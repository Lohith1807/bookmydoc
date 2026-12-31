package com.bookmydoc.api.service;

import com.bookmydoc.api.dto.AuthResponse;
import com.bookmydoc.api.dto.LoginRequest;
import com.bookmydoc.api.dto.PatientProfileResponse;
import com.bookmydoc.api.dto.RegisterRequest;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.exception.UnauthorizedException;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.PatientRepository;
import com.bookmydoc.api.security.AuthenticatedPatient;
import com.bookmydoc.api.security.JwtService;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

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

        Patient patient = new Patient(name, phone, null);
        patient.setPasswordHash(passwordEncoder.encode(request.password()));
        Patient saved = patientRepository.save(patient);

        return issueAuthResponse(saved);
    }

    @Transactional(readOnly = true)
    public AuthResponse login(LoginRequest request) {
        String phone = request.phone().trim();
        Patient patient = patientRepository.findByPhone(phone)
                .filter(p -> p.getPasswordHash() != null
                        && passwordEncoder.matches(request.password(), p.getPasswordHash()))
                .orElseThrow(() -> new UnauthorizedException("Invalid phone number or password"));

        return issueAuthResponse(patient);
    }

    private AuthResponse issueAuthResponse(Patient patient) {
        var principal = new AuthenticatedPatient(patient.getId(), patient.getName(), patient.getPhone());
        String token = jwtService.issueToken(principal);
        var profile = new PatientProfileResponse(patient.getId(), patient.getName(), patient.getPhone());
        return new AuthResponse(token, profile);
    }
}
