package com.barbershop.inventory;

import com.barbershop.domain.Branch;
import com.barbershop.domain.InventoryItem;
import com.barbershop.domain.Organization;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.InventoryItemRepository;
import com.barbershop.service.SaasSubscriptionService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class ProcurementService {

    private final PurchaseOrderRepository purchaseOrderRepository;
    private final PurchaseOrderLineRepository lineRepository;
    private final InventoryItemRepository inventoryItemRepository;
    private final BranchRepository branchRepository;
    private final SupplierRepository supplierRepository;
    private final TenantAccessService tenantAccessService;
    private final SaasSubscriptionService saasSubscriptionService;

    @Data
    @Builder
    public static class LineRequest {
        private UUID inventoryItemId;
        private int quantity;
        private BigDecimal unitCostEtb;
    }

    @Transactional(readOnly = true)
    public List<Supplier> listSuppliers() {
        UUID orgId = tenantAccessService.requireOrganizationId(SecurityUtils.requireAuthenticated());
        return supplierRepository.findByOrganizationIdOrderByNameAsc(orgId);
    }

    @Transactional
    public Supplier createSupplier(String name, String contactName, String phone, String email) {
        UUID orgId = tenantAccessService.requireOrganizationId(SecurityUtils.requireAuthenticated());
        saasSubscriptionService.assertFeature(orgId, "inventory");
        Organization org = new Organization();
        org.setId(orgId);
        return supplierRepository.save(Supplier.builder()
                .organization(org)
                .name(name)
                .contactName(contactName)
                .phone(phone)
                .email(email)
                .build());
    }

    @Transactional(readOnly = true)
    public List<PurchaseOrder> listOrders() {
        UUID orgId = tenantAccessService.requireOrganizationId(SecurityUtils.requireAuthenticated());
        return purchaseOrderRepository.findByBranchOrganizationIdOrderByCreatedAtDesc(orgId);
    }

    @Transactional
    public PurchaseOrder createPurchaseOrder(UUID branchId, UUID supplierId, UUID inventoryItemId,
                                              int quantity, BigDecimal unitCost) {
        return createPurchaseOrder(branchId, supplierId, List.of(LineRequest.builder()
                .inventoryItemId(inventoryItemId)
                .quantity(quantity)
                .unitCostEtb(unitCost)
                .build()));
    }

    @Transactional
    public PurchaseOrder createPurchaseOrder(UUID branchId, UUID supplierId, List<LineRequest> lines) {
        if (lines == null || lines.isEmpty()) {
            throw new IllegalArgumentException("At least one line item is required");
        }

        Branch branch = tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        saasSubscriptionService.assertFeature(branch.getOrganization().getId(), "inventory");
        Supplier supplier = supplierRepository.findById(supplierId)
                .orElseThrow(() -> new IllegalArgumentException("Supplier not found"));
        if (supplier.getOrganization() == null
                || !supplier.getOrganization().getId().equals(branch.getOrganization().getId())) {
            throw new IllegalArgumentException("Supplier does not belong to your organization");
        }

        BigDecimal total = BigDecimal.ZERO;
        List<PurchaseOrderLine> orderLines = new ArrayList<>();

        for (LineRequest line : lines) {
            InventoryItem item = inventoryItemRepository.findById(line.getInventoryItemId())
                    .orElseThrow(() -> new IllegalArgumentException("Inventory item not found"));
            if (!item.getBranch().getId().equals(branchId)) {
                throw new IllegalArgumentException("Inventory item does not belong to this branch");
            }
            BigDecimal lineTotal = line.getUnitCostEtb().multiply(BigDecimal.valueOf(line.getQuantity()));
            total = total.add(lineTotal);
            orderLines.add(PurchaseOrderLine.builder()
                    .inventoryItem(item)
                    .quantityOrdered(line.getQuantity())
                    .unitCostEtb(line.getUnitCostEtb())
                    .lineTotalEtb(lineTotal)
                    .build());
        }

        PurchaseOrder po = PurchaseOrder.builder()
                .branch(branch)
                .supplier(supplier)
                .totalCostEtb(total)
                .status("ORDERED")
                .lines(new ArrayList<>())
                .build();

        PurchaseOrder saved = purchaseOrderRepository.save(po);
        for (PurchaseOrderLine orderLine : orderLines) {
            orderLine.setPurchaseOrder(saved);
            saved.getLines().add(orderLine);
        }
        lineRepository.saveAll(orderLines);

        if (!orderLines.isEmpty()) {
            PurchaseOrderLine first = orderLines.get(0);
            saved.setInventoryItem(first.getInventoryItem());
            saved.setQuantityOrdered(first.getQuantityOrdered());
            saved.setUnitCostEtb(first.getUnitCostEtb());
        }

        log.info("Created PO {} with {} line(s), total ETB {}", saved.getId(), orderLines.size(), total);
        return purchaseOrderRepository.save(saved);
    }

    @Transactional
    public PurchaseOrder receivePurchaseOrder(UUID purchaseOrderId) {
        PurchaseOrder po = purchaseOrderRepository.findById(purchaseOrderId)
                .orElseThrow(() -> new IllegalArgumentException("Purchase Order not found"));
        tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), po.getBranch().getId());

        if ("RECEIVED".equals(po.getStatus())) {
            return po;
        }

        po.setStatus("RECEIVED");
        po.setReceivedAt(ZonedDateTime.now());

        List<PurchaseOrderLine> lines = po.getLines().isEmpty()
                ? lineRepository.findByPurchaseOrderId(po.getId())
                : po.getLines();

        if (lines.isEmpty() && po.getInventoryItem() != null && po.getQuantityOrdered() != null) {
            InventoryItem item = po.getInventoryItem();
            item.setQuantity(item.getQuantity() + po.getQuantityOrdered());
            inventoryItemRepository.save(item);
        } else {
            for (PurchaseOrderLine line : lines) {
                InventoryItem item = line.getInventoryItem();
                item.setQuantity(item.getQuantity() + line.getQuantityOrdered());
                inventoryItemRepository.save(item);
            }
        }

        return purchaseOrderRepository.save(po);
    }
}
