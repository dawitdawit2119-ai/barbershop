package com.barbershop.service;

import com.barbershop.ai.AiLlmClient;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolDescriptor;
import com.barbershop.ai.AiToolRegistry;
import com.barbershop.ai.AiToolResult;
import com.barbershop.ai.KeywordAiPlanner;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * AI assistant facade: plan tools → authorize → execute → answer.
 * No LLM yet — keyword planner only. When an LLM is added, it proposes tools;
 * this service still only runs them through {@link AiToolRegistry}.
 */
@Service
@RequiredArgsConstructor
public class AiAssistantService {

    private final AiToolRegistry toolRegistry;
    private final KeywordAiPlanner keywordPlanner;
    private final AiLlmClient llmClient;

    public String queryBarberAssistant(String prompt, String phone, AuthenticatedUser user, UUID branchId) {
        return ask(prompt, user, branchId, phone, null);
    }

    public String queryOwnerBusinessAssistant(String prompt, AuthenticatedUser user, UUID branchId) {
        return ask(prompt, user, branchId, null, null);
    }

    public String ask(String prompt, AuthenticatedUser user, UUID branchId,
                      String customerPhone, UUID customerId) {
        if (user == null) {
            return "Sign in to use the assistant.";
        }

        List<AiToolDescriptor> allowed = toolRegistry.catalogForRole(user.getRole());
        List<String> planned = planTools(prompt, allowed);

        if (planned.isEmpty()) {
            return helpText(allowed);
        }

        AiToolContext context = AiToolContext.builder()
                .user(user)
                .branchId(branchId != null ? branchId : user.getBranchId())
                .customerPhone(customerPhone)
                .customerId(customerId)
                .build();

        List<AiToolResult> results = new ArrayList<>();
        for (String toolName : planned) {
            results.add(toolRegistry.execute(toolName, context));
        }

        return formatAnswer(results, allowed);
    }

    public List<AiToolDescriptor> toolsFor(AuthenticatedUser user) {
        if (user == null) {
            return List.of();
        }
        return toolRegistry.catalogForRole(user.getRole());
    }

    private List<String> planTools(String prompt, List<AiToolDescriptor> allowed) {
        if (llmClient.isEnabled()) {
            List<String> fromLlm = llmClient.proposeTools(prompt, allowed);
            if (fromLlm != null && !fromLlm.isEmpty()) {
                // Only keep tools that exist in the caller's authorized catalog.
                return fromLlm.stream()
                        .filter(name -> allowed.stream().anyMatch(d -> d.getName().equalsIgnoreCase(name)))
                        .distinct()
                        .toList();
            }
        }
        return keywordPlanner.plan(prompt, allowed);
    }

    private String formatAnswer(List<AiToolResult> results, List<AiToolDescriptor> allowed) {
        List<String> lines = results.stream()
                .map(r -> r.isOk() ? r.getSummary() : ("[" + r.getTool() + "] " + r.getError()))
                .filter(s -> s != null && !s.isBlank())
                .toList();
        if (lines.isEmpty()) {
            return helpText(allowed);
        }
        return String.join("\n\n", lines);
    }

    private String helpText(List<AiToolDescriptor> allowed) {
        if (allowed.isEmpty()) {
            return "No AI tools are available for your role.";
        }
        String names = allowed.stream()
                .map(AiToolDescriptor::getName)
                .collect(Collectors.joining(", "));
        return "I use authorized tools only (not a general LLM yet). Try asking about: " + names + ".";
    }
}
