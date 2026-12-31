import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/doctor.dart';
import '../models/time_slot.dart';
import '../providers/appointment_provider.dart';
import '../providers/auth_provider.dart';

class BookingBottomSheet extends StatefulWidget {
  const BookingBottomSheet({
    super.key,
    required this.doctor,
    required this.slot,
  });

  final Doctor doctor;
  final TimeSlot slot;

  @override
  State<BookingBottomSheet> createState() => _BookingBottomSheetState();
}

class _BookingBottomSheetState extends State<BookingBottomSheet> {
  final _reasonController = TextEditingController();

  bool _isSubmitting = false;
  String? _submitError;
  Appointment? _confirmedAppointment;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = context.read<AuthProvider>().token;
    if (token == null) {
      setState(() => _submitError = 'Session expired. Please sign in again.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      final created = await context.read<AppointmentProvider>().book(
            token: token,
            doctorId: widget.doctor.id,
            appointmentTime: widget.slot.appointmentTime,
            reason: _reasonController.text,
          );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _confirmedAppointment = created;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final patient = context.watch<AuthProvider>().currentPatient;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: _confirmedAppointment != null
            ? _SuccessContent(
                appointment: _confirmedAppointment!,
                onDone: () => Navigator.of(context).pop(true),
              )
            : _ConfirmContent(
                doctor: widget.doctor,
                slot: widget.slot,
                patientName: patient?.name ?? '',
                patientPhone: patient?.phone ?? '',
                reasonController: _reasonController,
                isSubmitting: _isSubmitting,
                submitError: _submitError,
                onSubmit: _submit,
              ),
      ),
    );
  }
}

class _ConfirmContent extends StatelessWidget {
  const _ConfirmContent({
    required this.doctor,
    required this.slot,
    required this.patientName,
    required this.patientPhone,
    required this.reasonController,
    required this.isSubmitting,
    required this.submitError,
    required this.onSubmit,
  });

  final Doctor doctor;
  final TimeSlot slot;
  final String patientName;
  final String patientPhone;
  final TextEditingController reasonController;
  final bool isSubmitting;
  final String? submitError;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Confirm Appointment',
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.primaryContainer.withAlpha(115),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                doctor.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${doctor.specialty}  •  ₹${doctor.fee.toStringAsFixed(0)}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.calendar_today_rounded, size: 15, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text('${slot.date} at ${slot.time}',
                      style: theme.textTheme.labelLarge),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.person_outline_rounded, size: 15, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text('$patientName ($patientPhone)',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: reasonController,
          enabled: !isSubmitting,
          maxLines: 2,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Reason for Visit (Optional)',
            hintText: 'Briefly describe your symptoms or query',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
        if (submitError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              submitError!,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: isSubmitting ? null : onSubmit,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: isSubmitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Confirm Booking'),
        ),
      ],
    );
  }
}

class _SuccessContent extends StatelessWidget {
  const _SuccessContent({
    required this.appointment,
    required this.onDone,
  });

  final Appointment appointment;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        CircleAvatar(
          radius: 32,
          backgroundColor: scheme.primaryContainer,
          child: Icon(Icons.check_rounded, size: 36, color: scheme.primary),
        ),
        const SizedBox(height: 16),
        Text(
          'Appointment Confirmed!',
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          '${appointment.doctorName} on ${appointment.datePart} at ${appointment.timePart}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Patient: ${appointment.patientName} (${appointment.patientPhone})',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onDone,
            child: const Text('Done'),
          ),
        ),
      ],
    );
  }
}
