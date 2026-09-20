package com.barbershop.ai;

import java.util.Set;

/**
 * Authorized capability the AI assistant may invoke.
 * An LLM (when added) should only call tools from this registry — never raw DB/APIs.
 */
public interface AiTool {

    /** Stable name for planners / future LLM function calling (e.g. {@code revenue}). */
    String name();

    /** Human description for catalogs and LLM tool schemas. */
    String description();

    /** Roles allowed to invoke this tool. Empty = deny all. */
    Set<String> allowedRoles();

    AiToolResult execute(AiToolContext context);
}
