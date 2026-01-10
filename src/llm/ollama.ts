/**
 * Ollama LLM Client
 * Connects to locally running Ollama for offline LLM inference
 */

const OLLAMA_BASE_URL = process.env.OLLAMA_URL || "http://localhost:11434";
const OLLAMA_MODEL = process.env.OLLAMA_MODEL || "llama3.1:8b";

interface OllamaResponse {
  model: string;
  response: string;
  done: boolean;
}

/**
 * Check if Ollama is running and accessible
 */
export async function isOllamaAvailable(): Promise<boolean> {
  try {
    const response = await fetch(`${OLLAMA_BASE_URL}/api/tags`, {
      method: "GET",
      signal: AbortSignal.timeout(3000), // 3 second timeout
    });
    return response.ok;
  } catch {
    return false;
  }
}

/**
 * Get list of available models in Ollama
 */
export async function getOllamaModels(): Promise<string[]> {
  try {
    const response = await fetch(`${OLLAMA_BASE_URL}/api/tags`);
    if (!response.ok) return [];
    const data = await response.json();
    return data.models?.map((m: any) => m.name) || [];
  } catch {
    return [];
  }
}

/**
 * Find the best available model
 * Prefers the configured model, falls back to first available
 */
async function findBestModel(): Promise<string | null> {
  const models = await getOllamaModels();
  
  if (models.length === 0) {
    return null;
  }

  // Check if configured model is available
  if (models.includes(OLLAMA_MODEL)) {
    return OLLAMA_MODEL;
  }

  // Check for partial match (e.g., "llama3.1" matches "llama3.1:8b")
  const partialMatch = models.find(m => 
    m.startsWith(OLLAMA_MODEL) || OLLAMA_MODEL.startsWith(m.split(':')[0])
  );
  if (partialMatch) {
    return partialMatch;
  }

  // Fall back to first available model
  console.log(`   ⚠️ Configured model "${OLLAMA_MODEL}" not found. Using "${models[0]}"`);
  return models[0];
}

/**
 * Call Ollama API for text generation
 */
export async function callOllama(prompt: string): Promise<string> {
  const available = await isOllamaAvailable();
  if (!available) {
    throw new Error("Ollama is not running. Start it with: ollama serve");
  }

  const modelToUse = await findBestModel();
  if (!modelToUse) {
    throw new Error("No Ollama models installed. Run: ollama pull llama3.1:8b");
  }

  console.log(`   🦙 Using Ollama model: ${modelToUse}`);

  const response = await fetch(`${OLLAMA_BASE_URL}/api/generate`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model: modelToUse,
      prompt: prompt,
      stream: false,
      options: {
        temperature: 0.7,
        num_predict: 4096, // Max output tokens
        num_ctx: 8192, // Context window
      },
    }),
  });

  if (!response.ok) {
    const error = await response.text();
    throw new Error(`Ollama API error: ${error}`);
  }

  const data: OllamaResponse = await response.json();
  return data.response;
}
