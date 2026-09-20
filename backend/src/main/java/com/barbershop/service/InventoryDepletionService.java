package com.barbershop.service;

import com.barbershop.domain.InventoryItem;
import com.barbershop.domain.ServiceConsumable;
import com.barbershop.repository.InventoryItemRepository;
import com.barbershop.repository.ServiceConsumableRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class InventoryDepletionService {

    private final ServiceConsumableRepository serviceConsumableRepository;
    private final InventoryItemRepository inventoryItemRepository;

    /**
     * Fail-closed depletion: insufficient stock aborts the whole completion transaction.
     */
    @Transactional
    public void processServiceConsumables(UUID serviceId) {
        List<ServiceConsumable> consumables = serviceConsumableRepository.findByServiceId(serviceId);

        for (ServiceConsumable consumable : consumables) {
            UUID itemId = consumable.getInventoryItem().getId();
            InventoryItem item = inventoryItemRepository.findByIdForUpdate(itemId)
                    .orElseThrow(() -> new IllegalStateException("Inventory item missing for consumable"));

            int used = consumable.getQuantityUsed() != null ? consumable.getQuantityUsed() : 0;
            int onHand = item.getQuantity() != null ? item.getQuantity() : 0;
            if (onHand < used) {
                throw new IllegalStateException(
                        "Insufficient stock for '" + item.getName() + "' (need " + used + ", have " + onHand + ")");
            }

            int newQuantity = onHand - used;
            item.setQuantity(newQuantity);
            inventoryItemRepository.save(item);

            if (item.getMinThreshold() != null && newQuantity <= item.getMinThreshold()) {
                log.warn("LOW STOCK: Item '{}' (Branch {}) remaining: {}",
                        item.getName(),
                        item.getBranch() != null ? item.getBranch().getName() : "?",
                        newQuantity);
            }
        }
    }
}
