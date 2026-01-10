/**
 * LLM-Powered Gap Analysis & Question Generator
 * 
 * Uses Cursor's chat (Claude) to intelligently analyze:
 * 1. All requirements vs existing implementation
 * 2. Security and compliance gaps
 * 3. Missing information and ambiguities
 * 4. Generate targeted, context-aware questions per story
 * 
 * Usage: npm run gap-analysis:llm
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
const INGEST_DIR = path.join(ROOT, "src", "ingest");
const RUNS_DIR = path.join(ROOT, "runs", "latest");
const GAP_ANALYSIS_DIR = path.join(RUNS_DIR, "gap-analysis");

// Text extensions to read
const TEXT_EXTENSIONS = new Set([".md", ".txt", ".xml", ".json", ".cls", ".trigger"]);
const SKIP_FILES = new Set([".DS_Store", "Thumbs.db", ".gitkeep", ".gitignore"]);

// Token limits per scope to avoid overwhelming the LLM
const MAX_TOKENS_PER_SCOPE = 15000; // ~60KB of text
const CHARS_PER_TOKEN = 4;

interface RagScope {
  name: string;
  description: string;
  priority: "primary" | "reference" | "existing";
}

const RAG_SCOPES: RagScope[] = [
  { name: "requirements", description: "User stories and acceptance criteria", priority: "primary" },
  { name: "old-solution", description: "Previous solution design to build upon", priority: "existing" },
  { name: "metadata", description: "Existing Apex classes, triggers, flows", priority: "existing" },
  { name: "security-architecture", description: "Security constraints and patterns", priority: "reference" },
  { name: "best-practices-framework", description: "Development standards", priority: "reference" },
];

/**
 * Recursively collect file paths from a directory
 */
function collectFilePaths(dir: string): string[] {
  if (!fs.existsSync(dir)) return [];
  
  const results: string[] = [];
  const entries = fs.readdirSync(dir, { withFileTypes: true });

  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);

    if (SKIP_FILES.has(entry.name) || entry.name.startsWith(".")) {
      continue;
    }

    if (entry.isDirectory()) {
      // Prefer 'converted' subdirectory if it exists
      const convertedPath = path.join(fullPath, "converted");
      if (fs.existsSync(convertedPath) && entry.name !== "converted") {
        results.push(...collectFilePaths(convertedPath));
      } else {
        results.push(...collectFilePaths(fullPath));
      }
    } else if (entry.isFile()) {
      const ext = path.extname(entry.name).toLowerCase();
      if (TEXT_EXTENSIONS.has(ext) || ext === "") {
        results.push(fullPath);
      }
    }
  }

  return results;
}

/**
 * Read file content safely with size limit
 */
function readFileContent(filePath: string, maxChars: number = 50000): string {
  try {
    const content = fs.readFileSync(filePath, "utf-8");
    if (content.length > maxChars) {
      return content.slice(0, maxChars) + "\n\n[... TRUNCATED for token limits ...]";
    }
    return content;
  } catch {
    return "";
  }
}

/**
 * Load RAG content for a scope with token limiting
 */
function loadScopeContent(scopeName: string): string {
  const scopeDir = path.join(INGEST_DIR, scopeName);
  if (!fs.existsSync(scopeDir)) {
    return `[No content found for scope: ${scopeName}]`;
  }

  const filePaths = collectFilePaths(scopeDir);
  const maxCharsTotal = MAX_TOKENS_PER_SCOPE * CHARS_PER_TOKEN;
  
  let content = "";
  let currentChars = 0;

  for (const filePath of filePaths) {
    if (currentChars >= maxCharsTotal) {
      content += `\n\n[... Additional files truncated for token limits ...]`;
      break;
    }

    const relativePath = path.relative(scopeDir, filePath);
    const fileContent = readFileContent(filePath, maxCharsTotal - currentChars);
    
    if (fileContent) {
      const fileBlock = `\n--- FILE: ${relativePath} ---\n${fileContent}\n`;
      content += fileBlock;
      currentChars += fileBlock.length;
    }
  }

  return content || "[No readable files found]";
}

/**
 * Build the comprehensive LLM prompt for gap analysis
 */
