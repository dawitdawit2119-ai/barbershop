package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "customer_haircut_history")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class HaircutHistory {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "barber_id")
    private Barber barber;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "appointment_id")
    private Appointment appointment;

    @Column(name = "service_name", nullable = false)
    private String serviceName;

    @Column(name = "guard_sides")
    private String guardSides; // e.g. "#1 Low Fade"

    private String neckline; // e.g. "Natural Taper"

    @Column(name = "beard_notes")
    private String beardNotes;

    @Column(name = "custom_notes")
    private String customNotes;

    @ElementCollection
    @CollectionTable(name = "customer_haircut_photos", joinColumns = @JoinColumn(name = "history_id"))
    @Column(name = "photo_url")
    private List<String> photoUrls;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
