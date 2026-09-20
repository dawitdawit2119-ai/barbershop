package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Entity
@Table(name = "style_catalog")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class StyleCatalogEntry {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "style_name", nullable = false, unique = true)
    private String styleName;

    private String description;

    @Column(name = "face_shapes")
    private String faceShapes;

    @Column(name = "hair_types")
    private String hairTypes;

    @Column(name = "maintenance_level")
    private String maintenanceLevel;

    private String keywords;

    @Column(name = "image_url")
    private String imageUrl;

    @Column(name = "is_active", nullable = false)
    private Boolean isActive;
}
