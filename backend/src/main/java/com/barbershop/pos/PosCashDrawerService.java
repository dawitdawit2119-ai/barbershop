package com.barbershop.pos;

import com.barbershop.domain.Branch;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PosCashDrawerService {

    private final PosCashDrawerRepository cashDrawerRepository;
    private final PosCashDrawerMovementRepository movementRepository;
    private final UserRepository userRepository;
    private final TenantAccessService tenantAccessService;

    @Transactional(readOnly = true)
    public Optional<CashDrawerDtos.DrawerStatus> currentOpen(UUID branchId, AuthenticatedUser authUser) {
        tenantAccessService.requireBranchAccess(authUser, branchId);
        return cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN").map(this::toStatus);
    }

    @Transactional(readOnly = true)
    public CashDrawerDtos.DrawerDetail getDrawer(UUID drawerId, AuthenticatedUser authUser) {
        PosCashDrawer drawer = requireDrawer(drawerId);
        tenantAccessService.requireBranchAccess(authUser, drawer.getBranch().getId());
        return CashDrawerDtos.DrawerDetail.builder()
                .drawer(toStatus(drawer))
                .movements(listMovements(drawer.getId()))
                .build();
    }

    @Transactional
    public CashDrawerDtos.DrawerStatus openDrawer(UUID branchId, BigDecimal openingBalanceEtb,
                                                  AuthenticatedUser authUser) {
        Branch branch = tenantAccessService.requireBranchAccess(authUser, branchId);
        if (cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN").isPresent()) {
            throw new IllegalStateException("Branch already has an open cash drawer");
        }

        BigDecimal opening = requireNonNegative(openingBalanceEtb, "Opening balance");
        User user = userRepository.findById(authUser.getUserId())
                .orElseThrow(() -> new IllegalArgumentException("User not found"));

        PosCashDrawer drawer = PosCashDrawer.builder()
                .branch(branch)
                .user(user)
                .openingBalanceEtb(opening)
                .cashSalesEtb(BigDecimal.ZERO)
                .cashInEtb(BigDecimal.ZERO)
                .cashOutEtb(BigDecimal.ZERO)
                .cashRefundsEtb(BigDecimal.ZERO)
                .status("OPEN")
                .build();

        try {
            return toStatus(cashDrawerRepository.saveAndFlush(drawer));
        } catch (DataIntegrityViolationException ex) {
            throw new IllegalStateException("Branch already has an open cash drawer", ex);
        }
    }

    /**
     * Close drawer with physical cash count.
     * Variance = actual − expected.
     */
    @Transactional
    public CashDrawerDtos.DrawerStatus closeDrawer(UUID drawerId, UUID branchId,
                                                   BigDecimal actualCountEtb,
                                                   String notes,
                                                   AuthenticatedUser authUser) {
        PosCashDrawer drawer = resolveOpenDrawer(drawerId, branchId);
        tenantAccessService.requireBranchAccess(authUser, drawer.getBranch().getId());

        if (!"OPEN".equals(drawer.getStatus())) {
            throw new IllegalStateException("Drawer is already closed");
        }

        BigDecimal actual = requireNonNegative(actualCountEtb, "Actual cash count");
        BigDecimal expected = drawer.expectedCashEtb().setScale(2, RoundingMode.HALF_UP);
        BigDecimal variance = actual.subtract(expected).setScale(2, RoundingMode.HALF_UP);

        User closer = userRepository.findById(authUser.getUserId())
                .orElseThrow(() -> new IllegalArgumentException("User not found"));

        drawer.setClosingBalanceEtb(actual);
        drawer.setVarianceEtb(variance);
        drawer.setCloseNotes(notes);
        drawer.setClosedBy(closer);
        drawer.setStatus("CLOSED");
        drawer.setClosedAt(ZonedDateTime.now());

        return toStatus(cashDrawerRepository.save(drawer));
    }

    @Transactional
    public CashDrawerDtos.DrawerStatus cashIn(UUID drawerId, BigDecimal amountEtb, String reason,
                                              AuthenticatedUser authUser) {
        PosCashDrawer drawer = requireOpenDrawer(drawerId, authUser);
        BigDecimal amount = requirePositive(amountEtb, "Cash-in amount");
        User actor = loadUser(authUser);

        drawer.setCashInEtb(nz(drawer.getCashInEtb()).add(amount));
        cashDrawerRepository.save(drawer);
        recordMovement(drawer, "CASH_IN", amount, reason, null, actor);
        return toStatus(drawer);
    }

    @Transactional
    public CashDrawerDtos.DrawerStatus cashOut(UUID drawerId, BigDecimal amountEtb, String reason,
                                               AuthenticatedUser authUser) {
        PosCashDrawer drawer = requireOpenDrawer(drawerId, authUser);
        BigDecimal amount = requirePositive(amountEtb, "Cash-out amount");
        User actor = loadUser(authUser);

        drawer.setCashOutEtb(nz(drawer.getCashOutEtb()).add(amount));
        cashDrawerRepository.save(drawer);
        recordMovement(drawer, "CASH_OUT", amount, reason, null, actor);
        return toStatus(drawer);
    }

    /** Called from POS checkout when cash is tendered. No-op if no open drawer. */
    @Transactional
    public void recordCashSale(UUID branchId, BigDecimal amountEtb) {
        recordCashSale(branchId, amountEtb, null, null);
    }

    @Transactional
    public void recordCashSale(UUID branchId, BigDecimal amountEtb, UUID orderId, UUID actorUserId) {
        if (amountEtb == null || amountEtb.compareTo(BigDecimal.ZERO) <= 0) {
            return;
        }
        cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN").ifPresent(drawer -> {
            BigDecimal amount = amountEtb.setScale(2, RoundingMode.HALF_UP);
            drawer.setCashSalesEtb(nz(drawer.getCashSalesEtb()).add(amount));
            cashDrawerRepository.save(drawer);
            User actor = actorUserId != null ? userRepository.findById(actorUserId).orElse(null) : null;
            recordMovement(drawer, "SALE", amount, "POS cash sale", orderId, actor);
        });
    }

    /** Called when a cash (or cash-portion) sale is refunded. No-op if no open drawer. */
    @Transactional
    public void recordCashRefund(UUID branchId, BigDecimal amountEtb, UUID orderId, UUID actorUserId) {
        recordCashRefund(branchId, amountEtb, orderId, actorUserId, "POS cash refund");
    }

    @Transactional
    public void recordCashRefund(UUID branchId, BigDecimal amountEtb, UUID orderId, UUID actorUserId,
                                 String reason) {
        if (amountEtb == null || amountEtb.compareTo(BigDecimal.ZERO) <= 0) {
            return;
        }
        cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN").ifPresent(drawer -> {
            BigDecimal amount = amountEtb.setScale(2, RoundingMode.HALF_UP);
            drawer.setCashRefundsEtb(nz(drawer.getCashRefundsEtb()).add(amount));
            cashDrawerRepository.save(drawer);
            User actor = actorUserId != null ? userRepository.findById(actorUserId).orElse(null) : null;
            String note = reason != null && !reason.isBlank() ? reason : "POS cash refund";
            recordMovement(drawer, "REFUND", amount, note, orderId, actor);
        });
    }

    @Transactional(readOnly = true)
    public List<CashDrawerDtos.MovementView> listMovements(UUID drawerId) {
        return movementRepository.findByDrawerIdOrderByCreatedAtAsc(drawerId).stream()
                .map(this::toMovement)
                .toList();
    }

    private PosCashDrawer resolveOpenDrawer(UUID drawerId, UUID branchId) {
        if (drawerId != null) {
            return cashDrawerRepository.findById(drawerId)
                    .orElseThrow(() -> new IllegalArgumentException("Drawer not found"));
        }
        if (branchId == null) {
            throw new IllegalArgumentException("drawerId or branchId is required");
        }
        return cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN")
                .orElseThrow(() -> new IllegalStateException("No open cash drawer for this branch"));
    }

    private PosCashDrawer requireOpenDrawer(UUID drawerId, AuthenticatedUser authUser) {
        PosCashDrawer drawer = requireDrawer(drawerId);
        tenantAccessService.requireBranchAccess(authUser, drawer.getBranch().getId());
        if (!"OPEN".equals(drawer.getStatus())) {
            throw new IllegalStateException("Drawer is closed");
        }
        return drawer;
    }

    private PosCashDrawer requireDrawer(UUID drawerId) {
        return cashDrawerRepository.findById(drawerId)
                .orElseThrow(() -> new IllegalArgumentException("Drawer not found"));
    }

    private User loadUser(AuthenticatedUser authUser) {
        return userRepository.findById(authUser.getUserId())
                .orElseThrow(() -> new IllegalArgumentException("User not found"));
    }

    private void recordMovement(PosCashDrawer drawer, String type, BigDecimal amount,
                                String reason, UUID referenceId, User actor) {
        movementRepository.save(PosCashDrawerMovement.builder()
                .drawer(drawer)
                .movementType(type)
                .amountEtb(amount)
                .reason(reason)
                .referenceId(referenceId)
                .createdBy(actor)
                .build());
    }

    CashDrawerDtos.DrawerStatus toStatus(PosCashDrawer drawer) {
        BigDecimal expected = drawer.expectedCashEtb().setScale(2, RoundingMode.HALF_UP);
        User opener = drawer.getUser();
        User closer = drawer.getClosedBy();
        return CashDrawerDtos.DrawerStatus.builder()
                .id(drawer.getId())
                .branchId(drawer.getBranch() != null ? drawer.getBranch().getId() : null)
                .status(drawer.getStatus())
                .openingBalanceEtb(scale(drawer.getOpeningBalanceEtb()))
                .cashSalesEtb(scale(drawer.getCashSalesEtb()))
                .cashInEtb(scale(drawer.getCashInEtb()))
                .cashOutEtb(scale(drawer.getCashOutEtb()))
                .cashRefundsEtb(scale(drawer.getCashRefundsEtb()))
                .expectedCashEtb(expected)
                .actualCashEtb(scale(drawer.getClosingBalanceEtb()))
                .varianceEtb(scale(drawer.getVarianceEtb()))
                .closeNotes(drawer.getCloseNotes())
                .openedByUserId(opener != null ? opener.getId() : null)
                .openedByName(userLabel(opener))
                .openedAt(drawer.getOpenedAt())
                .closedByUserId(closer != null ? closer.getId() : null)
                .closedByName(userLabel(closer))
                .closedAt(drawer.getClosedAt())
                .build();
    }

    private CashDrawerDtos.MovementView toMovement(PosCashDrawerMovement m) {
        User actor = m.getCreatedBy();
        return CashDrawerDtos.MovementView.builder()
                .id(m.getId())
                .movementType(m.getMovementType())
                .amountEtb(scale(m.getAmountEtb()))
                .reason(m.getReason())
                .referenceId(m.getReferenceId())
                .createdByUserId(actor != null ? actor.getId() : null)
                .createdByName(userLabel(actor))
                .createdAt(m.getCreatedAt())
                .build();
    }

    private static String userLabel(User user) {
        if (user == null) return null;
        if (user.getDisplayName() != null && !user.getDisplayName().isBlank()) {
            return user.getDisplayName();
        }
        return user.getEmail();
    }

    private static BigDecimal nz(BigDecimal v) {
        return v != null ? v : BigDecimal.ZERO;
    }

    private static BigDecimal scale(BigDecimal v) {
        return v == null ? null : v.setScale(2, RoundingMode.HALF_UP);
    }

    private static BigDecimal requirePositive(BigDecimal amount, String label) {
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException(label + " must be greater than zero");
        }
        return amount.setScale(2, RoundingMode.HALF_UP);
    }

    private static BigDecimal requireNonNegative(BigDecimal amount, String label) {
        if (amount == null || amount.compareTo(BigDecimal.ZERO) < 0) {
            throw new IllegalArgumentException(label + " must be zero or greater");
        }
        return amount.setScale(2, RoundingMode.HALF_UP);
    }
}