function buildGapAnalysisPrompt(): string {
  let prompt = `# LLM-Powered Gap Analysis for HZCC-238: Round Behaviour and Execution

## Your Role

You are a **Senior Salesforce Solution Architect** with deep expertise in:
- Salesforce Health Cloud implementation
- Population Health program management
- Enterprise security and compliance
- Apex, Flows, LWC development best practices

## Your Task

Analyze the requirements, existing implementation, and reference documentation to:

1. **Identify Gaps** - What's missing, ambiguous, or potentially problematic?
2. **Generate Questions** - Context-aware, specific questions per user story
3. **Assess Risks** - Technical, security, and implementation risks
4. **Recommend Sequence** - Optimal implementation order considering dependencies

---

## Analysis Framework

For each user story, analyze:

| Dimension | Questions to Consider |
|-----------|----------------------|
| **Functional** | Are acceptance criteria complete? Edge cases covered? |
| **Technical** | Data model clear? Integration points defined? |
| **Security** | Permission model specified? Audit requirements? |
| **UX** | User flows clear? Error handling defined? |
| **Testing** | Test scenarios identifiable? Data requirements? |
| **Dependencies** | Blocked by other stories? Enables other stories? |

---

`;

  // Add each RAG scope with clear categorization
  prompt += `## INPUT DOCUMENTS\n\n`;

  // Primary: Requirements
  prompt += `### 📋 PRIMARY: Requirements (What needs to be built)\n\n`;
  prompt += `These are the user stories from Epic HZCC-238 that need analysis:\n\n`;
  prompt += "```\n";
  prompt += loadScopeContent("requirements");
  prompt += "\n```\n\n";

  // Existing: Old Solution & Metadata
  prompt += `### 🔧 EXISTING: Implementation (What's already built)\n\n`;
  prompt += `Reference these to understand current state and what to extend:\n\n`;
  
  prompt += `#### Old Solution Design\n\n`;
  prompt += "```\n";
  prompt += loadScopeContent("old-solution");
  prompt += "\n```\n\n";

  prompt += `#### Metadata (Apex Classes, Triggers, etc.)\n\n`;
  prompt += "```\n";
  const metadataContent = loadScopeContent("metadata");
  // For metadata, just show class/trigger names, not full content
  const metadataSummary = summarizeMetadata(metadataContent);
  prompt += metadataSummary;
  prompt += "\n```\n\n";

  // Reference: Security & Best Practices
  prompt += `### 🔒 REFERENCE: Constraints & Standards\n\n`;
  
  prompt += `#### Security Architecture\n\n`;
  prompt += "```\n";
  prompt += loadScopeContent("security-architecture");
  prompt += "\n```\n\n";

  prompt += `#### Best Practices Framework\n\n`;
  prompt += "```\n";
  prompt += loadScopeContent("best-practices-framework");
  prompt += "\n```\n\n";

  // Output instructions
  prompt += `---

## REQUIRED OUTPUT FORMAT

Please provide your analysis in the following structure:

### 1. Executive Summary
- Overall assessment of requirements completeness (1-10 scale)
- Top 3 critical gaps that need immediate attention
- Recommended approach

### 2. Story-by-Story Analysis

For EACH user story (HZCC-271, 366, 367, etc.), provide:

#### [STORY-KEY]: [Story Title]

**Completeness Score:** X/10

**Gaps Identified:**
- Gap 1: [Description]
- Gap 2: [Description]

**Questions for BA/PO:**
1. [Specific, context-aware question]
2. [Specific, context-aware question]

**Technical Considerations:**
- [Technical note 1]
- [Technical note 2]

**Dependencies:**
- Depends on: [Other stories]
- Enables: [Other stories]

### 3. Cross-Cutting Concerns

**Security Gaps:**
- [List security-related gaps across all stories]

**Integration Gaps:**
- [List integration-related gaps]

**Data Model Gaps:**
- [List data model questions/gaps]

**Testing Considerations:**
- [What test scenarios are unclear?]

### 4. Risk Assessment

| Risk | Severity | Story | Mitigation |
|------|----------|-------|------------|
| [Risk 1] | High/Medium/Low | HZCC-XXX | [Mitigation approach] |

### 5. Recommended Implementation Sequence

1. **Phase 1:** [Stories] - Reason
2. **Phase 2:** [Stories] - Reason
3. **Phase 3:** [Stories] - Reason

### 6. Questions Requiring Immediate Clarification

List the TOP 10 most critical questions that MUST be answered before solution design can proceed.

---

NOW ANALYZE THE DOCUMENTS AND GENERATE THE GAP ANALYSIS:
`;

  return prompt;
}

/**
 * Summarize metadata content to show component names without full code
 */
