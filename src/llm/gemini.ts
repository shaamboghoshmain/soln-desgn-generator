import { GoogleGenerativeAI } from "@google/generative-ai";

/**
 * Gemini models to try in order (most capable first)
 * Based on free tier allocations:
 * 
 * Model                  | RPM  | RPD    | Context
 * -----------------------|------|--------|----------
 * Gemini 2.5 Flash       | 5    | ~50    | 1M tokens
 * Gemini 2.5 Flash-Lite  | 10   | ~1,500 | 1M tokens
 * Gemini 3 Flash         | 5    | ~50    | 1M tokens
 * Gemini Robotics        | 10   | ~250   | 2M tokens
 * Gemma 3                | 30   | ~1,500 | 8K tokens (too small for RAG)
 * 
 * After these, fallback to local Llama
 */
const GEMINI_MODELS = [
  { name: "gemini-2.5-flash-preview-05-20", displayName: "Gemini 2.5 Flash", rpm: 5, rpd: 50 },
  { name: "gemini-2.5-flash-lite-preview-06-17", displayName: "Gemini 2.5 Flash-Lite", rpm: 10, rpd: 1500 },
  { name: "gemini-3-flash", displayName: "Gemini 3 Flash", rpm: 5, rpd: 50 },
  { name: "gemini-2.0-flash", displayName: "Gemini 2.0 Flash (fallback)", rpm: 15, rpd: 1500 },
  { name: "gemini-2.0-flash-lite", displayName: "Gemini 2.0 Flash-Lite", rpm: 30, rpd: 1500 },
] as const;

// Rate limiting configuration
const DELAY_BETWEEN_CALLS_MS = 2000; // 2 seconds between calls
const MAX_RETRIES_PER_MODEL = 2;
const RETRY_DELAY_MS = 5000; // 5 seconds retry delay

let lastCallTime = 0;

/**
 * Sleep for a specified duration
 */
function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Check if error is rate limit or quota related
 */
function isRateLimitError(err: any): boolean {
  const status = err?.status;
  const message = err?.message || "";
  
  return (
    status === 429 ||
    status === 503 ||
    message.includes("429") ||
    message.includes("503") ||
    message.includes("quota") ||
    message.includes("rate") ||
    message.includes("overloaded") ||
    message.includes("RESOURCE_EXHAUSTED")
  );
}

/**
 * Check if error means model doesn't exist
 */
function isModelNotFoundError(err: any): boolean {
  const status = err?.status;
  const message = err?.message || "";
  
  return (
    status === 404 ||
    message.includes("404") ||
    message.includes("not found") ||
    message.includes("does not exist") ||
    message.includes("not supported")
  );
}

/**
 * Try calling a specific Gemini model
 */
async function tryModel(
  genAI: GoogleGenerativeAI,
  modelConfig: typeof GEMINI_MODELS[number],
  prompt: string
): Promise<{ success: boolean; result?: string; error?: any; shouldTryNext: boolean; isQuotaError: boolean }> {
  
  const model = genAI.getGenerativeModel({ model: modelConfig.name });

  for (let attempt = 1; attempt <= MAX_RETRIES_PER_MODEL; attempt++) {
    try {
      lastCallTime = Date.now();
      const result = await model.generateContent(prompt);
      return { success: true, result: result.response.text(), shouldTryNext: false, isQuotaError: false };
    } catch (err: any) {
      // Model doesn't exist - skip to next model immediately
      if (isModelNotFoundError(err)) {
        console.log(`   ⚠️ ${modelConfig.displayName} not available, trying next...`);
        return { success: false, error: err, shouldTryNext: true, isQuotaError: false };
      }

      // Rate limit - retry a couple times then try next model
      if (isRateLimitError(err)) {
        if (attempt < MAX_RETRIES_PER_MODEL) {
          console.log(`   ⚠️ ${modelConfig.displayName}: Rate limited (attempt ${attempt}/${MAX_RETRIES_PER_MODEL}). Waiting ${RETRY_DELAY_MS / 1000}s...`);
          await sleep(RETRY_DELAY_MS);
          continue;
        }
        console.log(`   ⚠️ ${modelConfig.displayName}: Quota exhausted, trying next model...`);
        return { success: false, error: err, shouldTryNext: true, isQuotaError: true };
      }

      // Other error - fail immediately
      console.log(`   ❌ ${modelConfig.displayName}: Error - ${err.message?.slice(0, 100)}`);
      return { success: false, error: err, shouldTryNext: false, isQuotaError: false };
    }
  }

  return { success: false, shouldTryNext: true, isQuotaError: true };
}

/**
 * Custom error class to indicate all models exhausted (for Ollama fallback)
 */
export class AllModelsExhaustedError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AllModelsExhaustedError";
  }
}

/**
 * Call Gemini API, trying multiple models in order of capability
 * Order: 2.5 Flash → 2.5 Flash-Lite → 3 Flash → 2.0 Flash → 2.0 Flash-Lite → Ollama
 */
export async function callGemini(prompt: string): Promise<string> {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    throw new Error("GEMINI_API_KEY is not set in environment");
  }

  const genAI = new GoogleGenerativeAI(apiKey);

  // Rate limiting: ensure minimum delay between calls
  const now = Date.now();
  const timeSinceLastCall = now - lastCallTime;
  if (lastCallTime > 0 && timeSinceLastCall < DELAY_BETWEEN_CALLS_MS) {
    const waitTime = DELAY_BETWEEN_CALLS_MS - timeSinceLastCall;
    await sleep(waitTime);
  }

  let lastError: any = null;
  let anyQuotaError = false;

  // Try each model in order
  for (const modelConfig of GEMINI_MODELS) {
    console.log(`   🤖 Trying ${modelConfig.displayName}...`);

    const { success, result, error, shouldTryNext, isQuotaError } = await tryModel(genAI, modelConfig, prompt);

    if (success && result) {
      console.log(`   ✅ Success with ${modelConfig.displayName}`);
      return result;
    }

    lastError = error;
    if (isQuotaError) {
      anyQuotaError = true;
    }

    if (!shouldTryNext) {
      break;
    }

    // Small delay before trying next model
    await sleep(1000);
  }

  console.error("🔥 ALL GEMINI MODELS EXHAUSTED 🔥");
  
  // Throw a special error that triggers Ollama fallback
  if (anyQuotaError) {
    throw new AllModelsExhaustedError("All Gemini models exhausted due to rate limits");
  }
  
  throw lastError || new Error("All Gemini models failed");
}

/**
 * Get list of available Gemini models with their display names
 */
export function getGeminiModels(): { name: string; displayName: string }[] {
  return GEMINI_MODELS.map(m => ({ name: m.name, displayName: m.displayName }));
}
