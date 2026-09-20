package com.barbershop.organization;

import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class DatabaseConstraintsTest {

    @Test
    void testOrganizationSlugAndBranchCodeGettersSetters() {
        Organization org = Organization.builder()
                .name("Kemekem Barbershop")
                .slug("kemekem-barbershop")
                .build();

        assertEquals("kemekem-barbershop", org.getSlug());

        Branch branch = Branch.builder()
                .name("Bole Branch")
                .code("bole")
                .area("Bole")
                .build();

        assertEquals("bole", branch.getCode());
    }
}
