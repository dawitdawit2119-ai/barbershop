package com.barbershop.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "customers")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Customer {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "full_name", nullable = false)
    private String fullName;

    @Column(nullable = false, unique = true)
    private String phone;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "favorite_barber_id")
    private Barber favoriteBarber;

    @Column(name = "preferred_payment")
    private String preferredPayment; // TELEBIRR, CBE_BIRR, CASH, etc.

    @Column(name = "total_visits")
    private Integer totalVisits;

    @Column(name = "average_spend_etb")
    private BigDecimal averageSpendEtb;

    @Column(name = "last_visit_at")
    private ZonedDateTime lastVisitAt;

    @Column(name = "cancellation_count")
    private Integer cancellationCount;

    @Column(name = "no_show_count")
    private Integer noShowCount;

    @Column(name = "face_shape")
    private String faceShape;

    @Column(name = "hair_type")
    private String hairType;

    @Column(name = "preferred_style")
    private String preferredStyle;

    @Column(name = "maintenance_level")
    private String maintenanceLevel;

    @Column(name = "date_of_birth")
    private java.time.LocalDate dateOfBirth;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
