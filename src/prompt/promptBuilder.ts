export interface GlobalInstructions {
  persona: string;
  terminology: string;
  coherenceRule: string;
  publicDocsInstruction: string;
}

export interface SectionConfig {
  id: string;
  title: string;
  order: number;
  format: string;
  diagramType?: string;
  ragScopes?: string[];
  constraints?: Record<string, unknown>;
  llmInstructions: {
    command: string;
  };
}

export interface PromptBuilderInput {
  documentTitle: string;
  globalInstructions: GlobalInstructions;
  section: SectionConfig;
  ragContext: string;
}

/**
 * Categorize RAG scopes into primary (requirements) and reference contexts
 */
function categorizeRagContext(ragContext: string, ragScopes: string[]): {
  requirementsContext: string;
  existingImplementation: string;
  referenceContext: string;
} {
  const sections = ragContext.split(/=== SCOPE: /);
  
  let requirementsContext = "";
  let existingImplementation = "";
  let referenceContext = "";
  
  for (const section of sections) {
    if (!section.trim()) continue;
    
    const scopeMatch = section.match(/^(\S+)\s*===/);
    const scopeName = scopeMatch ? scopeMatch[1].toLowerCase() : "";
    const content = section.replace(/^\S+\s*===/, "").trim();
    
    if (scopeName.includes("requirement")) {
      requirementsContext += `\n${content}\n`;
    } else if (scopeName.includes("metadata") || scopeName.includes("old-solution")) {
      existingImplementation += `\n--- ${scopeName.toUpperCase()} ---\n${content}\n`;
    } else {
      // security-architecture, best-practices-framework, health-cloud-docs, ncsr-docs
      referenceContext += `\n--- ${scopeName.toUpperCase()} ---\n${content}\n`;
    }
  }
  
  return { requirementsContext, existingImplementation, referenceContext };
}

/**
 * Build the LLM prompt for a section with requirements-focused approach
 */
export function buildSectionPrompt(input: PromptBuilderInput): string {
  const { documentTitle, globalInstructions, section, ragContext } = input;

  // Categorize RAG context
  const { requirementsContext, existingImplementation, referenceContext } = 
    categorizeRagContext(ragContext, section.ragScopes || []);

  // Format constraints as pretty JSON if present
  const constraintsBlock = section.constraints
    ? `CONSTRAINTS:\n${JSON.stringify(section.constraints, null, 2)}`
    : "";

  // Format diagram type if present
  const diagramTypeBlock = section.diagramType
    ? `DIAGRAM TYPE: ${section.diagramType}`
    : "";

  // Build the enhanced prompt
  const prompt = `# SOLUTION DESIGN GENERATION TASK

## DOCUMENT CONTEXT
Document Title: ${documentTitle}
Section: ${section.title} (${section.id})
Output Format: ${section.format}${diagramTypeBlock ? `\n${diagramTypeBlock}` : ""}
${constraintsBlock}

## YOUR ROLE
${globalInstructions.persona}

## KEY PRINCIPLES
1. **Requirements First**: Focus on HOW to meet the requirements below
2. **Build on Existing**: Extend/enhance existing implementation - DO NOT rebuild from scratch
3. **Stay Compliant**: Adhere to security framework and best practices
4. **Use Standard Features**: Leverage Health Cloud standard objects and features where possible
5. **Terminology**: ${globalInstructions.terminology}
6. **Coherence**: ${globalInstructions.coherenceRule}

---

## PRIMARY INPUT: REQUIREMENTS TO ADDRESS
${requirementsContext || "No specific requirements provided for this section."}

---

## EXISTING IMPLEMENTATION (Build on top of this)
The following shows what is ALREADY built. Your solution MUST extend this, not replace it.
${existingImplementation || "No existing implementation context provided."}

---

## REFERENCE DOCUMENTATION (Must comply with these)
Use the following as constraints and guidance for your solution:
- Security Framework: Follow all security patterns and restrictions
- Best Practices: Adhere to coding standards and architectural patterns
- Health Cloud Docs: Use standard Health Cloud features appropriately
${referenceContext || "No reference documentation provided."}

---

## SECTION-SPECIFIC INSTRUCTIONS
${section.llmInstructions.command}

---

## OUTPUT REQUIREMENTS

### Format: ${section.format}
${getFormatGuidance(section.format)}

### Content Rules
1. Output ONLY content for this section "${section.title}"
2. Focus on HOW the requirements will be met
3. Reference existing objects/fields from Metadata when proposing changes
4. Explain what is NEW vs what is being EXTENDED
5. Cite specific security/compliance requirements when relevant
6. Use Salesforce Health Cloud terminology consistently
7. ${globalInstructions.publicDocsInstruction}

### Quality Checks
- [ ] Does the solution address ALL requirements?
- [ ] Does it build on existing implementation (not replace)?
- [ ] Does it comply with security framework?
- [ ] Does it follow best practices?
- [ ] Is it using Health Cloud standard features where possible?

NOW GENERATE THE SECTION CONTENT:`;

  return prompt;
}

/**
 * Get format-specific guidance for the LLM
 */
function getFormatGuidance(format: string): string {
  switch (format) {
    case "text":
      return "Output as plain text. Be concise and clear.";
    case "prose":
      return "Output as well-structured paragraphs with clear topic sentences. Use headers (##, ###) to organize.";
    case "bullets":
      return "Output as a bullet point list using - markers. Group related items together.";
    case "table":
      return `Output as a markdown table. Example:
| Column 1 | Column 2 | Column 3 |
|----------|----------|----------|
| Value 1  | Value 2  | Value 3  |`;
    case "diagram":
      return `Output as a Mermaid diagram in a code block. Example:
\`\`\`mermaid
graph TD
    A[Start] --> B[Process]
    B --> C[End]
\`\`\``;
    case "structured":
      return "Output with structured sections using headers (##, ###) and mixed formatting (tables, bullets, prose as appropriate).";
    case "checklist":
      return `Output as a checklist. Example:
- [ ] Item to complete
- [ ] Another item
- [x] Completed item`;
    default:
      return "Use appropriate markdown formatting.";
  }
}
