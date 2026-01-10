/**
 * Convert JIRA Word XML exports to clean Markdown
 * Extracts user stories, acceptance criteria, and key fields
 */

import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const REQUIREMENTS_DIR = path.join(__dirname, "..", "ingest", "requirements");
const OUTPUT_DIR = path.join(REQUIREMENTS_DIR, "converted");

interface JiraIssue {
  key: string;
  title: string;
  type: string;
  summary: string;
  description: string;
  acceptanceCriteria: string;
  priority: string;
  status: string;
  epicLink: string;
  parent: string;
  labels: string[];
  comments: string[];
  storyPoints: string;
}

/**
 * Decode HTML entities
 */
function decodeHtmlEntities(text: string): string {
  return text
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&#39;/g, "'");
}

/**
 * Extract and decode text content from Word XML <w:t> tags
 */
function extractTextFromWordXml(xmlContent: string): string {
  // Match all <w:t>content</w:t> patterns
  const textMatches = xmlContent.match(/<w:t>([^<]*)<\/w:t>/g) || [];
  
  let fullText = "";
  for (const match of textMatches) {
    const content = match.replace(/<w:t>/, "").replace(/<\/w:t>/, "");
    fullText += content;
  }
  
  // Decode HTML entities to get actual XML
  return decodeHtmlEntities(fullText);
}

/**
 * Clean HTML from content and convert to markdown
 */
