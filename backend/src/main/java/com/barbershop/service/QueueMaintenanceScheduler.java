package com.barbershop.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@Slf4j
public class QueueMaintenanceScheduler {

    private final QueueService queueService;

    /** Auto-skip customers who miss their notification window. */
    @Scheduled(fixedRate = 30_000)
    public void expireMissedNotifications() {
        int count = queueService.expireMissedNotifications();
        if (count > 0) {
            log.info("Auto-skipped {} walk-ins that missed notification", count);
        }
    }

    /** Rebuild Redis snapshots from Postgres periodically (and after Redis restart gaps). */
    @Scheduled(fixedRate = 120_000)
    public void rebuildCaches() {
        int branches = queueService.rebuildAllActiveCaches();
        if (branches > 0) {
            log.debug("Rebuilt queue cache for {} active branches", branches);
        }
    }
}
