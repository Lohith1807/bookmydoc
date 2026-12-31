package com.bookmydoc.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record ForgotPasswordRequest(
        @NotBlank(message = "phone is required")
        @Pattern(regexp = "^\\d{10}$", message = "phone must be exactly 10 digits")
        String phone,
        @NotBlank(message = "recoveryCode is required")
        String recoveryCode,
        @NotBlank(message = "newPassword is required")
        @Size(min = 6, max = 128, message = "newPassword must be between 6 and 128 characters")
        String newPassword) {}
