package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.domain.Appointment;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class AppointmentsTool implements AiTool {

    private final AppointmentRepository appointmentRepository;
    private final TenantAccessService tenantAccessService;

    @Override
    public String name() {
        return "appointments";
    }

    @Override
    public String description() {
        return "Today's appointments at the branch by status (booked, in service, completed, etc.).";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN", "BRANCH_MANAGER", "RECEPTIONIST", "BARBER", "CASHIER");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        if (context.getBranchId() == null) {
            return AiToolResult.failure(name(), "branchId is required");
        }
        tenantAccessService.requireBranchAccess(context.getUser(), context.getBranchId());

        ZonedDateTime start = LocalDate.now().atStartOfDay(ZoneId.systemDefault());
        ZonedDateTime end = start.plusDays(1);
        List<Appointment> today = appointmentRepository
                .findByBranchIdAndStartTimeBetween(context.getBranchId(), start, end);

        long booked = today.stream().filter(a -> "BOOKED".equals(a.getStatus())
                || "PENDING_PAYMENT".equals(a.getStatus())).count();
        long arrived = today.stream().filter(a -> "ARRIVED".equals(a.getStatus())).count();
        long inService = today.stream().filter(a -> "IN_SERVICE".equals(a.getStatus())).count();
        long completed = today.stream().filter(a -> "COMPLETED".equals(a.getStatus())).count();
        long cancelled = today.stream().filter(a -> "CANCELLED".equals(a.getStatus())
                || "NO_SHOW".equals(a.getStatus())).count();

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("total", today.size());
        data.put("booked", booked);
        data.put("arrived", arrived);
        data.put("inService", inService);
        data.put("completed", completed);
        data.put("cancelledOrNoShow", cancelled);

        String summary = String.format(
                "Today: %d appointments — %d booked, %d arrived, %d in service, %d completed, %d cancelled/no-show.",
                today.size(), booked, arrived, inService, completed, cancelled);

        return AiToolResult.success(name(), summary, data);
    }
}
