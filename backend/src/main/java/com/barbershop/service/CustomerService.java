package com.barbershop.service;

import com.barbershop.domain.*;
import com.barbershop.repository.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class CustomerService {

    private final CustomerRepository customerRepository;
    private final HaircutHistoryRepository haircutHistoryRepository;
    private final BarberRepository barberRepository;

    public Optional<Customer> getCustomerProfile(UUID customerId) {
        return customerRepository.findById(customerId);
    }

    public Optional<Customer> findByPhone(String phone) {
        if (phone == null || phone.isBlank()) return Optional.empty();
        return customerRepository.findByPhone(phone.trim());
    }

    @Transactional
    public Customer findOrCreateByPhone(String phone, String fullName, String preferredPayment) {
        if (phone == null || phone.isBlank()) {
            throw new IllegalArgumentException("Phone is required");
        }
        String normalized = phone.trim();
        return customerRepository.findByPhone(normalized).orElseGet(() -> {
            String name = (fullName != null && !fullName.isBlank()) ? fullName.trim() : "Walk-in Guest";
            return customerRepository.save(Customer.builder()
                    .fullName(name)
                    .phone(normalized)
                    .preferredPayment(preferredPayment)
                    .totalVisits(0)
                    .cancellationCount(0)
                    .noShowCount(0)
                    .build());
        });
    }

    @Transactional
    public Customer updateCustomerProfile(UUID customerId, String fullName, String phone, String preferredPayment) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        if (fullName != null && !fullName.isBlank()) {
            customer.setFullName(fullName.trim());
        }
        if (phone != null && !phone.isBlank()) {
            customer.setPhone(phone.trim());
        }
        if (preferredPayment != null) {
            customer.setPreferredPayment(preferredPayment.isBlank() ? null : preferredPayment.trim());
        }
        return customerRepository.save(customer);
    }

    public List<HaircutHistory> getHaircutHistory(UUID customerId) {
        return haircutHistoryRepository.findByCustomerIdOrderByCreatedAtDesc(customerId);
    }

    public Optional<HaircutHistory> getLastHaircut(UUID customerId) {
        return haircutHistoryRepository.findFirstByCustomerIdOrderByCreatedAtDesc(customerId);
    }

    @Transactional
    public HaircutHistory addHaircutRecord(UUID customerId, UUID barberId, String serviceName,
                                          String guardSides, String neckline, String beardNotes,
                                          String customNotes, List<String> photoUrls) {
        return addHaircutRecord(customerId, barberId, null, serviceName, guardSides, neckline, beardNotes, customNotes, photoUrls);
    }

    @Transactional
    public HaircutHistory addHaircutRecord(UUID customerId, UUID barberId, UUID appointmentId, String serviceName,
                                          String guardSides, String neckline, String beardNotes,
                                          String customNotes, List<String> photoUrls) {
        if (appointmentId != null) {
            var existing = haircutHistoryRepository.findByAppointmentId(appointmentId);
            if (existing.isPresent()) {
                return existing.get();
            }
        }

        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        Barber barber = (barberId != null) ? barberRepository.findById(barberId).orElse(null) : null;

        HaircutHistory history = HaircutHistory.builder()
                .customer(customer)
                .barber(barber)
                .serviceName(serviceName)
                .guardSides(guardSides)
                .neckline(neckline)
                .beardNotes(beardNotes)
                .customNotes(customNotes)
                .photoUrls(photoUrls)
                .build();

        if (appointmentId != null) {
            history.setAppointment(Appointment.builder().id(appointmentId).build());
        }

        try {
            return haircutHistoryRepository.saveAndFlush(history);
        } catch (org.springframework.dao.DataIntegrityViolationException ex) {
            if (appointmentId != null) {
                return haircutHistoryRepository.findByAppointmentId(appointmentId)
                        .orElseThrow(() -> ex);
            }
            throw ex;
        }
    }
}
