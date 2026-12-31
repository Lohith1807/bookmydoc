import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/doctor.dart';
import '../providers/appointment_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/doctor_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/page_transitions.dart';
import '../widgets/auth_bottom_sheet.dart';
import '../widgets/doctor_card.dart';
import '../widgets/state_views.dart';
import 'doctor_detail_screen.dart';
import 'my_appointments_screen.dart';

class DoctorListScreen extends StatefulWidget {
  const DoctorListScreen({super.key});

  @override
  State<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends State<DoctorListScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final provider = context.read<DoctorProvider>();
        if (provider.state != LoadState.loaded) {
          provider.loadDoctors();
        }
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openDoctorDetail(Doctor doctor) {
    Navigator.of(context).push(
      smoothPageRoute<void>(DoctorDetailScreen(initialDoctor: doctor)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final doctorProvider = context.watch<DoctorProvider>();
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('BookMyDOC'),
        actions: [
          IconButton(
            tooltip: authProvider.isAuthenticated
                ? 'Signed in as ${authProvider.currentPatient!.name} (Tap to Sign Out)'
                : 'Patient Sign In',
            icon: Icon(
              authProvider.isAuthenticated
                  ? Icons.account_circle_rounded
                  : Icons.login_rounded,
            ),
            onPressed: () async {
              if (authProvider.isAuthenticated) {
                authProvider.logout();
                context.read<AppointmentProvider>().clearSession();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Signed out')),
                );
              } else {
                await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => const AuthBottomSheet(),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'My Appointments',
            icon: const Icon(Icons.event_note_rounded),
            onPressed: () {
              Navigator.of(context).push(
                smoothPageRoute<void>(const MyAppointmentsScreen()),
              );
            },
          ),
          IconButton(
            tooltip: themeProvider.isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(
              themeProvider.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            onPressed: themeProvider.toggleTheme,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => doctorProvider.updateSearchQuery(value),
              decoration: InputDecoration(
                hintText: 'Search doctors by name...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: doctorProvider.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          doctorProvider.updateSearchQuery('', immediate: true);
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: doctorProvider.specialties.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final specialty = doctorProvider.specialties[index];
                final selected = doctorProvider.selectedSpecialty == specialty;
                return FilterChip(
                  label: Text(specialty),
                  selected: selected,
                  onSelected: (_) => doctorProvider.selectSpecialty(specialty),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _DoctorListBody(
              provider: doctorProvider,
              onClearFilters: () {
                _searchController.clear();
                doctorProvider.clearFilters();
              },
              onDoctorTap: _openDoctorDetail,
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorListBody extends StatelessWidget {
  const _DoctorListBody({
    required this.provider,
    required this.onClearFilters,
    required this.onDoctorTap,
  });

  final DoctorProvider provider;
  final VoidCallback onClearFilters;
  final ValueChanged<Doctor> onDoctorTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (provider.state) {
      case LoadState.loading:
        return const LoadingStateView(
          key: ValueKey('doctors-loading'),
          message: 'Finding available doctors...',
        );
      case LoadState.error:
        return ErrorStateView(
          key: const ValueKey('doctors-error'),
          message: provider.errorMessage ?? 'Unable to load doctors.',
          onRetry: provider.loadDoctors,
        );
      case LoadState.empty:
        return EmptyStateView(
          key: const ValueKey('doctors-empty'),
          icon: Icons.search_off_rounded,
          title: 'No matching doctors',
          subtitle: 'Try adjusting your search query or specialty filter.',
          actionLabel: 'Clear Filters',
          onAction: onClearFilters,
        );
      case LoadState.loaded:
        return RefreshIndicator(
          key: const ValueKey('doctors-loaded'),
          onRefresh: provider.loadDoctors,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 680) {
                final columns = constraints.maxWidth >= 1040 ? 3 : 2;
                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 148,
                  ),
                  itemCount: provider.doctors.length,
                  itemBuilder: (context, index) {
                    final doctor = provider.doctors[index];
                    return DoctorCard(
                      doctor: doctor,
                      onTap: () => onDoctorTap(doctor),
                    );
                  },
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: provider.doctors.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final doctor = provider.doctors[index];
                  return DoctorCard(
                    doctor: doctor,
                    onTap: () => onDoctorTap(doctor),
                  );
                },
              );
            },
          ),
        );
    }
  }
}
