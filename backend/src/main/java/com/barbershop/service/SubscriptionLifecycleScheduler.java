package com.barbershop.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@Slf4j
public class SubscriptionLifecycleScheduler {

    private final SaasSubscriptionService saasSubscriptionService;

    @Scheduled(cron = "0 0 2 * * *")
    public void processSubscriptionLifecycle() {
        int updated = saasSubscriptionService.processExpiredSubscriptions();
        if (updated > 0) {
            log.info("Updated {} organization subscription statuses (trial/grace/suspend)", updated);
        }
    }
}
