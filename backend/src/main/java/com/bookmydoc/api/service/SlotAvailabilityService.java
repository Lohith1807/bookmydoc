package com.bookmydoc.api.service;

import com.bookmydoc.api.dto.TimeSlotResponse;
import com.bookmydoc.api.model.Appointment;
import com.bookmydoc.api.model.AppointmentStatus;
import com.bookmydoc.api.model.Doctor;
import com.bookmydoc.api.repository.AppointmentRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import org.springframework.stereotype.Service;

@Service
public class SlotAvailabilityService {

    private static final List<LocalTime> DAILY_SLOT_TEMPLATE = List.of(
            LocalTime.of(10, 0),
            LocalTime.of(10, 30),
            LocalTime.of(14, 0),
            LocalTime.of(14, 30));
    private static final int HORIZON_DAYS = 3;
    private static final DateTimeFormatter TIME_FORMATTER = DateTimeFormatter.ofPattern("HH:mm");

    private final AppointmentRepository appointmentRepository;
    private final Clock clock;

    public SlotAvailabilityService(AppointmentRepository appointmentRepository, Clock clock) {
        this.appointmentRepository = appointmentRepository;
        this.clock = clock;
    }

    public List<TimeSlotResponse> buildUpcomingSlots(Doctor doctor) {
        if (!doctor.isAcceptsBookings()) {
            return List.of();
        }
        LocalDate startDate = LocalDate.now(clock).plusDays(1);
        LocalDate endDate = startDate.plusDays(HORIZON_DAYS - 1);
        return buildSlotsInRange(doctor.getId(), startDate, endDate, false);
    }

    public List<TimeSlotResponse> findFreeSlotsForDate(Doctor doctor, LocalDate date) {
        LocalDate today = LocalDate.now(clock);
        if (!doctor.isAcceptsBookings() || date.isBefore(today)) {
            return List.of();
        }
        return buildSlotsInRange(doctor.getId(), date, date, true);
    }

    private List<TimeSlotResponse> buildSlotsInRange(
            Long doctorId,
            LocalDate startDate,
            LocalDate endDate,
            boolean freeOnly) {
        LocalDateTime rangeStart = startDate.atStartOfDay();
        LocalDateTime rangeEnd = endDate.atTime(LocalTime.MAX);

        List<Appointment> bookedAppointments = appointmentRepository
                .findByDoctorIdAndStatusAndAppointmentTimeBetweenOrderByAppointmentTimeAsc(
                        doctorId, AppointmentStatus.BOOKED, rangeStart, rangeEnd);

        // O(1) lookup for booked timestamps and TreeSet for sorted chronological merge.
        Set<LocalDateTime> bookedTimes = HashSet.newHashSet(bookedAppointments.size());
        TreeSet<LocalDateTime> orderedSlotTimes = new TreeSet<>();

        for (Appointment appointment : bookedAppointments) {
            LocalDateTime time = appointment.getAppointmentTime();
            bookedTimes.add(time);
            if (!freeOnly) {
                orderedSlotTimes.add(time);
            }
        }

        LocalDateTime now = LocalDateTime.now(clock);
        for (LocalDate d = startDate; !d.isAfter(endDate); d = d.plusDays(1)) {
            for (LocalTime slotTime : DAILY_SLOT_TEMPLATE) {
                LocalDateTime candidate = LocalDateTime.of(d, slotTime);
                if (candidate.isAfter(now)) {
                    orderedSlotTimes.add(candidate);
                }
            }
        }

        List<TimeSlotResponse> result = new ArrayList<>(orderedSlotTimes.size());
        for (LocalDateTime slot : orderedSlotTimes) {
            boolean isBooked = bookedTimes.contains(slot);
            if (freeOnly && isBooked) {
                continue;
            }
            result.add(new TimeSlotResponse(
                    slot.toLocalDate().toString(),
                    slot.toLocalTime().format(TIME_FORMATTER),
                    slot,
                    isBooked));
        }
        return result;
    }
}
