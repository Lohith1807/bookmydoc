package com.bookmydoc.api.service;

import com.bookmydoc.api.dto.AppointmentResponse;
import com.bookmydoc.api.dto.CreateAppointmentRequest;
import com.bookmydoc.api.exception.BadRequestException;
import com.bookmydoc.api.exception.ResourceNotFoundException;
import com.bookmydoc.api.exception.SlotConflictException;
import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.model.Patient;
import com.bookmydoc.api.repository.AppointmentRepository;
import com.bookmydoc.api.repository.DoctorRepository;
import com.bookmydoc.api.repository.PatientRepository;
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
    public AppointmentResponse bookAppointment(CreateAppointmentRequest request) {
        validatePatientIdentifier(request);

        LocalDateTime now = LocalDateTime.now(clock);
        if (!request.appointmentTime().isAfter(now)) {
            throw new BadRequestException("Appointment time must be in the future");
        }

        // Acquire row-level pessimistic write lock on doctor so concurrent bookings
        // for the same doctor serialize cleanly inside the transaction boundary.
        Doctor doctor = doctorRepository.findByIdForUpdate(request.doctorId())
                .orElseThrow(() -> new ResourceNotFoundException("Doctor not found with id: " + request.doctorId()));

        Patient patient = resolvePatient(request);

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
    public List<AppointmentResponse> getAppointments(Long patientId, String phone) {
        if (patientId == null && (phone == null || phone.isBlank())) {
            throw new BadRequestException("Either patientId or phone query parameter is required");
        }

        if (patientId != null) {
            if (!patientRepository.existsById(patientId)) {
                throw new ResourceNotFoundException("Patient not found with id: " + patientId);
            }
            return appointmentRepository.findByPatientIdOrderByAppointmentTimeDesc(patientId)
                    .stream()
                    .map(this::toResponse)
                    .toList();
        }

        String normalizedPhone = phone.trim();
        if (!normalizedPhone.matches("^\\d{10}$")) {
            throw new BadRequestException("phone must be exactly 10 digits");
        }
        return appointmentRepository.findByPatientPhoneOrderByAppointmentTimeDesc(normalizedPhone)
                .stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional
    public AppointmentResponse cancelAppointment(Long appointmentId) {
        Appointment appointment = appointmentRepository.findWithDetailsById(appointmentId)
                .orElseThrow(() -> new ResourceNotFoundException("Appointment not found with id: " + appointmentId));
        appointment.cancel();
        Appointment saved = appointmentRepository.save(appointment);
        return toResponse(saved);
    }

    private void validatePatientIdentifier(CreateAppointmentRequest request) {
        if (request.patientId() != null) {
            return;
        }
        boolean hasName = request.patientName() != null && !request.patientName().isBlank();
        boolean hasPhone = request.patientPhone() != null && !request.patientPhone().isBlank();
        if (!hasName || !hasPhone) {
            throw new BadRequestException("Provide either patientId or both patientName and patientPhone");
        }
    }

    private Patient resolvePatient(CreateAppointmentRequest request) {
        if (request.patientId() != null) {
            return patientRepository.findById(request.patientId())
                    .orElseThrow(() -> new ResourceNotFoundException("Patient not found with id: " + request.patientId()));
        }

        String trimmedName = request.patientName().trim();
        String trimmedPhone = request.patientPhone().trim();
        return patientRepository.findByPhone(trimmedPhone)
                .map(existing -> {
                    if (!existing.getName().equals(trimmedName)) {
                        existing.setName(trimmedName);
                    }
                    return existing;
                })
                .orElseGet(() -> patientRepository.save(new Patient(trimmedName, trimmedPhone, null)));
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
