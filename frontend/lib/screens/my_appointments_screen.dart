import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../providers/appointment_provider.dart';
import '../widgets/state_views.dart';

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final lastPhone = context.read<AppointmentProvider>().lastPhone;
    if (lastPhone != null) {
      _phoneController.text = lastPhone;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _lookupByPhone() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    await context.read<AppointmentProvider>().fetchByPhone(_phoneController.text);
  }

  Future<void> _cancelAppointment(Appointment appointment) async {
    try {
      await context.read<AppointmentProvider>().cancel(appointment.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appointment cancelled and slot freed.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to cancel: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppointmentProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('My Appointments')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Form(
              key: _formKey,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Look up by 10-digit phone',
                        hintText: 'e.g. 9876543210',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (val) {
                        final cleaned = val?.trim() ?? '';
                        if (!RegExp(r'^\d{10}$').hasMatch(cleaned)) {
                          return 'Enter 10 digits';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: FilledButton(
                      onPressed: provider.isLoadingHistory ? null : _lookupByPhone,
                      child: const Text('Load'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _AppointmentsBody(
              provider: provider,
              onRetry: _lookupByPhone,
              onCancel: _cancelAppointment,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentsBody extends StatelessWidget {
  const _AppointmentsBody({
    required this.provider,
    required this.onRetry,
    required this.onCancel,
  });

  final AppointmentProvider provider;
  final VoidCallback onRetry;
  final ValueChanged<Appointment> onCancel;

  @override
  Widget build(BuildContext context) {
    if (provider.isLoadingHistory) {
      return const LoadingStateView(message: 'Loading appointments...');
    }
    if (provider.historyError != null) {
      return ErrorStateView(
        message: provider.historyError!,
        onRetry: onRetry,
      );
    }
    if (provider.appointments.isEmpty) {
      return const EmptyStateView(
        icon: Icons.event_available_rounded,
        title: 'No appointments yet',
        subtitle:
            'Book a slot with a doctor or enter your 10-digit phone number above.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: provider.appointments.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = provider.appointments[index];
        final scheme = Theme.of(context).colorScheme;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.doctorName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    Chip(
                      label: Text(item.status),
                      backgroundColor: item.isBooked
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHighest,
                    ),
                  ],
                ),
                Text('${item.doctorSpecialty} • ₹${item.fee.toStringAsFixed(0)}'),
                const SizedBox(height: 6),
                Text('${item.datePart} at ${item.timePart}'),
                Text('Patient: ${item.patientName} (${item.patientPhone})'),
                if (item.reason != null && item.reason!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('Reason: ${item.reason}'),
                ],
                if (item.isBooked) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => onCancel(item),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Cancel Appointment'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
