package com.bookmydoc.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record LoginRequest(
        @NotBlank(message = "phone is required")
        @Pattern(regexp = "^\\d{10}$", message = "phone must be exactly 10 digits")
        String phone,
        @NotBlank(message = "password is required")
        String password) {}
