package com.barbershop.notification;

import lombok.AllArgsConstructor;
import lombok.Getter;

import java.time.ZonedDateTime;
import java.util.UUID;

@Getter
@AllArgsConstructor
public class AppointmentCreatedEvent {
    private final UUID appointmentId;
    private final String customerName;
    private final String customerPhone;
    private final String barberName;
    private final String serviceName;
    private final ZonedDateTime startTime;
}
