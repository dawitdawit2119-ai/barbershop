package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "customer_memberships")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CustomerMembership {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "membership_id")
    private Membership membership;

    @Column(name = "remaining_haircuts", nullable = false)
    private Integer remainingHaircuts;

    @Column(name = "remaining_beard_trims", nullable = false)
    private Integer remainingBeardTrims;

    @Column(name = "expires_at", nullable = false)
    private ZonedDateTime expiresAt;

    @Column(nullable = false)
    private String status; // ACTIVE, EXPIRED, CANCELLED

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
