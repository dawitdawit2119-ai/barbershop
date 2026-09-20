package com.barbershop.analytics;

import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class DemandForecastService {

    private final AppointmentRepository appointmentRepository;
    private final TenantAccessService tenantAccessService;

    private static final String[] DOW_LABELS = {
            "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    };

    @Data
    @Builder
    public static class HeatCell {
        private int dayOfWeek;
        private String dayLabel;
        private int hour;
        private long bookings;
        private double intensity;
    }

    @Data
    @Builder
    public static class PeakWindow {
        private int dayOfWeek;
        private String dayLabel;
        private int hour;
        private long bookings;
        private String recommendation;
    }

    @Data
    @Builder
    public static class DemandForecast {
        private UUID organizationId;
        private ZonedDateTime from;
        private ZonedDateTime to;
        private long totalBookings;
        private List<HeatCell> heatmap;
        private List<PeakWindow> peakWindows;
        private List<PeakWindow> quietWindows;
    }

    @Transactional(readOnly = true)
    public DemandForecast forecast(AuthenticatedUser user, int lookbackDays) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        int days = Math.min(Math.max(lookbackDays, 7), 90);
        ZonedDateTime end = ZonedDateTime.now();
        ZonedDateTime start = end.minusDays(days);

        List<Object[]> rows = appointmentRepository.countBookingsByDowAndHour(orgId, start, end);
        Map<String, Long> counts = new HashMap<>();
        long max = 0;
        long total = 0;
        for (Object[] row : rows) {
            int dow = ((Number) row[0]).intValue();
            int hour = ((Number) row[1]).intValue();
            long bookings = ((Number) row[2]).longValue();
            counts.put(dow + "-" + hour, bookings);
            max = Math.max(max, bookings);
            total += bookings;
        }

        List<HeatCell> heatmap = new ArrayList<>();
        for (int dow = 0; dow <= 6; dow++) {
            for (int hour = 8; hour <= 20; hour++) {
                long bookings = counts.getOrDefault(dow + "-" + hour, 0L);
                heatmap.add(HeatCell.builder()
                        .dayOfWeek(dow)
                        .dayLabel(DOW_LABELS[dow])
                        .hour(hour)
                        .bookings(bookings)
                        .intensity(max == 0 ? 0 : (double) bookings / max)
                        .build());
            }
        }

        List<PeakWindow> ranked = heatmap.stream()
                .filter(c -> c.getBookings() > 0)
                .sorted(Comparator.comparingLong(HeatCell::getBookings).reversed())
                .map(c -> PeakWindow.builder()
                        .dayOfWeek(c.getDayOfWeek())
                        .dayLabel(c.getDayLabel())
                        .hour(c.getHour())
                        .bookings(c.getBookings())
                        .recommendation(c.getIntensity() >= 0.7
                                ? "Staff fully — high historical demand"
                                : "Moderate demand")
                        .build())
                .toList();

        List<PeakWindow> peaks = ranked.stream().limit(5).toList();
        List<PeakWindow> quiet = heatmap.stream()
                .sorted(Comparator.comparingLong(HeatCell::getBookings)
                        .thenComparingInt(HeatCell::getHour))
                .limit(5)
                .map(c -> PeakWindow.builder()
                        .dayOfWeek(c.getDayOfWeek())
                        .dayLabel(c.getDayLabel())
                        .hour(c.getHour())
                        .bookings(c.getBookings())
                        .recommendation("Good window for promos or maintenance")
                        .build())
                .toList();

        return DemandForecast.builder()
                .organizationId(orgId)
                .from(start)
                .to(end)
                .totalBookings(total)
                .heatmap(heatmap)
                .peakWindows(peaks)
                .quietWindows(quiet)
                .build();
    }

    @Transactional(readOnly = true)
    public Map<Integer, Long> branchHourlyFill(AuthenticatedUser user, UUID branchId, int lookbackDays) {
        tenantAccessService.requireBranchAccess(user, branchId);
        int days = Math.min(Math.max(lookbackDays, 7), 90);
        ZonedDateTime end = ZonedDateTime.now();
        ZonedDateTime start = end.minusDays(days);
        Map<Integer, Long> fill = new HashMap<>();
        for (Object[] row : appointmentRepository.countBookingsByHourForBranch(branchId, start, end)) {
            fill.put(((Number) row[0]).intValue(), ((Number) row[1]).longValue());
        }
        return fill;
    }
}
