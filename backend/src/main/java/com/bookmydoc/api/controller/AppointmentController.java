package com.bookmydoc.api.controller;

import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.CreateAppointmentRequest;
import com.bookmydoc.api.service.AppointmentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Positive;
import java.net.URI;
import java.util.List;
import org.springframework.http.ResponseEntity;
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
@Tag(name = "Appointments", description = "Book, list, and cancel patient appointments")
public class AppointmentController {

    private final AppointmentService appointmentService;

    public AppointmentController(AppointmentService appointmentService) {
        this.appointmentService = appointmentService;
    }

    @PostMapping
    @Operation(summary = "Book an appointment for a patient with a doctor")
    public ResponseEntity<AppointmentResponse> bookAppointment(@Valid @RequestBody CreateAppointmentRequest request) {
        AppointmentResponse created = appointmentService.bookAppointment(request);
        return ResponseEntity
                .created(URI.create("/appointments/" + created.id()))
                .body(created);
    }

    @GetMapping
    @Operation(summary = "List appointments for a patient by patientId or 10-digit phone")
    public List<AppointmentResponse> listAppointments(
            @RequestParam(required = false) @Positive Long patientId,
            @RequestParam(required = false) String phone) {
        return appointmentService.getAppointments(patientId, phone);
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Cancel an appointment and free its slot")
    public AppointmentResponse cancelAppointment(@PathVariable @Positive Long id) {
        return appointmentService.cancelAppointment(id);
    }
}
