package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.domain.Customer;
import com.barbershop.domain.HaircutHistory;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.service.CustomerService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Component
@RequiredArgsConstructor
public class CustomerHistoryTool implements AiTool {

    private final CustomerService customerService;
    private final CustomerRepository customerRepository;

    @Override
    public String name() {
        return "customerHistory";
    }

    @Override
    public String description() {
        return "Last haircut notes for a customer (guards, neckline, beard) by phone or customer id.";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN", "BRANCH_MANAGER", "RECEPTIONIST", "BARBER", "CUSTOMER");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        UUID customerId = resolveCustomerId(context);
        if (customerId == null) {
            return AiToolResult.failure(name(), "Provide customerPhone or customerId");
        }

        // Customers may only see their own history.
        if ("CUSTOMER".equalsIgnoreCase(context.role())
                && context.getUser().getCustomerId() != null
                && !context.getUser().getCustomerId().equals(customerId)) {
            return AiToolResult.failure(name(), "You can only view your own history");
        }

        Customer customer = customerRepository.findById(customerId).orElse(null);
        if (customer == null) {
            return AiToolResult.failure(name(), "Customer not found");
        }

        List<HaircutHistory> history = customerService.getHaircutHistory(customerId);
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("customerId", customerId);
        data.put("customerName", customer.getFullName());
        data.put("visitCount", history.size());

        if (history.isEmpty()) {
            return AiToolResult.success(name(),
                    customer.getFullName() + " has no haircut history on file.", data);
        }

        HaircutHistory last = history.get(0);
        data.put("lastService", last.getServiceName());
        data.put("guardSides", last.getGuardSides());
        data.put("neckline", last.getNeckline());
        data.put("beardNotes", last.getBeardNotes());
        data.put("createdAt", last.getCreatedAt() != null ? last.getCreatedAt().toString() : null);

        String summary = String.format(
                "%s's last visit: %s. Guards: %s, Neckline: %s, Beard: %s.",
                customer.getFullName(),
                last.getServiceName() != null ? last.getServiceName() : "—",
                last.getGuardSides() != null ? last.getGuardSides() : "—",
                last.getNeckline() != null ? last.getNeckline() : "—",
                last.getBeardNotes() != null ? last.getBeardNotes() : "—");

        return AiToolResult.success(name(), summary, data);
    }

    private UUID resolveCustomerId(AiToolContext context) {
        if (context.getCustomerId() != null) {
            return context.getCustomerId();
        }
        if (context.getCustomerPhone() != null && !context.getCustomerPhone().isBlank()) {
            return customerRepository.findByPhone(context.getCustomerPhone().trim())
                    .map(Customer::getId)
                    .orElse(null);
        }
        if ("CUSTOMER".equalsIgnoreCase(context.role())) {
            return context.getUser() != null ? context.getUser().getCustomerId() : null;
        }
        return null;
    }
}
