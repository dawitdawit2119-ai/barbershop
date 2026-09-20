package com.barbershop.service;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.CommissionEntry;
import com.barbershop.domain.HaircutHistory;
import com.barbershop.domain.PosOrder;
import com.barbershop.domain.ServiceCompletion;
import com.barbershop.payment.PaymentTenderResolver;
import com.barbershop.payment.TenderLine;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.CommissionEntryRepository;
import com.barbershop.repository.ServiceCompletionRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.UUID;

/**
 * Appointment checkout as a single transactional unit.
 * Retries of {@code POST /appointments/{id}/complete} return the stored snapshot —
 * no second POS order, inventory depletion, loyalty, commission, or haircut row.
 */
@Service
@RequiredArgsConstructor
public class ServiceCompletionService {

    private final AppointmentRepository appointmentRepository;
    private final PosService posService;
    private final InventoryDepletionService inventoryDepletionService;
    private final CustomerService customerService;
    private final LoyaltyService loyaltyService;
    private final MembershipService membershipService;
    private final ServiceCompletionRepository serviceCompletionRepository;
    private final CommissionEntryRepository commissionEntryRepository;
    private final com.barbershop.marketing.MarketingAutomationService marketingAutomationService;

    @Data
    @Builder
    public static class CompleteServiceRequest {
        private String paymentMethod;
        private List<TenderLine> tenders;
        private BigDecimal discount;
        private BigDecimal tip;
        private String guardSides;
        private String neckline;
        private String beardNotes;
        private String customNotes;
        private Integer loyaltyPointsToRedeem;
    }

    @Data
    @Builder
    public static class CompleteServiceResult {
        private UUID appointmentId;
        private String status;
        private UUID posOrderId;
        private BigDecimal subtotalEtb;
        private BigDecimal discountEtb;
        private BigDecimal tipEtb;
        private BigDecimal totalEtb;
        private String paymentMethod;
        private BigDecimal barberCommissionEtb;
        private UUID haircutHistoryId;
        private Integer loyaltyPointsEarned;
        private Integer loyaltyBalance;
        private String loyaltyTier;
        private Boolean membershipCreditApplied;
        private String membershipCreditType;
        private Integer loyaltyPointsRedeemed;
        private BigDecimal loyaltyDiscountEtb;
        private String message;
        private Boolean idempotentReplay;
    }

    @Transactional
    public CompleteServiceResult completeAppointment(UUID appointmentId, CompleteServiceRequest request) {
        Appointment appointment = appointmentRepository.findByIdForUpdate(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));

        if ("COMPLETED".equals(appointment.getStatus())) {
            return serviceCompletionRepository.findById(appointmentId)
                    .map(c -> toResult(c, true))
                    .orElseThrow(() -> new IllegalStateException(
                            "Appointment is COMPLETED but completion snapshot is missing"));
        }

        if (!"IN_SERVICE".equals(appointment.getStatus())) {
            throw new IllegalStateException(
                    "Appointment must be IN_SERVICE before checkout. Current status: " + appointment.getStatus());
        }

        BigDecimal servicePrice = appointment.getQuotedPriceEtb() != null
                ? appointment.getQuotedPriceEtb()
                : appointment.getService().getPriceEtb();
        MembershipService.MembershipCreditResult membershipCredit = membershipService.tryApplyCredit(
                appointment.getCustomer().getId(),
                appointment.getService().getName(),
                servicePrice);

        BigDecimal discount = request.getDiscount() != null ? request.getDiscount() : BigDecimal.ZERO;
        if (membershipCredit.isApplied()) {
            discount = discount.add(membershipCredit.getDiscountEtb());
        }

        LoyaltyService.RedemptionResult loyaltyRedemption = LoyaltyService.RedemptionResult.builder().applied(false).build();
        if (request.getLoyaltyPointsToRedeem() != null && request.getLoyaltyPointsToRedeem() > 0) {
            loyaltyRedemption = loyaltyService.redeemPoints(
                    appointment.getCustomer().getId(),
                    appointment.getBarber().getId(),
                    request.getLoyaltyPointsToRedeem(),
                    appointmentId);
            if (loyaltyRedemption.isApplied()) {
                discount = discount.add(loyaltyRedemption.getDiscountEtb());
            }
        }
        BigDecimal tip = request.getTip() != null ? request.getTip() : BigDecimal.ZERO;
        BigDecimal subtotal = servicePrice.add(tip);

        List<TenderLine> tenders = request.getTenders();
        if (tenders != null && !tenders.isEmpty()) {
            PaymentTenderResolver.validateSum(tenders, subtotal);
        }
        String paymentMethod = PaymentTenderResolver.resolvePaymentMethod(
                request.getPaymentMethod(), tenders);

        // POS → inventory → haircut → commission → loyalty accrue → mark COMPLETED → snapshot
        // Any exception rolls the entire unit back (single outer transaction).
        PosOrder order = posService.processCheckout(
                appointment.getBranch().getId(),
                appointment.getCustomer().getId(),
                appointment.getBarber().getId(),
                subtotal,
                discount,
                tip,
                paymentMethod,
                null,
                tenders,
                appointmentId
        );

        inventoryDepletionService.processServiceConsumables(appointment.getService().getId());

        HaircutHistory history = customerService.addHaircutRecord(
                appointment.getCustomer().getId(),
                appointment.getBarber().getId(),
                appointment.getId(),
                appointment.getService().getName(),
                request.getGuardSides(),
                request.getNeckline(),
                request.getBeardNotes(),
                request.getCustomNotes() != null ? request.getCustomNotes() : appointment.getNotes(),
                null
        );

