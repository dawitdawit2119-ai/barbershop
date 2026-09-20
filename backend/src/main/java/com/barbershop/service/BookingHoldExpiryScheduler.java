package com.barbershop.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@Slf4j
public class BookingHoldExpiryScheduler {

    private final BookingService bookingService;

    @Scheduled(fixedRate = 60_000)
    public void expireUnpaidHolds() {
        int count = bookingService.expireUnpaidDepositHolds();
        if (count > 0) {
            log.info("Expired {} unpaid deposit holds and released slots", count);
        }
    }

    @Scheduled(fixedRate = 120_000)
    public void autoMarkNoShows() {
        int count = bookingService.markAutoNoShows();
        if (count > 0) {
            log.info("Auto-marked {} appointments as NO_SHOW", count);
        }
    }
}
