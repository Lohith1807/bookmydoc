package com.bookmydoc.api.controller;

import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.CreateAppointmentRequest;
import com.bookmydoc.api.security.AuthenticatedPatient;
import com.bookmydoc.api.service.AppointmentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Positive;
import java.net.URI;
import java.util.List;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/appointments")
@Tag(name = "Appointments", description = "Book, list, and cancel the authenticated patient's appointments")
public class AppointmentController {

    private final AppointmentService appointmentService;

    public AppointmentController(AppointmentService appointmentService) {
        this.appointmentService = appointmentService;
    }

    @PostMapping
    @Operation(summary = "Book an appointment for the authenticated patient")
    public ResponseEntity<AppointmentResponse> bookAppointment(
            @Valid @RequestBody CreateAppointmentRequest request,
            @AuthenticationPrincipal AuthenticatedPatient currentPatient) {
        AppointmentResponse created = appointmentService.bookAppointment(request, currentPatient);
        return ResponseEntity
                .created(URI.create("/appointments/" + created.id()))
                .body(created);
    }

    @GetMapping
    @Operation(summary = "List appointments belonging to the authenticated patient")
    public List<AppointmentResponse> listAppointments(
            @RequestParam(required = false) @Positive Long patientId,
            @RequestParam(required = false) String phone,
            @AuthenticationPrincipal AuthenticatedPatient currentPatient) {
        return appointmentService.getAppointments(patientId, phone, currentPatient);
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Cancel an appointment owned by the authenticated patient")
    public AppointmentResponse cancelAppointment(
            @PathVariable @Positive Long id,
            @AuthenticationPrincipal AuthenticatedPatient currentPatient) {
        return appointmentService.cancelAppointment(id, currentPatient);
    }
}
