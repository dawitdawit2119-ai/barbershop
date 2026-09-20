package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "loyalty_accounts")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class LoyaltyAccount {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "barber_id")
    private Barber barber;

    @Column(name = "points_balance", nullable = false)
    private Integer pointsBalance;

    @Column(name = "vip_tier")
    private String vipTier; // STANDARD, SILVER, GOLD, VIP

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
