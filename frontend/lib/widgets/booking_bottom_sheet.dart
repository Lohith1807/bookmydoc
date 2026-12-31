import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../models/doctor.dart';
import '../models/time_slot.dart';
import '../providers/appointment_provider.dart';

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
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _reasonController = TextEditingController();

  bool _isSubmitting = false;
  String? _submitError;
  Appointment? _confirmedAppointment;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      final created = await context.read<AppointmentProvider>().book(
            doctorId: widget.doctor.id,
            patientName: _nameController.text,
            patientPhone: _phoneController.text,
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: _confirmedAppointment != null
            ? _SuccessContent(
                appointment: _confirmedAppointment!,
                onDone: () => Navigator.of(context).pop(true),
              )
            : _FormContent(
                formKey: _formKey,
                doctor: widget.doctor,
                slot: widget.slot,
                nameController: _nameController,
                phoneController: _phoneController,
                reasonController: _reasonController,
                isSubmitting: _isSubmitting,
                submitError: _submitError,
                onSubmit: _submit,
              ),
      ),
    );
  }
}

class _FormContent extends StatelessWidget {
  const _FormContent({
    required this.formKey,
    required this.doctor,
    required this.slot,
    required this.nameController,
    required this.phoneController,
    required this.reasonController,
    required this.isSubmitting,
    required this.submitError,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final Doctor doctor;
  final TimeSlot slot;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController reasonController;
  final bool isSubmitting;
  final String? submitError;
  final VoidCallback onSubmit;

  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Patient name is required';
    }
    if (value.trim().length < 2) {
      return 'Enter a valid full name';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final cleaned = value?.trim() ?? '';
    if (cleaned.isEmpty) {
      return 'Phone number is required';
    }
    if (!RegExp(r'^\d{10}$').hasMatch(cleaned)) {
      return 'Enter a valid 10-digit phone number';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Form(
      key: formKey,
      child: Column(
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
              color: scheme.primaryContainer.withValues(alpha: 0.45),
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
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: nameController,
            enabled: !isSubmitting,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Patient Name *',
              hintText: 'e.g. Aarav Sharma',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            validator: validateName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: phoneController,
            enabled: !isSubmitting,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            decoration: const InputDecoration(
              labelText: 'Phone Number *',
              hintText: '10-digit mobile number',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: validatePhone,
          ),
          const SizedBox(height: 12),
          TextFormField(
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
      ),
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
