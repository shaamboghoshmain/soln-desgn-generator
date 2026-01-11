# Solution Design Generator

A RAG-powered (Retrieval-Augmented Generation) tool for generating structured Salesforce Health Cloud solution design documents. Built with Node.js, TypeScript, and designed to work with Cursor's AI chat or Google Gemini API.

## 🎯 Overview

This tool automates the creation of solution design documents by:
- Reading requirements from JIRA XML exports
- Analyzing existing Salesforce metadata (Apex classes, triggers, flows)
- Cross-referencing security architecture and best practices
- Generating section-by-section documentation with proper context

## 📁 Project Structure

```
solution-design-generator/
├── src/
│   ├── generate/                 # Core generation logic
│   │   ├── sectionGenerator.ts   # Main section generator
│   │   └── solutionSections.json # Section definitions & RAG mappings
│   ├── ingest/                   # RAG source documents
│   │   ├── requirements/         # JIRA XML exports & converted MD
│   │   ├── metadata/             # Salesforce metadata (Apex, Flows, etc.)
│   │   ├── old-solution/         # Previous solution designs
│   │   ├── security-architecture/# Security framework docs
│   │   ├── best-practices-framework/
│   │   ├── health-cloud-docs/    # Salesforce Health Cloud docs
│   │   └── ncsr-docs/            # NCSR documentation
│   ├── llm/                      # LLM integrations
│   │   ├── gemini.ts             # Google Gemini API client
│   │   ├── ollama.ts             # Ollama (local Llama) client
│   │   └── index.ts              # Unified LLM interface
│   ├── rag/
│   │   └── ragLoader.ts          # RAG context loader
│   ├── prompt/
│   │   └── promptBuilder.ts      # LLM prompt construction
│   └── tools/                    # CLI tools
│       ├── cursorAssisted.ts     # Cursor chat workflow
│       ├── generateSection.ts    # Interactive section generator
│       ├── validateCoherence.ts  # Cross-section validation
│       ├── gapAnalysis.ts        # Rule-based gap analysis
│       ├── gapAnalysisLLM.ts     # LLM-powered gap analysis
│       ├── gapAnalysisChunked.ts # Multi-turn chunked analysis
│       ├── convertRequirementsToMarkdown.ts
│       └── fixOcrArtifacts.ts
├── runs/
│   └── latest/
│       ├── section-drafts/       # Generated section outputs
│       ├── prompts/              # Generated prompts for Cursor
│       ├── validation/           # Coherence validation reports
│       └── gap-analysis/         # Gap analysis outputs
│           └── chunks/           # Chunked prompts for multi-turn
├── .env                          # API keys (not committed)
├── .env.example                  # Environment template
├── package.json
├── tsconfig.json
└── README.md
```

## 🚀 Quick Start

### Prerequisites

- Node.js >= 18
- npm or yarn
- (Optional) Ollama for local LLM fallback

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd solution-design-generator

# Install dependencies
npm install

# Copy environment template
cp .env.example .env

# Edit .env with your API key (if using Gemini)
nano .env
```

### Environment Configuration

Edit `.env` file:

```env
# Google Gemini API Key (optional - for automated generation)
GEMINI_API_KEY=your_gemini_api_key_here

# LLM Provider: "gemini", "ollama", or "auto"
LLM_PROVIDER=auto

# Enable fallback to Ollama if Gemini fails
LLM_FALLBACK=true

# Ollama configuration (for local LLM)
OLLAMA_URL=http://localhost:11434
OLLAMA_MODEL=llama3.1:8b
```

## 📋 Available Commands

### Section Generation

| Command | Description |
|---------|-------------|
| `npm run generate` | Generate all sections automatically (requires Gemini API) |
| `npm run generate:interactive` | Interactive mode - select sections one by one |
| `npm run generate:cursor` | Generate prompts for Cursor chat (recommended) |

### Gap Analysis

| Command | Description |
|---------|-------------|
| `npm run gap-analysis` | Quick rule-based gap analysis (~12KB) |
| `npm run gap-analysis:llm` | Full LLM-powered analysis (~60K tokens) |
| `npm run gap-analysis:chunked` | Chunked analysis for multi-turn chat (~21K tokens) |

### Validation

| Command | Description |
|---------|-------------|
| `npm run validate:coherence` | Check if generated sections are consistent |

### RAG Preparation

| Command | Description |
|---------|-------------|
| `npm run prepare-rag` | Convert & fix all RAG documents |
| `npm run convert-requirements` | Convert JIRA XML to clean Markdown |
| `npm run fix-ocr` | Fix OCR artifacts in old solution docs |
| `npm run convert-pdfs` | Convert PDF files to Markdown |

## 🔧 Usage Workflows

### Workflow 1: Cursor-Assisted Generation (Recommended)

Best for quality output using Cursor's built-in AI.

```bash
# Step 1: Generate prompt for a section
npm run generate:cursor

# Step 2: Select section number (e.g., 12)

# Step 3: Open the generated prompt file
# runs/latest/prompts/12-solution-overview-prompt.md

# Step 4: Copy entire content, paste into Cursor chat (Cmd+L)

# Step 5: Copy Claude's response back

# Step 6: The tool saves output to:
# runs/latest/section-drafts/12-solution-overview.md
```

### Workflow 2: Gap Analysis (Multi-Turn)

For comprehensive requirements analysis.

```bash
# Generate chunked prompts
npm run gap-analysis:chunked

