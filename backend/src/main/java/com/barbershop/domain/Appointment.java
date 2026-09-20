package com.barbershop.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import lombok.*;
import org.hibernate.annotations.Filter;
import org.hibernate.annotations.FilterDef;
import org.hibernate.annotations.ParamDef;

import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "appointments")
@FilterDef(name = "organizationFilter", parameters = @ParamDef(name = "orgId", type = java.util.UUID.class))
@Filter(name = "organizationFilter",
        condition = "branch_id IN (SELECT b.id FROM branches b WHERE b.organization_id = :orgId)")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Appointment {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "branch_id")
    private Branch branch;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "barber_id")
    private Barber barber;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "service_id")
    private ServiceEntity service;

    @Column(name = "start_time", nullable = false)
    private ZonedDateTime startTime;

    @Column(name = "end_time", nullable = false)
    private ZonedDateTime endTime;

    @Column(nullable = false)
    private String status; // BOOKED, ARRIVED, IN_SERVICE, COMPLETED, CANCELLED, NO_SHOW

    private String notes;

    @Column(name = "deposit_etb", nullable = false)
    @Builder.Default
    private java.math.BigDecimal depositEtb = java.math.BigDecimal.ZERO;

    @Column(name = "deposit_paid", nullable = false)
    @Builder.Default
    private Boolean depositPaid = false;

    /** Price locked at booking time (dynamic quote). Used for deposit + checkout. */
    @Column(name = "quoted_price_etb")
    private java.math.BigDecimal quotedPriceEtb;

    /** Duration snapshot at booking; end_time is derived from this at create/reschedule. */
    @Column(name = "duration_minutes")
    private Integer durationMinutes;

    @Column(name = "buffer_minutes", nullable = false)
    @Builder.Default
    private Integer bufferMinutes = 5;

    @Column(name = "actual_arrival")
    private ZonedDateTime actualArrival;

    @Column(name = "actual_start")
    private ZonedDateTime actualStart;

    @Column(name = "actual_end")
    private ZonedDateTime actualEnd;

    /** When status is PENDING_PAYMENT, unpaid holds auto-cancel after this instant. */
    @Column(name = "hold_expires_at")
    private ZonedDateTime holdExpiresAt;


    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
