package com.barbershop.service;

import com.barbershop.domain.InventoryItem;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.InventoryItemRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class InventoryQueryService {

    private final InventoryItemRepository inventoryItemRepository;
    private final TenantAccessService tenantAccessService;

    @Data
    @Builder
    public static class InventoryItemSummary {
        private UUID id;
        private String name;
        private String category;
        private int quantity;
        private String unit;
        private int minThreshold;
        private BigDecimal priceEtb;
        private boolean lowStock;
    }

    @Transactional(readOnly = true)
    public List<InventoryItemSummary> getBranchInventory(UUID branchId) {
        tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        return inventoryItemRepository.findByBranchId(branchId).stream()
                .map(this::toSummary)
                .toList();
    }

    private InventoryItemSummary toSummary(InventoryItem item) {
        return InventoryItemSummary.builder()
                .id(item.getId())
                .name(item.getName())
                .category(item.getCategory())
                .quantity(item.getQuantity())
                .unit(item.getUnit())
                .minThreshold(item.getMinThreshold())
                .priceEtb(item.getPriceEtb())
                .lowStock(item.getQuantity() <= item.getMinThreshold())
                .build();
    }
}
