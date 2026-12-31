package com.bookmydoc.api.service;

import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.CreateAppointmentRequest;
import com.bookmydoc.api.exception.BadRequestException;
import com.bookmydoc.api.exception.ForbiddenException;
import com.bookmydoc.api.exception.ResourceNotFoundException;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.AppointmentRepository;
import com.bookmydoc.api.repository.DoctorRepository;
import com.bookmydoc.api.repository.PatientRepository;
import com.bookmydoc.api.security.AuthenticatedPatient;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AppointmentService {

    private final AppointmentRepository appointmentRepository;
    private final DoctorRepository doctorRepository;
    private final PatientRepository patientRepository;
    private final Clock clock;

    public AppointmentService(
            AppointmentRepository appointmentRepository,
            DoctorRepository doctorRepository,
            PatientRepository patientRepository,
            Clock clock) {
        this.appointmentRepository = appointmentRepository;
        this.doctorRepository = doctorRepository;
        this.patientRepository = patientRepository;
        this.clock = clock;
    }

    @Transactional
    public AppointmentResponse bookAppointment(
            CreateAppointmentRequest request,
            AuthenticatedPatient currentPatient) {
        if (request.patientId() != null && !request.patientId().equals(currentPatient.id())) {
            throw new ForbiddenException("Cannot book an appointment on behalf of another patient");
        }

        LocalDateTime now = LocalDateTime.now(clock);
        if (!request.appointmentTime().isAfter(now)) {
            throw new BadRequestException("Appointment time must be in the future");
        }

        // Acquire row-level pessimistic write lock on doctor so concurrent bookings
        // for the same doctor serialize cleanly inside the transaction boundary.
        Doctor doctor = doctorRepository.findByIdForUpdate(request.doctorId())
                .orElseThrow(() -> new ResourceNotFoundException("Doctor not found with id: " + request.doctorId()));

        Patient patient = patientRepository.findById(currentPatient.id())
                .orElseThrow(() -> new ResourceNotFoundException("Patient not found with id: " + currentPatient.id()));

        boolean alreadyBooked = appointmentRepository.existsByDoctorIdAndAppointmentTimeAndStatus(
                doctor.getId(),
                request.appointmentTime(),
                AppointmentStatus.BOOKED);
        if (alreadyBooked) {
            throw new SlotConflictException("Doctor already has an appointment at this time");
        }

        String sanitizedReason = request.reason() == null || request.reason().isBlank()
                ? null
                : request.reason().trim();

        Appointment appointment = new Appointment(doctor, patient, request.appointmentTime(), sanitizedReason);
        try {
            Appointment saved = appointmentRepository.saveAndFlush(appointment);
            return toResponse(saved);
        } catch (DataIntegrityViolationException ex) {
            throw new SlotConflictException("Doctor already has an appointment at this time");
        }
    }

    @Transactional(readOnly = true)
    public List<AppointmentResponse> getAppointments(
            Long patientId,
            String phone,
            AuthenticatedPatient currentPatient) {
        if (patientId != null && !patientId.equals(currentPatient.id())) {
            throw new ForbiddenException("You can only view your own appointments");
        }
        if (phone != null && !phone.isBlank() && !phone.trim().equals(currentPatient.phone())) {
            throw new ForbiddenException("You can only view your own appointments");
        }

        return appointmentRepository.findByPatientIdOrderByAppointmentTimeDesc(currentPatient.id())
                .stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional
    public AppointmentResponse cancelAppointment(Long appointmentId, AuthenticatedPatient currentPatient) {
        Appointment appointment = appointmentRepository.findWithDetailsById(appointmentId)
                .orElseThrow(() -> new ResourceNotFoundException("Appointment not found with id: " + appointmentId));
        if (!appointment.getPatient().getId().equals(currentPatient.id())) {
            throw new ForbiddenException("You can only cancel your own appointments");
        }
        appointment.cancel();
        Appointment saved = appointmentRepository.save(appointment);
        return toResponse(saved);
    }

    private AppointmentResponse toResponse(Appointment appointment) {
        return new AppointmentResponse(
                appointment.getId(),
                appointment.getDoctor().getId(),
                appointment.getDoctor().getName(),
                appointment.getDoctor().getSpecialty(),
                appointment.getDoctor().getConsultationFee(),
                appointment.getPatient().getId(),
                appointment.getPatient().getName(),
                appointment.getPatient().getPhone(),
                appointment.getAppointmentTime(),
                appointment.getStatus(),
                appointment.getReason(),
                appointment.getCreatedAt());
    }
}