function cleanHtmlToMarkdown(html: string): string {
  return html
    .replace(/<\/?p>/g, "\n\n")
    .replace(/<br\s*\/?>/g, "\n")
    .replace(/<b>/g, "**")
    .replace(/<\/b>/g, "**")
    .replace(/<del>/g, "~~")
    .replace(/<\/del>/g, "~~")
    .replace(/<ol>/g, "\n")
    .replace(/<\/ol>/g, "\n")
    .replace(/<ul>/g, "\n")
    .replace(/<\/ul>/g, "\n")
    .replace(/<li>/g, "\n- ")
    .replace(/<\/li>/g, "")
    .replace(/<font[^>]*>/g, "")
    .replace(/<\/font>/g, "")
    .replace(/<a[^>]*>([^<]*)<\/a>/g, "$1")  // Keep link text, remove tags
    .replace(/<!\[CDATA\[\s*/g, "")
    .replace(/\s*\]\]>/g, "")
    .replace(/<[^>]+>/g, "")  // Remove any remaining HTML tags
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

/**
 * Extract value between XML-like tags from text
 */
function extractTagContent(text: string, tagName: string): string {
  // Handle self-closing tags
  if (text.includes(`<${tagName}/>`)) {
    return "";
  }
  
  // Handle tags with attributes
  const regex = new RegExp(`<${tagName}[^>]*>([\\s\\S]*?)<\\/${tagName}>`, "i");
  const match = text.match(regex);
  return match ? match[1] : "";
}

/**
 * Parse extracted JIRA RSS XML to find issue details
 */
function parseJiraContent(text: string, filename: string): JiraIssue | null {
  const issue: JiraIssue = {
    key: "",
    title: "",
    type: "",
    summary: "",
    description: "",
    acceptanceCriteria: "",
    priority: "",
    status: "",
    epicLink: "",
    parent: "",
    labels: [],
    comments: [],
    storyPoints: ""
  };

  // Extract key from filename as fallback
  const keyFromFile = filename.replace(".xml", "");
  
  // Find the <item> section
  const itemMatch = text.match(/<item>([\s\S]*?)<\/item>/);
  if (!itemMatch) {
    // Try to extract key at least
    const keyMatch = text.match(/<key[^>]*>(HZCC-\d+)<\/key>/);
    if (keyMatch) {
      issue.key = keyMatch[1];
    }
    return issue.key ? issue : null;
  }
  
  const itemContent = itemMatch[1];
  
  // Extract key
  const keyMatch = itemContent.match(/<key[^>]*>(HZCC-\d+)<\/key>/);
  if (keyMatch) {
    issue.key = keyMatch[1];
  } else {
    issue.key = `HZCC-${keyFromFile}`;
  }
  
  // Extract title
  const titleMatch = itemContent.match(/<title>\[?HZCC-\d+\]?\s*(.*?)<\/title>/);
  if (titleMatch) {
    issue.title = titleMatch[1];
  }
  
  // Extract summary
  const summaryMatch = itemContent.match(/<summary>(.*?)<\/summary>/);
  if (summaryMatch) {
    issue.summary = summaryMatch[1];
  }
  
  // Extract description
  const descMatch = itemContent.match(/<description>([\s\S]*?)<\/description>/);
  if (descMatch) {
    issue.description = cleanHtmlToMarkdown(descMatch[1]);
  }
  
  // Extract type
  const typeMatch = itemContent.match(/<type[^>]*>([^<]+)<\/type>/);
  if (typeMatch) {
    issue.type = typeMatch[1];
  }
  
  // Extract priority
  const priorityMatch = itemContent.match(/<priority[^>]*>([^<]+)<\/priority>/);
  if (priorityMatch) {
    issue.priority = priorityMatch[1];
  }
  
  // Extract status
  const statusMatch = itemContent.match(/<status[^>]*>([^<]+)<\/status>/);
  if (statusMatch) {
    issue.status = statusMatch[1];
  }
  
  // Extract parent
  const parentMatch = itemContent.match(/<parent[^>]*>(HZCC-\d+)<\/parent>/);
  if (parentMatch) {
    issue.parent = parentMatch[1];
  }
  
  // Extract labels
  const labelMatches = itemContent.matchAll(/<label>([^<]+)<\/label>/g);
  for (const match of labelMatches) {
    issue.labels.push(match[1]);
  }
  
  // Extract Acceptance Criteria from custom fields
  const acMatch = itemContent.match(/<customfieldname>Acceptance Criteria<\/customfieldname>[\s\S]*?<customfieldvalue>([\s\S]*?)<\/customfieldvalue>/);
  if (acMatch) {
    issue.acceptanceCriteria = cleanHtmlToMarkdown(acMatch[1]);
  }
  
  // Extract Epic Link
  const epicMatch = itemContent.match(/<customfieldname>Epic Link<\/customfieldname>[\s\S]*?<customfieldvalue[^>]*>([\s\S]*?)<\/customfieldvalue>/);
  if (epicMatch) {
    issue.epicLink = cleanHtmlToMarkdown(epicMatch[1]);
  }
  
  // Extract Story Points
  const spMatch = itemContent.match(/<customfieldname>Story Points<\/customfieldname>[\s\S]*?<customfieldvalue>([\d.]+)<\/customfieldvalue>/);
  if (spMatch) {
    issue.storyPoints = spMatch[1];
  }
  
  // Extract comments (limit to 3)
  const commentMatches = itemContent.matchAll(/<comment[^>]*>([\s\S]*?)<\/comment>/g);
  let commentCount = 0;
  for (const match of commentMatches) {
    if (commentCount >= 3) break;
    const cleanComment = cleanHtmlToMarkdown(match[1]);
    if (cleanComment.length > 20) {
      issue.comments.push(cleanComment);
      commentCount++;
    }
  }
  
  return issue;
}

/**
 * Convert JIRA issue to clean Markdown
 */
function issueToMarkdown(issue: JiraIssue): string {
  let md = `# ${issue.key}: ${issue.summary || issue.title}\n\n`;
  
  md += `| Field | Value |\n`;
  md += `|-------|-------|\n`;
  if (issue.type) md += `| **Type** | ${issue.type} |\n`;
  if (issue.priority) md += `| **Priority** | ${issue.priority} |\n`;
  if (issue.status) md += `| **Status** | ${issue.status} |\n`;
  if (issue.parent) md += `| **Parent** | ${issue.parent} |\n`;
  if (issue.epicLink) md += `| **Epic** | ${issue.epicLink} |\n`;
  if (issue.storyPoints) md += `| **Story Points** | ${issue.storyPoints} |\n`;
  if (issue.labels.length > 0) md += `| **Labels** | ${issue.labels.join(", ")} |\n`;
  
  md += "\n";
  
  if (issue.description) {
    md += `## User Story\n\n${issue.description}\n\n`;
  }
  
  if (issue.acceptanceCriteria) {
    md += `## Acceptance Criteria\n\n${issue.acceptanceCriteria}\n\n`;
  }
  
  if (issue.comments.length > 0) {
    md += `## Key Comments\n\n`;
    for (const comment of issue.comments) {
      const truncated = comment.length > 500 ? comment.substring(0, 500) + "..." : comment;
      md += `> ${truncated}\n\n`;
    }
  }
  
  return md;
}

async function main() {
  console.log("🔄 Converting JIRA Word XML to Markdown...\n");
  
  // Create output directory
  fs.mkdirSync(OUTPUT_DIR, { recursive: true });
  
  // Find all XML files
  const files = fs.readdirSync(REQUIREMENTS_DIR)
    .filter(f => f.endsWith(".xml"));
  
  console.log(`📁 Found ${files.length} XML files\n`);
  
  let converted = 0;
  let allIssues: JiraIssue[] = [];
  
  for (const file of files) {
    const filePath = path.join(REQUIREMENTS_DIR, file);
    const content = fs.readFileSync(filePath, "utf-8");
    
    // Extract text from Word XML and decode HTML entities
    const text = extractTextFromWordXml(content);
    
    // Parse JIRA issue
    const issue = parseJiraContent(text, file);
    
    if (issue && issue.key) {
      allIssues.push(issue);
      
      // Write individual file
      const outputPath = path.join(OUTPUT_DIR, `${issue.key}.md`);
      const markdown = issueToMarkdown(issue);
      fs.writeFileSync(outputPath, markdown, "utf-8");
      
      console.log(`✅ ${file} → ${issue.key}.md`);
      if (issue.summary) console.log(`   "${issue.summary}"`);
      if (issue.acceptanceCriteria) {
        const acLines = issue.acceptanceCriteria.split("\n").filter(l => l.trim()).length;
        console.log(`   ${acLines} acceptance criteria items`);
      }
      converted++;
    } else {
      console.log(`⚠️ ${file} - Could not parse`);
    }
  }
  
  // Write combined requirements file
  if (allIssues.length > 0) {
    let combined = `# Requirements Summary\n\n`;
    combined += `*Extracted from ${files.length} JIRA exports*\n\n`;
    combined += `## Quick Reference\n\n`;
    combined += `| Key | Summary | Type | Priority | Epic |\n`;
    combined += `|-----|---------|------|----------|------|\n`;
    
    for (const issue of allIssues.sort((a, b) => a.key.localeCompare(b.key))) {
      combined += `| ${issue.key} | ${issue.summary || issue.title} | ${issue.type} | ${issue.priority} | ${issue.epicLink || "-"} |\n`;
    }
    
    combined += `\n---\n\n`;
    
    for (const issue of allIssues.sort((a, b) => a.key.localeCompare(b.key))) {
      combined += issueToMarkdown(issue);
      combined += `\n---\n\n`;
    }
    
    const combinedPath = path.join(OUTPUT_DIR, "_all-requirements.md");
    fs.writeFileSync(combinedPath, combined, "utf-8");
    console.log(`\n📄 Combined file: _all-requirements.md`);
  }
  
  console.log(`\n✅ Converted ${converted}/${files.length} files`);
  console.log(`📂 Output: ${OUTPUT_DIR}`);
}

main().catch(console.error);
