import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:math' as Math;
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/copyable_text.dart';

class SecretSharingEncryptScreen extends StatefulWidget {
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const SecretSharingEncryptScreen({super.key, this.onToggleTheme, this.isDarkMode = false});

  @override
  State<SecretSharingEncryptScreen> createState() => _SecretSharingEncryptScreenState();
}

class _SecretSharingEncryptScreenState extends State<SecretSharingEncryptScreen> {
  final _formKey = GlobalKey<FormState>();
  final _plaintextController = TextEditingController();
  final _expiresAtController = TextEditingController();
  final _recipientController = TextEditingController(); // For notifications
  final _recipientUsernameController = TextEditingController(); // For user tracking
  final _mfaController = TextEditingController(); // For MFA authentication
  
  int _threshold = 2;
  int _totalShares = 3;
  bool _oneTimeUsed = false;
  bool _isLoading = false;
  bool _sendNotification = false; // New option
  bool _useManualShares = false; // New option for manual share entry
  
  Map<String, dynamic>? _encryptionResult;
  String? _qrCode;
  List<ManualShareInput> _manualShareInputs = []; // For manual share entry

  // Dark mode color helpers - Force dark colors when in dark mode
  Color get _cardColor => Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A1A) : Colors.white;
  Color get _textColor => Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black;
  Color get _accentColor => Theme.of(context).brightness == Brightness.dark ? Colors.yellow.shade300 : Colors.blue.shade700;
  Color get _containerColor => Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A1A) : Colors.grey.shade50;
  Color get _borderColor => Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade600 : Colors.grey.shade300;

  @override
  void initState() {
    super.initState();
    _initializeManualShareInputs();
  }

  @override
  void dispose() {
    _plaintextController.dispose();
    _expiresAtController.dispose();
    _recipientController.dispose();
    _recipientUsernameController.dispose();
    _mfaController.dispose();
    for (var input in _manualShareInputs) {
      input.dispose();
    }
    super.dispose();
  }

  void _initializeManualShareInputs() {
    print('DEBUG: _initializeManualShareInputs called');
    // Clear existing inputs
    for (var input in _manualShareInputs) {
      input.dispose();
    }
    _manualShareInputs.clear();

    // Create input fields for manual shares
    for (int i = 1; i <= _totalShares; i++) {
      _manualShareInputs.add(ManualShareInput(
        index: i,
        label: 'Share $i',
      ));
    }
    print('DEBUG: Created ${_manualShareInputs.length} manual share inputs');
  }

  void _onTotalSharesChanged(int newTotal) {
    setState(() {
      _totalShares = newTotal;
      if (_threshold > _totalShares) {
        _threshold = _totalShares;
      }
      _initializeManualShareInputs();
    });
  }

  Future<void> _encryptWithSecretSharing() async {
    if (!_formKey.currentState!.validate()) return;

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    // Validate manual keys if using manual mode
    if (_useManualShares) {
      print('DEBUG: Manual keys mode is enabled');
      print('DEBUG: Total manual key inputs: ${_manualShareInputs.length}');
      
      final validKeys = _manualShareInputs
          .where((input) => input.shareValue.trim().isNotEmpty)
          .toList();
      
      print('DEBUG: Valid keys found: ${validKeys.length}');
      for (var key in validKeys) {
        print('DEBUG: Key ${key.index}: ${key.shareValue.substring(0, Math.min(10, key.shareValue.length))}...');
      }
      
      if (validKeys.length < _threshold) {
        _showSnackBar('Please enter at least $_threshold keys for manual encryption', isError: true);
        return;
      }
    } else {
      print('DEBUG: Using auto-generated shares mode');
    }

    setState(() => _isLoading = true);

    try {
      Map<String, dynamic>? result;

      if (_useManualShares) {
        // Use manual keys encryption (user can enter any keys)
        final keysList = _manualShareInputs
            .where((input) => input.shareValue.trim().isNotEmpty)
            .map((input) => [input.index, input.shareValue.trim()])
            .toList();

        print('DEBUG: Using manual keys mode');
        print('DEBUG: Keys list: $keysList');
        print('DEBUG: Threshold: $_threshold');

        result = await ApiService.encryptWithManualKeys(
          plaintext: _plaintextController.text.trim(),
          manualKeys: keysList,
          threshold: _threshold,
          token: token,
          recipientUsername: _recipientUsernameController.text.trim().isEmpty 
              ? null 
              : _recipientUsernameController.text.trim(),
          mfaToken: _mfaController.text.trim(),
        );
        
        print('DEBUG: Manual keys result: $result');
      } else {
        // Use regular auto-generated shares encryption
        result = await ApiService.encryptWithSecretSharing(
          plaintext: _plaintextController.text.trim(),
          token: token,
          threshold: _threshold,
          totalShares: _totalShares,
          expiresAt: _expiresAtController.text.trim().isEmpty 
              ? null 
              : _expiresAtController.text.trim(),
          oneTimeUsed: _oneTimeUsed,
          recipientUsername: _recipientUsernameController.text.trim().isEmpty 
              ? null 
              : _recipientUsernameController.text.trim(),
          mfaToken: _mfaController.text.trim(),
        );
      }

      if (result != null) {
        final nonNullResult = result; // Create non-nullable reference
        setState(() {
          _encryptionResult = nonNullResult;
          _qrCode = nonNullResult['qr_code'] as String?;
        });
        
        if (_useManualShares) {
          _showSnackBar('✅ Encrypted with your custom keys!');
        } else {
          _showSnackBar('✅ Encrypted with ${_threshold}-of-${_totalShares} secret sharing!');
        }
        
        // Send notification if requested
        if (_sendNotification && _recipientController.text.trim().isNotEmpty) {
          _sendNotificationToRecipient(result);
        }
      } else {
        _showSnackBar('Failed to encrypt with secret sharing', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error: $e', isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _sendNotificationToRecipient(Map<String, dynamic> encryptResult) async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    try {
      final result = await ApiService.sendSecretSharingNotification(
        recipientUsername: _recipientController.text.trim(),
        entryId: encryptResult['entry_id'],
        qrCode: encryptResult['qr_code'],
        sharingMethod: 'Shamir Secret Sharing',
        threshold: _threshold,
        totalShares: _totalShares,
        message: 'I shared a secret with you using ${_threshold}-of-${_totalShares} secret sharing',
        token: token,
      );

      if (result != null) {
        _showSnackBar('📤 Notification sent to ${_recipientController.text.trim()}!');
      } else {
        _showSnackBar('Failed to send notification', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error sending notification: $e', isError: true);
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

  void _showShareDialog() {
    if (_encryptionResult == null || _qrCode == null) return;

    final shareRecipientController = TextEditingController();
    final shareMessageController = TextEditingController(
      text: 'I\'ve shared a secret with you using ${_threshold}-of-${_totalShares} secret sharing. Use the QR code to decrypt it.',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📤 Share QR Code'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Send this encrypted QR code directly to another user. It will appear in their decrypt folder.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              
              // Recipient username
              TextFormField(
                controller: shareRecipientController,
                decoration: const InputDecoration(
                  labelText: 'Recipient Username',
                  hintText: 'Enter username to share with',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 16),
              
              // Custom message
              TextFormField(
                controller: shareMessageController,
                decoration: const InputDecoration(
                  labelText: 'Message (Optional)',
                  hintText: 'Custom message for the recipient',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.message),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              
              // Preview of what will be shared
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? const Color(0xFF1A1A2E) 
                      : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark 
                        ? Colors.blue.shade600 
                        : Colors.blue.shade200
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📋 What will be shared:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _textColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CopyableText(
                      '• Entry ID: ${_encryptionResult!['entry_id']}',
                      style: TextStyle(
                        color: _textColor,
                      ),
                      copyMessage: 'Entry ID copied!',
                    ),
                    Text(
                      '• QR Code: Encrypted image',
                      style: TextStyle(
                        color: _textColor,
                      ),
                    ),
                    Text(
                      '• Sharing Method: Shamir Secret Sharing',
                      style: TextStyle(
                        color: _textColor,
                      ),
                    ),
                    Text(
                      '• Threshold: $_threshold/$_totalShares shares needed',
                      style: TextStyle(
                        color: _textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              shareRecipientController.dispose();
              shareMessageController.dispose();
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => _sendQRCodeShare(
              shareRecipientController.text.trim(),
              shareMessageController.text.trim(),
              shareRecipientController,
              shareMessageController,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Send Share'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendQRCodeShare(
    String recipientUsername,
    String message,
    TextEditingController recipientController,
    TextEditingController messageController,
  ) async {
    if (recipientUsername.isEmpty) {
      _showSnackBar('Please enter a recipient username', isError: true);
      return;
    }

    if (_encryptionResult == null || _qrCode == null) {
      _showSnackBar('No QR code to share', isError: true);
      return;
    }

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    try {
      final result = await ApiService.sendSecretSharingNotification(
        recipientUsername: recipientUsername,
        entryId: _encryptionResult!['entry_id'],
        qrCode: _qrCode!,
        sharingMethod: 'Shamir Secret Sharing',
        threshold: _threshold,
        totalShares: _totalShares,
        message: message.isEmpty ? null : message,
        token: token,
      );

      if (result != null) {
        // Close the dialog
        recipientController.dispose();
        messageController.dispose();
        Navigator.pop(context);
        
        _showSnackBar('✅ QR code shared successfully with $recipientUsername!');
      } else {
        _showSnackBar('Failed to share QR code', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error sharing QR code: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔐 Secret Sharing Encrypt'),
        centerTitle: true,
        actions: [
          if (widget.onToggleTheme != null)
            ThemeToggleIconButton(
              isDarkMode: widget.isDarkMode,
              onToggle: widget.onToggleTheme!,
            ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info Card with proper dark colors
              Card(
                color: _cardColor,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '🔒 Shamir\'s Secret Sharing',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your data will be encrypted with AES, and the encryption key will be split into multiple shares. Only a threshold number of shares are needed to decrypt.',
                        style: TextStyle(color: _textColor),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Current setting: Any ${_threshold} out of ${_totalShares} shares can decrypt the data.',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: _accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Plaintext Input
              TextFormField(
                controller: _plaintextController,
                decoration: const InputDecoration(
                  labelText: 'Text to Encrypt',
                  hintText: 'Enter your confidential message...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.message),
                ),
                maxLines: 4,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter text to encrypt';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Threshold Settings Card
              Card(
                color: _cardColor,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '⚙️ Sharing Configuration',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _textColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Threshold Slider with buttons
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Threshold (minimum shares needed): $_threshold',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: _textColor,
                              ),
                            ),
                          ),
                          // Decrease button
                          IconButton(
                            onPressed: _threshold > 2 ? () {
                              setState(() {
                                _threshold--;
                                print('DEBUG: Threshold decreased to $_threshold via button');
                              });
                            } : null,
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: 'Decrease threshold',
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A2E) : Colors.blue.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$_threshold',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).brightness == Brightness.dark ? Colors.blue.shade200 : Colors.blue.shade700,
                              ),
                            ),
                          ),
                          // Increase button
                          IconButton(
                            onPressed: _threshold < _totalShares ? () {
                              setState(() {
                                _threshold++;
                                print('DEBUG: Threshold increased to $_threshold via button');
                              });
                            } : null,
                            icon: const Icon(Icons.add_circle_outline),
                            tooltip: 'Increase threshold',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      
                      // Simple slider
                      Container(
                        height: 60,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Theme.of(context).brightness == Brightness.dark ? Colors.blue.shade400 : Colors.blue.shade400,
                            inactiveTrackColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A2E) : Colors.blue.shade100,
                            thumbColor: Theme.of(context).brightness == Brightness.dark ? Colors.blue.shade300 : Colors.blue.shade600,
                            overlayColor: (Theme.of(context).brightness == Brightness.dark ? Colors.blue.shade400 : Colors.blue.shade100).withOpacity(0.3),
                            valueIndicatorColor: Theme.of(context).brightness == Brightness.dark ? Colors.blue.shade400 : Colors.blue.shade600,
                            valueIndicatorTextStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                            trackHeight: 8.0,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 15.0),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 25.0),
                          ),
                          child: Slider(
                            value: _threshold.toDouble(),
                            min: 2.0,
                            max: _totalShares.toDouble(),
                            divisions: _totalShares > 2 ? _totalShares - 2 : 1,
                            label: '$_threshold shares needed',
                            onChanged: (value) {
                              print('DEBUG: Threshold slider onChanged called with value: $value');
                              final newThreshold = value.round();
                              print('DEBUG: Setting threshold from $_threshold to $newThreshold');
                              setState(() {
                                _threshold = newThreshold;
                                if (_threshold > _totalShares) {
                                  _threshold = _totalShares;
                                  print('DEBUG: Threshold capped at $_threshold');
                                }
                              });
                            },
                            onChangeStart: (value) {
                              print('DEBUG: Threshold slider interaction started at: $value');
                            },
                            onChangeEnd: (value) {
                              print('DEBUG: Threshold slider interaction ended at: $value');
                            },
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 8),
                      
                      // Total Shares Slider with buttons
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Total shares to generate: $_totalShares',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: _useManualShares ? Colors.grey.shade500 : _textColor,
                              ),
                            ),
                          ),
                          // Decrease button
                          IconButton(
                            onPressed: (!_useManualShares && _totalShares > _threshold) ? () {
                              final newTotal = _totalShares - 1;
                              print('DEBUG: Total shares decreased to $newTotal via button');
                              _onTotalSharesChanged(newTotal);
                            } : null,
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: 'Decrease total shares',
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _useManualShares 
                                  ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A1A) : Colors.grey.shade200)
                                  : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A2E1A) : Colors.green.shade100),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$_totalShares',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _useManualShares 
                                    ? (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade300 : Colors.grey.shade600)
                                    : (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade200 : Colors.green.shade700),
                              ),
                            ),
                          ),
                          // Increase button
                          IconButton(
                            onPressed: (!_useManualShares && _totalShares < 5) ? () {
                              final newTotal = _totalShares + 1;
                              print('DEBUG: Total shares increased to $newTotal via button');
                              _onTotalSharesChanged(newTotal);
                            } : null,
                            icon: const Icon(Icons.add_circle_outline),
                            tooltip: 'Increase total shares',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 60,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: _useManualShares 
                                ? (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade600 : Colors.grey.shade300)
                                : (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade400 : Colors.green.shade400),
                            inactiveTrackColor: _useManualShares 
                                ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A1A) : Colors.grey.shade200)
                                : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A2E1A) : Colors.green.shade100),
                            thumbColor: _useManualShares 
                                ? (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade500 : Colors.grey.shade400)
                                : (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade300 : Colors.green.shade600),
                            overlayColor: (_useManualShares 
                                ? (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade600 : Colors.grey.shade200)
                                : (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade400 : Colors.green.shade100)).withOpacity(0.3),
                            valueIndicatorColor: _useManualShares 
                                ? (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade600 : Colors.grey.shade500)
                                : (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade400 : Colors.green.shade600),
                            valueIndicatorTextStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                            trackHeight: 8.0,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 15.0),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 25.0),
                          ),
                          child: Slider(
                            value: _totalShares.toDouble(),
                            min: _threshold.toDouble(),
                            max: 5.0,
                            divisions: 5 - _threshold > 0 ? 5 - _threshold : 1,
                            label: '$_totalShares total shares',
                            onChanged: _useManualShares ? null : (value) {
                              print('DEBUG: Total shares slider onChanged called with value: $value');
                              print('DEBUG: _useManualShares is: $_useManualShares');
                              final newTotal = value.round();
                              print('DEBUG: Setting total shares from $_totalShares to $newTotal');
                              _onTotalSharesChanged(newTotal);
                            },
                            onChangeStart: _useManualShares ? null : (value) {
                              print('DEBUG: Total shares slider interaction started at: $value');
                            },
                            onChangeEnd: _useManualShares ? null : (value) {
                              print('DEBUG: Total shares slider interaction ended at: $value');
                            },
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Manual Share Entry Toggle
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _useManualShares 
                              ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A2E1A) : Colors.orange.shade50)
                              : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1A1A1A) : Colors.grey.shade50),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _useManualShares 
                                ? (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade400 : Colors.orange.shade200)
                                : (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade600 : Colors.grey.shade200)
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _useManualShares ? Icons.edit : Icons.auto_awesome,
                                  color: _useManualShares 
                                      ? (Theme.of(context).brightness == Brightness.dark ? Colors.green.shade300 : Colors.orange)
                                      : (Theme.of(context).brightness == Brightness.dark ? Colors.cyan.shade300 : Colors.blue),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _useManualShares ? 'Manual Key Entry Mode' : 'Auto-Generate Shares Mode',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: _textColor,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: _useManualShares,
                                  onChanged: (value) {
                                    print('DEBUG: Manual shares toggle changed to: $value');
                                    setState(() {
                                      _useManualShares = value;
                                      if (value) {
                                        print('DEBUG: Initializing manual share inputs');
                                        _initializeManualShareInputs();
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _useManualShares 
                                ? 'Enter your own custom keys instead of auto-generating them. You can use any text as keys - passwords, phrases, or any strings you want.'
                                : 'Shares will be automatically generated using cryptographically secure methods.',
                              style: TextStyle(
                                fontSize: 12,
                                color: _textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Manual Share Input Section
              if (_useManualShares) ...[
                Card(
                  color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E1A1A) : Colors.orange.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.edit, 
                              color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade300 : Colors.orange.shade700
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '✏️ Enter Your Custom Keys',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: _textColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Enter your own keys for encryption. You can use any text - passwords, phrases, or any strings you want. You need at least $_threshold keys, but can enter up to $_totalShares keys.',
                          style: TextStyle(color: _textColor),
                        ),
                        const SizedBox(height: 16),
                        
                        // Manual share input fields
                        ..._manualShareInputs.map((input) => _buildManualShareInput(input)),
                        
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF3D2A1A) : Colors.orange.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade400 : Colors.orange.shade300
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '⚠️ Important Notes:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade200 : Colors.orange.shade800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '• Your custom keys will be converted to cryptographic shares',
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade100 : Colors.orange.shade700,
                                ),
                              ),
                              Text(
                                '• The same keys will be required for decryption',
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade100 : Colors.orange.shade700,
                                ),
                              ),
                              Text(
                                '• Make sure you remember your keys exactly (case-sensitive)',
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade100 : Colors.orange.shade700,
                                ),
                              ),
                              Text(
                                '• Keys can be any text - passwords, phrases, or strings',
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark ? Colors.orange.shade100 : Colors.orange.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Advanced Options
              Card(
                color: _cardColor,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '🔧 Advanced Options',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _textColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Recipient Username
                      TextFormField(
                        controller: _recipientUsernameController,
                        decoration: const InputDecoration(
                          labelText: 'Recipient Username (Optional)',
                          hintText: 'Enter username of intended recipient...',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.person_outline),
                          helperText: 'Track who this secret is intended for',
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
                      const SizedBox(height: 16),
                      
                      // MFA Authentication
                      TextFormField(
                        controller: _mfaController,
                        decoration: const InputDecoration(
                          labelText: 'Google Authenticator Code (Required)',
                          hintText: 'Enter 6-digit MFA code for security',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.phone_android),
                          helperText: 'Required: Provide MFA code for security during encryption',
                        ),
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'MFA code is required';
                          }
                          if (value.length != 6) {
                            return 'MFA code must be 6 digits';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      // One-time use
                      SwitchListTile(
                        title: Text('One-time Use', style: TextStyle(color: _textColor)),
                        subtitle: Text('Entry will be deleted after first decryption', style: TextStyle(color: _textColor)),
                        value: _oneTimeUsed,
                        onChanged: (value) {
                          setState(() => _oneTimeUsed = value);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Notification Section
              Card(
                color: _cardColor,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '📤 Send Notification',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Optionally send the QR code and Entry ID directly to another user',
                        style: TextStyle(fontSize: 14, color: _textColor),
                      ),
                      const SizedBox(height: 16),
                      
                      // Send notification toggle
                      SwitchListTile(
                        title: Text('Send Notification', style: TextStyle(color: _textColor)),
                        subtitle: Text('Send QR code and Entry ID to recipient', style: TextStyle(color: _textColor)),
                        value: _sendNotification,
                        onChanged: (value) {
                          setState(() => _sendNotification = value);
                        },
                      ),
                      
                      // Recipient field (only show if notification is enabled)
                      if (_sendNotification) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _recipientController,
                          decoration: const InputDecoration(
                            labelText: 'Recipient Username',
                            hintText: 'Enter username to notify...',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person),
                          ),
                          validator: _sendNotification ? (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter recipient username';
                            }
                            return null;
                          } : null,
                        ),
                      ],
                      
                      // Quick share info
                      if (!_sendNotification) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? const Color(0xFF1A2E1A) 
                                : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark 
                                  ? Colors.green.shade600 
                                  : Colors.green.shade200
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Theme.of(context).brightness == Brightness.dark 
                                    ? Colors.green.shade300 
                                    : Colors.green.shade700,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'You can also share the QR code manually after encryption using the "Share QR Code" button.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context).brightness == Brightness.dark 
                                        ? Colors.green.shade200 
                                        : Colors.green.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Encrypt Button
              ElevatedButton(
                onPressed: _isLoading ? null : _encryptWithSecretSharing,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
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
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Encrypting...'),
                        ],
                      )
                    : const Text(
                        '🔐 Encrypt with Secret Sharing',
                        style: TextStyle(fontSize: 16),
                      ),
              ),

              // Results Section
              if (_encryptionResult != null) ...[
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                
                Text(
                  '✅ Encryption Successful!',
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
                  color: _cardColor,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.key),
                            const SizedBox(width: 8),
                            Text(
                              'Entry ID',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: _textColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        CopyableText(
                          _encryptionResult!['entry_id'] ?? 'Unknown',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14,
                            color: _textColor,
                          ),
                          copyMessage: 'Entry ID copied to clipboard!',
                        ),
                      ],
                    ),
                  ),
                ),

                // QR Code
                if (_qrCode != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: _cardColor,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            '📱 QR Code',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _textColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Image.memory(
                              base64Decode(_qrCode!),
                              width: 200,
                              height: 200,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () => _copyToClipboard(_qrCode!, 'QR Code'),
                                icon: const Icon(Icons.copy),
                                label: const Text('Copy QR Code'),
                              ),
                              ElevatedButton.icon(
                                onPressed: () => _showShareDialog(),
                                icon: const Icon(Icons.share),
                                label: const Text('Share QR Code'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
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

  Widget _buildManualShareInput(ManualShareInput input) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 1,
        color: _cardColor,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${input.label} (Index: ${input.index})',
                style: TextStyle(fontWeight: FontWeight.bold, color: _textColor),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: input.controller,
                decoration: InputDecoration(
                  labelText: 'Enter Your Key',
                  hintText: 'Enter any text as your key (password, phrase, etc.)',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.key),
                  suffixIcon: input.shareValue.isNotEmpty
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : null,
                ),
                maxLines: 3,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                validator: _useManualShares ? (value) {
                  final filledShares = _manualShareInputs
                      .where((inp) => inp.shareValue.trim().isNotEmpty)
                      .length;
                  
                  if (filledShares < _threshold) {
                    return 'Need at least $_threshold keys';
                  }
                  return null;
                } : null,
                onChanged: (value) {
                  setState(() {}); // Refresh UI to show check mark
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Enter any text you want to use as key ${input.index}. This can be a password, phrase, or any string.',
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade300 : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ManualShareInput {
  final int index;
  final String label;
  final TextEditingController controller;
  
  ManualShareInput({
    required this.index,
    required this.label,
  }) : controller = TextEditingController();

  String get shareValue => controller.text;

  void dispose() {
    controller.dispose();
  }
}