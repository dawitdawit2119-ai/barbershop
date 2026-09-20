package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "barber_service_stats")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class BarberServiceStats {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "barber_id", nullable = false)
    private Barber barber;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "service_id", nullable = false)
    private ServiceEntity service;

    @Column(name = "sample_count", nullable = false)
    @Builder.Default
    private Integer sampleCount = 0;

    @Column(name = "avg_duration_minutes", nullable = false)
    @Builder.Default
    private Integer avgDurationMinutes = 30;

    @Column(name = "median_duration_minutes", nullable = false)
    @Builder.Default
    private Integer medianDurationMinutes = 30;

    @Column(name = "p90_duration_minutes", nullable = false)
    @Builder.Default
    private Integer p90DurationMinutes = 40;

    @Column(name = "updated_at")
    @Builder.Default
    private ZonedDateTime updatedAt = ZonedDateTime.now();
}
