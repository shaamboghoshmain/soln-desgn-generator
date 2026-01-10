/**
 * Fix OCR artifacts in Old Solution Markdown files
 * Specifically fixes the "spaced i" problem: "Perm i ss i on" → "Permission"
 */

import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const OLD_SOLUTION_DIR = path.join(__dirname, "..", "ingest", "old-solution", "Old Soln Design");

/**
 * Fix spaced-out characters (OCR artifacts)
 * Common patterns:
 * - "i " followed by lowercase → spaced "i" 
 * - " i " in middle of words
 */
function fixOcrArtifacts(text: string): string {
  let fixed = text;
  
  // Pattern 1: Fix "word i word" where it should be "word" (spaced i between letters)
  // e.g., "Perm i ss i on" → "Permission"
  // e.g., "f i le" → "file"
  // e.g., "def i n i t i on" → "definition"
  
  // First pass: fix isolated "i" between word characters
  // This catches: "Perm i ss i on" pattern
  fixed = fixed.replace(/(\w) i (\w)/g, "$1i$2");
  
  // Second pass: run again to catch overlapping patterns
  fixed = fixed.replace(/(\w) i (\w)/g, "$1i$2");
  
  // Third pass: for deeply nested patterns
  fixed = fixed.replace(/(\w) i (\w)/g, "$1i$2");
  
  // Fourth pass: catch any remaining
  fixed = fixed.replace(/(\w) i (\w)/g, "$1i$2");
  
  // Fifth pass: final cleanup
  fixed = fixed.replace(/(\w) i (\w)/g, "$1i$2");
  
  // Fix common OCR word fragments that might remain
  const wordFixes: Record<string, string> = {
    "i on": "ion",
    "i ng": "ing",
    "i ty": "ity",
    "i es": "ies",
    "i ve": "ive",
    "i le": "ile",
    "i ne": "ine",
    "i ce": "ice",
    "i de": "ide",
    "i se": "ise",
    "i ze": "ize",
    "i al": "ial",
    "i an": "ian",
    "i um": "ium",
    "i fy": "ify",
    "i sm": "ism",
    "i st": "ist",
    "f i ": "fi",
    "l i ": "li",
    "t i ": "ti",
    "s i ": "si",
    "r i ": "ri",
    "n i ": "ni",
    "m i ": "mi",
    "d i ": "di",
    "b i ": "bi",
    "g i ": "gi",
    "c i ": "ci",
    "p i ": "pi",
    "v i ": "vi",
    "h i ": "hi",
    " i s ": "is ",
    " i t ": "it ",
    " i n ": "in ",
    " i f ": "if ",
  };
  
  // Apply word-level fixes
  for (const [pattern, replacement] of Object.entries(wordFixes)) {
    fixed = fixed.split(pattern).join(replacement);
  }
  
  // Clean up double spaces
  fixed = fixed.replace(/  +/g, " ");
  
  // Fix common misspellings after OCR correction
  const spellingFixes: Record<string, string> = {
    "Configuraton": "Configuration",
    "Informaton": "Information",
    "Applicaton": "Application",
    "Implementaton": "Implementation",
    "Definiion": "Definition",
    "Soluion": "Solution",
    "Secion": "Section",
    "Descripton": "Description",
    "Funcional": "Functional",
    "Integraion": "Integration",
    "Validaion": "Validation",
    "Operaion": "Operation",
    "Administraion": "Administration",
    "Organizaton": "Organization",
    "Personalizaton": "Personalization",
  };
  
  for (const [wrong, correct] of Object.entries(spellingFixes)) {
    const regex = new RegExp(wrong, "gi");
    fixed = fixed.replace(regex, correct);
  }
  
  return fixed;
}

async function main() {
  console.log("🔧 Fixing OCR artifacts in Old Solution files...\n");
  
  // Check if directory exists
  if (!fs.existsSync(OLD_SOLUTION_DIR)) {
    console.error(`❌ Directory not found: ${OLD_SOLUTION_DIR}`);
    return;
  }
  
  // Find all markdown files
  const files = fs.readdirSync(OLD_SOLUTION_DIR)
    .filter(f => f.endsWith(".md"));
  
  console.log(`📁 Found ${files.length} Markdown files\n`);
  
  for (const file of files) {
    const filePath = path.join(OLD_SOLUTION_DIR, file);
    const originalContent = fs.readFileSync(filePath, "utf-8");
    
    // Count "spaced i" patterns before
    const beforeCount = (originalContent.match(/ i /g) || []).length;
    
    // Fix OCR artifacts
    const fixedContent = fixOcrArtifacts(originalContent);
    
    // Count "spaced i" patterns after
    const afterCount = (fixedContent.match(/ i /g) || []).length;
    
    // Create backup
    const backupPath = filePath.replace(".md", ".md.bak");
    if (!fs.existsSync(backupPath)) {
      fs.writeFileSync(backupPath, originalContent, "utf-8");
    }
    
    // Write fixed content
    fs.writeFileSync(filePath, fixedContent, "utf-8");
    
    console.log(`✅ ${file}`);
    console.log(`   Before: ${beforeCount} "spaced i" patterns`);
    console.log(`   After:  ${afterCount} "spaced i" patterns`);
    console.log(`   Fixed:  ${beforeCount - afterCount} patterns\n`);
  }
  
  console.log("✅ OCR artifact fixing complete!");
  console.log("   Backups saved with .bak extension");
}

main().catch(console.error);

