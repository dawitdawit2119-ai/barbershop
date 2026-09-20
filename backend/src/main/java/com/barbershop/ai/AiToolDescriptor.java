package com.barbershop.ai;

import lombok.Builder;
import lombok.Data;

import java.util.List;
import java.util.Set;

@Data
@Builder
public class AiToolDescriptor {
    private String name;
    private String description;
    private Set<String> allowedRoles;
}
