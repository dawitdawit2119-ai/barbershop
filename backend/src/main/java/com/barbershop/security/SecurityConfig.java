package com.barbershop.security;

import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.List;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
@RequiredArgsConstructor
public class SecurityConfig {

    private final JwtAuthenticationFilter jwtAuthenticationFilter;
    private final OrgSubscriptionEnforcementFilter orgSubscriptionEnforcementFilter;
    private final com.barbershop.observability.RequestIdFilter requestIdFilter;
    private final RateLimitFilter rateLimitFilter;
    private final RestAuthenticationEntryPoint authenticationEntryPoint;

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
                .csrf(AbstractHttpConfigurer::disable)
                .cors(cors -> cors.configurationSource(corsConfigurationSource()))
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .exceptionHandling(ex -> ex.authenticationEntryPoint(authenticationEntryPoint))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/auth/login", "/auth/register/**", "/auth/refresh",
                                "/auth/forgot-password", "/auth/reset-password", "/auth/verify-email").permitAll()
                        .requestMatchers(HttpMethod.POST, "/queue/join").permitAll()
                        .requestMatchers(HttpMethod.GET, "/queue/active/**").permitAll()
                        .requestMatchers(HttpMethod.GET, "/queue/snapshot/**").permitAll()
                        .requestMatchers("/discovery/**").permitAll()
                        .requestMatchers(HttpMethod.GET, "/reviews/branch/*/public").permitAll()
                        .requestMatchers(HttpMethod.GET, "/reviews/barber/**").permitAll()
                        .requestMatchers(HttpMethod.POST, "/reviews/submit").hasAuthority("CUSTOMER")
                        .requestMatchers(HttpMethod.PATCH, "/reviews/{reviewId}").hasAuthority("CUSTOMER")
                        .requestMatchers(HttpMethod.GET, "/reviews/mine").hasAuthority("CUSTOMER")
                        .requestMatchers(HttpMethod.GET, "/reviews/reviewable").hasAuthority("CUSTOMER")
                        .requestMatchers(HttpMethod.GET, "/booking/**").permitAll()
                        .requestMatchers(HttpMethod.GET, "/liveshop/**").permitAll()
                        .requestMatchers("/swagger-ui/**", "/v3/api-docs/**").permitAll()
                        .requestMatchers("/payment/webhook/**").permitAll()
                        .requestMatchers(HttpMethod.POST, "/saas/webhook/**").permitAll()
                        .requestMatchers("/actuator/health", "/actuator/info").permitAll()
                        .requestMatchers("/ws/**", "/ws-raw/**").permitAll()
                        .requestMatchers("/actuator/**").hasAnyAuthority("ADMIN", "OWNER")
                        .requestMatchers(HttpMethod.POST, "/payment/manual/verify").hasAnyAuthority(
                                "ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER", "BARBER")
                        .requestMatchers(HttpMethod.POST, "/payment/manual/verify-by-txref").hasAnyAuthority(
                                "ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER", "BARBER")
                        .requestMatchers(HttpMethod.GET, "/payment/manual/pending").hasAnyAuthority(
                                "ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER", "BARBER")
                        .requestMatchers(HttpMethod.GET, "/payment/manual/txref/**").hasAnyAuthority(
                                "ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER", "BARBER")
                        .requestMatchers("/branches/**").hasAnyAuthority("ADMIN", "OWNER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.GET, "/inventory/**").hasAnyAuthority(
                                "ADMIN", "OWNER", "BRANCH_MANAGER", "INVENTORY_MANAGER",
                                "CASHIER", "RECEPTIONIST")
                        .requestMatchers(HttpMethod.GET, "/staff/{barberId}/payout").hasAnyAuthority("ADMIN", "OWNER", "BARBER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.PATCH, "/appointments/{id}/status").hasAnyAuthority("BARBER", "ADMIN", "OWNER", "RECEPTIONIST", "BRANCH_MANAGER", "CASHIER")
                        .requestMatchers(HttpMethod.POST, "/appointments/{id}/complete").hasAnyAuthority("BARBER", "ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.POST, "/pos/checkout").hasAnyAuthority("BARBER", "ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.POST, "/pos/orders/{orderId}/refund").hasAnyAuthority("ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.GET, "/pos/drawer/**").hasAnyAuthority("ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.POST, "/pos/drawer/**").hasAnyAuthority("ADMIN", "OWNER", "RECEPTIONIST", "CASHIER", "BRANCH_MANAGER")
                        .requestMatchers("/payroll/**").hasAnyAuthority("ADMIN", "OWNER", "BRANCH_MANAGER")
                        .requestMatchers(HttpMethod.POST, "/ai/owner-query").hasAnyAuthority("ADMIN", "OWNER")
                        .requestMatchers(HttpMethod.POST, "/ai/barber-query").hasAnyAuthority("BARBER", "ADMIN", "OWNER", "RECEPTIONIST")
                        .requestMatchers(HttpMethod.GET, "/ai/tools").authenticated()
                        .requestMatchers("/offline/**").hasAnyAuthority(
                                "BARBER", "ADMIN", "OWNER", "RECEPTIONIST", "BRANCH_MANAGER", "CASHIER")
                        .requestMatchers("/barbers/me/**").hasAuthority("BARBER")
                        .requestMatchers(HttpMethod.POST, "/inventory/procurement/**").hasAnyAuthority("ADMIN", "OWNER", "INVENTORY_MANAGER")
                        .requestMatchers("/platform/**").hasAuthority("SUPER_ADMIN")
                        .requestMatchers("/admin/**").hasAnyAuthority(
                                "ADMIN", "OWNER", "BRANCH_MANAGER", "RECEPTIONIST",
                                "INVENTORY_MANAGER", "CASHIER")
                        .requestMatchers("/audit/**").hasAnyAuthority("ADMIN", "OWNER")
                        .anyRequest().authenticated()
                )
                // Register before UsernamePasswordAuthenticationFilter (last added sits closest to it).
                .addFilterBefore(jwtAuthenticationFilter, UsernamePasswordAuthenticationFilter.class)
                .addFilterBefore(rateLimitFilter, UsernamePasswordAuthenticationFilter.class)
                .addFilterBefore(requestIdFilter, UsernamePasswordAuthenticationFilter.class)
                .addFilterAfter(orgSubscriptionEnforcementFilter, JwtAuthenticationFilter.class);

        return http.build();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration config = new CorsConfiguration();
        config.setAllowedOriginPatterns(List.of("*"));
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(List.of("*"));
        config.setAllowCredentials(true);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return source;
    }
}
