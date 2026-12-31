package com.bookmydoc.api.controller;

import com.bookmydoc.api.dto.AuthResponse;
import com.bookmydoc.api.dto.ChangePasswordRequest;
import com.bookmydoc.api.dto.ForgotPasswordRequest;
import com.bookmydoc.api.dto.LoginRequest;
import com.bookmydoc.api.dto.PasswordUpdateResponse;
import com.bookmydoc.api.dto.RegisterRequest;
import com.bookmydoc.api.security.AuthenticatedPatient;
import com.bookmydoc.api.service.AuthService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/auth")
@Tag(name = "Authentication", description = "Patient registration, login, and password management")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    @Operation(summary = "Register a new patient account and receive a JWT plus one-time recovery code")
    public ResponseEntity<AuthResponse> register(@Valid @RequestBody RegisterRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED).body(authService.register(request));
    }

    @PostMapping("/login")
    @Operation(summary = "Sign in with phone and password to receive a JWT")
    public AuthResponse login(@Valid @RequestBody LoginRequest request) {
        return authService.login(request);
    }

    @PostMapping("/forgot-password")
    @Operation(summary = "Reset password using phone and one-time recovery code")
    public PasswordUpdateResponse forgotPassword(@Valid @RequestBody ForgotPasswordRequest request) {
        return authService.forgotPassword(request);
    }

    @PostMapping("/change-password")
    @Operation(summary = "Change password for the currently signed-in patient")
    public PasswordUpdateResponse changePassword(
            @Valid @RequestBody ChangePasswordRequest request,
            @AuthenticationPrincipal AuthenticatedPatient currentPatient) {
        return authService.changePassword(request, currentPatient);
    }
}
