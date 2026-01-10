/**
 * Gap Analysis & Question Generator
 * 
 * Analyzes all RAG documents to identify:
 * 1. Questions that need answers (categorized by user story)
 * 2. Gaps between requirements and existing implementation
 * 3. Missing information for solution design
 * 
 * Usage: npm run gap-analysis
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
const TEXT_EXTENSIONS = new Set([".md", ".txt", ".xml", ".json", ".cls", ".trigger", ".html", ".js", ".ts"]);
const SKIP_FILES = new Set([".DS_Store", "Thumbs.db", ".gitkeep", ".gitignore"]);

interface UserStory {
  key: string;
  title: string;
  description: string;
  acceptanceCriteria: string[];
  rawContent: string;
}

interface GapAnalysisResult {
  stories: UserStory[];
  existingComponents: string[];
  securityConstraints: string[];
  bestPractices: string[];
  potentialGaps: GapItem[];
  questionsByStory: Map<string, string[]>;
}

interface GapItem {
  storyKey: string;
  category: string;
  description: string;
  severity: "high" | "medium" | "low";
}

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
      if (entry.name !== "converted") {
        const convertedPath = path.join(fullPath, "converted");
        if (fs.existsSync(convertedPath)) {
          results.push(...collectFilePaths(convertedPath));
        } else {
          results.push(...collectFilePaths(fullPath));
        }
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
 * Parse requirements from converted markdown files
 */
function parseRequirements(): UserStory[] {
  const requirementsDir = path.join(INGEST_DIR, "requirements", "converted");
  const stories: UserStory[] = [];

  if (!fs.existsSync(requirementsDir)) {
    console.warn("⚠️ No converted requirements found. Run: npm run convert-requirements");
    return stories;
  }

  const files = fs.readdirSync(requirementsDir).filter(f => f.endsWith(".md"));

  for (const file of files) {
    const content = readFileContent(path.join(requirementsDir, file));
    const story = parseUserStoryMarkdown(content, file);
    if (story) {
      stories.push(story);
    }
  }

  return stories.sort((a, b) => a.key.localeCompare(b.key));
}

/**
 * Parse a user story from markdown format
 */
