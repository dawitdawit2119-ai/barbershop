package com.barbershop.ai;

/**
 * Seam for a future LLM. Not wired to Gemini/OpenAI — keep keyword routing until tools are solid.
 */
public interface AiLlmClient {

    boolean isEnabled();

    /**
     * Given a user prompt and tool catalog, return tool names to invoke (in order).
     * Implementations must never call tools themselves — only propose names.
     */
    java.util.List<String> proposeTools(String prompt, java.util.List<AiToolDescriptor> catalog);
}
