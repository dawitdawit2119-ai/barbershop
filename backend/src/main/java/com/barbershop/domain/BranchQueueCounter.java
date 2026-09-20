package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Entity
@Table(name = "branch_queue_counters")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class BranchQueueCounter {

    @Id
    @Column(name = "branch_id")
    private UUID branchId;

    @Column(name = "next_number", nullable = false)
    private Integer nextNumber;
}
