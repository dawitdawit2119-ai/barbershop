package com.barbershop.observability;

import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.stereotype.Component;

@Component
public class BusinessMetrics {

    private final Counter bookingsCreated;
    private final Counter bookingConflicts;
    private final Counter paymentsSucceeded;
    private final Counter paymentsFailed;

    public BusinessMetrics(MeterRegistry registry) {
        this.bookingsCreated = Counter.builder("barbershop.bookings.created")
                .description("Appointments successfully created")
                .register(registry);
        this.bookingConflicts = Counter.builder("barbershop.bookings.conflicts")
                .description("Booking attempts rejected due to slot conflicts")
                .register(registry);
        this.paymentsSucceeded = Counter.builder("barbershop.payments.succeeded")
                .description("Successful payment verifications")
                .register(registry);
        this.paymentsFailed = Counter.builder("barbershop.payments.failed")
                .description("Failed or rejected payment attempts")
                .register(registry);
    }

    public void recordBookingCreated() {
        bookingsCreated.increment();
    }

    public void recordBookingConflict() {
        bookingConflicts.increment();
    }

    public void recordPaymentSucceeded() {
        paymentsSucceeded.increment();
    }

    public void recordPaymentFailed() {
        paymentsFailed.increment();
    }
}
