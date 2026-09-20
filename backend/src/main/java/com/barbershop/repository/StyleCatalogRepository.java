package com.barbershop.repository;

import com.barbershop.domain.StyleCatalogEntry;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface StyleCatalogRepository extends JpaRepository<StyleCatalogEntry, UUID> {
    List<StyleCatalogEntry> findByIsActiveTrueOrderByStyleNameAsc();
}
