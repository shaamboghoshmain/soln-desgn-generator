/**
 * Coherence Validator for Solution Design Sections
 * 
 * This tool reads all generated section drafts and validates that they
 * form one coherent, internally consistent solution design document.
 * 
 * Usage: npm run validate:coherence
 */

import dotenv from "dotenv";
dotenv.config();

import fs from "fs";
import path from "path";
import readline from "readline";
import { fileURLToPath } from "url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const ROOT = process.cwd();
const RUNS_DIR = path.join(ROOT, "runs", "latest");
const SECTION_DRAFTS_DIR = path.join(RUNS_DIR, "section-drafts");
const VALIDATION_DIR = path.join(RUNS_DIR, "validation");
const SECTIONS_FILE = path.join(__dirname, "..", "generate", "solutionSections.json");

interface SectionConfig {
  id: string;
  title: string;
  order: number;
  format: string;
  ragScopes?: string[];
}

interface SolutionSections {
  documentTitle: string;
  globalInstructions: {
    persona: string;
    terminology: string;
    coherenceRule: string;
  };
  sections: SectionConfig[];
}

interface GeneratedSection {
  order: number;
  id: string;
  title: string;
  filename: string;
  content: string;
  wordCount: number;
}

function padOrder(order: number): string {
  return order.toString().padStart(2, "0");
}

/**
 * Load all generated section drafts
 */
function loadGeneratedSections(sections: SectionConfig[]): GeneratedSection[] {
  const generated: GeneratedSection[] = [];

  for (const section of sections) {
    const filename = `${padOrder(section.order)}-${section.id}.md`;
    const filepath = path.join(SECTION_DRAFTS_DIR, filename);

    if (fs.existsSync(filepath)) {
      const content = fs.readFileSync(filepath, "utf-8");
      const wordCount = content.split(/\s+/).filter((w) => w.length > 0).length;

      generated.push({
        order: section.order,
        id: section.id,
        title: section.title,
        filename,
        content,
        wordCount,
      });
    }
  }

  return generated.sort((a, b) => a.order - b.order);
}

/**
 * Build the coherence validation prompt
 */
function buildCoherencePrompt(
  documentTitle: string,
  globalInstructions: SolutionSections["globalInstructions"],
  sections: GeneratedSection[]
): string {
  const sectionContents = sections
    .map(
      (s) => `
================================================================================
SECTION ${padOrder(s.order)}: ${s.title}
================================================================================
${s.content}
`
    )
    .join("\n\n");

  return `# SOLUTION DESIGN COHERENCE VALIDATION

## DOCUMENT CONTEXT
Document Title: ${documentTitle}
Total Sections Generated: ${sections.length}
Total Word Count: ${sections.reduce((sum, s) => sum + s.wordCount, 0).toLocaleString()}

## YOUR ROLE
You are a Senior Salesforce Solution Architect reviewing a complete solution design document.
Your task is to validate that ALL sections below form ONE coherent, internally consistent solution.

## VALIDATION CRITERIA

### 1. Terminology Consistency
- Are the same terms used consistently across all sections?
- Are Salesforce and Health Cloud standard terms used correctly?
- Are custom object/field names consistent throughout?

### 2. Architectural Coherence
- Does the High-Level Architecture align with Solution Components?
- Do the Data Model changes support the Functional Overview?
- Are all referenced components actually defined somewhere?

### 3. Requirements Traceability
- Do the solution sections address all requirements mentioned in Overview?
- Are there any requirements mentioned but not addressed?
- Are there solution components without a clear requirement?

### 4. Security Alignment
- Do security sections align with component security contexts?
- Are personas consistently referenced across sections?
- Do sharing strategies match the functional descriptions?

### 5. Cross-Reference Accuracy
- When one section references another, is the reference accurate?
- Are dependency relationships consistent?
- Do "Not Covered" items match what's actually excluded?

### 6. Technical Consistency
- Are API names used consistently?
- Are trigger handlers, services, and flows referenced correctly?
- Do field types and relationships match across sections?

---

## SECTIONS TO VALIDATE

${sectionContents}

---

## OUTPUT FORMAT

Provide your validation report in the following format:

### COHERENCE SCORE: [1-10]/10

### SUMMARY
[2-3 sentence overall assessment]

### ✅ STRENGTHS
[What's working well across sections]

### ⚠️ INCONSISTENCIES FOUND
[List each inconsistency with specific section references]

Format each inconsistency as:
- **Issue**: [Description]
  - **Found in**: Section X (line/paragraph reference)
  - **Conflicts with**: Section Y (line/paragraph reference)
  - **Recommendation**: [How to fix]

### 🔗 MISSING CROSS-REFERENCES
[Any sections that should reference each other but don't]

### 📋 REQUIREMENTS COVERAGE
[Quick check: Are all requirements from Overview addressed?]

### 🔧 RECOMMENDED FIXES
[Prioritized list of fixes, most important first]

---

NOW PERFORM THE COHERENCE VALIDATION:`;
}

/**
 * Generate a summary of what sections exist
 */
function generateSectionSummary(
  allSections: SectionConfig[],
  generated: GeneratedSection[]
): string {
  const generatedIds = new Set(generated.map((g) => g.id));

  let summary = `
================================================================================
📋 SECTION STATUS SUMMARY
================================================================================

`;

  for (const section of allSections.sort((a, b) => a.order - b.order)) {
    const isGenerated = generatedIds.has(section.id);
    const genSection = generated.find((g) => g.id === section.id);
    const status = isGenerated ? "✅" : "⏳";
    const words = genSection ? `(${genSection.wordCount.toLocaleString()} words)` : "";
    summary += `${status} [${padOrder(section.order)}] ${section.title} ${words}\n`;
  }

  summary += `
--------------------------------------------------------------------------------
Generated: ${generated.length}/${allSections.length} sections
Total words: ${generated.reduce((sum, s) => sum + s.wordCount, 0).toLocaleString()}
--------------------------------------------------------------------------------
`;

  return summary;
}

