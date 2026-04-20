import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class MFAKeyRetrieveScreen extends StatefulWidget {
  const MFAKeyRetrieveScreen({super.key});

  @override
  State<MFAKeyRetrieveScreen> createState() => _MFAKeyRetrieveScreenState();
}

class _MFAKeyRetrieveScreenState extends State<MFAKeyRetrieveScreen> {
  final _formKey = GlobalKey<FormState>();
  final _entryIdController = TextEditingController();
  final _receiverTotpController = TextEditingController();
  
  bool _isLoading = false;
  Map<String, dynamic>? _retrieveResult;

  @override
  void dispose() {
    _entryIdController.dispose();
    _receiverTotpController.dispose();
    super.dispose();
  }

  Future<void> _retrieveKey() async {
    if (!_formKey.currentState!.validate()) return;

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await ApiService.retrieveSharedKey(
        entryId: _entryIdController.text.trim(),
        receiverTotpToken: _receiverTotpController.text.trim(),
        token: token,
      );

      if (result != null) {
        setState(() => _retrieveResult = result);
        _showSnackBar('✅ Key retrieved successfully!');
      } else {
        _showSnackBar('Failed to retrieve key', isError: true);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔓 Retrieve Shared Key'),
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
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🔓 Retrieve MFA-Protected Key',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Enter the Entry ID and your current Google Authenticator token to retrieve the shared key.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Entry ID Input
              TextFormField(
                controller: _entryIdController,
                decoration: const InputDecoration(
                  labelText: 'Entry ID',
                  hintText: 'Enter the Entry ID from the sender...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.key),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter the Entry ID';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Receiver TOTP Token Input
              TextFormField(
                controller: _receiverTotpController,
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
              const SizedBox(height: 24),

              // Retrieve Button
              ElevatedButton(
                onPressed: _isLoading ? null : _retrieveKey,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.orange,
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
                          Text('Retrieving Key...'),
                        ],
                      )
                    : const Text(
                        '🔓 Retrieve Shared Key',
                        style: TextStyle(fontSize: 16),
                      ),
              ),

              // Instructions Card
              const SizedBox(height: 24),
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '📱 Instructions',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '1. Make sure you have MFA enabled in QVault\n'
                        '2. Enter the Entry ID provided by the sender\n'
                        '3. Get your current token from Google Authenticator app\n'
                        '4. Enter your token to decrypt the shared key',
                        style: TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),

              // Results Section
              if (_retrieveResult != null) ...[
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                
                Text(
                  '✅ Key Retrieved Successfully!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Retrieved Key
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.key, color: Colors.green),
                            const SizedBox(width: 8),
                            const Text(
                              'Retrieved Key',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.copy),
                              onPressed: () => _copyToClipboard(
                                _retrieveResult!['shared_key'] ?? '',
                                'Retrieved key',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: SelectableText(
                            _retrieveResult!['shared_key'] ?? 'No content',
                            style: const TextStyle(
                              fontSize: 16,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Sender Information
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
                        _buildInfoRow('Sender', _retrieveResult!['sender_username'] ?? 'Unknown'),
                        _buildInfoRow('Receiver', _retrieveResult!['receiver_username'] ?? 'Unknown'),
                        _buildInfoRow('Shared At', _formatDateTime(_retrieveResult!['created_at'])),
                      ],
                    ),
                  ),
                ),

                // Success Message
                if (_retrieveResult!['message'] != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.green.shade700),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _retrieveResult!['message'],
                              style: TextStyle(color: Colors.green.shade700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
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