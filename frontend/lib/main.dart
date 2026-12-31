import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/appointment_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/doctor_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/doctor_list_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/api_client.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(BookMyDocApp(api: HttpBookMyDocApi()));
}

class BookMyDocApp extends StatelessWidget {
  const BookMyDocApp({
    super.key,
    required this.api,
    this.showWelcome = true,
  });

  final BookMyDocApi api;
  final bool showWelcome;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<BookMyDocApi>.value(value: api),
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(api: api),
        ),
        ChangeNotifierProvider<DoctorProvider>(
          create: (_) => DoctorProvider(api: api),
        ),
        ChangeNotifierProvider<AppointmentProvider>(
          create: (_) => AppointmentProvider(api: api),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'BookMyDOC',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeProvider.themeMode,
            home: showWelcome
                ? const WelcomeScreen()
                : const DoctorListScreen(),
          );
        },
      ),
    );
  }
}
