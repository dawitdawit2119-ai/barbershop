package com.barbershop.controller;

import com.barbershop.domain.PosOrder;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.payment.TenderLine;
import com.barbershop.pos.CashDrawerDtos;
import com.barbershop.pos.PosCashDrawerService;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.PosService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/pos")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PosController {

    private final PosService posService;
    private final PosCashDrawerService cashDrawerService;
    private final TenantAccessService tenantAccessService;

    @Data
    public static class CheckoutLineItem {
        private UUID inventoryItemId;
        private Integer quantity;
    }

    @Data
    public static class CheckoutRequest {
        /** Client-generated UUID; the same id replayed returns the original order (no double charge). */
        private UUID operationId;
        private UUID branchId;
        private UUID customerId;
        private UUID barberId;
        private BigDecimal subtotal;
        private BigDecimal discount;
        private String paymentMethod;
        private List<CheckoutLineItem> items;
        private List<TenderLine> tenders;
    }

    @Data
    public static class OpenDrawerRequest {
        private UUID branchId;
        private BigDecimal openingBalanceEtb;
    }

    @Data
    public static class CloseDrawerRequest {
        /** Preferred: close by drawer id. */
        private UUID drawerId;
        /** Alternate: close the open drawer for this branch (Flutter / admin clients). */
        private UUID branchId;
        /** Physical cash counted in the drawer. */
        private BigDecimal actualCountEtb;
        /** Alias accepted from older clients. */
        private BigDecimal closingBalanceEtb;
        private String notes;
    }

    @Data
    public static class CashMovementRequest {
        private BigDecimal amountEtb;
        private String reason;
    }

    @Data
    public static class RefundOrderRequest {
        /** Cash portion to pull from the open drawer; defaults to full total when method is CASH. */
        private BigDecimal cashRefundEtb;
        private String reason;
    }

    @PostMapping("/checkout")
    public ResponseEntity<PosOrder> checkout(@RequestBody CheckoutRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        tenantAccessService.requireBranchAccess(user, request.getBranchId());
        List<PosService.CheckoutLineItem> lines = null;
        if (request.getItems() != null) {
            lines = request.getItems().stream().map(i -> {
                PosService.CheckoutLineItem line = new PosService.CheckoutLineItem();
                line.setInventoryItemId(i.getInventoryItemId());
                line.setQuantity(i.getQuantity());
                return line;
            }).toList();
        }
        PosOrder order = posService.processCheckout(
                request.getBranchId(),
                request.getCustomerId(),
                request.getBarberId(),
                request.getSubtotal(),
                request.getDiscount(),
                BigDecimal.ZERO,
                request.getPaymentMethod(),
                lines,
                request.getTenders(),
                null,
                user.getUserId(),
                request.getOperationId()
        );
        return ResponseEntity.ok(order);
    }

    @PostMapping("/orders/{orderId}/refund")
    public ResponseEntity<PosOrder> refundOrder(@PathVariable UUID orderId,
                                                @RequestBody(required = false) RefundOrderRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        BigDecimal cash = request != null ? request.getCashRefundEtb() : null;
        String reason = request != null ? request.getReason() : null;
        return ResponseEntity.ok(posService.refundOrder(orderId, cash, reason, user));
    }

    @GetMapping("/drawer/current")
    public ResponseEntity<?> currentDrawer(@RequestParam UUID branchId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        return cashDrawerService.currentOpen(branchId, user)
                .<ResponseEntity<?>>map(ResponseEntity::ok)
                .orElseGet(() -> ResponseEntity.ok(Map.of("open", false)));
    }

    @GetMapping("/drawer/{drawerId}")
    public ResponseEntity<CashDrawerDtos.DrawerDetail> getDrawer(@PathVariable UUID drawerId) {
        return ResponseEntity.ok(cashDrawerService.getDrawer(drawerId, SecurityUtils.requireAuthenticated()));
    }

    @PostMapping("/drawer/open")
    public ResponseEntity<CashDrawerDtos.DrawerStatus> openDrawer(@RequestBody OpenDrawerRequest request) {
        return ResponseEntity.ok(cashDrawerService.openDrawer(
                request.getBranchId(),
                request.getOpeningBalanceEtb(),
                SecurityUtils.requireAuthenticated()));
    }

    @PostMapping("/drawer/close")
    public ResponseEntity<CashDrawerDtos.DrawerStatus> closeDrawer(@RequestBody CloseDrawerRequest request) {
        BigDecimal actual = request.getActualCountEtb() != null
                ? request.getActualCountEtb()
                : request.getClosingBalanceEtb();
        return ResponseEntity.ok(cashDrawerService.closeDrawer(
                request.getDrawerId(),
                request.getBranchId(),
                actual,
                request.getNotes(),
                SecurityUtils.requireAuthenticated()));
    }

    @PostMapping("/drawer/{drawerId}/cash-in")
    public ResponseEntity<CashDrawerDtos.DrawerStatus> cashIn(@PathVariable UUID drawerId,
                                                             @RequestBody CashMovementRequest request) {
        return ResponseEntity.ok(cashDrawerService.cashIn(
                drawerId,
                request.getAmountEtb(),
                request.getReason(),
                SecurityUtils.requireAuthenticated()));
    }

    @PostMapping("/drawer/{drawerId}/cash-out")
    public ResponseEntity<CashDrawerDtos.DrawerStatus> cashOut(@PathVariable UUID drawerId,
                                                              @RequestBody CashMovementRequest request) {
        return ResponseEntity.ok(cashDrawerService.cashOut(
                drawerId,
                request.getAmountEtb(),
                request.getReason(),
                SecurityUtils.requireAuthenticated()));
    }
}
