/**
 * PDF to Markdown Converter
 * Converts all PDFs in ingest folders to markdown files for better RAG processing
 * Uses pdfjs-dist for reliable PDF text extraction
 */

import fs from "fs";
import path from "path";
import { getDocument } from "pdfjs-dist/legacy/build/pdf.mjs";

const ROOT = process.cwd();
const INGEST_DIR = path.join(ROOT, "src", "ingest");

/**
 * Extract text from a PDF file using pdfjs-dist
 */
async function extractPdfText(filePath: string): Promise<{ success: boolean; text: string; error?: string }> {
  try {
    const dataBuffer = fs.readFileSync(filePath);
    const data = new Uint8Array(dataBuffer);
    
    const pdf = await getDocument({ data }).promise;
    const numPages = pdf.numPages;
    
    let fullText = "";
    
    for (let pageNum = 1; pageNum <= numPages; pageNum++) {
      const page = await pdf.getPage(pageNum);
      const textContent = await page.getTextContent();
      const pageText = textContent.items
        .map((item: any) => item.str)
        .join(" ");
      fullText += pageText + "\n\n";
    }
    
    if (!fullText || fullText.trim().length < 50) {
      return {
        success: false,
        text: "",
        error: "PDF appears to be scanned/image-based (no extractable text)",
      };
    }
    
    return { success: true, text: fullText.trim() };
  } catch (err: any) {
    return {
      success: false,
      text: "",
      error: err.message || "Unknown error",
    };
  }
}

/**
 * Clean up extracted text for markdown
 */
function cleanTextForMarkdown(text: string, filename: string): string {
  // Remove excessive whitespace and clean up
  let cleaned = text
    .replace(/\r\n/g, "\n")
    .replace(/\n{3,}/g, "\n\n")
    .replace(/[ \t]+/g, " ")
    .replace(/\n /g, "\n")
    .trim();

  // Add document title
  const title = filename
    .replace(/\.pdf$/i, "")
    .replace(/[-_]/g, " ")
    .replace(/\d{6}-\d{6}$/, "") // Remove timestamp suffixes
    .trim();
  
  cleaned = `# ${title}\n\n*Source: ${filename}*\n\n---\n\n${cleaned}`;

  return cleaned;
}

/**
 * Find all PDFs in ingest folders
 */
function findAllPdfs(): string[] {
  const pdfs: string[] = [];

  function scanDir(dir: string) {
    if (!fs.existsSync(dir)) return;

    const entries = fs.readdirSync(dir, { withFileTypes: true });
    for (const entry of entries) {
      const fullPath = path.join(dir, entry.name);
      if (entry.isDirectory()) {
        scanDir(fullPath);
      } else if (entry.isFile() && entry.name.toLowerCase().endsWith(".pdf")) {
        pdfs.push(fullPath);
      }
    }
  }

  scanDir(INGEST_DIR);
  return pdfs;
}

/**
 * Main conversion function
 */
async function convertAllPdfs() {
  console.log("🔍 Scanning for PDFs in ingest folders...\n");

  const pdfs = findAllPdfs();
  console.log(`📄 Found ${pdfs.length} PDF files\n`);

  if (pdfs.length === 0) {
    console.log("No PDFs found to convert.");
    return;
  }

  const results = {
    success: 0,
    failed: 0,
    skipped: 0,
    failedFiles: [] as string[],
  };

  for (const pdfPath of pdfs) {
    const relativePath = path.relative(INGEST_DIR, pdfPath);
    const mdPath = pdfPath.replace(/\.pdf$/i, ".md");
    const filename = path.basename(pdfPath);

    // Check if markdown already exists
    if (fs.existsSync(mdPath)) {
      console.log(`⏭️  Skipping (already converted): ${relativePath}`);
      results.skipped++;
      continue;
    }

    console.log(`📖 Converting: ${relativePath}`);

    const extraction = await extractPdfText(pdfPath);

    if (extraction.success) {
      const markdown = cleanTextForMarkdown(extraction.text, filename);
      fs.writeFileSync(mdPath, markdown, "utf-8");
      console.log(`   ✅ Created: ${path.basename(mdPath)} (${markdown.length} chars)`);
      results.success++;
    } else {
      console.log(`   ❌ Failed: ${extraction.error}`);
      results.failed++;
      results.failedFiles.push(relativePath);
    }
  }

  console.log("\n" + "=".repeat(50));
  console.log("📊 Conversion Summary:");
  console.log(`   ✅ Converted: ${results.success}`);
  console.log(`   ❌ Failed: ${results.failed}`);
  console.log(`   ⏭️  Skipped: ${results.skipped}`);

  if (results.failed > 0) {
    console.log("\n⚠️  Failed PDFs (likely scanned/image-based):");
    results.failedFiles.forEach((f) => console.log(`   - ${f}`));
    console.log("\n💡 Manual conversion options for failed PDFs:");
    console.log("   1. Open in Adobe Reader → File → Export → Text");
    console.log("   2. Use Google Drive: Upload PDF → Open with Google Docs → Download as .txt");
    console.log("   3. Use online OCR: https://www.onlineocr.net/");
    console.log("   4. Copy-paste content manually to .md files");
  }

  if (results.success > 0) {
    console.log("\n✅ Converted files are ready for RAG processing!");
    console.log("   Run: npm run generate");
  }
}

// Run the converter
convertAllPdfs().catch((err) => {
  console.error("❌ Conversion failed:", err);
  process.exit(1);
});
