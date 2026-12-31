import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/doctor.dart';
import '../models/time_slot.dart';
import '../providers/auth_provider.dart';
import '../providers/doctor_detail_provider.dart';
import '../providers/doctor_provider.dart';
import '../services/api_client.dart';
import '../widgets/auth_bottom_sheet.dart';
import '../widgets/booking_bottom_sheet.dart';
import '../widgets/state_views.dart';

class DoctorDetailScreen extends StatelessWidget {
  const DoctorDetailScreen({
    super.key,
    required this.initialDoctor,
  });

  final Doctor initialDoctor;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<DoctorDetailProvider>(
      create: (context) =>
          DoctorDetailProvider(api: context.read<BookMyDocApi>())
            ..loadDoctor(initialDoctor.id),
      child: _DoctorDetailView(initialDoctor: initialDoctor),
    );
  }
}

class _DoctorDetailView extends StatelessWidget {
  const _DoctorDetailView({required this.initialDoctor});

  final Doctor initialDoctor;

  Future<void> _openBookingSheet(
    BuildContext context,
    Doctor doctor,
    TimeSlot slot,
  ) async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      final signedIn = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const AuthBottomSheet(
          subtitle: 'Sign in or create a patient account to book this slot.',
        ),
      );
      if (signedIn != true || !context.mounted) return;
    }

    final detailProvider = context.read<DoctorDetailProvider>();
    final booked = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BookingBottomSheet(doctor: doctor, slot: slot),
    );
    if (booked == true) {
      detailProvider.markSlotBooked(slot.appointmentTime, booked: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DoctorDetailProvider>();
    final doctor = provider.doctor ?? initialDoctor;

    return Scaffold(
      appBar: AppBar(
        title: Text(doctor.name),
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.loadDoctor(initialDoctor.id),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _DoctorHeaderCard(doctor: doctor),
            const SizedBox(height: 20),
            Text(
              'Available Time Slots',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            _SlotsSection(
              provider: provider,
              doctor: doctor,
              onSlotTap: (slot) => _openBookingSheet(context, doctor, slot),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoctorHeaderCard extends StatelessWidget {
  const _DoctorHeaderCard({required this.doctor});

  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Hero(
              tag: 'doctor-avatar-${doctor.id}',
              child: CircleAvatar(
                radius: 32,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  Icons.medical_services_rounded,
                  size: 32,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    doctor.specialty,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _MetricPill(
                        icon: Icons.work_outline_rounded,
                        label: '${doctor.experienceYears} years experience',
                      ),
                      _MetricPill(
                        icon: Icons.currency_rupee_rounded,
                        label: '${doctor.fee.toStringAsFixed(0)} consultation fee',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _SlotsSection extends StatelessWidget {
  const _SlotsSection({
    required this.provider,
    required this.doctor,
    required this.onSlotTap,
  });

  final DoctorDetailProvider provider;
  final Doctor doctor;
  final ValueChanged<TimeSlot> onSlotTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: _buildSlots(context),
    );
  }

  Widget _buildSlots(BuildContext context) {
    switch (provider.state) {
      case LoadState.loading:
        return const Padding(
          key: ValueKey('slots-loading'),
          padding: EdgeInsets.symmetric(vertical: 40),
          child: LoadingStateView(message: 'Loading schedule...'),
        );
      case LoadState.error:
        return Padding(
          key: const ValueKey('slots-error'),
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: ErrorStateView(
            message: provider.errorMessage ?? 'Could not load slots.',
            onRetry: () => provider.loadDoctor(doctor.id),
          ),
        );
      case LoadState.empty:
        return const Padding(
          key: ValueKey('slots-empty'),
          padding: EdgeInsets.symmetric(vertical: 24),
          child: EmptyStateView(
            icon: Icons.event_busy_rounded,
            title: 'No upcoming slots',
            subtitle: 'This doctor currently has no scheduled appointment slots.',
          ),
        );
      case LoadState.loaded:
        final entries = provider.groupedSlots.entries.toList(growable: false);
        return Column(
          key: const ValueKey('slots-loaded'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!provider.hasAvailableSlot)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'All upcoming slots for this doctor are currently booked.',
                      ),
                    ),
                  ],
                ),
              ),
            for (final entry in entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Text(
                  entry.key,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final slot in entry.value)
                    _SlotChip(
                      slot: slot,
                      onTap: slot.booked ? null : () => onSlotTap(slot),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
    }
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({required this.slot, required this.onTap});

  final TimeSlot slot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (slot.booked) {
      return Tooltip(
        message: 'Already booked',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withAlpha(150),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_clock_rounded, size: 16, color: scheme.outline),
              const SizedBox(width: 6),
              Text(
                '${slot.time} • Booked',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.outline,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.schedule_rounded, size: 18),
      label: Text(slot.time),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
