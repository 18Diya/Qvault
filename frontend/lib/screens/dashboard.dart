import 'package:flutter/material.dart';
import '../services/auth_storage.dart';
import '../widgets/mfa_status_widget.dart';
import '../widgets/chat_notification_widget.dart';
import 'mfa_setup.dart';
import 'auth/login.dart';
import '../services/api_service.dart';
import '../widgets/mfa_dialog.dart';

class _NotificationIcon extends StatefulWidget {
  const _NotificationIcon();
  @override
  State<_NotificationIcon> createState() => _NotificationIconState();
}

class _NotificationIconState extends State<_NotificationIcon> {
  int _count = 0;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final token = AuthStorage.getToken();
    if (token != null) {
      final c = await ApiService.unreadCount(token);
      if (mounted) setState(() => _count = c);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          icon: const Icon(Icons.notifications),
          onPressed: () => Navigator.pushNamed(context, '/send-receive').then((_) => _refresh()),
        ),
        if (_count > 0)
          Positioned(
            right: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
              child: Text('$_count', style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
      ],
    );
  }
}

class DashboardScreen extends StatelessWidget {
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const DashboardScreen({super.key, this.onToggleTheme, this.isDarkMode = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("QVault Dashboard"),
        centerTitle: true,
        leading: onToggleTheme != null
            ? Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDarkMode ? Colors.orange.shade600 : Colors.blue.shade600,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: IconButton(
                  onPressed: onToggleTheme,
                  icon: Icon(
                    isDarkMode ? Icons.light_mode : Icons.dark_mode,
                    color: Colors.white,
                  ),
                  tooltip: isDarkMode ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                ),
              )
            : null,
        actions: [
          const ChatNotificationWidget(),
          const _NotificationIcon(),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'mfa':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const MFASetupScreen()),
                  );
                  break;
                case 'delete':
                  _confirmDelete(context);
                  break;
                case 'logout':
                  AuthStorage.clearToken();
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (context) => const LoginScreen()),
                  );
                  break;
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem<String>(
                value: 'mfa',
                child: Row(
                  children: [
                    Icon(Icons.security, color: Colors.orange),
                    SizedBox(width: 8),
                    Text('MFA Settings'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_forever, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete Account'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
            icon: const Icon(Icons.more_vert),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Welcome to QVault 👋",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const MFAStatusWidget(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              "Securely encrypt, disguise, and decrypt sensitive data using QR codes.",
              style: TextStyle(
                fontSize: 16,
                color: isDarkMode ? Colors.white70 : Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            _buildActionCard(
              context,
              icon: Icons.lock,
              title: "Encrypt",
              subtitle: "Encrypt text/images and generate QR",
              route: '/encrypt',
            ),
            const SizedBox(height: 16),
            _buildActionCard(
              context,
              icon: Icons.lock_open,
              title: "Decrypt",
              subtitle: "Scan & reveal encrypted data",
              route: '/decrypt',
            ),
            const SizedBox(height: 16),
            _buildActionCard(
              context,
              icon: Icons.security,
              title: "Secret Sharing",
              subtitle: "Advanced multi-party encryption",
              route: '/secret-sharing',
            ),
            const SizedBox(height: 16),
            _buildActionCard(
              context,
              icon: Icons.swap_horiz,
              title: "Send & Receive",
              subtitle: "Share QRs and view incoming",
              route: '/send-receive',
            ),
            const SizedBox(height: 16),
            _buildActionCard(
              context,
              icon: Icons.qr_code_2,
              title: "QR Preview",
              subtitle: "Preview & test QR disguises",
              route: '/qr-preview',
            ),
            const SizedBox(height: 16),
            _buildMFACard(context),
            const SizedBox(height: 20), // Add bottom padding
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    final token = AuthStorage.getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in')),);
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Account Deletion'),
        content: const Text('This action is irreversible. To proceed, verify MFA.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => MFADialog(
                  authToken: token,
                  onVerify: (code) => ApiService.deleteAccount(token, code),
                  onSuccess: () async {
                    // If deleteAccount returns 200, MFADialog will call onSuccess
                    // Proceed to logout and redirect
                    AuthStorage.clearToken();
                    if (context.mounted) {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (route) => false,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Account deleted')),);
                    }
                  },
                ),
              );
            },
            child: const Text('Verify MFA'),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context,
      {required IconData icon,
      required String title,
      required String subtitle,
      required String route}) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, route),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 4,
        shadowColor: Colors.teal.withOpacity(0.2),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          child: Row(
            children: [
              Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        )),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 18, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMFACard(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MFASetupScreen()),
      ),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 4,
        shadowColor: Colors.orange.withOpacity(0.2),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [Colors.orange.shade50, Colors.orange.shade100],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.security, size: 28, color: Colors.white),
                ),
                const SizedBox(width: 20),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Multi-Factor Authentication",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 4),
                      Text(
                        "Secure your account with MFA",
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, size: 18, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
