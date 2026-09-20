package com.barbershop.inventory;

import com.barbershop.domain.Branch;
import com.barbershop.domain.InventoryItem;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.InventoryItemRepository;
import com.barbershop.security.AuthenticatedUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.MockedStatic;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ProcurementServiceTest {

    @Mock private PurchaseOrderRepository purchaseOrderRepository;
    @Mock private PurchaseOrderLineRepository lineRepository;
    @Mock private InventoryItemRepository inventoryItemRepository;
    @Mock private BranchRepository branchRepository;
    @Mock private SupplierRepository supplierRepository;
    @Mock private TenantAccessService tenantAccessService;

    @InjectMocks
    private ProcurementService procurementService;

    @Test
    void receivePurchaseOrder_incrementsInventory() {
        UUID branchId = UUID.randomUUID();
        UUID poId = UUID.randomUUID();
        Branch branch = Branch.builder().id(branchId).build();
        InventoryItem item = InventoryItem.builder().id(UUID.randomUUID()).branch(branch).quantity(10).build();
        PurchaseOrderLine line = PurchaseOrderLine.builder()
                .inventoryItem(item)
                .quantityOrdered(5)
                .build();
        PurchaseOrder po = PurchaseOrder.builder()
                .id(poId)
                .branch(branch)
                .inventoryItem(item)
                .quantityOrdered(5)
                .status("ORDERED")
                .lines(new java.util.ArrayList<>(java.util.List.of(line)))
                .build();
        line.setPurchaseOrder(po);

        AuthenticatedUser user = new AuthenticatedUser(
                UUID.randomUUID(), "owner@test.com", "OWNER", UUID.randomUUID(), branchId, null, true);

        try (MockedStatic<SecurityUtils> security = mockStatic(SecurityUtils.class)) {
            security.when(SecurityUtils::requireAuthenticated).thenReturn(user);
            when(purchaseOrderRepository.findById(poId)).thenReturn(Optional.of(po));
            when(tenantAccessService.requireBranchAccess(user, branchId)).thenReturn(branch);
            when(purchaseOrderRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
            when(inventoryItemRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

            PurchaseOrder received = procurementService.receivePurchaseOrder(poId);

            assertEquals("RECEIVED", received.getStatus());
            assertEquals(15, item.getQuantity());
        }
    }
}
