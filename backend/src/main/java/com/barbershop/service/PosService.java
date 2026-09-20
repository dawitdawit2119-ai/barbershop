package com.barbershop.service;

import com.barbershop.domain.*;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.payment.PaymentTenderResolver;
import com.barbershop.payment.TenderLine;
import com.barbershop.pos.PosCashDrawerService;
import com.barbershop.repository.*;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.settings.SettingsService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PosService {

    private final PosOrderRepository posOrderRepository;
    private final BranchRepository branchRepository;
    private final CustomerRepository customerRepository;
    private final BarberRepository barberRepository;
    private final InventoryItemRepository inventoryItemRepository;
    private final PosCashDrawerService cashDrawerService;
    private final SettingsService settingsService;
    private final SaasSubscriptionService saasSubscriptionService;
    private final TenantAccessService tenantAccessService;

    @Data
    public static class CheckoutLineItem {
        private UUID inventoryItemId;
        private Integer quantity;
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, BigDecimal tip,
                                    String paymentMethod,
                                    List<CheckoutLineItem> items) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, tip,
                paymentMethod, items, null);
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, BigDecimal tip,
                                    String paymentMethod,
                                    List<CheckoutLineItem> items,
                                    List<TenderLine> tenders) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, tip,
                paymentMethod, items, tenders, null);
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, BigDecimal tip,
                                    String paymentMethod,
                                    List<CheckoutLineItem> items,
                                    List<TenderLine> tenders,
                                    UUID appointmentId) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, tip,
                paymentMethod, items, tenders, appointmentId, null);
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, BigDecimal tip,
                                    String paymentMethod,
                                    List<CheckoutLineItem> items,
                                    List<TenderLine> tenders,
                                    UUID appointmentId,
                                    UUID actorUserId) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, tip,
                paymentMethod, items, tenders, appointmentId, actorUserId, null);
    }

    /**
     * Full checkout. {@code clientOperationId} is an optional client-generated idempotency key:
     * a retried request with the same key returns the original order instead of charging twice.
     */
    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, BigDecimal tip,
                                    String paymentMethod,
                                    List<CheckoutLineItem> items,
                                    List<TenderLine> tenders,
                                    UUID appointmentId,
                                    UUID actorUserId,
                                    UUID clientOperationId) {
        if (appointmentId != null) {
            var existing = posOrderRepository.findByAppointmentId(appointmentId);
            if (existing.isPresent()) {
                return existing.get();
            }
        }
        if (clientOperationId != null) {
            var replay = posOrderRepository.findByClientOperationId(clientOperationId);
            if (replay.isPresent()) {
                return replay.get();
            }
        }

        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));

        if (branch.getOrganization() != null) {
            saasSubscriptionService.assertFeature(branch.getOrganization().getId(), "pos");
        }

        Customer customer = (customerId != null) ? customerRepository.findById(customerId).orElse(null) : null;
        Barber barber = (barberId != null) ? barberRepository.findById(barberId).orElse(null) : null;
        Appointment appointment = null;
        if (appointmentId != null) {
            appointment = Appointment.builder().id(appointmentId).build();
        }

        BigDecimal productsTotal = BigDecimal.ZERO;
        if (items != null) {
            for (CheckoutLineItem line : items) {
                if (line.getInventoryItemId() == null) continue;
                int qty = line.getQuantity() != null && line.getQuantity() > 0 ? line.getQuantity() : 1;
                InventoryItem item = inventoryItemRepository.findByIdForUpdate(line.getInventoryItemId())
                        .orElseThrow(() -> new IllegalArgumentException("Inventory item not found"));
                if (!item.getBranch().getId().equals(branchId)) {
                    throw new IllegalArgumentException("Inventory item is not at this branch");
                }
                if (!"PRODUCT".equalsIgnoreCase(item.getCategory())) {
                    throw new IllegalArgumentException("Only PRODUCT inventory items can be sold at POS");
                }
                if (item.getQuantity() == null || item.getQuantity() < qty) {
                    throw new IllegalStateException("Insufficient stock for " + item.getName());
                }
                BigDecimal unit = item.getPriceEtb() != null ? item.getPriceEtb() : BigDecimal.ZERO;
                productsTotal = productsTotal.add(unit.multiply(BigDecimal.valueOf(qty)));
                item.setQuantity(item.getQuantity() - qty);
                inventoryItemRepository.save(item);
            }
        }

        BigDecimal safeSubtotal = subtotal != null ? subtotal : BigDecimal.ZERO;
        if (tenders != null && !tenders.isEmpty()) {
            PaymentTenderResolver.validateSum(tenders, safeSubtotal.add(productsTotal));
            paymentMethod = PaymentTenderResolver.resolvePaymentMethod(paymentMethod, tenders);
        } else if (paymentMethod == null || paymentMethod.isBlank()) {
            paymentMethod = "CASH";
        }

        BigDecimal safeDiscount = discount != null ? discount : BigDecimal.ZERO;
        BigDecimal safeTip = tip != null ? tip : BigDecimal.ZERO;
        BigDecimal baseSubtotal = safeSubtotal.add(productsTotal);
        BigDecimal serviceSubtotal = baseSubtotal.subtract(safeTip);
        if (serviceSubtotal.compareTo(BigDecimal.ZERO) < 0) {
            serviceSubtotal = productsTotal;
        }
        BigDecimal taxableBase = serviceSubtotal.subtract(safeDiscount).max(BigDecimal.ZERO);

        BigDecimal taxRate = branch.getOrganization() != null
                ? settingsService.getTaxRatePercent(branch.getOrganization().getId())
                : BigDecimal.ZERO;
        BigDecimal tax = taxableBase.multiply(taxRate)
                .divide(BigDecimal.valueOf(100), 2, java.math.RoundingMode.HALF_UP);
        BigDecimal total = taxableBase.add(tax).add(safeTip);

        PosOrder order = PosOrder.builder()
                .branch(branch)
                .customer(customer)
                .barber(barber)
                .appointment(appointment)
                .clientOperationId(clientOperationId)
                .subtotalEtb(serviceSubtotal)
                .tipEtb(safeTip)
                .discountEtb(safeDiscount)
                .taxEtb(tax)
                .totalEtb(total)
                .paymentMethod(paymentMethod)
                .status("PAID")
                .build();

        if (customer != null) {
            int visits = customer.getTotalVisits() != null ? customer.getTotalVisits() : 0;
            BigDecimal previousAverage = customer.getAverageSpendEtb() != null
                    ? customer.getAverageSpendEtb() : BigDecimal.ZERO;
            int newVisits = visits + 1;
            BigDecimal newAverage = previousAverage.multiply(BigDecimal.valueOf(visits))
                    .add(total)
                    .divide(BigDecimal.valueOf(newVisits), 2, java.math.RoundingMode.HALF_UP);

            customer.setTotalVisits(newVisits);
            customer.setAverageSpendEtb(newAverage);
            customer.setLastVisitAt(java.time.ZonedDateTime.now());
            customerRepository.save(customer);
        }

        try {
            PosOrder saved = posOrderRepository.saveAndFlush(order);
            BigDecimal cashAmount = PaymentTenderResolver.cashPortion(tenders, paymentMethod, total);
            if (cashAmount.compareTo(BigDecimal.ZERO) > 0) {
                cashDrawerService.recordCashSale(branchId, cashAmount, saved.getId(), actorUserId);
            }
            return saved;
        } catch (org.springframework.dao.DataIntegrityViolationException ex) {
            if (appointmentId != null) {
                return posOrderRepository.findByAppointmentId(appointmentId)
                        .orElseThrow(() -> ex);
            }
            throw ex;
        }
    }

    /**
     * Refund a paid POS order and pull any cash portion from the open drawer.
     */
    @Transactional
    public PosOrder refundOrder(UUID orderId, BigDecimal cashRefundEtb, String reason,
                                AuthenticatedUser authUser) {
        PosOrder order = posOrderRepository.findById(orderId)
                .orElseThrow(() -> new IllegalArgumentException("POS order not found"));
        tenantAccessService.requireBranchAccess(authUser, order.getBranch().getId());

        if (!"PAID".equalsIgnoreCase(order.getStatus())) {
            throw new IllegalStateException("Only paid POS orders can be refunded");
        }

        BigDecimal cash = cashRefundEtb;
        if (cash == null) {
            if ("CASH".equalsIgnoreCase(order.getPaymentMethod())) {
                cash = order.getTotalEtb() != null ? order.getTotalEtb() : BigDecimal.ZERO;
            } else {
                cash = BigDecimal.ZERO;
            }
        }
        if (cash.compareTo(BigDecimal.ZERO) < 0) {
            throw new IllegalArgumentException("Cash refund amount cannot be negative");
        }

        order.setStatus("REFUNDED");
        PosOrder saved = posOrderRepository.save(order);

        if (cash.compareTo(BigDecimal.ZERO) > 0) {
            cashDrawerService.recordCashRefund(
                    order.getBranch().getId(),
                    cash,
                    saved.getId(),
                    authUser.getUserId(),
                    reason != null && !reason.isBlank() ? reason : "POS cash refund");
        }
        return saved;
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, String paymentMethod) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, BigDecimal.ZERO, paymentMethod, null, null);
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, String paymentMethod,
                                    List<CheckoutLineItem> items) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, BigDecimal.ZERO, paymentMethod, items, null);
    }

    @Transactional
    public PosOrder processCheckout(UUID branchId, UUID customerId, UUID barberId,
                                    BigDecimal subtotal, BigDecimal discount, BigDecimal tip,
                                    String paymentMethod) {
        return processCheckout(branchId, customerId, barberId, subtotal, discount, tip, paymentMethod, null, null);
    }
}
