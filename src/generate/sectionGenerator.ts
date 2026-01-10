// Load environment variables first
import dotenv from "dotenv";
dotenv.config();

console.log("🔥 sectionGenerator.ts loaded");

import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";
import { callLLM } from "../llm/index.js";
import { loadRagContext } from "../rag/ragLoader.js";
import { buildSectionPrompt, GlobalInstructions, SectionConfig } from "../prompt/promptBuilder.js";

// ESM __dirname equivalent
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const ROOT = process.cwd();
const RUNS_DIR = path.join(ROOT, "runs", "latest", "section-drafts");
const SECTIONS_FILE = path.join(__dirname, "solutionSections.json");

interface SolutionSections {
  documentTitle: string;
  globalInstructions: GlobalInstructions;
  sections: SectionConfig[];
}

/**
 * Zero-pad a number to 2 digits
 */
function padOrder(order: number): string {
  return order.toString().padStart(2, "0");
}

/**
 * Generate all sections from the solution sections JSON
 */
export async function generateAllSections(): Promise<void> {
  // 1. Ensure output directory exists
  fs.mkdirSync(RUNS_DIR, { recursive: true });

  // 2. Load section definitions
  const raw = fs.readFileSync(SECTIONS_FILE, "utf-8");
  const parsed: SolutionSections = JSON.parse(raw);

  // 3. Sort sections by order
  const sections = parsed.sections.sort((a, b) => a.order - b.order);

  console.log(`📄 Document: ${parsed.documentTitle}`);
  console.log(`📋 Sections to generate: ${sections.length}`);
  console.log("");

  // 4. Generate each section
  for (const section of sections) {
    console.log(`🧠 Generating section: ${section.id}`);

    // 4a. Load RAG context for this section's scopes
    if (section.ragScopes && section.ragScopes.length > 0) {
      console.log(`   📚 RAG scopes: ${section.ragScopes.join(", ")}`);
    }
    const ragContext = await loadRagContext(section.ragScopes || []);

    // 4b. Build the prompt using the exact template
    const prompt = buildSectionPrompt({
      documentTitle: parsed.documentTitle,
      globalInstructions: parsed.globalInstructions,
      section,
      ragContext,
    });

    // 4c. Call LLM (Gemini primary, Ollama fallback)
    const text = await callLLM(prompt);

    // 4d. Write output file with zero-padded order
    const filename = `${padOrder(section.order)}-${section.id}.md`;
    const outPath = path.join(RUNS_DIR, filename);
    
    // Add section header to output
    const output = `# ${section.title}\n\n${text}`;
    fs.writeFileSync(outPath, output);

    console.log(`✅ Written ${outPath}`);
  }

  console.log("");
  console.log("🎉 All sections generated");
}

// Run if executed directly
generateAllSections().catch((err) => {
  console.error("❌ Section generation failed");
  console.error(err);
  process.exit(1);
});