# Files are created in:
# runs/latest/gap-analysis/chunks/
#   chunk-1-context.md
#   chunk-2-requirements.md
#   chunk-3-existing.md
#   chunk-4-security.md
#   chunk-5-request.md

# Paste each chunk into Cursor chat in order
# Wait for confirmation before pasting next chunk
```

### Workflow 3: Automated Generation (Requires Gemini API)

```bash
# Set up API key
export GEMINI_API_KEY=your_key_here

# Generate all sections
npm run generate

# Or interactively select sections
npm run generate:interactive
```

### Workflow 4: Validate Coherence

After generating multiple sections:

```bash
npm run validate:coherence

# Opens validation report showing:
# - Which sections are generated
# - Total word count
# - Generates prompt to check consistency
```

## 📄 Section Definitions

The solution design has 21 sections defined in `src/generate/solutionSections.json`:

| # | Section | RAG Scopes |
|---|---------|------------|
| 1 | Contents | (auto-generated) |
| 2 | Overview | requirements, old-solution |
| 3 | Customisation Summary | requirements, security, health-cloud, best-practices |
| 4 | Applicable Personas | requirements, metadata, best-practices, security |
| 5 | Applicable Market Segments | requirements, ncsr-docs |
| 6 | Reference User Stories | requirements |
| 7 | Reference Documentation | health-cloud, security, best-practices, old-solution |
| 8 | Not Covered by this Epic | requirements, old-solution |
| 9 | Assumptions | health-cloud, security, old-solution |
| 10 | Dependencies / Pre-requisites | security, old-solution |
| 11 | Impact | metadata, old-solution |
| 12 | Solution Overview | requirements, security, best-practices, old-solution, metadata |
| 13 | High-Level Architecture | requirements, security, best-practices, old-solution, metadata |
| 14 | Solution Components | health-cloud, metadata, security, best-practices, requirements, old-solution |
| 15 | Functional Overview | health-cloud, metadata, security, best-practices, requirements, old-solution |
| 16 | Data Model | health-cloud, metadata, security, best-practices, requirements, old-solution |
| 17 | Object & Field Changes | health-cloud, metadata, security, best-practices, requirements, old-solution |
| 18 | Security | security, best-practices, requirements, health-cloud, metadata |
| 19 | **Security - Detailed Persona Access** | security, best-practices, requirements, health-cloud, metadata |
| 20 | Definition of Done | requirements, old-solution |
| 21 | Decisions Register for Epic | requirements, old-solution |

### Section 19: Security - Detailed Persona Access

This section provides comprehensive security documentation for each persona type:

- **High Level Sharing Strategy** - OWD settings, sharing rules, record access
- **Customer Business Persona** - Object/field permissions, ownership exceptions
- **Integration Persona** - API access, Named Credentials, External Apps
- **Internal System Persona** - Batch job permissions, system context access
- **Internal Admin Persona** - Configuration and setup permissions
- **External Authenticated Persona** - Community/Experience Cloud access
- **External Unauthenticated Persona** - Public access and guest user restrictions

## 📂 Adding RAG Documents

### Requirements (JIRA Exports)

1. Export from JIRA as XML
2. Place in `src/ingest/requirements/`
3. Run `npm run convert-requirements`

### Salesforce Metadata

1. Pull metadata using SFDX:
   ```bash
   sfdx force:source:retrieve -m ApexClass,ApexTrigger,Flow
   ```
2. Copy to `src/ingest/metadata/default/`

### Old Solution Designs

1. Place PDF or Markdown files in `src/ingest/old-solution/`
2. Run `npm run convert-pdfs` (if PDF)
3. Run `npm run fix-ocr` (if OCR issues)

### Security & Best Practices

1. Place documentation in respective folders:
   - `src/ingest/security-architecture/`
   - `src/ingest/best-practices-framework/`

## 🔐 Security Notes

- **Never commit `.env`** - contains API keys
- `.env.example` is safe to commit (template only)
- Generated content may contain sensitive project details
- Consider adding `runs/` to `.gitignore` for sensitive projects

## 🛠 Troubleshooting

### "GEMINI_API_KEY is not set"

```bash
# Check .env file exists and has key
cat .env | grep GEMINI

# Or export directly
export GEMINI_API_KEY=your_key
```

### "Rate limit exceeded" (Gemini)

The tool automatically:
1. Tries multiple Gemini models in order
2. Falls back to Ollama if configured
3. Uses exponential backoff for retries

### "Ollama not available"

```bash
# Install Ollama
brew install ollama

# Pull model
ollama pull llama3.1:8b

# Start Ollama
ollama serve
```

### Large prompt files (>100KB)

Use chunked approach:
```bash
npm run gap-analysis:chunked
```

## 📈 Output Examples

### Generated Section (Markdown)

```markdown
# Solution Overview

## Introduction

This solution design addresses Epic **HZCC-238: Round Behaviour and Execution**...

## Solution Narrative

When a participant is enrolled in a Care Program...
```

### Generated Architecture (Mermaid)

```mermaid
flowchart TB
    subgraph UI["User Interface"]
        RV["Round View"]
        FC["Force Close Action"]
    end
    ...
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch: `git checkout -b feature/my-feature`
3. Commit changes: `git commit -m 'Add my feature'`
4. Push to branch: `git push origin feature/my-feature`
5. Open Pull Request

## 📜 License

ISC License - See LICENSE file for details.

## 👥 Authors

- Solution Design Generator Team

---

**Built with ❤️ for Salesforce Health Cloud implementations**

