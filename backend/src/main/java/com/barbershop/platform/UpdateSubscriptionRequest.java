package com.barbershop.platform;

import jakarta.validation.constraints.Pattern;
import lombok.Data;

import java.util.UUID;

@Data
public class UpdateSubscriptionRequest {

    private UUID planId;

    @Pattern(regexp = "TRIAL|ACTIVE|GRACE|SUSPENDED|CANCELLED", message = "Invalid subscription status")
    private String status;

    private Integer extendTrialDays;
}
