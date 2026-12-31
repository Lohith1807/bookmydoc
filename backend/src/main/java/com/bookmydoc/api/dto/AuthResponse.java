package com.bookmydoc.api.dto;

public record AuthResponse(
        String token,
        PatientProfileResponse patient) {}
