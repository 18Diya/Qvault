import 'package:flutter/material.dart';
import '../widgets/theme_toggle_button.dart';
import 'secret_sharing_encrypt.dart';
import 'secret_sharing_decrypt.dart';
import 'secret_sharing_notifications.dart';

class SecretSharingScreen extends StatelessWidget {
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const SecretSharingScreen({super.key, this.onToggleTheme, this.isDarkMode = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔐 Secret Sharing'),
        centerTitle: true,
        actions: [
          if (onToggleTheme != null)
            ThemeToggleIconButton(
              isDarkMode: isDarkMode,
              onToggle: onToggleTheme!,
            ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Manage Entries',
            onPressed: () => Navigator.pushNamed(context, '/secret-sharing-manager'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Card
            Card(
              color: Colors.purple.shade50,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.security,
                      size: 48,
                      color: Colors.purple.shade700,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Shamir\'s Secret Sharing',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.purple.shade700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Advanced cryptographic protection using threshold schemes',
                      style: TextStyle(fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Action Buttons
            _buildActionButton(
              context,
              icon: Icons.lock,
              title: 'Encrypt with Secret Sharing',
              subtitle: 'Split your data into secure shares',
              color: Colors.blue,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SecretSharingEncryptScreen(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildActionButton(
              context,
              icon: Icons.lock_open,
              title: 'Decrypt with Shares',
              subtitle: 'Reconstruct data from key shares',
              color: Colors.orange,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SecretSharingDecryptScreen(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildActionButton(
              context,
              icon: Icons.security,
              title: 'MFA Key Sharing',
              subtitle: 'Share keys protected by Google Authenticator',
              color: Colors.green,
              onTap: () => Navigator.pushNamed(context, '/mfa-key-sharing'),
            ),
            const SizedBox(height: 16),
            _buildActionButton(
              context,
              icon: Icons.notifications,
              title: 'Sharing Notifications',
              subtitle: 'View received secret sharing notifications',
              color: Colors.purple,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SecretSharingNotificationsScreen(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildActionButton(
              context,
              icon: Icons.folder_open,
              title: 'Manage Entries',
              subtitle: 'View and manage your secret sharing entries',
              color: Colors.purple,
              onTap: () => Navigator.pushNamed(context, '/secret-sharing-manager'),
            ),
            const SizedBox(height: 32),

            // Security Notice
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber, color: Colors.amber.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'Security Notice',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '• Keep your shares secure and separate\n'
                      '• Store shares in different locations/channels\n'
                      '• Remember your threshold requirements\n'
                      '• Consider backup strategies for critical data',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 4,
        shadowColor: color.withOpacity(0.3),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: [
                color.withOpacity(0.1),
                color.withOpacity(0.2),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 32, color: Colors.white),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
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