/**
 * Unified LLM Interface
 * 
 * Priority Order:
 * 1. Gemini 2.5 Pro (best quality)
 * 2. Gemini 2.5 Flash (fast)
 * 3. Gemini 2.0 Flash (stable)
 * 4. Gemini 2.0 Flash-Lite (lightweight)
 * 5. Gemini 1.5 Flash (legacy)
 * 6. Gemini 1.5 Pro (legacy)
 * 7. Ollama/Llama (local fallback, unlimited)
 */

import { callGemini, getGeminiModels, AllModelsExhaustedError } from "./gemini.js";
import { callOllama, isOllamaAvailable } from "./ollama.js";

export type LLMProvider = "gemini" | "ollama" | "auto";

interface LLMConfig {
  provider: LLMProvider;
  enableFallback: boolean;
}

// Default configuration
const config: LLMConfig = {
  provider: (process.env.LLM_PROVIDER as LLMProvider) || "auto",
  enableFallback: process.env.LLM_FALLBACK !== "false",
};

/**
 * Call LLM with automatic fallback support
 * 
 * Flow:
 * 1. If provider="gemini" -> Try all Gemini models in order, no Ollama fallback
 * 2. If provider="ollama" -> Use Ollama only
 * 3. If provider="auto" -> Try all Gemini models, then fallback to Ollama
 */
export async function callLLM(prompt: string): Promise<string> {
  const provider = config.provider;

  // Direct Ollama selection
  if (provider === "ollama") {
    console.log("   🦙 Using Ollama directly");
    return callOllama(prompt);
  }

  // Gemini only (no fallback)
  if (provider === "gemini") {
    console.log("   🤖 Using Gemini (trying all models in order)...");
    return callGemini(prompt);
  }

  // Auto mode: Try all Gemini models first, then fallback to Ollama
  try {
    console.log("   🤖 Trying Gemini models (2.5 Flash → 2.5 Flash-Lite → 3 Flash → 2.0 Flash → 2.0 Flash-Lite)...");
    const result = await callGemini(prompt);
    return result;
  } catch (geminiError: any) {
    // Check if we should fallback to Ollama
    const shouldFallback = 
      geminiError instanceof AllModelsExhaustedError ||
      geminiError?.message?.includes("429") ||
      geminiError?.message?.includes("quota") ||
      geminiError?.message?.includes("exhausted") ||
      geminiError?.message?.includes("RESOURCE_EXHAUSTED");

    if (shouldFallback && config.enableFallback) {
      console.log("   ⚠️ All Gemini models exhausted. Checking Ollama fallback...");
      
      const ollamaAvailable = await isOllamaAvailable();
      if (ollamaAvailable) {
        console.log("   🔄 Falling back to Ollama (local Llama)...");
        return callOllama(prompt);
      } else {
        console.log("   ❌ Ollama not available. Start with: ollama serve");
        console.log("   💡 Or install: brew install ollama && ollama pull llama3.1:8b");
        throw geminiError;
      }
    }

    throw geminiError;
  }
}

/**
 * Get current LLM provider status
 */
export async function getLLMStatus(): Promise<{
  provider: LLMProvider;
  geminiConfigured: boolean;
  geminiModels: { name: string; displayName: string }[];
  ollamaAvailable: boolean;
}> {
  const geminiConfigured = !!process.env.GEMINI_API_KEY;
  const ollamaAvailable = await isOllamaAvailable();

  return {
    provider: config.provider,
    geminiConfigured,
    geminiModels: getGeminiModels(),
    ollamaAvailable,
  };
}

/**
 * Set LLM provider at runtime
 */
export function setLLMProvider(provider: LLMProvider): void {
  config.provider = provider;
}

export { callGemini, getGeminiModels, AllModelsExhaustedError } from "./gemini.js";
export { callOllama, isOllamaAvailable } from "./ollama.js";
