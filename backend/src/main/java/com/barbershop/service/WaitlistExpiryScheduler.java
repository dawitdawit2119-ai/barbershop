package com.barbershop.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@Slf4j
public class WaitlistExpiryScheduler {

    private final DigitalWaitlistService digitalWaitlistService;

    @Scheduled(fixedRate = 300_000)
    public void expireOffers() {
        int count = digitalWaitlistService.expireStaleOffers();
        if (count > 0) {
            log.info("Expired {} stale waitlist offers", count);
        }
    }
}
