package com.barbershop.offline;

import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AppointmentService;
import com.barbershop.service.QueueService;
import com.barbershop.service.ServiceCompletionService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class OfflineSyncServiceTest {

    @Mock
    private OfflineOperationRepository offlineOperationRepository;

    @Mock
    private AppointmentService appointmentService;

    @Mock
    private QueueService queueService;

    @Mock
    private ServiceCompletionService serviceCompletionService;

    @Spy
    private ObjectMapper objectMapper = new ObjectMapper();

    @InjectMocks
    private OfflineSyncService offlineSyncService;

    private AuthenticatedUser user;
    private UUID operationId;
    private UUID appointmentId;

    @BeforeEach
    void setUp() {
        UUID userId = UUID.randomUUID();
        UUID orgId = UUID.randomUUID();
        user = new AuthenticatedUser(userId, "barber@kemekem.et", "BARBER", orgId, null, null, true);
        operationId = UUID.randomUUID();
        appointmentId = UUID.randomUUID();
    }

    @Test
    void apply_NewOperation_ProcessesAndSaves() {
        OfflineSyncService.OfflineOperationRequest req = new OfflineSyncService.OfflineOperationRequest();
        req.setOperationId(operationId);
        req.setDeviceId("device-xyz");
        req.setUserId(user.getUserId());
        req.setTimestamp(ZonedDateTime.now());
        req.setOperationType("UPDATE_STATUS");
        req.setPayload(Map.of("appointmentId", appointmentId.toString(), "status", "IN_SERVICE"));

        when(offlineOperationRepository.findById(operationId)).thenReturn(Optional.empty());

        AppointmentService.AppointmentSummary mockSummary = AppointmentService.AppointmentSummary.builder()
                .id(appointmentId)
                .status("IN_SERVICE")
                .build();
        when(appointmentService.updateStatus(appointmentId, "IN_SERVICE")).thenReturn(mockSummary);

        when(offlineOperationRepository.save(any(OfflineOperation.class))).thenAnswer(inv -> {
            OfflineOperation op = inv.getArgument(0);
            op.setProcessedAt(ZonedDateTime.now());
            return op;
        });

        OfflineSyncService.OfflineOperationResponse response = offlineSyncService.apply(user, req);

        assertNotNull(response);
        assertEquals(operationId, response.getOperationId());
        assertEquals("UPDATE_STATUS", response.getOperationType());
        assertEquals("APPLIED", response.getStatus());
        assertFalse(response.isReplayed());
        assertNotNull(response.getResult());

        verify(appointmentService, times(1)).updateStatus(appointmentId, "IN_SERVICE");
        verify(offlineOperationRepository, times(1)).save(any(OfflineOperation.class));
    }

    @Test
    void apply_ExistingOperation_ReturnsReplayedResultWithoutProcessing() {
        OfflineSyncService.OfflineOperationRequest req = new OfflineSyncService.OfflineOperationRequest();
        req.setOperationId(operationId);
        req.setDeviceId("device-xyz");
        req.setUserId(user.getUserId());
        req.setTimestamp(ZonedDateTime.now());
        req.setOperationType("UPDATE_STATUS");
        req.setPayload(Map.of("appointmentId", appointmentId.toString(), "status", "IN_SERVICE"));

        OfflineOperation existingOp = OfflineOperation.builder()
                .operationId(operationId)
                .deviceId("device-xyz")
                .userId(user.getUserId())
                .organizationId(user.getOrganizationId())
                .clientTimestamp(ZonedDateTime.now())
                .operationType("UPDATE_STATUS")
                .payloadJson("{\"appointmentId\":\"" + appointmentId + "\",\"status\":\"IN_SERVICE\"}")
                .status("APPLIED")
                .resultJson("{\"id\":\"" + appointmentId + "\",\"status\":\"IN_SERVICE\"}")
                .processedAt(ZonedDateTime.now())
                .build();

        when(offlineOperationRepository.findById(operationId)).thenReturn(Optional.of(existingOp));

        OfflineSyncService.OfflineOperationResponse response = offlineSyncService.apply(user, req);

        assertNotNull(response);
        assertEquals(operationId, response.getOperationId());
        assertTrue(response.isReplayed());
        assertEquals("APPLIED", response.getStatus());

        // Verify underlying service was NEVER called on duplicate operationId
        verify(appointmentService, never()).updateStatus(any(), any());
        verify(offlineOperationRepository, never()).save(any());
    }

    @Test
    void applyBatch_ProcessesAllRequests() {
        UUID op2 = UUID.randomUUID();
        OfflineSyncService.OfflineOperationRequest req1 = new OfflineSyncService.OfflineOperationRequest();
        req1.setOperationId(operationId);
        req1.setDeviceId("dev1");
        req1.setOperationType("UPDATE_STATUS");
        req1.setPayload(Map.of("appointmentId", appointmentId.toString(), "status", "COMPLETED"));

        OfflineSyncService.OfflineOperationRequest req2 = new OfflineSyncService.OfflineOperationRequest();
        req2.setOperationId(op2);
        req2.setDeviceId("dev1");
        req2.setOperationType("UPDATE_STATUS");
        req2.setPayload(Map.of("appointmentId", appointmentId.toString(), "status", "ARRIVED"));

        when(offlineOperationRepository.findById(any())).thenReturn(Optional.empty());
        when(offlineOperationRepository.save(any(OfflineOperation.class))).thenAnswer(inv -> inv.getArgument(0));

        List<OfflineSyncService.OfflineOperationResponse> responses = offlineSyncService.applyBatch(user, List.of(req1, req2));

        assertEquals(2, responses.size());
        verify(appointmentService, times(2)).updateStatus(any(), any());
    }
}
