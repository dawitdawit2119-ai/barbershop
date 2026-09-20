package com.barbershop.review;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.Customer;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "reviews")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Review {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    /** Immutable once set — one review per completed appointment. */
    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "appointment_id", nullable = false, unique = true, updatable = false)
    private Appointment appointment;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id", nullable = false, updatable = false)
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "barber_id", nullable = false, updatable = false)
    private Barber barber;

    @Column(name = "haircut_rating", nullable = false)
    private Integer haircutRating;

    @Column(name = "cleanliness_rating", nullable = false)
    private Integer cleanlinessRating;

    @Column(name = "wait_time_rating", nullable = false)
    private Integer waitTimeRating;

    @Column(name = "overall_rating", nullable = false)
    private BigDecimal overallRating;

    private String comment;

    @Column(name = "owner_response")
    private String ownerResponse;

    @Column(name = "owner_responded_at")
    private ZonedDateTime ownerRespondedAt;

    @Column(name = "owner_responded_by")
    private UUID ownerRespondedBy;

    /** PENDING, APPROVED, HIDDEN */
    @Column(nullable = false)
    private String status;

    @Column(name = "moderated_at")
    private ZonedDateTime moderatedAt;

    @Column(name = "moderated_by")
    private UUID moderatedBy;

    @Column(name = "edited_at")
    private ZonedDateTime editedAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private ZonedDateTime updatedAt;
}
