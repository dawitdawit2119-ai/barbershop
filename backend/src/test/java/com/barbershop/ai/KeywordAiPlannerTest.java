package com.barbershop.ai;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class KeywordAiPlannerTest {

    private final KeywordAiPlanner planner = new KeywordAiPlanner();

    private List<AiToolDescriptor> allTools() {
        return List.of(
                desc("revenue"),
                desc("appointments"),
                desc("queue"),
                desc("inventory"),
                desc("customerHistory"),
                desc("barberPerformance"),
                desc("demand")
        );
    }

    private AiToolDescriptor desc(String name) {
        return AiToolDescriptor.builder().name(name).description(name).allowedRoles(Set.of("OWNER")).build();
    }

    @Test
    void mapsRevenueKeywords() {
        assertEquals(List.of("revenue"), planner.plan("What's today's revenue?", allTools()));
    }

    @Test
    void mapsQueueKeywords() {
        assertTrue(planner.plan("How busy is the queue?", allTools()).contains("queue"));
    }

    @Test
    void respectsAllowedCatalog() {
        List<AiToolDescriptor> barberOnly = List.of(desc("queue"), desc("customerHistory"));
        List<String> planned = planner.plan("What's today's revenue and queue?", barberOnly);
        assertEquals(List.of("queue"), planned);
    }
}
