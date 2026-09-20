package com.barbershop.settings;

import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.OrganizationRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class SettingsServiceTest {

    @Mock private OrganizationSettingRepository settingRepository;
    @Mock private OrganizationRepository organizationRepository;
    @Mock private BranchRepository branchRepository;
    @Mock private TenantAccessService tenantAccessService;

    @InjectMocks
    private SettingsService settingsService;

    @Test
    void getBookingBufferMinutesForBranch_usesOrgSetting() {
        UUID orgId = UUID.randomUUID();
        UUID branchId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Org").build();
        Branch branch = Branch.builder().id(branchId).organization(org).build();

        when(branchRepository.findById(branchId)).thenReturn(Optional.of(branch));
        when(settingRepository.findByOrganizationIdAndSettingKey(orgId, SettingsService.BOOKING_BUFFER))
                .thenReturn(Optional.of(OrganizationSetting.builder().settingValue("12").build()));

        assertEquals(12, settingsService.getBookingBufferMinutesForBranch(branchId));
    }

    @Test
    void getLoyaltyPointsPerEtb_defaultsWhenMissing() {
        UUID orgId = UUID.randomUUID();
        when(settingRepository.findByOrganizationIdAndSettingKey(orgId, SettingsService.LOYALTY_POINTS_PER_ETB))
                .thenReturn(Optional.empty());

        assertEquals(0, settingsService.getLoyaltyPointsPerEtb(orgId).compareTo(java.math.BigDecimal.ONE));
    }
}