function parseUserStoryMarkdown(content: string, filename: string): UserStory | null {
  const keyMatch = content.match(/^#\s+\[?(HZCC-\d+)\]?/m) || filename.match(/(HZCC-\d+)/);
  const key = keyMatch ? keyMatch[1] : filename.replace(".md", "");

  const titleMatch = content.match(/^#\s+.*?:\s*(.+)$/m) || content.match(/\*\*Summary\*\*:\s*(.+)/);
  const title = titleMatch ? titleMatch[1].trim() : "Unknown Title";

  const descMatch = content.match(/## Description\s+([\s\S]*?)(?=##|$)/);
  const description = descMatch ? descMatch[1].trim() : "";

  const acMatch = content.match(/## Acceptance Criteria\s+([\s\S]*?)(?=##|$)/);
  const acceptanceCriteria: string[] = [];
  if (acMatch) {
    const acContent = acMatch[1];
    const criteria = acContent.match(/[-*]\s+\[.\]\s+(.+)/g) || acContent.match(/[-*]\s+(.+)/g);
    if (criteria) {
      acceptanceCriteria.push(...criteria.map(c => c.replace(/^[-*]\s+(\[.\]\s+)?/, "").trim()));
    }
  }

  return {
    key,
    title,
    description,
    acceptanceCriteria,
    rawContent: content,
  };
}

/**
 * Load existing implementation components from metadata and old solution
 */
function loadExistingComponents(): string[] {
  const components: string[] = [];

  // Check metadata for existing Apex classes, triggers, flows, etc.
  const metadataDir = path.join(INGEST_DIR, "metadata", "default");
  if (fs.existsSync(metadataDir)) {
    // Apex classes
    const classesDir = path.join(metadataDir, "classes");
    if (fs.existsSync(classesDir)) {
      const classes = fs.readdirSync(classesDir).filter(f => f.endsWith(".cls"));
      components.push(...classes.map(c => `Apex Class: ${c.replace(".cls", "")}`));
    }

    // Triggers
    const triggersDir = path.join(metadataDir, "triggers");
    if (fs.existsSync(triggersDir)) {
      const triggers = fs.readdirSync(triggersDir).filter(f => f.endsWith(".trigger"));
      components.push(...triggers.map(t => `Trigger: ${t.replace(".trigger", "")}`));
    }

    // Flows
    const flowsDir = path.join(metadataDir, "flows");
    if (fs.existsSync(flowsDir)) {
      const flows = fs.readdirSync(flowsDir).filter(f => f.endsWith(".xml"));
      components.push(...flows.map(f => `Flow: ${f.replace(".flow-meta.xml", "")}`));
    }

    // LWC
    const lwcDir = path.join(metadataDir, "lwc");
    if (fs.existsSync(lwcDir)) {
      const lwcs = fs.readdirSync(lwcDir).filter(f => !f.startsWith("."));
      components.push(...lwcs.map(l => `LWC: ${l}`));
    }
  }

  // Check old solution for mentioned components
  const oldSolutionDir = path.join(INGEST_DIR, "old-solution");
  const oldSolutionFiles = collectFilePaths(oldSolutionDir);
  for (const file of oldSolutionFiles) {
    const content = readFileContent(file);
    // Extract component names mentioned in old solution
    const apexMatches = content.match(/\b[A-Z][a-zA-Z]+(?:Service|Handler|Controller|Batch|Trigger|Helper|Util)\b/g);
    if (apexMatches) {
      components.push(...apexMatches.map(m => `Referenced: ${m}`));
    }
  }

  // Deduplicate
  return [...new Set(components)];
}

/**
 * Load security constraints from security architecture docs
 */
function loadSecurityConstraints(): string[] {
  const constraints: string[] = [];
  const securityDir = path.join(INGEST_DIR, "security-architecture");
  const files = collectFilePaths(securityDir);

  for (const file of files) {
    const content = readFileContent(file);
    
    // Extract key security requirements
    const mustMatch = content.match(/(?:must|shall|required to|mandatory)[^.]+\./gi);
    if (mustMatch) {
      constraints.push(...mustMatch.slice(0, 10)); // Limit per file
    }
  }

  return [...new Set(constraints)].slice(0, 30);
}

/**
 * Load best practices from framework docs
 */
function loadBestPractices(): string[] {
  const practices: string[] = [];
  const bpDir = path.join(INGEST_DIR, "best-practices-framework");
  const files = collectFilePaths(bpDir);

  for (const file of files) {
    const content = readFileContent(file);
    
    // Extract key best practices
    const practiceMatches = content.match(/(?:should|recommend|best practice|always|never)[^.]+\./gi);
    if (practiceMatches) {
      practices.push(...practiceMatches.slice(0, 10));
    }
  }

  return [...new Set(practices)].slice(0, 30);
}

/**
 * Analyze gaps between requirements and existing implementation
 */
function analyzeGaps(stories: UserStory[], existingComponents: string[]): GapItem[] {
  const gaps: GapItem[] = [];
  const existingLower = existingComponents.map(c => c.toLowerCase());

  for (const story of stories) {
    const content = (story.description + " " + story.acceptanceCriteria.join(" ")).toLowerCase();

    // Check for common gap patterns
    
    // 1. API/Integration gaps
    if (content.includes("api") || content.includes("integration") || content.includes("external")) {
      if (!existingLower.some(c => c.includes("callout") || c.includes("api") || c.includes("integration"))) {
        gaps.push({
          storyKey: story.key,
          category: "Integration",
          description: "Story mentions API/integration but no existing callout components found",
          severity: "medium",
        });
      }
    }

    // 2. Batch processing gaps
    if (content.includes("batch") || content.includes("scheduled") || content.includes("automated")) {
      if (!existingLower.some(c => c.includes("batch"))) {
        gaps.push({
          storyKey: story.key,
          category: "Batch Processing",
          description: "Story requires batch/scheduled processing - verify batch framework exists",
          severity: "low",
        });
      }
    }

    // 3. UI/LWC gaps
    if (content.includes("screen") || content.includes("modal") || content.includes("button") || content.includes("page")) {
      if (!existingLower.some(c => c.includes("lwc"))) {
        gaps.push({
          storyKey: story.key,
          category: "User Interface",
          description: "Story requires UI components - confirm LWC implementation approach",
          severity: "medium",
        });
      }
    }

    // 4. Validation/Rules gaps
    if (content.includes("validation") || content.includes("mandatory") || content.includes("required field")) {
      gaps.push({
        storyKey: story.key,
        category: "Validation",
        description: "Story mentions validation rules - document field-level and record-level validations",
        severity: "low",
      });
    }

    // 5. Audit/Logging gaps
    if (content.includes("audit") || content.includes("log") || content.includes("track") || content.includes("history")) {
      gaps.push({
        storyKey: story.key,
        category: "Audit & Logging",
        description: "Story requires audit trail - confirm logging strategy (Field History vs Custom Object vs Nebula Logger)",
        severity: "medium",
      });
    }

    // 6. Permission/Security gaps
    if (content.includes("permission") || content.includes("access") || content.includes("role") || content.includes("profile")) {
      gaps.push({
        storyKey: story.key,
        category: "Security",
        description: "Story has security implications - document Permission Set and sharing requirements",
        severity: "high",
      });
    }

    // 7. Missing acceptance criteria
    if (story.acceptanceCriteria.length === 0) {
      gaps.push({
        storyKey: story.key,
        category: "Requirements",
        description: "No acceptance criteria found - clarification needed from BA/PO",
        severity: "high",
      });
    }
  }

  return gaps;
}

/**
 * Generate questions for each user story based on gap analysis
 */
function generateQuestions(stories: UserStory[], gaps: GapItem[], existingComponents: string[]): Map<string, string[]> {
  const questionsByStory = new Map<string, string[]>();

  for (const story of stories) {
    const questions: string[] = [];
    const storyGaps = gaps.filter(g => g.storyKey === story.key);
    const content = (story.description + " " + story.acceptanceCriteria.join(" ")).toLowerCase();

    // Standard questions based on story content
    
    // Data model questions
    if (content.includes("field") || content.includes("object") || content.includes("record")) {
      questions.push("What new fields or objects are required? Are there any field dependencies?");
    }

    // Error handling questions
    if (content.includes("error") || content.includes("fail") || content.includes("exception")) {
      questions.push("What error scenarios should be handled? What are the error messages?");
    } else {
      questions.push("What happens when an error occurs? How should failures be communicated to users?");
    }

    // Edge case questions
    questions.push(`What are the edge cases for ${story.title}?`);

    // Performance questions
    if (content.includes("bulk") || content.includes("batch") || content.includes("large")) {
      questions.push("What is the expected data volume? Are there performance requirements?");
    }

    // User questions
    if (content.includes("user") || content.includes("operator") || content.includes("admin")) {
      questions.push("Which user personas can perform this action? Are there different behaviors per role?");
    }

    // Automation questions
    if (content.includes("automat") || content.includes("trigger") || content.includes("schedule")) {
      questions.push("What triggers this automation? What is the expected schedule/frequency?");
    }

    // Existing implementation questions
    if (existingComponents.some(c => content.includes(c.split(": ")[1]?.toLowerCase() || ""))) {
      questions.push("Does this extend or replace existing functionality? What is the migration path?");
    }

    // Gap-specific questions
    for (const gap of storyGaps) {
      switch (gap.category) {
        case "Integration":
          questions.push("What external systems are involved? Are there existing Named Credentials?");
          questions.push("What is the authentication method? What are the API rate limits?");
          break;
        case "Security":
          questions.push("What Permission Sets are required? Is there OWD/sharing rule impact?");
          questions.push("Are there field-level security considerations?");
          break;
        case "Audit & Logging":
          questions.push("What fields need history tracking? Is there a compliance requirement?");
          questions.push("Should we use Nebula Logger, Field History, or Custom Audit Object?");
          break;
        case "User Interface":
          questions.push("Is there a wireframe/mockup for the UI? What is the expected UX flow?");
          questions.push("Should this be a Quick Action, FlexiPage component, or standalone page?");
          break;
        case "Requirements":
          questions.push("Can you provide detailed acceptance criteria for this story?");
          questions.push("What are the definition of done items for this story?");
          break;
      }
    }

    // Deduplicate questions
    questionsByStory.set(story.key, [...new Set(questions)]);
  }

  return questionsByStory;
}

/**
 * Generate the gap analysis prompt for Cursor
 */
function generateGapAnalysisPrompt(result: GapAnalysisResult): string {
  let prompt = `# Gap Analysis & Questions for HZCC-238

## Overview

This gap analysis reviews all requirements from the HZCC-238 epic against:
- Existing implementation (metadata, old solution)
- Security architecture constraints
- Best practices framework

---

## User Stories Analyzed

| Story | Title |
|-------|-------|
`;

  for (const story of result.stories) {
    prompt += `| ${story.key} | ${story.title} |\n`;
  }

  prompt += `\n---\n\n## Identified Gaps\n\n`;

  // Group gaps by severity
  const highGaps = result.potentialGaps.filter(g => g.severity === "high");
  const mediumGaps = result.potentialGaps.filter(g => g.severity === "medium");
  const lowGaps = result.potentialGaps.filter(g => g.severity === "low");

  if (highGaps.length > 0) {
    prompt += `### 🔴 High Priority Gaps\n\n`;
    for (const gap of highGaps) {
      prompt += `- **${gap.storyKey}** [${gap.category}]: ${gap.description}\n`;
    }
    prompt += `\n`;
  }

  if (mediumGaps.length > 0) {
    prompt += `### 🟡 Medium Priority Gaps\n\n`;
    for (const gap of mediumGaps) {
      prompt += `- **${gap.storyKey}** [${gap.category}]: ${gap.description}\n`;
    }
    prompt += `\n`;
  }

  if (lowGaps.length > 0) {
    prompt += `### 🟢 Low Priority / Considerations\n\n`;
    for (const gap of lowGaps) {
      prompt += `- **${gap.storyKey}** [${gap.category}]: ${gap.description}\n`;
    }
    prompt += `\n`;
  }

  prompt += `---\n\n## Questions by User Story\n\n`;

  for (const story of result.stories) {
    const questions = result.questionsByStory.get(story.key) || [];
    prompt += `### ${story.key}: ${story.title}\n\n`;
    
    if (story.description) {
      prompt += `**Summary:** ${story.description.slice(0, 200)}${story.description.length > 200 ? "..." : ""}\n\n`;
    }

    if (questions.length > 0) {
      prompt += `**Questions to Clarify:**\n\n`;
      for (let i = 0; i < questions.length; i++) {
        prompt += `${i + 1}. ${questions[i]}\n`;
      }
    } else {
      prompt += `*No specific questions identified*\n`;
    }
    prompt += `\n`;
  }

  prompt += `---\n\n## Existing Components Reference\n\n`;
  prompt += `The following components already exist and may be relevant:\n\n`;
  
  const componentsByType = new Map<string, string[]>();
  for (const comp of result.existingComponents.slice(0, 50)) {
    const [type, name] = comp.split(": ");
    if (!componentsByType.has(type)) {
      componentsByType.set(type, []);
    }
    componentsByType.get(type)!.push(name);
  }

  for (const [type, names] of componentsByType) {
    prompt += `**${type}:** ${names.slice(0, 10).join(", ")}${names.length > 10 ? ` (+${names.length - 10} more)` : ""}\n\n`;
  }

  prompt += `---\n\n## Security Constraints (from Security Architecture)\n\n`;
  for (const constraint of result.securityConstraints.slice(0, 10)) {
    prompt += `- ${constraint.trim()}\n`;
  }

  prompt += `\n---\n\n## Best Practices Reminders\n\n`;
  for (const practice of result.bestPractices.slice(0, 10)) {
    prompt += `- ${practice.trim()}\n`;
  }

  prompt += `\n---\n\n## Instructions for LLM\n\n`;
  prompt += `Based on the gaps and questions above, please:\n\n`;
  prompt += `1. Review each user story's questions and provide answers where possible based on the context\n`;
  prompt += `2. Highlight any CRITICAL gaps that would block solution design\n`;
  prompt += `3. Suggest clarification questions to ask the BA/PO\n`;
  prompt += `4. Recommend any additional technical considerations\n`;
  prompt += `5. Identify any dependencies between stories that affect implementation order\n\n`;
  prompt += `Output a structured response with:\n`;
  prompt += `- Answers to questions (where inferable from context)\n`;
  prompt += `- Remaining open questions (need BA/PO input)\n`;
  prompt += `- Recommended implementation sequence\n`;
  prompt += `- Risk assessment\n`;

  return prompt;
}

/**
 * Main execution
 */
async function main() {
  console.log("🔍 Gap Analysis & Question Generator");
  console.log("────────────────────────────────────────\n");

  // Ensure output directory exists
  fs.mkdirSync(GAP_ANALYSIS_DIR, { recursive: true });

  // Step 1: Load requirements
  console.log("📋 Loading requirements...");
  const stories = parseRequirements();
  console.log(`   Found ${stories.length} user stories\n`);

  if (stories.length === 0) {
    console.error("❌ No requirements found. Please run: npm run convert-requirements");
    process.exit(1);
  }

  // Step 2: Load existing components
  console.log("🔧 Analyzing existing implementation...");
  const existingComponents = loadExistingComponents();
  console.log(`   Found ${existingComponents.length} existing components\n`);

  // Step 3: Load security constraints
  console.log("🔒 Loading security constraints...");
  const securityConstraints = loadSecurityConstraints();
  console.log(`   Found ${securityConstraints.length} security requirements\n`);

  // Step 4: Load best practices
  console.log("📚 Loading best practices...");
  const bestPractices = loadBestPractices();
  console.log(`   Found ${bestPractices.length} best practice guidelines\n`);

  // Step 5: Analyze gaps
  console.log("🔎 Analyzing gaps...");
  const potentialGaps = analyzeGaps(stories, existingComponents);
  console.log(`   Identified ${potentialGaps.length} potential gaps\n`);

  // Step 6: Generate questions
  console.log("❓ Generating questions...");
  const questionsByStory = generateQuestions(stories, potentialGaps, existingComponents);
  const totalQuestions = Array.from(questionsByStory.values()).reduce((sum, q) => sum + q.length, 0);
  console.log(`   Generated ${totalQuestions} questions across ${stories.length} stories\n`);

  // Compile result
  const result: GapAnalysisResult = {
    stories,
    existingComponents,
    securityConstraints,
    bestPractices,
    potentialGaps,
    questionsByStory,
  };

  // Display summary
  console.log("================================================================================");
  console.log("📊 GAP ANALYSIS SUMMARY");
  console.log("================================================================================\n");

  console.log("📋 User Stories:");
  for (const story of stories) {
    const questions = questionsByStory.get(story.key) || [];
    const gaps = potentialGaps.filter(g => g.storyKey === story.key);
    console.log(`   ${story.key}: ${story.title}`);
    console.log(`      └─ ${questions.length} questions, ${gaps.length} gaps`);
  }

  console.log("\n🔴 High Priority Gaps:");
  const highGaps = potentialGaps.filter(g => g.severity === "high");
  if (highGaps.length === 0) {
    console.log("   None identified");
  } else {
    for (const gap of highGaps) {
      console.log(`   • ${gap.storyKey} [${gap.category}]: ${gap.description}`);
    }
  }

  console.log("\n--------------------------------------------------------------------------------");

  // Generate prompt
  const prompt = generateGapAnalysisPrompt(result);
  const timestamp = new Date().toISOString().replace(/[:.]/g, "-").slice(0, 19);
  const promptFilename = `gap-analysis-${timestamp}.md`;
  const promptPath = path.join(GAP_ANALYSIS_DIR, promptFilename);
  const latestPath = path.join(GAP_ANALYSIS_DIR, "gap-analysis-latest.md");

  fs.writeFileSync(promptPath, prompt, "utf-8");
  fs.writeFileSync(latestPath, prompt, "utf-8");

  console.log(`\n✅ Gap analysis prompt saved!`);
  console.log(`   📁 File: ${promptPath}`);
  console.log(`   📁 Latest: ${latestPath}`);
  console.log(`   📊 Size: ${prompt.length.toLocaleString()} chars (~${Math.round(prompt.length / 4).toLocaleString()} tokens)`);

  console.log("\n════════════════════════════════════════════════════════════════");
  console.log("📋 NEXT STEPS:");
  console.log("════════════════════════════════════════════════════════════════\n");
  console.log("1. Open the gap analysis prompt in Cursor:");
  console.log(`   ${latestPath}\n`);
  console.log("2. Copy the content and paste into Cursor's chat (Claude)\n");
  console.log("3. Review the answers and remaining open questions\n");
  console.log("4. Address gaps before generating remaining solution sections\n");
  console.log("════════════════════════════════════════════════════════════════\n");

  // Optional: Ask if user wants to paste response
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  rl.question("Would you like to view the questions for a specific story? (Enter story key or 'n'): ", (answer) => {
    if (answer.toLowerCase() !== "n" && answer.toUpperCase().startsWith("HZCC")) {
      const storyKey = answer.toUpperCase();
      const questions = questionsByStory.get(storyKey);
      if (questions) {
        console.log(`\n📋 Questions for ${storyKey}:\n`);
        questions.forEach((q, i) => console.log(`   ${i + 1}. ${q}`));
      } else {
        console.log(`\n⚠️ Story ${storyKey} not found`);
      }
    }
    rl.close();
    console.log("\n✅ Done!");
  });
}

main().catch((err) => {
  console.error("❌ Gap analysis failed");
  console.error(err);
  process.exit(1);
});

