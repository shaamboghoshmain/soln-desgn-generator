/**
 * Chunked Gap Analysis for Multi-Turn Cursor Chat
 * 
 * Splits the comprehensive gap analysis into digestible chunks
 * for pasting into Cursor's chat in multiple turns.
 * 
 * Usage: npm run gap-analysis:chunked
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
const CHUNKS_DIR = path.join(GAP_ANALYSIS_DIR, "chunks");

// Text extensions to read
const TEXT_EXTENSIONS = new Set([".md", ".txt", ".json", ".cls", ".trigger"]);
const SKIP_FILES = new Set([".DS_Store", "Thumbs.db", ".gitkeep", ".gitignore"]);

// Target ~8000 tokens per chunk (~32KB) for safe context window usage
const TARGET_CHARS_PER_CHUNK = 32000;

interface ChunkInfo {
  number: number;
  title: string;
  filename: string;
  content: string;
  tokenEstimate: number;
}

/**
 * Recursively collect file paths, preferring 'converted' subdirectory
 */
function collectFilePaths(dir: string): string[] {
  if (!fs.existsSync(dir)) return [];
  
  const results: string[] = [];
  
  // Check for converted subdirectory first
  const convertedDir = path.join(dir, "converted");
  if (fs.existsSync(convertedDir)) {
    return collectFilePaths(convertedDir);
  }
  
  const entries = fs.readdirSync(dir, { withFileTypes: true });

  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);

    if (SKIP_FILES.has(entry.name) || entry.name.startsWith(".")) {
      continue;
    }

    if (entry.isDirectory()) {
      results.push(...collectFilePaths(fullPath));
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
 * Read file content safely
 */
function readFileContent(filePath: string): string {
  try {
    return fs.readFileSync(filePath, "utf-8");
  } catch {
    return "";
  }
}

/**
 * Load content from a RAG scope
 */
function loadScopeContent(scopeName: string, maxChars: number = 30000): string {
  const scopeDir = path.join(INGEST_DIR, scopeName);
  if (!fs.existsSync(scopeDir)) {
    return `[No content found for scope: ${scopeName}]`;
  }

  const filePaths = collectFilePaths(scopeDir);
  let content = "";
  let currentChars = 0;

  for (const filePath of filePaths) {
    if (currentChars >= maxChars) {
      content += `\n\n[... Additional files omitted for size ...]`;
      break;
    }

    const relativePath = path.relative(scopeDir, filePath);
    const fileContent = readFileContent(filePath);
    
    if (fileContent) {
      const remaining = maxChars - currentChars;
      const truncatedContent = fileContent.length > remaining 
        ? fileContent.slice(0, remaining) + "\n[... truncated ...]"
        : fileContent;
      
      const fileBlock = `\n--- ${relativePath} ---\n${truncatedContent}\n`;
      content += fileBlock;
      currentChars += fileBlock.length;
    }
  }

  return content || "[No readable files found]";
}

/**
 * Generate Chunk 1: Context & Instructions
 */
function generateChunk1(): ChunkInfo {
  const content = `# Gap Analysis - Part 1 of 5: Context & Instructions

## Your Role

You are a **Senior Salesforce Solution Architect** analyzing requirements for Epic HZCC-238: Round Behaviour and Execution.

## This Analysis Will Be Multi-Turn

I will provide the following in separate messages:
- **Part 1 (this message):** Context and instructions
- **Part 2:** Requirements (user stories)
- **Part 3:** Existing implementation reference
- **Part 4:** Security & best practices constraints
- **Part 5:** Request for analysis output

## Analysis Framework

For each user story, analyze across these dimensions:

| Dimension | Questions to Consider |
|-----------|----------------------|
| **Functional** | Are acceptance criteria complete? Edge cases covered? |
| **Technical** | Data model clear? Integration points defined? |
| **Security** | Permission model specified? Audit requirements? |
| **UX** | User flows clear? Error handling defined? |
| **Testing** | Test scenarios identifiable? Data requirements? |
| **Dependencies** | Blocked by other stories? Enables other stories? |

## Key Focus Areas

1. **Requirements completeness** - What's missing or ambiguous?
2. **Implementation gaps** - What's not addressed vs existing solution?
3. **Security compliance** - What security requirements are unclear?
4. **Technical risks** - What could cause implementation issues?

## Expected Final Output (in Part 5)

You will be asked to provide:
1. Executive Summary with completeness score
2. Story-by-story gap analysis with questions
3. Cross-cutting concerns (security, data model, testing)
4. Risk assessment table
5. Recommended implementation sequence
6. Top 10 critical questions needing BA/PO input

---

**Please confirm you understand this context, then I will provide Part 2 (Requirements).**
`;

  return {
    number: 1,
    title: "Context & Instructions",
    filename: "chunk-1-context.md",
    content,
    tokenEstimate: Math.round(content.length / 4),
  };
}

/**
 * Generate Chunk 2: Requirements
 */
function generateChunk2(): ChunkInfo {
  const requirementsContent = loadScopeContent("requirements", 28000);
  
  const content = `# Gap Analysis - Part 2 of 5: Requirements

## User Stories for HZCC-238: Round Behaviour and Execution

These are the user stories that need to be analyzed for gaps and questions.

\`\`\`
${requirementsContent}
\`\`\`

---

**Key User Stories to Analyze:**
- HZCC-271: Automated Round Closure
- HZCC-366: Force Close Round
- HZCC-367: Reopen Most Recently Closed Round
- HZCC-396: Round Closure Behaviour Automation
- HZCC-577: Participant Round/Case View
- HZCC-600: Time Travel for Testing
- HZCC-603: Round rule changes apply only at next execution
- HZCC-629: Round Close Reason List Maintenance
- HZCC-707: Add Round End Date Extension Period
- HZCC-783: Create Round after Participant Enrolled
- HZCC-786: Calculate Predicted Round End Date

---

**Please confirm you have received the requirements. I will provide Part 3 (Existing Implementation) next.**
`;

  return {
    number: 2,
    title: "Requirements",
    filename: "chunk-2-requirements.md",
    content,
    tokenEstimate: Math.round(content.length / 4),
  };
}

/**
 * Generate Chunk 3: Existing Implementation
 */
function generateChunk3(): ChunkInfo {
  const oldSolutionContent = loadScopeContent("old-solution", 25000);
  
  // Get metadata summary (just component names)
  const metadataDir = path.join(INGEST_DIR, "metadata", "default");
  let metadataSummary = "**Existing Components:**\n\n";
  
  if (fs.existsSync(metadataDir)) {
    const classesDir = path.join(metadataDir, "classes");
    if (fs.existsSync(classesDir)) {
      const classes = fs.readdirSync(classesDir).filter(f => f.endsWith(".cls")).slice(0, 30);
      metadataSummary += `Apex Classes (${classes.length}+): ${classes.map(c => c.replace(".cls", "")).join(", ")}\n\n`;
    }
    
    const triggersDir = path.join(metadataDir, "triggers");
    if (fs.existsSync(triggersDir)) {
      const triggers = fs.readdirSync(triggersDir).filter(f => f.endsWith(".trigger"));
      metadataSummary += `Triggers: ${triggers.map(t => t.replace(".trigger", "")).join(", ")}\n\n`;
    }
    
    const flowsDir = path.join(metadataDir, "flows");
    if (fs.existsSync(flowsDir)) {
      const flows = fs.readdirSync(flowsDir).filter(f => f.endsWith(".xml")).slice(0, 20);
      metadataSummary += `Flows (${flows.length}+): ${flows.map(f => f.replace(".flow-meta.xml", "")).join(", ")}\n\n`;
    }
  }

  const content = `# Gap Analysis - Part 3 of 5: Existing Implementation

## Previous Solution Design (HZCC-25)

This is the existing implementation that the new HZCC-238 solution must EXTEND (not replace).

\`\`\`
${oldSolutionContent}
\`\`\`

---

## Existing Metadata Components

${metadataSummary}

---

**Key Points:**
- New solution must BUILD ON TOP of existing implementation
- Reference existing services (RoundManagementService, EligibilityExecutionBatch, etc.)
- Extend existing trigger handlers, don't create parallel ones
- Reuse existing Decision Tables for eligibility and round duration

---

**Please confirm you have received the existing implementation. I will provide Part 4 (Security & Best Practices) next.**
`;

  return {
    number: 3,
    title: "Existing Implementation",
    filename: "chunk-3-existing.md",
    content,
    tokenEstimate: Math.round(content.length / 4),
  };
}

/**
 * Generate Chunk 4: Security & Best Practices
 */
function generateChunk4(): ChunkInfo {
  const securityContent = loadScopeContent("security-architecture", 15000);
  const bpContent = loadScopeContent("best-practices-framework", 10000);

  const content = `# Gap Analysis - Part 4 of 5: Security & Best Practices

## Security Architecture Constraints

All solutions must comply with these security requirements:

\`\`\`
${securityContent}
\`\`\`

---

## Development Best Practices

All code must follow these standards:

\`\`\`
${bpContent}
\`\`\`

---

**Key Security Requirements:**
- Use \`with sharing\` or \`without sharing\` explicitly
- All SOQL must use \`WITH USER_MODE\` or \`WITH SYSTEM_MODE\`
- Use parameterized queries (no SOQL injection)
- Permission Sets must align with POLP (Principle of Least Privilege)
- Audit all lifecycle events with user ID, timestamp, reason

---

**Please confirm you have received the security & best practices. I will provide Part 5 (Analysis Request) next.**
`;

  return {
    number: 4,
    title: "Security & Best Practices",
    filename: "chunk-4-security.md",
    content,
    tokenEstimate: Math.round(content.length / 4),
  };
}

/**
 * Generate Chunk 5: Analysis Request
 */
function generateChunk5(): ChunkInfo {
  const content = `# Gap Analysis - Part 5 of 5: Generate Analysis

## Now Generate the Gap Analysis

Based on all the context provided (Parts 1-4), please generate a comprehensive gap analysis.

---

## Required Output Structure

### 1. Executive Summary
- Overall requirements completeness score (1-10)
- Top 3 critical gaps requiring immediate attention
- Recommended overall approach

### 2. Story-by-Story Analysis

For EACH of these stories, provide:

**[HZCC-XXX]: [Story Title]**
- **Completeness Score:** X/10
- **Gaps Identified:** (list specific gaps)
- **Questions for BA/PO:** (specific, context-aware questions)
- **Technical Considerations:** (implementation notes)
- **Dependencies:** (what it depends on / what depends on it)

Stories to analyze:
1. HZCC-271: Automated Round Closure
2. HZCC-366: Force Close Round
3. HZCC-367: Reopen Most Recently Closed Round
4. HZCC-396: Round Closure Behaviour Automation
5. HZCC-577: Participant Round/Case View
6. HZCC-600: Time Travel for Testing
7. HZCC-603: Round rule changes apply only at next execution
8. HZCC-629: Round Close Reason List Maintenance
9. HZCC-707: Add Round End Date Extension Period
10. HZCC-783: Create Round after Participant Enrolled
11. HZCC-786: Calculate Predicted Round End Date

### 3. Cross-Cutting Concerns

**Security Gaps:**
- List any security-related gaps across stories

**Data Model Gaps:**
- List any unclear field/object requirements

**Integration Gaps:**
- List any integration points that are unclear

**Testing Considerations:**
- What test scenarios need clarification?

### 4. Risk Assessment

| Risk | Severity | Story | Mitigation |
|------|----------|-------|------------|
| ... | High/Medium/Low | HZCC-XXX | ... |

### 5. Recommended Implementation Sequence

Considering dependencies between stories:
1. **Phase 1:** [Stories] - Reason
2. **Phase 2:** [Stories] - Reason
3. **Phase 3:** [Stories] - Reason

### 6. Top 10 Critical Questions

List the 10 most important questions that MUST be answered before solution design can proceed.

---

**NOW GENERATE THE COMPLETE GAP ANALYSIS:**
`;

  return {
    number: 5,
    title: "Analysis Request",
    filename: "chunk-5-request.md",
    content,
    tokenEstimate: Math.round(content.length / 4),
  };
}

/**
 * Main execution
 */
async function main() {
  console.log("🧠 Chunked Gap Analysis Generator");
  console.log("────────────────────────────────────────\n");

  // Ensure output directories exist
  fs.mkdirSync(CHUNKS_DIR, { recursive: true });

  // Check for converted requirements
  const convertedReqDir = path.join(INGEST_DIR, "requirements", "converted");
  if (fs.existsSync(convertedReqDir)) {
    console.log("✅ Using converted requirements (clean markdown)\n");
  } else {
    console.log("⚠️  Converted requirements not found. Run: npm run prepare-rag\n");
  }

  // Generate all chunks
  console.log("📝 Generating chunks...\n");
  
  const chunks: ChunkInfo[] = [
    generateChunk1(),
    generateChunk2(),
    generateChunk3(),
    generateChunk4(),
    generateChunk5(),
  ];

  // Save each chunk
  let totalTokens = 0;
  for (const chunk of chunks) {
    const chunkPath = path.join(CHUNKS_DIR, chunk.filename);
    fs.writeFileSync(chunkPath, chunk.content, "utf-8");
    totalTokens += chunk.tokenEstimate;
    
    console.log(`   ✅ Chunk ${chunk.number}: ${chunk.title}`);
    console.log(`      📁 ${chunk.filename}`);
    console.log(`      📊 ~${chunk.tokenEstimate.toLocaleString()} tokens\n`);
  }

  console.log("================================================================================");
  console.log("📊 CHUNK SUMMARY");
  console.log("================================================================================\n");

  console.log("| Chunk | Title | Tokens | Purpose |");
  console.log("|-------|-------|--------|---------|");
  for (const chunk of chunks) {
    console.log(`| ${chunk.number} | ${chunk.title} | ~${chunk.tokenEstimate.toLocaleString()} | ${getChunkPurpose(chunk.number)} |`);
  }
  console.log(`\n**Total:** ~${totalTokens.toLocaleString()} tokens across 5 chunks\n`);

  console.log("================================================================================");
  console.log("📋 HOW TO USE - Step by Step");
  console.log("================================================================================\n");

  console.log("1️⃣  Open Cursor Chat (Cmd+L)\n");
  
  console.log("2️⃣  Paste chunks in order, waiting for acknowledgment:\n");
  for (const chunk of chunks) {
    console.log(`   📄 ${CHUNKS_DIR}/${chunk.filename}`);
    console.log(`      → Paste → Wait for Claude to confirm → Next chunk\n`);
  }

  console.log("3️⃣  After Chunk 5, Claude will generate the complete gap analysis\n");
  
  console.log("4️⃣  (Optional) Save Claude's response to:");
  console.log(`   ${GAP_ANALYSIS_DIR}/gap-analysis-response.md\n`);

  console.log("================================================================================\n");

  // Interactive mode
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  rl.question("Open chunk files in order? (y/n): ", (answer) => {
    if (answer.toLowerCase() === "y") {
      console.log(`\n📂 Chunks saved to: ${CHUNKS_DIR}/`);
      console.log("\nStart with chunk-1-context.md and work through to chunk-5-request.md");
    }
    rl.close();
    console.log("\n✅ Done!");
  });
}

function getChunkPurpose(num: number): string {
  switch (num) {
    case 1: return "Sets up the analysis framework";
    case 2: return "Provides all user stories";
    case 3: return "Shows existing implementation";
    case 4: return "Defines constraints";
    case 5: return "Requests the output";
    default: return "";
  }
}

main().catch((err) => {
  console.error("❌ Chunked gap analysis failed");
  console.error(err);
  process.exit(1);
});

