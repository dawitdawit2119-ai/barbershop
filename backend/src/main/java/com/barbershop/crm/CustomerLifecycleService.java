package com.barbershop.crm;

import com.barbershop.domain.Customer;
import com.barbershop.repository.CustomerRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class CustomerLifecycleService {

    private final CustomerRepository customerRepository;

    @Transactional
    public void recordCancellation(UUID customerId) {
        adjustCounter(customerId, CounterType.CANCELLATION);
    }

    @Transactional
    public void recordNoShow(UUID customerId) {
        adjustCounter(customerId, CounterType.NO_SHOW);
    }

    @Transactional
    public void recordVisit(UUID customerId) {
        customerRepository.findById(customerId).ifPresent(customer -> {
            customer.setLastVisitAt(ZonedDateTime.now());
            customerRepository.save(customer);
        });
    }

    private void adjustCounter(UUID customerId, CounterType type) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        switch (type) {
            case CANCELLATION -> customer.setCancellationCount(safeInt(customer.getCancellationCount()) + 1);
            case NO_SHOW -> customer.setNoShowCount(safeInt(customer.getNoShowCount()) + 1);
        }
        customerRepository.save(customer);
    }

    private int safeInt(Integer value) {
        return value != null ? value : 0;
    }

    private enum CounterType {
        CANCELLATION, NO_SHOW
    }
}
