import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/normas_repository.dart';
import 'screens/home_screen.dart';
import 'services/follow_store.dart';
import 'services/notification_service.dart';
import 'services/update_service.dart';

const Color _azulMarinho = Color(0xFF0A2540);
const Color _laranja = Color(0xFFFF7A00);
const Color _fundo = Color(0xFFF6F8FB);

ThemeData _tema() {
  final esquema = ColorScheme.fromSeed(
    seedColor: _azulMarinho,
    primary: _laranja,
    onPrimary: Colors.white,
    secondary: _azulMarinho,
    onSecondary: Colors.white,
    surface: _fundo,
    onSurface: const Color(0xFF12263A),
  );

  return ThemeData(
    colorScheme: esquema,
    scaffoldBackgroundColor: _fundo,
    appBarTheme: const AppBarTheme(
      backgroundColor: _fundo,
      foregroundColor: _azulMarinho,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: _azulMarinho,
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    ),
    cardTheme: const CardThemeData(color: Colors.white),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: _laranja,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _azulMarinho,
        side: const BorderSide(color: Color(0xFFC9D6E6)),
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Color(0xFFFFE3CC),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: _azulMarinho,
      contentTextStyle: TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final prefs = await SharedPreferences.getInstance();
    final normas = await NormasRepository().carregar();

    final followStore = FollowStore(prefs);
    final notificationService = NotificationService();
    await notificationService.inicializar();

    final updateService = UpdateService(
      prefs: prefs,
      notifications: notificationService,
      followStore: followStore,
      normas: normas,
    );

    // Verificação periódica com o app aberto + uma checagem ao abrir,
    // sem bloquear a abertura da interface.
    updateService.iniciarVerificacaoPeriodica();
    unawaited(updateService.verificarAgora());

    runApp(
      MaterialApp(
        title: 'NR Segurança',
        debugShowCheckedModeBanner: false,
        theme: _tema(),
        home: HomeScreen(
          normas: normas,
          followStore: followStore,
          updateService: updateService,
          notificationService: notificationService,
        ),
      ),
    );
  } catch (erro) {
    runApp(
      MaterialApp(
        title: 'NR Segurança',
        debugShowCheckedModeBanner: false,
        theme: _tema(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 48,
                    color: _laranja,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Não foi possível carregar as normas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _azulMarinho,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'O arquivo de dados do app (assets/nrs.json) pode estar '
                    'ausente ou corrompido. Reinstale o app e tente de novo.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$erro',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8A9BAE),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
