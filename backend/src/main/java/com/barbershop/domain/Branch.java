package com.barbershop.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "branches")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Branch {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "organization_id")
    private Organization organization;

    @Column(nullable = false)
    private String name;

    @Column
    private String code;

    @Column(name = "location_city", nullable = false)
    private String locationCity;

    @Column(nullable = false)
    private String area; // e.g. Bole, Kazanchis, CMC

    @Column(name = "chairs_count", nullable = false)
    private Integer chairsCount;

    @Column(name = "is_active", nullable = false)
    private Boolean isActive;

    private BigDecimal latitude;

    private BigDecimal longitude;

    @Column(name = "list_on_marketplace", nullable = false)
    @Builder.Default
    private Boolean listOnMarketplace = true;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
