package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.service.InventoryQueryService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class InventoryTool implements AiTool {

    private final InventoryQueryService inventoryQueryService;
    private final TenantAccessService tenantAccessService;

    @Override
    public String name() {
        return "inventory";
    }

    @Override
    public String description() {
        return "Branch inventory levels and low-stock items.";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN", "BRANCH_MANAGER", "INVENTORY_MANAGER", "RECEPTIONIST");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        if (context.getBranchId() == null) {
            return AiToolResult.failure(name(), "branchId is required");
        }
        tenantAccessService.requireBranchAccess(context.getUser(), context.getBranchId());

        List<InventoryQueryService.InventoryItemSummary> items =
                inventoryQueryService.getBranchInventory(context.getBranchId());
        List<InventoryQueryService.InventoryItemSummary> low = items.stream()
                .filter(InventoryQueryService.InventoryItemSummary::isLowStock)
                .toList();

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("itemCount", items.size());
        data.put("lowStockCount", low.size());
        data.put("lowStock", low.stream()
                .limit(10)
                .map(i -> Map.of(
                        "name", i.getName(),
                        "quantity", i.getQuantity(),
                        "minThreshold", i.getMinThreshold(),
                        "unit", i.getUnit() != null ? i.getUnit() : ""))
                .toList());

        String summary;
        if (low.isEmpty()) {
            summary = String.format("Inventory OK — %d items, none below threshold.", items.size());
        } else {
            String names = low.stream()
                    .limit(5)
                    .map(i -> i.getName() + " (" + i.getQuantity() + ")")
                    .reduce((a, b) -> a + ", " + b)
                    .orElse("");
            summary = String.format("%d of %d items low stock: %s.", low.size(), items.size(), names);
        }

        return AiToolResult.success(name(), summary, data);
    }
}