function summarizeMetadata(content: string): string {
  const lines = content.split("\n");
  const components: { [key: string]: string[] } = {
    "Apex Classes": [],
    "Triggers": [],
    "Flows": [],
    "LWC": [],
    "Objects": [],
  };

  let currentFile = "";
  for (const line of lines) {
    if (line.startsWith("--- FILE:")) {
      currentFile = line.replace("--- FILE:", "").replace("---", "").trim();
      
      if (currentFile.endsWith(".cls")) {
        const className = path.basename(currentFile, ".cls");
        if (!components["Apex Classes"].includes(className)) {
          components["Apex Classes"].push(className);
        }
      } else if (currentFile.endsWith(".trigger")) {
        const triggerName = path.basename(currentFile, ".trigger");
        if (!components["Triggers"].includes(triggerName)) {
          components["Triggers"].push(triggerName);
        }
      } else if (currentFile.includes("/flows/")) {
        const flowName = path.basename(currentFile).replace(".flow-meta.xml", "");
        if (!components["Flows"].includes(flowName)) {
          components["Flows"].push(flowName);
        }
      } else if (currentFile.includes("/lwc/")) {
        const lwcMatch = currentFile.match(/lwc\/([^/]+)/);
        if (lwcMatch && !components["LWC"].includes(lwcMatch[1])) {
          components["LWC"].push(lwcMatch[1]);
        }
      } else if (currentFile.includes("/objects/")) {
        const objMatch = currentFile.match(/objects\/([^/]+)/);
        if (objMatch && !components["Objects"].includes(objMatch[1])) {
          components["Objects"].push(objMatch[1]);
        }
      }
    }
  }

  let summary = "EXISTING COMPONENTS SUMMARY:\n\n";
  
  for (const [type, items] of Object.entries(components)) {
    if (items.length > 0) {
      summary += `${type} (${items.length}):\n`;
      // Show first 20, summarize rest
      const shown = items.slice(0, 20);
      const remaining = items.length - 20;
      summary += shown.map(i => `  - ${i}`).join("\n");
      if (remaining > 0) {
        summary += `\n  ... and ${remaining} more`;
      }
      summary += "\n\n";
    }
  }

  // Also extract key service/handler classes mentioned in content
  const serviceMatches = content.match(/\b[A-Z][a-zA-Z]+(?:Service|Handler|Controller|Batch|Helper|Manager)\b/g);
  if (serviceMatches) {
    const uniqueServices = [...new Set(serviceMatches)].slice(0, 30);
    summary += `\nKEY SERVICE/HANDLER CLASSES REFERENCED:\n`;
    summary += uniqueServices.map(s => `  - ${s}`).join("\n");
  }

  return summary;
}

/**
 * Main execution
 */
async function main() {
  console.log("🧠 LLM-Powered Gap Analysis Generator");
  console.log("────────────────────────────────────────\n");

  // Ensure output directory exists
  fs.mkdirSync(GAP_ANALYSIS_DIR, { recursive: true });

  // Check for converted requirements
  const convertedReqDir = path.join(INGEST_DIR, "requirements", "converted");
  if (!fs.existsSync(convertedReqDir)) {
    console.warn("⚠️  Converted requirements not found. Running: npm run convert-requirements");
    console.log("   Please run 'npm run prepare-rag' first for best results.\n");
  }

  // Build the comprehensive prompt
  console.log("📋 Loading all RAG scopes...");
  
  for (const scope of RAG_SCOPES) {
    const scopeDir = path.join(INGEST_DIR, scope.name);
    const exists = fs.existsSync(scopeDir);
    const status = exists ? "✅" : "⚠️";
    console.log(`   ${status} ${scope.name}: ${scope.description}`);
  }

  console.log("\n🔧 Building comprehensive analysis prompt...");
  const prompt = buildGapAnalysisPrompt();
  
  const promptChars = prompt.length;
  const estimatedTokens = Math.round(promptChars / 4);
  
  console.log(`   📊 Prompt size: ${promptChars.toLocaleString()} chars (~${estimatedTokens.toLocaleString()} tokens)`);

  // Save the prompt
  const timestamp = new Date().toISOString().replace(/[:.]/g, "-").slice(0, 19);
  const promptFilename = `gap-analysis-llm-${timestamp}.md`;
  const promptPath = path.join(GAP_ANALYSIS_DIR, promptFilename);
  const latestPath = path.join(GAP_ANALYSIS_DIR, "gap-analysis-llm-latest.md");

  fs.writeFileSync(promptPath, prompt, "utf-8");
  fs.writeFileSync(latestPath, prompt, "utf-8");

  console.log(`\n✅ LLM Gap Analysis prompt saved!`);
  console.log(`   📁 File: ${promptPath}`);
  console.log(`   📁 Latest: ${latestPath}`);

  console.log("\n════════════════════════════════════════════════════════════════");
  console.log("📋 NEXT STEPS - Cursor-Assisted Workflow");
  console.log("════════════════════════════════════════════════════════════════\n");
  
  console.log("1. 📂 Open the prompt file in your IDE:");
  console.log(`   ${latestPath}\n`);
  
  console.log("2. 📋 Copy the ENTIRE content of the file\n");
  
  console.log("3. 💬 Open Cursor's chat (Cmd+L) and paste the prompt\n");
  
  console.log("4. ⏳ Wait for Claude to analyze and generate:\n");
  console.log("   - Story-by-story gap analysis");
  console.log("   - Context-aware questions for each story");
  console.log("   - Risk assessment");
  console.log("   - Recommended implementation sequence");
  console.log("   - Top 10 critical questions\n");
  
  console.log("5. 💾 (Optional) Save Claude's response to:");
  console.log(`   ${GAP_ANALYSIS_DIR}/gap-analysis-response-${timestamp}.md\n`);
  
  console.log("════════════════════════════════════════════════════════════════\n");

  // Ask if user wants to save response
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  rl.question("Press Enter to open the prompt file, or 'q' to quit: ", (answer) => {
    if (answer.toLowerCase() !== "q") {
      console.log(`\n📂 Prompt file ready at:\n   ${latestPath}`);
    }
    rl.close();
    console.log("\n✅ Done!");
  });
}

main().catch((err) => {
  console.error("❌ LLM Gap Analysis failed");
  console.error(err);
  process.exit(1);
});

