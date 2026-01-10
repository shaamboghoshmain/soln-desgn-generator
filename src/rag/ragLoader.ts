import fs from "fs";
import path from "path";

// Dynamic import for pdf-parse to handle ESM/CJS compatibility
let pdfParse: any;
async function getPdfParser() {
  if (!pdfParse) {
    const module = await import("pdf-parse");
    pdfParse = module.default || module;
  }
  return pdfParse;
}

const ROOT = process.cwd();
const INGEST_DIR = path.join(ROOT, "src", "ingest");

// Limits to prevent exceeding API token limits
const MAX_CHARS_PER_SCOPE = 50000; // ~12,500 tokens per scope
const MAX_TOTAL_CHARS = 150000; // ~37,500 tokens total
const MAX_FILES_PER_SCOPE = 100; // Limit number of files per scope

// File extensions to read as text
const TEXT_EXTENSIONS = new Set([
  ".txt",
  ".md",
  ".xml",
  ".json",
  ".html",
  ".htm",
  ".cls",
  ".trigger",
  ".js",
  ".ts",
  ".css",
  ".yaml",
  ".yml",
  ".csv",
  ".log",
  ".apex",
  ".page",
  ".component",
  ".cmp",
]);

// PDF extension
const PDF_EXTENSION = ".pdf";

// Files/extensions to skip
const SKIP_EXTENSIONS = new Set([".zip", ".png", ".jpg", ".jpeg", ".gif", ".doc", ".docx", ".xls", ".xlsx", ".bak"]);

// Files to always skip (system files, etc.)
const SKIP_FILES = new Set([".DS_Store", "Thumbs.db", ".gitkeep", ".gitignore"]);

// Priority file patterns for metadata scope (most relevant first)
const METADATA_PRIORITY_PATTERNS = [
  /\.cls$/i,           // Apex classes
  /\.trigger$/i,       // Triggers
  /\.flow-meta\.xml$/i, // Flows
  /CustomObject.*\.xml$/i, // Custom objects
  /\.field-meta\.xml$/i,   // Fields
];

interface FileInfo {
  path: string;
  content: string;
  priority: number;
}

/**
 * Get priority score for a file (lower = higher priority)
 */
function getFilePriority(filePath: string): number {
  for (let i = 0; i < METADATA_PRIORITY_PATTERNS.length; i++) {
    if (METADATA_PRIORITY_PATTERNS[i].test(filePath)) {
      return i;
    }
  }
  return METADATA_PRIORITY_PATTERNS.length; // Lowest priority
}

/**
 * Extract text from a PDF file
 */
async function extractPdfText(filePath: string): Promise<string> {
  try {
    const parser = await getPdfParser();
    const dataBuffer = fs.readFileSync(filePath);
    const data = await parser(dataBuffer);
    return data.text;
  } catch (err) {
    console.warn(`   ⚠️ Could not parse PDF: ${path.basename(filePath)}`);
    return "";
  }
}

/**
 * Recursively collect all file paths from a directory
 */
function collectFilePaths(dir: string): string[] {
  const results: string[] = [];

  if (!fs.existsSync(dir)) {
    return results;
  }

  const entries = fs.readdirSync(dir, { withFileTypes: true });

  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);

    // Skip system/hidden files
    if (SKIP_FILES.has(entry.name) || entry.name.startsWith(".")) {
      continue;
    }

    if (entry.isDirectory()) {
      results.push(...collectFilePaths(fullPath));
    } else if (entry.isFile()) {
      const ext = path.extname(entry.name).toLowerCase();

      // Skip binary files (except PDFs which we'll parse)
      if (SKIP_EXTENSIONS.has(ext)) {
        continue;
      }

      // Include text files and PDFs
      if (TEXT_EXTENSIONS.has(ext) || ext === "" || ext === PDF_EXTENSION) {
        results.push(fullPath);
      }
    }
  }

  return results;
}

/**
 * Read file content (handles both text and PDF)
 */
async function readFileContent(filePath: string): Promise<string> {
  const ext = path.extname(filePath).toLowerCase();
  
  if (ext === PDF_EXTENSION) {
    return extractPdfText(filePath);
  } else {
    try {
      return fs.readFileSync(filePath, "utf-8");
    } catch (err) {
      return "";
    }
  }
}

/**
 * Load RAG context for a single scope with limits (async for PDF support)
 */
