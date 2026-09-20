package com.barbershop.service;

import com.barbershop.domain.PosOrder;
import com.barbershop.repository.PosOrderRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * A replayed checkout carrying the same client operationId must return the original order
 * and never create a second one (mobile retry after a slow network or a double tap).
 */
@ExtendWith(MockitoExtension.class)
class PosServiceIdempotencyTest {

    @Mock PosOrderRepository posOrderRepository;
    @InjectMocks PosService posService;

    @Test
    void replayedOperationIdReturnsExistingOrderWithoutSaving() {
        UUID operationId = UUID.randomUUID();
        PosOrder existing = PosOrder.builder().id(UUID.randomUUID()).clientOperationId(operationId).build();
        when(posOrderRepository.findByClientOperationId(operationId)).thenReturn(Optional.of(existing));

        PosOrder result = posService.processCheckout(
                UUID.randomUUID(), null, null,
                new BigDecimal("300"), BigDecimal.ZERO, BigDecimal.ZERO,
                "CASH", null, null, null, UUID.randomUUID(), operationId);

        assertSame(existing, result);
        verify(posOrderRepository, never()).save(any());
    }
}