        BigDecimal barberCommission = persistCommission(appointment, order);

        LoyaltyService.LoyaltySummary loyalty = loyaltyService.accruePoints(
                appointment.getCustomer().getId(),
                appointment.getBarber().getId(),
                order.getTotalEtb(),
                appointmentId);

        appointment.setStatus("COMPLETED");
        appointmentRepository.save(appointment);

        UUID orgId = appointment.getBranch().getOrganization().getId();
        UUID customerId = appointment.getCustomer().getId();
        int visits = appointment.getCustomer().getTotalVisits() != null
                ? appointment.getCustomer().getTotalVisits() : 0;
        marketingAutomationService.fire(com.barbershop.marketing.MarketingEvent.of(
                "APPOINTMENT_COMPLETED",
                orgId,
                customerId,
                appointment.getBranch().getId(),
                appointment.getService() != null ? appointment.getService().getId() : null,
                appointment.getBarber().getId(),
                order.getTotalEtb(),
                visits
        ));
        marketingAutomationService.fire(com.barbershop.marketing.MarketingEvent.of(
                "LOYALTY_MILESTONE",
                orgId,
                customerId,
                appointment.getBranch().getId(),
                appointment.getService() != null ? appointment.getService().getId() : null,
                appointment.getBarber().getId(),
                order.getTotalEtb(),
                visits
        ));

        ServiceCompletion completion = ServiceCompletion.builder()
                .appointmentId(appointmentId)
                .posOrderId(order.getId())
                .haircutHistoryId(history.getId())
                .commissionEtb(barberCommission)
                .subtotalEtb(subtotal)
                .discountEtb(discount)
                .tipEtb(tip)
                .totalEtb(order.getTotalEtb())
                .paymentMethod(paymentMethod)
                .loyaltyPointsEarned(loyalty.getPointsEarned())
                .loyaltyPointsRedeemed(loyaltyRedemption.isApplied() ? loyaltyRedemption.getPointsRedeemed() : 0)
                .loyaltyDiscountEtb(loyaltyRedemption.getDiscountEtb() != null
                        ? loyaltyRedemption.getDiscountEtb() : BigDecimal.ZERO)
                .loyaltyBalance(loyalty.getPointsBalance())
                .loyaltyTier(loyalty.getVipTier())
                .membershipCreditApplied(membershipCredit.isApplied())
                .membershipCreditType(membershipCredit.getCreditType())
                .build();

        try {
            serviceCompletionRepository.saveAndFlush(completion);
        } catch (DataIntegrityViolationException ex) {
            // Concurrent winner already wrote the snapshot — return theirs.
            return serviceCompletionRepository.findById(appointmentId)
                    .map(c -> toResult(c, true))
                    .orElseThrow(() -> ex);
        }

        return toResult(completion, false);
    }

    private BigDecimal persistCommission(Appointment appointment, PosOrder order) {
        return commissionEntryRepository.findByAppointmentId(appointment.getId())
                .map(CommissionEntry::getCommissionEtb)
                .orElseGet(() -> {
                    Barber barber = appointment.getBarber();
                    BigDecimal rate = BigDecimal.ZERO;
                    if (("COMMISSION".equals(barber.getCompensationType())
                            || "HYBRID".equals(barber.getCompensationType()))
                            && barber.getCommissionRate() != null) {
                        rate = barber.getCommissionRate()
                                .divide(BigDecimal.valueOf(100), 4, RoundingMode.HALF_UP);
                    }
                    BigDecimal commission = order.getTotalEtb()
                            .multiply(rate)
                            .setScale(2, RoundingMode.HALF_UP);
                    try {
                        commissionEntryRepository.saveAndFlush(CommissionEntry.builder()
                                .appointmentId(appointment.getId())
                                .posOrderId(order.getId())
                                .barberId(barber.getId())
                                .orderTotalEtb(order.getTotalEtb())
                                .commissionRate(rate)
                                .commissionEtb(commission)
                                .build());
                    } catch (DataIntegrityViolationException ex) {
                        return commissionEntryRepository.findByAppointmentId(appointment.getId())
                                .map(CommissionEntry::getCommissionEtb)
                                .orElse(commission);
                    }
                    return commission;
                });
    }

    private CompleteServiceResult toResult(ServiceCompletion completion, boolean replay) {
        return CompleteServiceResult.builder()
                .appointmentId(completion.getAppointmentId())
                .status("COMPLETED")
                .posOrderId(completion.getPosOrderId())
                .subtotalEtb(completion.getSubtotalEtb())
                .discountEtb(completion.getDiscountEtb())
                .tipEtb(completion.getTipEtb())
                .totalEtb(completion.getTotalEtb())
                .paymentMethod(completion.getPaymentMethod())
                .barberCommissionEtb(completion.getCommissionEtb())
                .haircutHistoryId(completion.getHaircutHistoryId())
                .loyaltyPointsEarned(completion.getLoyaltyPointsEarned())
                .loyaltyBalance(completion.getLoyaltyBalance())
                .loyaltyTier(completion.getLoyaltyTier())
                .membershipCreditApplied(completion.getMembershipCreditApplied())
                .membershipCreditType(completion.getMembershipCreditType())
                .loyaltyPointsRedeemed(completion.getLoyaltyPointsRedeemed())
                .loyaltyDiscountEtb(completion.getLoyaltyDiscountEtb())
                .idempotentReplay(replay)
                .message(replay
                        ? "Completion already recorded (idempotent replay)"
                        : (Boolean.TRUE.equals(completion.getMembershipCreditApplied())
                        ? "Service completed with membership credit applied"
                        : "Service completed, payment recorded, inventory updated"))
                .build();
    }
}
