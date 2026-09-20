package com.barbershop.queue;

import com.barbershop.domain.WalkinQueue;
import lombok.Builder;
import lombok.Data;

import java.util.List;
import java.util.UUID;

@Data
@Builder
public class QueueSnapshotDto {
    private UUID branchId;
    private long sequence;
    private String updatedAt;
    private int count;
    private List<QueueUpdateItem> items;

    @Data
    @Builder
    public static class QueueUpdateItem {
        private UUID id;
        private String customerName;
        private String customerPhone;
        private Integer queueNumber;
        private Integer priority;
        private String status;
        private Integer estimatedWaitMinutes;
        private Long version;
        private UUID barberId;
        private String barberName;

        public static QueueUpdateItem from(WalkinQueue queue) {
            return QueueUpdateItem.builder()
                    .id(queue.getId())
                    .customerName(queue.getCustomerName())
                    .customerPhone(queue.getCustomerPhone())
                    .queueNumber(queue.getQueueNumber())
                    .priority(queue.getPriority() != null ? queue.getPriority() : 0)
                    .status(queue.getStatus())
                    .estimatedWaitMinutes(queue.getEstimatedWaitMinutes())
                    .version(queue.getVersion())
                    .barberId(queue.getBarber() != null ? queue.getBarber().getId() : null)
                    .barberName(queue.getBarber() != null ? queue.getBarber().getFullName() : null)
                    .build();
        }
    }
}
