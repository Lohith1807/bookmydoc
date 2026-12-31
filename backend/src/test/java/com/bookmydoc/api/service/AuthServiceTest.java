package com.bookmydoc.api.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import com.bookmydoc.api.dto.AuthResponse;
import com.bookmydoc.api.dto.ChangePasswordRequest;
import com.bookmydoc.api.dto.ForgotPasswordRequest;
import com.bookmydoc.api.dto.LoginRequest;
import com.bookmydoc.api.dto.RegisterRequest;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.exception.UnauthorizedException;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.PatientRepository;
import com.bookmydoc.api.security.AuthenticatedPatient;
import com.bookmydoc.api.security.JwtService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.env.MockEnvironment;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    private static final Clock FIXED_CLOCK =
            Clock.fixed(Instant.parse("2027-01-01T09:00:00Z"), ZoneOffset.UTC);

    @Mock
    private PatientRepository patientRepository;

    private PasswordEncoder passwordEncoder;
    private JwtService jwtService;
    private AuthService authService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder();
        jwtService = new JwtService("", 3600, new MockEnvironment(), new ObjectMapper(), FIXED_CLOCK);
        authService = new AuthService(patientRepository, passwordEncoder, jwtService);
    }

    @Test
    @DisplayName("Should register new patient, hash password, and return JWT + recovery code")
    void shouldRegisterAndIssueJwt() {
        when(patientRepository.findByPhone("9123456789")).thenReturn(Optional.empty());
        when(patientRepository.save(any(Patient.class))).thenAnswer(inv -> {
            Patient p = inv.getArgument(0);
            p.setId(55L);
            return p;
        });

        AuthResponse response = authService.register(new RegisterRequest("Maya Rao", "9123456789", "secret123"));

        assertThat(response.patient().id()).isEqualTo(55L);
        assertThat(response.patient().phone()).isEqualTo("9123456789");
        assertThat(response.recoveryCode()).hasSize(8);
        var verified = jwtService.verifyToken(response.token());
        assertThat(verified).isPresent();
        assertThat(verified.get().id()).isEqualTo(55L);
    }

    @Test
    @DisplayName("Should reject registering a phone number that already exists")
    void shouldRejectDuplicatePhoneRegistration() {
        Patient existing = new Patient("Aarav Sharma", "9876543210", null);
        existing.setId(1L);
        when(patientRepository.findByPhone("9876543210")).thenReturn(Optional.of(existing));

        assertThatThrownBy(() -> authService.register(new RegisterRequest("Imposter", "9876543210", "secret123")))
                .isInstanceOf(SlotConflictException.class);
    }

    @Test
    @DisplayName("Should authenticate valid credentials and reject wrong password")
    void shouldAuthenticateAndRejectWrongPassword() {
        Patient existing = new Patient("Maya Rao", "9123456789", null);
        existing.setId(55L);
        existing.setPasswordHash(passwordEncoder.encode("secret123"));
        when(patientRepository.findByPhone("9123456789")).thenReturn(Optional.of(existing));

        AuthResponse loginOk = authService.login(new LoginRequest("9123456789", "secret123"));
        assertThat(jwtService.verifyToken(loginOk.token())).isPresent();

        assertThatThrownBy(() -> authService.login(new LoginRequest("9123456789", "wrongpass")))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    @DisplayName("Should reset password with valid recovery code and rotate code")
    void shouldResetPasswordWithRecoveryCode() {
        Patient existing = new Patient("Maya Rao", "9123456789", null);
        existing.setId(55L);
        existing.setPasswordHash(passwordEncoder.encode("oldpass123"));
        existing.setRecoveryCodeHash(passwordEncoder.encode("ABCD1234"));
        when(patientRepository.findByPhone("9123456789")).thenReturn(Optional.of(existing));
        when(patientRepository.save(existing)).thenReturn(existing);

        var res = authService.forgotPassword(new ForgotPasswordRequest("9123456789", "abcd1234", "newpass123"));

        assertThat(res.recoveryCode()).isNotEqualTo("ABCD1234").hasSize(8);
        assertThat(passwordEncoder.matches("newpass123", existing.getPasswordHash())).isTrue();

        assertThatThrownBy(() -> authService.forgotPassword(
                new ForgotPasswordRequest("9123456789", "WRONGCOD", "hacked123")))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    @DisplayName("Should change password when authenticated user supplies correct current password")
    void shouldChangePasswordForAuthenticatedPatient() {
        Patient existing = new Patient("Maya Rao", "9123456789", null);
        existing.setId(55L);
        existing.setPasswordHash(passwordEncoder.encode("oldpass123"));
        when(patientRepository.findById(55L)).thenReturn(Optional.of(existing));
        when(patientRepository.save(existing)).thenReturn(existing);

        var principal = new AuthenticatedPatient(55L, "Maya Rao", "9123456789");
        authService.changePassword(new ChangePasswordRequest("oldpass123", "betterPass9"), principal);

        assertThat(passwordEncoder.matches("betterPass9", existing.getPasswordHash())).isTrue();
    }
}
