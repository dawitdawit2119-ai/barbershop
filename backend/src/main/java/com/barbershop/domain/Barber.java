package com.barbershop.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "barbers")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Barber {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "branch_id")
    private Branch branch;

    @Column(name = "full_name", nullable = false)
    private String fullName;

    private String phone;

    private BigDecimal rating;

    @Column(name = "total_reviews")
    private Integer totalReviews;

    @Column(name = "compensation_type", nullable = false)
    private String compensationType; // COMMISSION, FIXED_SALARY, CHAIR_RENTAL, HYBRID

    @Column(name = "commission_rate")
    private BigDecimal commissionRate;

    @Column(name = "monthly_salary")
    private BigDecimal monthlySalary;

    @Column(name = "chair_rent_weekly")
    private BigDecimal chairRentWeekly;

    @Column(name = "is_available")
    private Boolean isAvailable;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