async function promptUser(query: string): Promise<string> {
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });
  return new Promise((resolve) => {
    rl.question(query, (answer) => {
      rl.close();
      resolve(answer);
    });
  });
}

async function main() {
  console.log("🔍 Solution Design Coherence Validator");
  console.log("────────────────────────────────────────\n");

  // Ensure directories exist
  fs.mkdirSync(VALIDATION_DIR, { recursive: true });

  // Load section definitions
  if (!fs.existsSync(SECTIONS_FILE)) {
    console.error("❌ Section definitions not found:", SECTIONS_FILE);
    process.exit(1);
  }

  const raw = fs.readFileSync(SECTIONS_FILE, "utf-8");
  const parsed: SolutionSections = JSON.parse(raw);
  const allSections = parsed.sections.sort((a, b) => a.order - b.order);

  console.log(`📄 Document: ${parsed.documentTitle}`);
  console.log(`📋 Total defined sections: ${allSections.length}\n`);

  // Check for section drafts directory
  if (!fs.existsSync(SECTION_DRAFTS_DIR)) {
    console.error("❌ No section drafts directory found:", SECTION_DRAFTS_DIR);
    console.log("   Run 'npm run generate:cursor' to generate sections first.");
    process.exit(1);
  }

  // Load generated sections
  const generated = loadGeneratedSections(allSections);

  if (generated.length === 0) {
    console.error("❌ No generated sections found in:", SECTION_DRAFTS_DIR);
    console.log("   Run 'npm run generate:cursor' to generate sections first.");
    process.exit(1);
  }

  // Display summary
  console.log(generateSectionSummary(allSections, generated));

  // Check minimum sections for coherence validation
  if (generated.length < 3) {
    console.warn("⚠️ Warning: Only", generated.length, "section(s) generated.");
    console.warn("   Coherence validation works best with more sections.\n");
  }

  // Ask user to proceed
  const proceed = await promptUser(
    "\n🎯 Generate coherence validation prompt? (y/n): "
  );

  if (proceed.toLowerCase() !== "y") {
    console.log("Exiting.");
    process.exit(0);
  }

  // Build the coherence prompt
  console.log("\n============================================================");
  console.log("📝 Building coherence validation prompt...");
  console.log("============================================================\n");

  const prompt = buildCoherencePrompt(
    parsed.documentTitle,
    parsed.globalInstructions,
    generated
  );

  // Save the prompt
  const timestamp = new Date().toISOString().replace(/[:.]/g, "-").slice(0, 19);
  const promptFilename = `coherence-validation-${timestamp}.md`;
  const promptPath = path.join(VALIDATION_DIR, promptFilename);
  fs.writeFileSync(promptPath, prompt, "utf-8");

  // Also save as "latest"
  const latestPromptPath = path.join(VALIDATION_DIR, "coherence-validation-latest.md");
  fs.writeFileSync(latestPromptPath, prompt, "utf-8");

  const promptStats = {
    chars: prompt.length,
    tokens: Math.round(prompt.length / 4), // rough estimate
  };

  console.log(`✅ Coherence validation prompt saved!`);
  console.log(`   📁 File: ${promptPath}`);
  console.log(`   📁 Latest: ${latestPromptPath}`);
  console.log(`   📊 Size: ${promptStats.chars.toLocaleString()} chars (~${promptStats.tokens.toLocaleString()} tokens)`);

  console.log(`
════════════════════════════════════════════════════════════
📋 NEXT STEPS:
════════════════════════════════════════════════════════════

1. Open the validation prompt file in Cursor:
   ${latestPromptPath}

2. Copy the entire content

3. Paste into Cursor's chat (Claude) to get the validation report

4. Review the coherence report and address any issues

5. (Optional) Save the response to:
   ${VALIDATION_DIR}/coherence-report-${timestamp}.md

════════════════════════════════════════════════════════════
`);

  // Ask if user wants to paste response
  const saveResponse = await promptUser(
    "Would you like to paste the validation response now? (y/n): "
  );

  if (saveResponse.toLowerCase() === "y") {
    console.log("\nPaste the LLM response below. Type 'END' on a new line when done:\n");

    let response = "";
    const rlInput = readline.createInterface({
      input: process.stdin,
      output: process.stdout,
      terminal: false,
    });

    for await (const line of rlInput) {
      if (line.trim().toUpperCase() === "END") {
        break;
      }
      response += line + "\n";
    }
    rlInput.close();

    if (response.trim()) {
      const reportFilename = `coherence-report-${timestamp}.md`;
      const reportPath = path.join(VALIDATION_DIR, reportFilename);
      const latestReportPath = path.join(VALIDATION_DIR, "coherence-report-latest.md");

      const reportContent = `# Coherence Validation Report

**Generated:** ${new Date().toISOString()}
**Sections Validated:** ${generated.length}
**Total Words:** ${generated.reduce((sum, s) => sum + s.wordCount, 0).toLocaleString()}

---

${response.trim()}
`;

      fs.writeFileSync(reportPath, reportContent, "utf-8");
      fs.writeFileSync(latestReportPath, reportContent, "utf-8");

      console.log(`\n✅ Coherence report saved to:`);
      console.log(`   📁 ${reportPath}`);
      console.log(`   📁 ${latestReportPath}`);
    } else {
      console.log("No response received.");
    }
  }

  console.log("\n🎉 Done!");
}

main().catch((err) => {
  console.error("❌ Coherence validation failed");
  console.error(err);
  process.exit(1);
});

