package com.bookmydoc.api.service;

import com.bookmydoc.api.dto.AuthResponse;
import com.bookmydoc.api.dto.ChangePasswordRequest;
import com.bookmydoc.api.dto.ForgotPasswordRequest;
import com.bookmydoc.api.dto.LoginRequest;
import com.bookmydoc.api.dto.PasswordUpdateResponse;
import com.bookmydoc.api.dto.PatientProfileResponse;
import com.bookmydoc.api.dto.RegisterRequest;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.exception.UnauthorizedException;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.PatientRepository;
import com.bookmydoc.api.security.AuthenticatedPatient;
import com.bookmydoc.api.security.JwtService;
import java.security.SecureRandom;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

    private static final String RECOVERY_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final SecureRandom RANDOM = new SecureRandom();

    private final PatientRepository patientRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthService(
            PatientRepository patientRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService) {
        this.patientRepository = patientRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        String name = request.name().trim();
        String phone = request.phone().trim();

        if (patientRepository.findByPhone(phone).isPresent()) {
            throw new SlotConflictException("An account with this phone number already exists. Please sign in.");
        }

        String recoveryCode = generateRecoveryCode();
        Patient patient = new Patient(name, phone, null);
        patient.setPasswordHash(passwordEncoder.encode(request.password()));
        patient.setRecoveryCodeHash(passwordEncoder.encode(recoveryCode));
        Patient saved = patientRepository.save(patient);

        return issueAuthResponse(saved, recoveryCode);
    }

    @Transactional(readOnly = true)
    public AuthResponse login(LoginRequest request) {
        String phone = request.phone().trim();
        Patient patient = patientRepository.findByPhone(phone)
                .filter(p -> p.getPasswordHash() != null
                        && passwordEncoder.matches(request.password(), p.getPasswordHash()))
                .orElseThrow(() -> new UnauthorizedException("Invalid phone number or password"));

        return issueAuthResponse(patient, null);
    }

    @Transactional
    public PasswordUpdateResponse forgotPassword(ForgotPasswordRequest request) {
        String phone = request.phone().trim();
        String normalizedCode = request.recoveryCode().trim().toUpperCase();
        Patient patient = patientRepository.findByPhone(phone)
                .filter(p -> p.getRecoveryCodeHash() != null
                        && passwordEncoder.matches(normalizedCode, p.getRecoveryCodeHash()))
                .orElseThrow(() -> new UnauthorizedException("Invalid phone number or recovery code"));

        String nextRecoveryCode = generateRecoveryCode();
        patient.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        patient.setRecoveryCodeHash(passwordEncoder.encode(nextRecoveryCode));
        patientRepository.save(patient);

        return new PasswordUpdateResponse(
                "Password updated successfully. Please save your new recovery code.",
                nextRecoveryCode);
    }

    @Transactional
    public PasswordUpdateResponse changePassword(
            ChangePasswordRequest request,
            AuthenticatedPatient currentPatient) {
        Patient patient = patientRepository.findById(currentPatient.id())
                .filter(p -> p.getPasswordHash() != null
                        && passwordEncoder.matches(request.currentPassword(), p.getPasswordHash()))
                .orElseThrow(() -> new UnauthorizedException("Current password is incorrect"));

        patient.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        patientRepository.save(patient);

        return new PasswordUpdateResponse("Password updated successfully", null);
    }

    private AuthResponse issueAuthResponse(Patient patient, String recoveryCode) {
        var principal = new AuthenticatedPatient(patient.getId(), patient.getName(), patient.getPhone());
        String token = jwtService.issueToken(principal);
        var profile = new PatientProfileResponse(patient.getId(), patient.getName(), patient.getPhone());
        return new AuthResponse(token, profile, recoveryCode);
    }

    private String generateRecoveryCode() {
        StringBuilder sb = new StringBuilder(8);
        for (int i = 0; i < 8; i++) {
            sb.append(RECOVERY_ALPHABET.charAt(RANDOM.nextInt(RECOVERY_ALPHABET.length())));
        }
        return sb.toString();
    }
}
