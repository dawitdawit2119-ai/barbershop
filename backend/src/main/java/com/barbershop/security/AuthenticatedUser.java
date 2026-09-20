package com.barbershop.security;

import lombok.Getter;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetails;

import java.security.Principal;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

@Getter
public class AuthenticatedUser implements UserDetails, Principal {

    private final UUID userId;
    private final String email;
    private final String role;
    private final UUID organizationId;
    private final UUID branchId;
    private final UUID customerId;
    private final boolean active;
    private final UUID impersonatorUserId;
    private final boolean supportSession;

    public AuthenticatedUser(UUID userId, String email, String role, UUID organizationId, UUID branchId, UUID customerId, boolean active) {
        this(userId, email, role, organizationId, branchId, customerId, active, null, false);
    }

    public AuthenticatedUser(UUID userId, String email, String role, UUID organizationId, UUID branchId, UUID customerId,
                             boolean active, UUID impersonatorUserId, boolean supportSession) {
        this.userId = userId;
        this.email = email;
        this.role = role;
        this.organizationId = organizationId;
        this.branchId = branchId;
        this.customerId = customerId;
        this.active = active;
        this.impersonatorUserId = impersonatorUserId;
        this.supportSession = supportSession;
    }

    @Override
    public Collection<? extends GrantedAuthority> getAuthorities() {
        return List.of(new SimpleGrantedAuthority(role));
    }

    @Override
    public String getPassword() {
        return "";
    }

    @Override
    public String getUsername() {
        return email;
    }

    @Override
    public String getName() {
        return email;
    }

    @Override
    public boolean isAccountNonExpired() {
        return true;
    }

    @Override
    public boolean isAccountNonLocked() {
        return active;
    }

    @Override
    public boolean isCredentialsNonExpired() {
        return true;
    }

    @Override
    public boolean isEnabled() {
        return active;
    }
}
