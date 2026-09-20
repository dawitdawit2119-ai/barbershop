package com.barbershop.inventory;

import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/inventory/procurement")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ProcurementController {

    private final ProcurementService procurementService;

    @Data
    public static class CreatePORequest {
        private UUID branchId;
        private UUID supplierId;
        private UUID inventoryItemId;
        private int quantity;
        private BigDecimal unitCostEtb;
        private List<LineItemRequest> lines;
    }

    @Data
    public static class LineItemRequest {
        private UUID inventoryItemId;
        private int quantity;
        private BigDecimal unitCostEtb;
    }

    @Data
    public static class CreateSupplierRequest {
        private String name;
        private String contactName;
        private String phone;
        private String email;
    }

    @GetMapping("/suppliers")
    public ResponseEntity<List<Supplier>> listSuppliers() {
        return ResponseEntity.ok(procurementService.listSuppliers());
    }

    @PostMapping("/suppliers")
    public ResponseEntity<Supplier> createSupplier(@RequestBody CreateSupplierRequest request) {
        return ResponseEntity.ok(procurementService.createSupplier(
                request.getName(), request.getContactName(), request.getPhone(), request.getEmail()));
    }

    @GetMapping("/orders")
    public ResponseEntity<List<PurchaseOrder>> listOrders() {
        return ResponseEntity.ok(procurementService.listOrders());
    }

    @PostMapping("/orders")
    public ResponseEntity<PurchaseOrder> createPurchaseOrder(@RequestBody CreatePORequest request) {
        PurchaseOrder po;
        if (request.getLines() != null && !request.getLines().isEmpty()) {
            po = procurementService.createPurchaseOrder(
                    request.getBranchId(),
                    request.getSupplierId(),
                    request.getLines().stream()
                            .map(line -> ProcurementService.LineRequest.builder()
                                    .inventoryItemId(line.getInventoryItemId())
                                    .quantity(line.getQuantity())
                                    .unitCostEtb(line.getUnitCostEtb())
                                    .build())
                            .toList());
        } else {
            po = procurementService.createPurchaseOrder(
                    request.getBranchId(),
                    request.getSupplierId(),
                    request.getInventoryItemId(),
                    request.getQuantity(),
                    request.getUnitCostEtb());
        }
        return ResponseEntity.ok(po);
    }

    @PostMapping("/orders/{purchaseOrderId}/receive")
    public ResponseEntity<PurchaseOrder> receivePurchaseOrder(@PathVariable UUID purchaseOrderId) {
        return ResponseEntity.ok(procurementService.receivePurchaseOrder(purchaseOrderId));
    }
}
