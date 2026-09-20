package com.barbershop.erp;

import jakarta.persistence.*;
import lombok.*;

@Entity
@Table(name = "erp_permissions")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class ErpPermission {

    @Id
    @Column(length = 80)
    private String code;

    @Column(nullable = false, length = 40)
    private String module;

    @Column(nullable = false, length = 120)
    private String label;

    private String description;
}
