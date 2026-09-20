package com.barbershop.service;

import com.barbershop.domain.*;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.CommissionEntryRepository;
import com.barbershop.repository.ServiceCompletionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ServiceCompletionServiceTest {

    @Mock private AppointmentRepository appointmentRepository;
    @Mock private PosService posService;
    @Mock private InventoryDepletionService inventoryDepletionService;
    @Mock private CustomerService customerService;
    @Mock private LoyaltyService loyaltyService;
    @Mock private MembershipService membershipService;
    @Mock private ServiceCompletionRepository serviceCompletionRepository;
    @Mock private CommissionEntryRepository commissionEntryRepository;
    @Mock private com.barbershop.marketing.MarketingAutomationService marketingAutomationService;


    @InjectMocks
    private ServiceCompletionService serviceCompletionService;

    private UUID appointmentId;
    private Appointment appointment;

    @BeforeEach
    void setUp() {
        appointmentId = UUID.randomUUID();
        UUID serviceId = UUID.randomUUID();
        UUID barberId = UUID.randomUUID();

        Organization org = Organization.builder().id(UUID.randomUUID()).name("Kemekem").build();
        Branch branch = Branch.builder().id(UUID.randomUUID()).name("Bole").area("Bole").organization(org).build();

        Customer customer = Customer.builder().id(UUID.randomUUID()).fullName("Samuel").phone("+251911").build();
        Barber barber = Barber.builder()
                .id(barberId)
                .fullName("Dawit")
                .compensationType("COMMISSION")
                .commissionRate(BigDecimal.valueOf(40))
                .build();
        ServiceEntity service = ServiceEntity.builder()
                .id(serviceId)
                .name("Low Fade")
                .priceEtb(BigDecimal.valueOf(500))
                .durationMinutes(25)
                .build();

        appointment = Appointment.builder()
                .id(appointmentId)
                .branch(branch)
                .customer(customer)
                .barber(barber)
                .service(service)
                .status("IN_SERVICE")
                .startTime(ZonedDateTime.now())
                .endTime(ZonedDateTime.now().plusMinutes(25))
                .notes("#1 sides")
                .build();
    }

    @Test
    void completeAppointment_recordsPaymentAndUpdatesInventory() {
        when(appointmentRepository.findByIdForUpdate(appointmentId)).thenReturn(Optional.of(appointment));
        when(appointmentRepository.save(any(Appointment.class))).thenAnswer(inv -> inv.getArgument(0));
        when(commissionEntryRepository.findByAppointmentId(appointmentId)).thenReturn(Optional.empty());
        when(commissionEntryRepository.saveAndFlush(any(CommissionEntry.class)))
                .thenAnswer(inv -> inv.getArgument(0));
        when(serviceCompletionRepository.saveAndFlush(any(ServiceCompletion.class)))
                .thenAnswer(inv -> inv.getArgument(0));

        PosOrder order = PosOrder.builder()
                .id(UUID.randomUUID())
                .totalEtb(BigDecimal.valueOf(500))
                .paymentMethod("CASH")
                .build();
        when(posService.processCheckout(any(), any(), any(), any(), any(), any(), eq("CASH"), isNull(), isNull(), eq(appointmentId)))
                .thenReturn(order);

        HaircutHistory history = HaircutHistory.builder().id(UUID.randomUUID()).build();
        when(customerService.addHaircutRecord(any(), any(), any(), any(), any(), any(), any(), any(), any()))
                .thenReturn(history);

        when(loyaltyService.accruePoints(any(), any(), any(), eq(appointmentId)))
                .thenReturn(LoyaltyService.LoyaltySummary.builder()
                        .pointsEarned(500)
                        .pointsBalance(1300)
                        .vipTier("SILVER")
                        .build());

        when(membershipService.tryApplyCredit(any(), any(), any()))
                .thenReturn(MembershipService.MembershipCreditResult.builder()
                        .applied(false)
                        .discountEtb(BigDecimal.ZERO)
                        .build());

        ServiceCompletionService.CompleteServiceResult result =
                serviceCompletionService.completeAppointment(appointmentId,
                        ServiceCompletionService.CompleteServiceRequest.builder()
                                .paymentMethod("CASH")
                                .build());

        assertEquals("COMPLETED", result.getStatus());
        assertEquals(BigDecimal.valueOf(500), result.getTotalEtb());
        assertFalse(Boolean.TRUE.equals(result.getIdempotentReplay()));
        verify(inventoryDepletionService).processServiceConsumables(appointment.getService().getId());
        verify(posService).processCheckout(any(), any(), any(), any(), any(), any(), eq("CASH"), isNull(), isNull(), eq(appointmentId));
        verify(serviceCompletionRepository).saveAndFlush(any(ServiceCompletion.class));
    }

    @Test
    void completeAppointment_rejectsWhenNotInService() {
        appointment.setStatus("BOOKED");
        when(appointmentRepository.findByIdForUpdate(appointmentId)).thenReturn(Optional.of(appointment));

        assertThrows(IllegalStateException.class, () ->
                serviceCompletionService.completeAppointment(appointmentId,
                        ServiceCompletionService.CompleteServiceRequest.builder().paymentMethod("CASH").build()));
        verify(posService, never()).processCheckout(any(), any(), any(), any(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void completeAppointment_isIdempotentWhenAlreadyCompleted() {
        appointment.setStatus("COMPLETED");
        when(appointmentRepository.findByIdForUpdate(appointmentId)).thenReturn(Optional.of(appointment));

        ServiceCompletion snapshot = ServiceCompletion.builder()
                .appointmentId(appointmentId)
                .posOrderId(UUID.randomUUID())
                .haircutHistoryId(UUID.randomUUID())
                .commissionEtb(BigDecimal.valueOf(200))
                .subtotalEtb(BigDecimal.valueOf(500))
                .discountEtb(BigDecimal.ZERO)
                .tipEtb(BigDecimal.ZERO)
                .totalEtb(BigDecimal.valueOf(500))
                .paymentMethod("CASH")
                .loyaltyPointsEarned(500)
                .loyaltyPointsRedeemed(0)
                .loyaltyDiscountEtb(BigDecimal.ZERO)
                .loyaltyBalance(1300)
                .loyaltyTier("SILVER")
                .membershipCreditApplied(false)
                .build();
        when(serviceCompletionRepository.findById(appointmentId)).thenReturn(Optional.of(snapshot));

        ServiceCompletionService.CompleteServiceResult result =
                serviceCompletionService.completeAppointment(appointmentId,
                        ServiceCompletionService.CompleteServiceRequest.builder().paymentMethod("CASH").build());

        assertTrue(result.getIdempotentReplay());
        assertEquals(snapshot.getPosOrderId(), result.getPosOrderId());
        verify(posService, never()).processCheckout(any(), any(), any(), any(), any(), any(), any(), any(), any(), any());
        verify(inventoryDepletionService, never()).processServiceConsumables(any());
        verify(loyaltyService, never()).accruePoints(any(), any(), any(), any());
    }

    @Test
    void completeAppointment_inventoryFailurePreventsCompletion() {
        when(appointmentRepository.findByIdForUpdate(appointmentId)).thenReturn(Optional.of(appointment));
        when(membershipService.tryApplyCredit(any(), any(), any()))
                .thenReturn(MembershipService.MembershipCreditResult.builder()
                        .applied(false).discountEtb(BigDecimal.ZERO).build());
        when(posService.processCheckout(any(), any(), any(), any(), any(), any(), eq("CASH"), isNull(), isNull(), eq(appointmentId)))
                .thenReturn(PosOrder.builder().id(UUID.randomUUID()).totalEtb(BigDecimal.valueOf(500)).paymentMethod("CASH").build());
        doThrow(new IllegalStateException("Insufficient stock for Blade"))
                .when(inventoryDepletionService).processServiceConsumables(any());

        assertThrows(IllegalStateException.class, () ->
                serviceCompletionService.completeAppointment(appointmentId,
                        ServiceCompletionService.CompleteServiceRequest.builder().paymentMethod("CASH").build()));

        verify(serviceCompletionRepository, never()).saveAndFlush(any());
    }
}
