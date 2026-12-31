package com.bookmydoc.api.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record PasswordUpdateResponse(
        String message,
        String recoveryCode) {}
