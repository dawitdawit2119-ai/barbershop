package com.barbershop.notification;

import lombok.RequiredArgsConstructor;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
public class NotificationEventListener {

    private final NotificationDispatchService notificationDispatchService;

    @EventListener
    public void handleAppointmentCreated(AppointmentCreatedEvent event) {
        String msg = String.format(
                "Hi %s! Your %s with %s is confirmed for %s.",
                event.getCustomerName(),
                event.getServiceName(),
                event.getBarberName(),
                event.getStartTime());

        notificationDispatchService.sendBookingConfirmation(
                event.getCustomerPhone(), msg, null);
    }
}
