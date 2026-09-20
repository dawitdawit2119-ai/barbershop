package com.barbershop.ai;

import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Keyword planner — selects authorized tools from a prompt.
 * Replaceable by {@link AiLlmClient} when an LLM is plugged in later.
 */
@Component
public class KeywordAiPlanner {

    public List<String> plan(String prompt, List<AiToolDescriptor> allowedCatalog) {
        if (prompt == null || prompt.isBlank() || allowedCatalog == null || allowedCatalog.isEmpty()) {
            return List.of();
        }
        Set<String> available = new LinkedHashSet<>();
        for (AiToolDescriptor d : allowedCatalog) {
            available.add(d.getName());
        }

        String lower = prompt.toLowerCase(Locale.ROOT);
        List<String> selected = new ArrayList<>();

        if (matches(lower, "revenue", "sales", "make", "profit", "p&l", "finance", "money")
                && available.contains("revenue")) {
            selected.add("revenue");
        }
        if (matches(lower, "appointment", "booking", "schedule", "today's book")
                && available.contains("appointments")) {
            selected.add("appointments");
        }
        if (matches(lower, "queue", "wait", "busy", "walk-in", "walkin")
                && available.contains("queue")) {
            selected.add("queue");
        }
        if (matches(lower, "inventory", "stock", "supplies", "product")
                && available.contains("inventory")) {
            selected.add("inventory");
        }
        if (matches(lower, "history", "last time", "last cut", "guard", "neckline", "beard", "customer")
                && available.contains("customerHistory")) {
            selected.add("customerHistory");
        }
        if (matches(lower, "barber", "performance", "rating", "top performer", "commission")
                && available.contains("barberPerformance")) {
            selected.add("barberPerformance");
        }
        if (matches(lower, "demand", "forecast", "peak", "quiet", "heatmap", "busy day")
                && available.contains("demand")) {
            selected.add("demand");
        }

        return selected;
    }

    private boolean matches(String haystack, String... needles) {
        for (String n : needles) {
            if (haystack.contains(n)) {
                return true;
            }
        }
        return false;
    }
}
