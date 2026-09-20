package com.barbershop.ai;

import com.barbershop.ai.tools.RevenueTool;
import com.barbershop.security.AuthenticatedUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

@ExtendWith(MockitoExtension.class)
class AiToolRegistryTest {

    @Mock private RevenueTool revenueTool;
    @Mock private com.barbershop.ai.tools.QueueTool queueTool;

    private AiToolRegistry registry;

    @BeforeEach
    void setUp() {
        org.mockito.Mockito.lenient().when(revenueTool.name()).thenReturn("revenue");
        org.mockito.Mockito.lenient().when(revenueTool.allowedRoles()).thenReturn(java.util.Set.of("OWNER", "ADMIN"));
        org.mockito.Mockito.lenient().when(revenueTool.description()).thenReturn("revenue");
        org.mockito.Mockito.lenient().when(queueTool.name()).thenReturn("queue");
        org.mockito.Mockito.lenient().when(queueTool.allowedRoles())
                .thenReturn(java.util.Set.of("OWNER", "ADMIN", "BARBER", "RECEPTIONIST"));
        org.mockito.Mockito.lenient().when(queueTool.description()).thenReturn("queue");
        registry = new AiToolRegistry(List.of(revenueTool, queueTool));
    }

    @Test
    void barberDeniedRevenueTool() {
        AuthenticatedUser barber = new AuthenticatedUser(
                UUID.randomUUID(), "b@shop.et", "BARBER", UUID.randomUUID(), UUID.randomUUID(), null, true);
        AiToolContext ctx = AiToolContext.builder()
                .user(barber)
                .branchId(UUID.randomUUID())
                .build();

        AiToolResult result = registry.execute("revenue", ctx);
        assertTrue(!result.isOk());
        assertTrue(result.getError().toLowerCase().contains("cannot use tool")
                || result.getError().toLowerCase().contains("denied"));
    }

    @Test
    void catalogFiltersByRole() {
        List<AiToolDescriptor> ownerTools = registry.catalogForRole("OWNER");
        assertEquals(2, ownerTools.size());

        List<AiToolDescriptor> barberTools = registry.catalogForRole("BARBER");
        assertEquals(1, barberTools.size());
        assertEquals("queue", barberTools.get(0).getName());
    }

    @Test
    void unknownToolThrows() {
        AuthenticatedUser owner = new AuthenticatedUser(
                UUID.randomUUID(), "o@shop.et", "OWNER", UUID.randomUUID(), null, null, true);
        assertThrows(IllegalArgumentException.class, () ->
                registry.execute("teleport", AiToolContext.builder().user(owner).build()));
    }
}
