import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class MFAKeyShareScreen extends StatefulWidget {
  const MFAKeyShareScreen({super.key});

  @override
  State<MFAKeyShareScreen> createState() => _MFAKeyShareScreenState();
}

class _MFAKeyShareScreenState extends State<MFAKeyShareScreen> {
  final _formKey = GlobalKey<FormState>();
  final _keyController = TextEditingController();
  final _recipientController = TextEditingController();
  final _senderTotpController = TextEditingController();
  final _expiresAtController = TextEditingController();
  
  bool _isLoading = false;
  Map<String, dynamic>? _shareResult;

  @override
  void dispose() {
    _keyController.dispose();
    _recipientController.dispose();
    _senderTotpController.dispose();
    _expiresAtController.dispose();
    super.dispose();
  }

  Future<void> _shareKey() async {
    if (!_formKey.currentState!.validate()) return;

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await ApiService.shareKeyWithMFA(
        keyToShare: _keyController.text.trim(),
        receiverUsername: _recipientController.text.trim(),
        senderTotpToken: _senderTotpController.text.trim(),
        expiresAt: _expiresAtController.text.trim().isEmpty 
            ? null 
            : _expiresAtController.text.trim(),
        token: token,
      );

      if (result != null) {
        setState(() => _shareResult = result);
        _showSnackBar('✅ Key shared successfully with MFA protection!');
      } else {
        _showSnackBar('Failed to share key', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error: $e', isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    _showSnackBar('$label copied to clipboard!');
  }

  void _showSetupInstructions() {
    if (_shareResult == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📱 Setup Instructions'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '1. Install Google Authenticator',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Download Google Authenticator from your app store if you haven\'t already.'),
              const SizedBox(height: 16),
              
              const Text(
                '2. Scan QR Code',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Use Google Authenticator to scan the QR code below:'),
              const SizedBox(height: 12),
              
              if (_shareResult!['qr_code'] != null) ...[
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Image.memory(
                      base64Decode(_shareResult!['qr_code']),
                      width: 200,
                      height: 200,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              
              const Text(
                '3. Share Entry ID',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Send the Entry ID to the recipient through a secure channel:'),
              const SizedBox(height: 8),
              
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        _shareResult!['entry_id'] ?? '',
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copyToClipboard(
                        _shareResult!['entry_id'] ?? '',
                        'Entry ID',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              const Text(
                '4. Recipient Instructions',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'The recipient should:\n'
                '• Set up the same TOTP secret in their Google Authenticator\n'
                '• Use the Entry ID and current TOTP token to retrieve the key\n'
                '• Tokens change every 30 seconds, so timing is important',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it!'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔐 Share Key with MFA'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info Card
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🔒 Dual MFA-Protected Key Sharing',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your key will be encrypted using your Google Authenticator code. The receiver will need their own MFA token to decrypt it.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Key Input
              TextFormField(
                controller: _keyController,
                decoration: const InputDecoration(
                  labelText: 'Key to Share',
                  hintText: 'Enter the key/secret you want to share...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.key),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a key to share';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Receiver Username (now required)
              TextFormField(
                controller: _recipientController,
                decoration: const InputDecoration(
                  labelText: 'Receiver Username (Required)',
                  hintText: 'Username of the receiver...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter the receiver\'s username';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Sender TOTP Token
              TextFormField(
                controller: _senderTotpController,
                decoration: const InputDecoration(
                  labelText: 'Your Google Authenticator Token',
                  hintText: 'Enter your current 6-digit token...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.security),
                ),
                keyboardType: TextInputType.number,
                maxLength: 6,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your current TOTP token';
                  }
                  if (value.trim().length != 6) {
                    return 'TOTP token must be 6 digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Optional Fields
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '⚙️ Settings',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Expiration
                      TextFormField(
                        controller: _expiresAtController,
                        decoration: const InputDecoration(
                          labelText: 'Expires At (Optional)',
                          hintText: '2024-12-31T23:59:59Z',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.schedule),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Share Button
              ElevatedButton(
                onPressed: _isLoading ? null : _shareKey,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isLoading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Sharing Key...'),
                        ],
                      )
                    : const Text(
                        '🔐 Share Key with MFA Protection',
                        style: TextStyle(fontSize: 16),
                      ),
              ),

              // Results Section
              if (_shareResult != null) ...[
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                
                Text(
                  '✅ Key Shared Successfully!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Entry ID
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.key),
                    title: const Text('Entry ID'),
                    subtitle: Text(_shareResult!['entry_id'] ?? 'Unknown'),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copyToClipboard(
                        _shareResult!['entry_id'] ?? '',
                        'Entry ID',
                      ),
                    ),
                  ),
                ),

                // Share Info
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '📤 Share Information',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildInfoRow('Receiver', _shareResult!['receiver_username'] ?? 'Unknown'),
                        _buildInfoRow('Created At', _formatDateTime(_shareResult!['created_at'])),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '🔐 Sender MFA Protection Active',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(_shareResult!['message'] ?? ''),
                              const SizedBox(height: 8),
                              const Text(
                                'The receiver will need to provide their own MFA token to decrypt this key.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Next Steps
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '📋 Next Steps',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '1. Share the Entry ID with the receiver through a secure channel\n'
                          '2. The receiver can retrieve the key using their own MFA token\n'
                          '3. No coordination needed - receiver can decrypt anytime with their token',
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _formatDateTime(String? dateTimeStr) {
    if (dateTimeStr == null) return 'Unknown';
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeStr;
    }
  }
}