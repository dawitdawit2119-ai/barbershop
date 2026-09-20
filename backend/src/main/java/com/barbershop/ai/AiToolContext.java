package com.barbershop.ai;

import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;

import java.util.Collections;
import java.util.Map;
import java.util.UUID;

/** Execution context for an authorized AI tool. Always tenant-scoped via the caller. */
@Data
@Builder
public class AiToolContext {
    private AuthenticatedUser user;
    private UUID branchId;
    private UUID customerId;
    private UUID barberId;
    private String customerPhone;
    @Builder.Default
    private Map<String, Object> params = Collections.emptyMap();

    public String role() {
        return user != null && user.getRole() != null ? user.getRole().toUpperCase() : "";
    }
}
