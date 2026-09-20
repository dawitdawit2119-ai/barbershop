package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "slot_waitlist")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SlotWaitlist {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "branch_id")
    private Branch branch;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @Column(name = "customer_name", nullable = false)
    private String customerName;

    @Column(name = "customer_phone", nullable = false)
    private String customerPhone;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "service_id")
    private ServiceEntity service;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "preferred_barber_id")
    private Barber preferredBarber;

    @Column(nullable = false)
    private String status;

    @Column(name = "offered_start_time")
    private ZonedDateTime offeredStartTime;

    @Column(name = "offered_end_time")
    private ZonedDateTime offeredEndTime;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "offered_barber_id")
    private Barber offeredBarber;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "offered_service_id")
    private ServiceEntity offeredService;

    @Column(name = "expires_at")
    private ZonedDateTime expiresAt;

    @Column(name = "source_appointment_id")
    private UUID sourceAppointmentId;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