async function loadScopeContext(scope: string): Promise<string> {
  const scopeDir = path.join(INGEST_DIR, scope);

  if (!fs.existsSync(scopeDir)) {
    return `No context found for scope: ${scope}`;
  }

  // Check for converted subdirectory (preferred source)
  const convertedDir = path.join(scopeDir, "converted");
  const hasConvertedDir = fs.existsSync(convertedDir);
  
  // Use converted files if available, otherwise use original scope
  const sourceDir = hasConvertedDir ? convertedDir : scopeDir;
  
  if (hasConvertedDir) {
    console.log(`   📂 Using converted files for ${scope}`);
  }

  const isMetadata = scope === "metadata";
  let filePaths = collectFilePaths(sourceDir);
  
  // For requirements scope, if converted dir exists, use ONLY converted files
  // Skip original XML files which are hard to parse
  if (scope === "requirements" && hasConvertedDir) {
    filePaths = filePaths.filter(p => p.includes("converted") && p.endsWith(".md"));
  }

  if (filePaths.length === 0) {
    return `No context found for scope: ${scope}`;
  }

  // For metadata, prioritize and limit files
  let selectedPaths = filePaths;
  if (isMetadata) {
    // Sort by priority
    selectedPaths = filePaths.sort((a, b) => getFilePriority(a) - getFilePriority(b));
    console.log(`   📊 Metadata: ${filePaths.length} files found, limiting to ${MAX_FILES_PER_SCOPE}`);
    selectedPaths = selectedPaths.slice(0, MAX_FILES_PER_SCOPE);
  } else {
    selectedPaths = filePaths.slice(0, MAX_FILES_PER_SCOPE);
  }

  // Check for PDFs
  const pdfCount = selectedPaths.filter(p => path.extname(p).toLowerCase() === PDF_EXTENSION).length;
  if (pdfCount > 0) {
    console.log(`   📄 Parsing ${pdfCount} PDF file(s) in ${scope}...`);
  }

  // Read files and build content
  let result = "";
  let fileCount = 0;

  for (const filePath of selectedPaths) {
    const content = await readFileContent(filePath);
    if (!content) continue;

    const relativePath = path.relative(INGEST_DIR, filePath);
    const fileBlock = `--- FILE: ${relativePath} ---\n${content}`;

    if (result.length + fileBlock.length > MAX_CHARS_PER_SCOPE) {
      console.log(`   ⚠️ Scope ${scope}: Truncated at ${fileCount} files (${result.length} chars)`);
      result += `\n\n--- TRUNCATED: ${selectedPaths.length - fileCount} more files not included due to size limits ---`;
      break;
    }

    result += (result ? "\n\n" : "") + fileBlock;
    fileCount++;
  }

  if (fileCount > 0) {
    console.log(`   ✅ Loaded ${fileCount} files from ${scope}`);
  }

  return result || `No readable content found for scope: ${scope}`;
}

/**
 * Load RAG context for multiple scopes, returning grouped output with limits
 */
export async function loadRagContext(scopes: string[]): Promise<string> {
  if (!scopes || scopes.length === 0) {
    return "";
  }

  const parts: string[] = [];
  let totalChars = 0;

  for (const scope of scopes) {
    if (totalChars >= MAX_TOTAL_CHARS) {
      console.log(`   ⚠️ Total context limit reached, skipping remaining scopes`);
      parts.push(`=== SCOPE: ${scope} ===\n[Skipped due to total context size limit]`);
      continue;
    }

    const context = await loadScopeContext(scope);
    const scopeContent = `=== SCOPE: ${scope} ===\n${context}`;
    
    // Check if adding this scope would exceed total limit
    if (totalChars + scopeContent.length > MAX_TOTAL_CHARS) {
      const available = MAX_TOTAL_CHARS - totalChars;
      const truncated = scopeContent.substring(0, available) + "\n\n--- TRUNCATED due to total context limit ---";
      parts.push(truncated);
      totalChars = MAX_TOTAL_CHARS;
    } else {
      parts.push(scopeContent);
      totalChars += scopeContent.length;
    }
  }

  return parts.join("\n\n");
}

/**
 * Get list of available scopes (directories in ingest folder)
 */
export function getAvailableScopes(): string[] {
  if (!fs.existsSync(INGEST_DIR)) {
    return [];
  }

  return fs
    .readdirSync(INGEST_DIR, { withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .map((entry) => entry.name);
}
