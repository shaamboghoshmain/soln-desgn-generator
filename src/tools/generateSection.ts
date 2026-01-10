/**
 * Interactive Section Generator
 * Allows selecting and generating individual sections one at a time
 */

// Load environment variables first
import dotenv from "dotenv";
dotenv.config();

import fs from "fs";
import path from "path";
import readline from "readline";
import { fileURLToPath } from "url";
import { callLLM, getLLMStatus } from "../llm/index.js";
import { loadRagContext } from "../rag/ragLoader.js";
import { buildSectionPrompt, GlobalInstructions, SectionConfig } from "../prompt/promptBuilder.js";

// ESM __dirname equivalent
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const ROOT = process.cwd();
const RUNS_DIR = path.join(ROOT, "runs", "latest", "section-drafts");
const SECTIONS_FILE = path.join(ROOT, "src", "generate", "solutionSections.json");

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
 * Check if a section file already exists
 */
function sectionExists(order: number, id: string): boolean {
  const filename = `${padOrder(order)}-${id}.md`;
  const filePath = path.join(RUNS_DIR, filename);
  return fs.existsSync(filePath);
}

/**
 * Display all sections with their RAG scopes
 */
function displaySections(sections: SectionConfig[]): void {
  console.log("\n" + "=".repeat(80));
  console.log("📋 SOLUTION DESIGN SECTIONS");
  console.log("=".repeat(80));
  console.log("");

  for (const section of sections) {
    const exists = sectionExists(section.order, section.id);
    const status = exists ? "✅" : "⏳";
    const ragScopes = section.ragScopes && section.ragScopes.length > 0 
      ? section.ragScopes.join(", ") 
      : "(no RAG context)";

    console.log(`${status} [${padOrder(section.order)}] ${section.title}`);
    console.log(`       Format: ${section.format}${section.diagramType ? ` (${section.diagramType})` : ""}`);
    console.log(`       RAG Scopes: ${ragScopes}`);
    console.log("");
  }

  console.log("=".repeat(80));
  console.log("Legend: ✅ = Already generated, ⏳ = Pending");
  console.log("=".repeat(80));
}

/**
 * Prompt user to select a section
 */
async function promptForSection(rl: readline.Interface, maxOrder: number): Promise<number | null> {
  return new Promise((resolve) => {
    rl.question("\n🎯 Enter section number to generate (1-20), 'all' for all pending, or 'q' to quit: ", (answer) => {
      const trimmed = answer.trim().toLowerCase();
      
      if (trimmed === "q" || trimmed === "quit" || trimmed === "exit") {
        resolve(null);
        return;
      }
      
      if (trimmed === "all") {
        resolve(-1); // Special value for "all pending"
        return;
      }
      
      const num = parseInt(trimmed, 10);
      if (isNaN(num) || num < 1 || num > maxOrder) {
        console.log(`❌ Invalid selection. Please enter a number between 1 and ${maxOrder}.`);
        resolve(0); // 0 = invalid, try again
        return;
      }
      
      resolve(num);
    });
  });
}

/**
 * Generate a single section
 */
async function generateSection(
  section: SectionConfig,
  parsed: SolutionSections
): Promise<boolean> {
  console.log("");
  console.log("=".repeat(60));
  console.log(`🧠 Generating: [${padOrder(section.order)}] ${section.title}`);
  console.log("=".repeat(60));

  if (section.ragScopes && section.ragScopes.length > 0) {
    console.log(`📚 Loading RAG context from: ${section.ragScopes.join(", ")}`);
  }

  try {
    // Load RAG context
    const ragContext = await loadRagContext(section.ragScopes || []);

    // Build prompt
    const prompt = buildSectionPrompt({
      documentTitle: parsed.documentTitle,
      globalInstructions: parsed.globalInstructions,
      section,
      ragContext,
    });

    console.log(`📝 Prompt size: ${prompt.length} characters (~${Math.round(prompt.length / 4)} tokens)`);
    console.log(`🔄 Calling LLM (Gemini → Ollama fallback)...`);

    // Call LLM with fallback
    const text = await callLLM(prompt);

    // Write output
    fs.mkdirSync(RUNS_DIR, { recursive: true });
    const filename = `${padOrder(section.order)}-${section.id}.md`;
    const outPath = path.join(RUNS_DIR, filename);
    const output = `# ${section.title}\n\n${text}`;
    fs.writeFileSync(outPath, output);

    console.log(`✅ Written: ${filename} (${output.length} chars)`);
    return true;
  } catch (err: any) {
    console.error(`❌ Failed to generate section: ${err.message}`);
    return false;
  }
}

/**
 * Main interactive function
 */
async function main() {
  console.log("🔥 Interactive Section Generator");
  console.log("");

  // Load section definitions
  const raw = fs.readFileSync(SECTIONS_FILE, "utf-8");
  const parsed: SolutionSections = JSON.parse(raw);
  const sections = parsed.sections.sort((a, b) => a.order - b.order);

  console.log(`📄 Document: ${parsed.documentTitle}`);
  console.log(`📋 Total sections: ${sections.length}`);

  // Create readline interface
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  let running = true;

  while (running) {
    // Display sections
    displaySections(sections);

    // Get user selection
    const selection = await promptForSection(rl, sections.length);

    if (selection === null) {
      // User wants to quit
      console.log("\n👋 Goodbye!");
      running = false;
      continue;
    }

    if (selection === 0) {
      // Invalid input, show menu again
      continue;
    }

    if (selection === -1) {
      // Generate all pending sections
      console.log("\n🚀 Generating all pending sections...");
      for (const section of sections) {
        if (!sectionExists(section.order, section.id)) {
          const success = await generateSection(section, parsed);
          if (!success) {
            console.log("\n⚠️ Stopping due to error. Try again later for remaining sections.");
            break;
          }
        }
      }
      continue;
    }

    // Generate selected section
    const selectedSection = sections.find((s) => s.order === selection);
    if (!selectedSection) {
      console.log(`❌ Section ${selection} not found.`);
      continue;
    }

    await generateSection(selectedSection, parsed);
  }

  rl.close();
}

// Run
main().catch((err) => {
  console.error("❌ Error:", err);
  process.exit(1);
});

