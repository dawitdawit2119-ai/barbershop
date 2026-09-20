package com.barbershop.ai;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Component;

import java.util.Collection;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Central gate for AI capabilities. Assistants and (later) LLMs may only reach data through here.
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class AiToolRegistry {

    private final List<AiTool> tools;

    public List<AiToolDescriptor> catalog() {
        return tools.stream()
                .map(t -> AiToolDescriptor.builder()
                        .name(t.name())
                        .description(t.description())
                        .allowedRoles(t.allowedRoles())
                        .build())
                .toList();
    }

    public List<AiToolDescriptor> catalogForRole(String role) {
        String normalized = role != null ? role.toUpperCase(Locale.ROOT) : "";
        return catalog().stream()
                .filter(d -> d.getAllowedRoles() != null && d.getAllowedRoles().contains(normalized))
                .toList();
    }

    public AiToolResult execute(String toolName, AiToolContext context) {
        AiTool tool;
        try {
            tool = find(toolName);
        } catch (IllegalArgumentException ex) {
            throw ex;
        }
        try {
            authorize(tool, context);
            log.info("AI tool '{}' invoked by role={}", tool.name(), context.role());
            return tool.execute(context);
        } catch (AccessDeniedException | SecurityException ex) {
            log.warn("AI tool '{}' denied: {}", tool.name(), ex.getMessage());
            return AiToolResult.failure(tool.name(), ex.getMessage());
        } catch (IllegalArgumentException | IllegalStateException ex) {
            return AiToolResult.failure(tool.name(), ex.getMessage());
        } catch (Exception ex) {
            log.error("AI tool '{}' failed", tool.name(), ex);
            return AiToolResult.failure(tool.name(), "Tool failed: " + ex.getMessage());
        }
    }

    public List<AiToolResult> executeAll(Collection<String> toolNames, AiToolContext context) {
        return toolNames.stream().map(name -> execute(name, context)).toList();
    }

    private AiTool find(String toolName) {
        if (toolName == null || toolName.isBlank()) {
            throw new IllegalArgumentException("Tool name is required");
        }
        String key = toolName.trim();
        return tools.stream()
                .filter(t -> t.name().equalsIgnoreCase(key))
                .findFirst()
                .orElseThrow(() -> new IllegalArgumentException("Unknown AI tool: " + toolName));
    }

    private void authorize(AiTool tool, AiToolContext context) {
        if (context.getUser() == null) {
            throw new AccessDeniedException("Authentication required");
        }
        Set<String> allowed = tool.allowedRoles();
        if (allowed == null || allowed.isEmpty() || !allowed.contains(context.role())) {
            throw new AccessDeniedException(
                    "Role " + context.role() + " cannot use tool '" + tool.name() + "'");
        }
    }
}
