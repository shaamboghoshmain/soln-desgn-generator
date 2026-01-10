/**
 * Cursor-Assisted Section Generator
 * 
 * Generates prompts for manual use with Cursor's built-in Claude chat.
 * Workflow:
 * 1. Select a section
 * 2. Tool generates and saves the full prompt
 * 3. Copy prompt to Cursor chat
 * 4. Paste response back
 * 5. Tool saves to correct location
 */

import dotenv from "dotenv";
dotenv.config();

import fs from "fs";
import path from "path";
import readline from "readline";
import { fileURLToPath } from "url";
import { loadRagContext } from "../rag/ragLoader.js";
import { buildSectionPrompt, GlobalInstructions, SectionConfig } from "../prompt/promptBuilder.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const ROOT = process.cwd();
const RUNS_DIR = path.join(ROOT, "runs", "latest", "section-drafts");
const PROMPTS_DIR = path.join(ROOT, "runs", "latest", "prompts");
const SECTIONS_FILE = path.join(ROOT, "src", "generate", "solutionSections.json");

interface SolutionSections {
  documentTitle: string;
  globalInstructions: GlobalInstructions;
  sections: SectionConfig[];
}

function padOrder(order: number): string {
  return order.toString().padStart(2, "0");
}

function sectionExists(order: number, id: string): boolean {
  const filename = `${padOrder(order)}-${id}.md`;
  return fs.existsSync(path.join(RUNS_DIR, filename));
}

function displaySections(sections: SectionConfig[]): void {
  console.log("\n" + "=".repeat(80));
  console.log("📋 CURSOR-ASSISTED SECTION GENERATOR");
  console.log("=".repeat(80));
  console.log("");

  for (const section of sections) {
    const exists = sectionExists(section.order, section.id);
    const status = exists ? "✅" : "⏳";
    const ragScopes = section.ragScopes?.length 
      ? section.ragScopes.join(", ") 
      : "(no RAG)";

    console.log(`${status} [${padOrder(section.order)}] ${section.title}`);
    console.log(`       RAG: ${ragScopes}`);
  }

  console.log("");
  console.log("=".repeat(80));
}

async function promptUser(rl: readline.Interface, question: string): Promise<string> {
  return new Promise((resolve) => {
    rl.question(question, (answer) => resolve(answer.trim()));
  });
}

async function readMultilineInput(rl: readline.Interface): Promise<string> {
  console.log("\n📝 Paste the LLM response below.");
  console.log("   When done, type 'END' on a new line and press Enter:\n");
  console.log("─".repeat(60));

  const lines: string[] = [];
  
  return new Promise((resolve) => {
    const lineHandler = (line: string) => {
      if (line.trim().toUpperCase() === "END") {
        rl.removeListener("line", lineHandler);
        resolve(lines.join("\n"));
      } else {
        lines.push(line);
      }
    };
    rl.on("line", lineHandler);
  });
}

async function generatePromptForSection(
  section: SectionConfig,
  parsed: SolutionSections
): Promise<{ prompt: string; promptFile: string }> {
  console.log("");
  console.log("=".repeat(60));
  console.log(`📝 Preparing: [${padOrder(section.order)}] ${section.title}`);
  console.log("=".repeat(60));

  if (section.ragScopes?.length) {
    console.log(`📚 Loading RAG context from: ${section.ragScopes.join(", ")}`);
  }

  // Load RAG context
  const ragContext = await loadRagContext(section.ragScopes || []);

  // Build prompt
  const prompt = buildSectionPrompt({
    documentTitle: parsed.documentTitle,
    globalInstructions: parsed.globalInstructions,
    section,
    ragContext,
  });

  // Save prompt to file
  fs.mkdirSync(PROMPTS_DIR, { recursive: true });
  const promptFilename = `${padOrder(section.order)}-${section.id}-prompt.md`;
  const promptFile = path.join(PROMPTS_DIR, promptFilename);
  fs.writeFileSync(promptFile, prompt);

  console.log(`\n✅ Prompt saved to: ${promptFilename}`);
  console.log(`   Size: ${prompt.length} chars (~${Math.round(prompt.length / 4)} tokens)`);

  return { prompt, promptFile };
}

function saveResponse(section: SectionConfig, response: string): string {
  fs.mkdirSync(RUNS_DIR, { recursive: true });
  const filename = `${padOrder(section.order)}-${section.id}.md`;
  const outPath = path.join(RUNS_DIR, filename);
  
  // Add section header
  const output = `# ${section.title}\n\n${response}`;
  fs.writeFileSync(outPath, output);

  return filename;
}

async function main() {
  console.log("🎯 Cursor-Assisted Section Generator");
  console.log("────────────────────────────────────");
  console.log("");
  console.log("This tool generates prompts for use with Cursor's built-in chat.");
  console.log("You copy the prompt → paste in Cursor → paste response back here.");
  console.log("");

  // Load sections
  const raw = fs.readFileSync(SECTIONS_FILE, "utf-8");
  const parsed: SolutionSections = JSON.parse(raw);
  const sections = parsed.sections.sort((a, b) => a.order - b.order);

  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  let running = true;

  while (running) {
    displaySections(sections);

    const input = await promptUser(rl, "\n🎯 Enter section number (1-20), or 'q' to quit: ");

    if (input.toLowerCase() === "q") {
      console.log("\n👋 Goodbye!");
      running = false;
      continue;
    }

    const sectionNum = parseInt(input, 10);
    if (isNaN(sectionNum) || sectionNum < 1 || sectionNum > 20) {
      console.log("❌ Invalid section number.");
      continue;
    }

    const section = sections.find((s) => s.order === sectionNum);
    if (!section) {
      console.log("❌ Section not found.");
      continue;
    }

    // Step 1: Generate prompt
    const { prompt, promptFile } = await generatePromptForSection(section, parsed);

    // Step 2: Show instructions
    console.log("\n" + "═".repeat(60));
    console.log("📋 NEXT STEPS:");
    console.log("═".repeat(60));
    console.log("");
    console.log("1. Open the prompt file in Cursor:");
    console.log(`   ${promptFile}`);
    console.log("");
    console.log("2. Select all content (Cmd+A) and copy (Cmd+C)");
    console.log("");
    console.log("3. Open Cursor Chat (Cmd+L) and paste the prompt");
    console.log("");
    console.log("4. Wait for Claude to generate the response");
    console.log("");
    console.log("5. Copy the ENTIRE response from Cursor");
    console.log("");
    console.log("═".repeat(60));

    const proceed = await promptUser(rl, "\nReady to paste response? (y/n): ");
    
    if (proceed.toLowerCase() !== "y") {
      console.log("⏭️  Skipped. Prompt is saved for later use.");
      continue;
    }

    // Step 3: Get response from user
    const response = await readMultilineInput(rl);

    if (response.trim().length === 0) {
      console.log("❌ Empty response. Skipped.");
      continue;
    }

    // Step 4: Save response
    const savedFilename = saveResponse(section, response);
    console.log("\n" + "─".repeat(60));
    console.log(`✅ Saved: ${savedFilename} (${response.length} chars)`);
    console.log("─".repeat(60));
  }

  rl.close();
}

main().catch((err) => {
  console.error("❌ Error:", err);
  process.exit(1);
});

