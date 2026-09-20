package com.barbershop.repository;

import com.barbershop.domain.MarketingRule;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface MarketingRuleRepository extends JpaRepository<MarketingRule, UUID> {
    List<MarketingRule> findByOrganizationIdOrderByNameAsc(UUID organizationId);

    List<MarketingRule> findByIsActiveTrueAndRuleType(String ruleType);

    List<MarketingRule> findByOrganizationIdAndIsActiveTrueAndTriggerType(UUID organizationId, String triggerType);

    List<MarketingRule> findByIsActiveTrueAndTriggerType(String triggerType);
}
