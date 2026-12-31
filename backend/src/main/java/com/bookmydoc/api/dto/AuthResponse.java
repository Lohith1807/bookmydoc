package com.bookmydoc.api.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record AuthResponse(
        String token,
        PatientProfileResponse patient,
        String recoveryCode) {

    public AuthResponse(String token, PatientProfileResponse patient) {
        this(token, patient, null);
    }
}
