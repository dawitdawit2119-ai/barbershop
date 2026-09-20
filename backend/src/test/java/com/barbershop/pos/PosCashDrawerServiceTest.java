package com.barbershop.pos;

import com.barbershop.domain.Branch;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.security.AuthenticatedUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PosCashDrawerServiceTest {

    @Mock private PosCashDrawerRepository cashDrawerRepository;
    @Mock private PosCashDrawerMovementRepository movementRepository;
    @Mock private UserRepository userRepository;
    @Mock private TenantAccessService tenantAccessService;

    @InjectMocks
    private PosCashDrawerService service;

    private UUID branchId;
    private UUID drawerId;
    private UUID userId;
    private Branch branch;
    private User user;
    private AuthenticatedUser authUser;

    @BeforeEach
    void setUp() {
        branchId = UUID.randomUUID();
        drawerId = UUID.randomUUID();
        userId = UUID.randomUUID();
        branch = Branch.builder().id(branchId).build();
        user = User.builder().id(userId).email("cashier@shop.et").displayName("Abebe").build();
        authUser = new AuthenticatedUser(userId, "cashier@shop.et", "CASHIER", null, branchId, null, true);
    }

    @Test
    void closeDrawer_recordsVarianceClosedByAndTimestamp() {
        PosCashDrawer open = PosCashDrawer.builder()
                .id(drawerId)
                .branch(branch)
                .user(user)
                .openingBalanceEtb(new BigDecimal("500"))
                .cashSalesEtb(new BigDecimal("24000"))
                .cashInEtb(BigDecimal.ZERO)
                .cashOutEtb(BigDecimal.ZERO)
                .cashRefundsEtb(BigDecimal.ZERO)
                .status("OPEN")
                .build();

        when(cashDrawerRepository.findById(drawerId)).thenReturn(Optional.of(open));
        when(tenantAccessService.requireBranchAccess(authUser, branchId)).thenReturn(branch);
        when(userRepository.findById(userId)).thenReturn(Optional.of(user));
        when(cashDrawerRepository.save(any(PosCashDrawer.class))).thenAnswer(inv -> inv.getArgument(0));

        CashDrawerDtos.DrawerStatus closed = service.closeDrawer(
                drawerId, null, new BigDecimal("24200"), "Short 300", authUser);

        assertEquals("CLOSED", closed.getStatus());
        assertEquals(0, new BigDecimal("24500.00").compareTo(closed.getExpectedCashEtb()));
        assertEquals(0, new BigDecimal("24200.00").compareTo(closed.getActualCashEtb()));
        assertEquals(0, new BigDecimal("-300.00").compareTo(closed.getVarianceEtb()));
        assertEquals(userId, closed.getClosedByUserId());
        assertEquals("Abebe", closed.getClosedByName());
        assertEquals("Short 300", closed.getCloseNotes());

        ArgumentCaptor<PosCashDrawer> captor = ArgumentCaptor.forClass(PosCashDrawer.class);
        verify(cashDrawerRepository).save(captor.capture());
        assertEquals("CLOSED", captor.getValue().getStatus());
        assertEquals(user, captor.getValue().getClosedBy());
    }

    @Test
    void closeDrawer_byBranchId_resolvesOpenDrawer() {
        PosCashDrawer open = PosCashDrawer.builder()
                .id(drawerId)
                .branch(branch)
                .user(user)
                .openingBalanceEtb(new BigDecimal("1000"))
                .cashSalesEtb(BigDecimal.ZERO)
                .cashInEtb(BigDecimal.ZERO)
                .cashOutEtb(BigDecimal.ZERO)
                .cashRefundsEtb(BigDecimal.ZERO)
                .status("OPEN")
                .build();

        when(cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN")).thenReturn(Optional.of(open));
        when(tenantAccessService.requireBranchAccess(authUser, branchId)).thenReturn(branch);
        when(userRepository.findById(userId)).thenReturn(Optional.of(user));
        when(cashDrawerRepository.save(any(PosCashDrawer.class))).thenAnswer(inv -> inv.getArgument(0));

        CashDrawerDtos.DrawerStatus closed = service.closeDrawer(
                null, branchId, new BigDecimal("1000"), null, authUser);

        assertEquals("CLOSED", closed.getStatus());
        assertEquals(0, BigDecimal.ZERO.setScale(2).compareTo(closed.getVarianceEtb()));
    }

    @Test
    void openDrawer_rejectsSecondOpen() {
        when(tenantAccessService.requireBranchAccess(authUser, branchId)).thenReturn(branch);
        when(cashDrawerRepository.findByBranchIdAndStatus(branchId, "OPEN"))
                .thenReturn(Optional.of(PosCashDrawer.builder().id(drawerId).status("OPEN").build()));

        assertThrows(IllegalStateException.class,
                () -> service.openDrawer(branchId, new BigDecimal("500"), authUser));
    }

    @Test
    void cashIn_updatesExpected() {
        PosCashDrawer open = PosCashDrawer.builder()
                .id(drawerId)
                .branch(branch)
                .user(user)
                .openingBalanceEtb(new BigDecimal("500"))
                .cashSalesEtb(BigDecimal.ZERO)
                .cashInEtb(BigDecimal.ZERO)
                .cashOutEtb(BigDecimal.ZERO)
                .cashRefundsEtb(BigDecimal.ZERO)
                .status("OPEN")
                .build();

        when(cashDrawerRepository.findById(drawerId)).thenReturn(Optional.of(open));
        when(tenantAccessService.requireBranchAccess(authUser, branchId)).thenReturn(branch);
        when(userRepository.findById(userId)).thenReturn(Optional.of(user));
        when(cashDrawerRepository.save(any(PosCashDrawer.class))).thenAnswer(inv -> inv.getArgument(0));

        CashDrawerDtos.DrawerStatus status = service.cashIn(drawerId, new BigDecimal("200"), "Change float", authUser);

        assertEquals(0, new BigDecimal("200.00").compareTo(status.getCashInEtb()));
        assertEquals(0, new BigDecimal("700.00").compareTo(status.getExpectedCashEtb()));
        verify(movementRepository).save(any(PosCashDrawerMovement.class));
    }
}
