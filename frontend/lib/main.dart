import 'package:flutter/material.dart';
import 'screens/dashboard.dart';
import 'screens/encrypt.dart';
import 'screens/decrypt.dart';
import 'screens/qr_preview.dart';
import 'screens/auth/login.dart';
import 'screens/auth/register.dart';
import 'screens/mfa_setup.dart';
import 'screens/send_receive.dart';
import 'screens/chat_screen.dart';
import 'screens/secret_sharing_screen.dart';
import 'screens/secret_sharing_encrypt.dart';
import 'screens/secret_sharing_decrypt.dart';
import 'screens/secret_sharing_manager.dart';
import 'screens/mfa_key_sharing_screen.dart';

import 'theme.dart'; // Import your custom theme

void main() {
  runApp(const QVaultApp());
}

class QVaultApp extends StatefulWidget {
  const QVaultApp({super.key});

  @override
  State<QVaultApp> createState() => _QVaultAppState();
}

class _QVaultAppState extends State<QVaultApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  bool get _isDarkMode => _themeMode == ThemeMode.dark;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QVault',
      debugShowCheckedModeBanner: false,
      theme: qvaultTheme,
      darkTheme: qvaultDarkTheme,
      themeMode: _themeMode,
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/dashboard': (context) => DashboardScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/encrypt': (context) => EncryptScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/decrypt': (context) => DecryptScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/qr-preview': (context) => const QRPreviewScreen(),
        '/mfa-setup': (context) => const MFASetupScreen(),
        '/send-receive': (context) => SendReceiveScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/chat': (context) => ChatScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/secret-sharing': (context) => SecretSharingScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/secret-sharing-encrypt': (context) => SecretSharingEncryptScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/secret-sharing-decrypt': (context) => SecretSharingDecryptScreen(
          onToggleTheme: _toggleTheme,
          isDarkMode: _isDarkMode,
        ),
        '/secret-sharing-manager': (context) => const SecretSharingManagerScreen(),
        '/mfa-key-sharing': (context) => const MFAKeySharingScreen(),
      },
    );
  }
}
