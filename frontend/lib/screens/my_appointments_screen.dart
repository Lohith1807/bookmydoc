import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/appointment.dart';
import '../providers/appointment_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_bottom_sheet.dart';
import '../widgets/state_views.dart';

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadIfAuthenticated();
      }
    });
  }

  Future<void> _loadIfAuthenticated() async {
    final token = context.read<AuthProvider>().token;
    if (token != null) {
      await context.read<AppointmentProvider>().fetchMyAppointments(token);
    }
  }

  Future<void> _openSignIn() async {
    final signedIn = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AuthBottomSheet(
        subtitle: 'Sign in to view and manage only your own appointments.',
      ),
    );
    if (signedIn == true && mounted) {
      await _loadIfAuthenticated();
    }
  }

  Future<void> _cancelAppointment(Appointment appointment) async {
    final token = context.read<AuthProvider>().token;
    if (token == null) return;
    try {
      await context
          .read<AppointmentProvider>()
          .cancel(token: token, appointmentId: appointment.id);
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

  void _logout() {
    context.read<AuthProvider>().logout();
    context.read<AppointmentProvider>().clearSession();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final provider = context.watch<AppointmentProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Appointments'),
        actions: [
          if (auth.isAuthenticated) ...[
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadIfAuthenticated,
            ),
            IconButton(
              tooltip: 'Sign Out',
              icon: const Icon(Icons.logout_rounded),
              onPressed: _logout,
            ),
          ],
        ],
      ),
      body: auth.isAuthenticated
          ? Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  color: Theme.of(context).colorScheme.primaryContainer.withAlpha(100),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_user_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Signed in as ${auth.currentPatient!.name} (${auth.currentPatient!.phone})',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _AppointmentsBody(
                    provider: provider,
                    onRetry: _loadIfAuthenticated,
                    onCancel: _cancelAppointment,
                  ),
                ),
              ],
            )
          : EmptyStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Sign in required',
              subtitle:
                  'For your privacy, appointments are visible only to the signed-in patient.',
              actionLabel: 'Sign In / Create Account',
              onAction: _openSignIn,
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
      return const LoadingStateView(message: 'Loading your appointments...');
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
        subtitle: 'Select a doctor and tap an available time slot to book.',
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
