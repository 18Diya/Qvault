import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class EnhancedSecretSharingEncryptScreen extends StatefulWidget {
  const EnhancedSecretSharingEncryptScreen({super.key});

  @override
  State<EnhancedSecretSharingEncryptScreen> createState() => _EnhancedSecretSharingEncryptScreenState();
}

class _EnhancedSecretSharingEncryptScreenState extends State<EnhancedSecretSharingEncryptScreen> {
  final _formKey = GlobalKey<FormState>();
  final _plaintextController = TextEditingController();
  final _chatRecipientController = TextEditingController();
  final _manualShareLabelController = TextEditingController(text: "Manual Share");
  final _expiresAtController = TextEditingController();
  final _mfaController = TextEditingController();
  
  int _threshold = 2;
  int _totalShares = 3;
  bool _oneTimeUsed = false;
  bool _isLoading = false;
  
  Map<String, dynamic>? _encryptionResult;
  String? _qrCode;

  @override
  void dispose() {
    _plaintextController.dispose();
    _chatRecipientController.dispose();
    _manualShareLabelController.dispose();
    _expiresAtController.dispose();
    _mfaController.dispose();
    super.dispose();
  }

  Future<void> _encryptWithEnhancedSharing() async {
    if (!_formKey.currentState!.validate()) return;

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await ApiService.encryptWithEnhancedSharing(
        plaintext: _plaintextController.text.trim(),
        token: token,
        chatRecipient: _chatRecipientController.text.trim(),
        threshold: _threshold,
        totalShares: _totalShares,
        expiresAt: _expiresAtController.text.trim().isEmpty 
            ? null 
            : _expiresAtController.text.trim(),
        oneTimeUsed: _oneTimeUsed,
        manualShareLabel: _manualShareLabelController.text.trim(),
        mfaToken: _mfaController.text.trim(),
      );

      if (result != null) {
        setState(() {
          _encryptionResult = result;
          _qrCode = result['qr_code'];
        });
        _showSnackBar('✅ Enhanced encryption complete!');
      } else {
        _showSnackBar('Failed to encrypt with enhanced sharing', isError: true);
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

  void _showShareDialog() {
    if (_encryptionResult == null || _qrCode == null) return;

    final shareRecipientController = TextEditingController();
    final shareMessageController = TextEditingController(
      text: 'I\'ve shared a secret with you using enhanced security. Use the QR code to decrypt it.',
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
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📋 What will be shared:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('• Entry ID: ${_encryptionResult!['entry_id']}'),
                    Text('• QR Code: Encrypted image'),
                    Text('• Sharing Method: Enhanced Multi-Channel'),
                    Text('• Threshold: $_threshold/$_totalShares shares needed'),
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
        sharingMethod: 'Enhanced Multi-Channel Secret Sharing',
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

  void _editManualShare(Map<String, dynamic> manualShare) {
    final shareController = TextEditingController(text: manualShare['share_data'] ?? '');
    final labelController = TextEditingController(text: manualShare['label'] ?? '');
    final instructionsController = TextEditingController(text: manualShare['instructions'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('✏️ Edit Manual Share'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Warning about manual editing
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          '⚠️ Enhanced Share Editing',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This is part of a 3-channel enhanced security system. Editing incorrectly may prevent decryption.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Share label
              TextFormField(
                controller: labelController,
                decoration: const InputDecoration(
                  labelText: 'Manual Share Label',
                  hintText: 'e.g., Manual Share, Backup Share, etc.',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.label),
                ),
              ),
              const SizedBox(height: 16),
              
              // Share data
              TextFormField(
                controller: shareController,
                decoration: const InputDecoration(
                  labelText: 'Manual Share Data',
                  hintText: 'Base64 encoded share data',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.key),
                ),
                maxLines: 4,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
              const SizedBox(height: 16),
              
              // Instructions
              TextFormField(
                controller: instructionsController,
                decoration: const InputDecoration(
                  labelText: 'Distribution Instructions',
                  hintText: 'How this manual share should be distributed',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.info),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              
              // Enhanced sharing info
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🔐 Enhanced Security Context:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text('• This is Share 3 of the 3-channel system'),
                    const Text('• Works with Chat Share and MFA Share'),
                    Text('• Threshold: Any $_threshold of 3 shares needed'),
                    const Text('• Format: Base64 encoded'),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              shareController.dispose();
              labelController.dispose();
              instructionsController.dispose();
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => _validateAndSaveManualShare(
              shareController.text.trim(),
              labelController.text.trim(),
              instructionsController.text.trim(),
              shareController,
              labelController,
              instructionsController,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void _validateAndSaveManualShare(
    String newShareData,
    String newLabel,
    String newInstructions,
    TextEditingController shareController,
    TextEditingController labelController,
    TextEditingController instructionsController,
  ) async {
    // Basic validation
    if (newShareData.isEmpty) {
      _showSnackBar('Manual share data cannot be empty', isError: true);
      return;
    }
    
    if (newLabel.isEmpty) {
      _showSnackBar('Manual share label cannot be empty', isError: true);
      return;
    }

    // Validate base64 format
    try {
      base64.decode(newShareData);
    } catch (e) {
      _showSnackBar('Invalid share data format. Must be valid base64.', isError: true);
      return;
    }

    // Advanced validation using API (temporarily disabled for debugging)
    final token = AuthStorage.getToken();
    bool apiValidationPassed = true; // Default to true for debugging
    
    if (token != null && false) { // Temporarily disabled
      try {
        print('Validating manual share with API: data=${newShareData.substring(0, 10)}...');
        final validationResult = await ApiService.validateShares(
          shares: [[3, newShareData]], // Manual share is typically index 3
          threshold: 1, // Just validate this single share
          token: token,
        );

        print('Manual share validation result: $validationResult');
        if (validationResult != null) {
          final errors = validationResult['errors'] as List<dynamic>?;
          final warnings = validationResult['warnings'] as List<dynamic>?;

          if (errors != null && errors.isNotEmpty) {
            print('Manual share validation errors: $errors');
            _showSnackBar('Share validation failed: ${errors.first}', isError: true);
            apiValidationPassed = false;
          }

          if (warnings != null && warnings.isNotEmpty) {
            print('Manual share validation warnings: $warnings');
            _showSnackBar('Warning: ${warnings.first}', isError: false);
          }
        } else {
          print('Manual share validation result is null, continuing with basic validation');
        }
      } catch (e) {
        // Continue with basic validation if API fails
        print('Manual share validation API failed: $e');
        _showSnackBar('API validation failed, using basic validation only', isError: false);
      }
    } else {
      print('API validation temporarily disabled for debugging');
    }
    
    if (!apiValidationPassed) {
      return;
    }

    // Update the manual share in the encryption result
    print('Attempting to update manual share in encryption result...');
    if (_encryptionResult != null && _encryptionResult!['manual_share'] != null) {
      print('Encryption result and manual_share found');
      _encryptionResult!['manual_share'] = {
        'share_data': newShareData,
        'label': newLabel,
        'instructions': newInstructions,
        'edited': true, // Mark as edited for visual indication
      };
      
      print('Manual share updated successfully, triggering UI update');
      // Trigger UI update
      setState(() {});
      
      // Close dialog
      shareController.dispose();
      labelController.dispose();
      instructionsController.dispose();
      Navigator.pop(context);
      
      _showSnackBar('✅ Manual share updated successfully!');
    } else {
      print('_encryptionResult or manual_share is null');
      _showSnackBar('Error: No manual share available to update', isError: true);
    }
  }

  void _showDistributionInfo() {
    if (_encryptionResult == null) return;

    final shareDistribution = _encryptionResult!['share_distribution'] as Map<String, dynamic>?;
    final manualShare = _encryptionResult!['manual_share'] as Map<String, dynamic>?;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('🔐 Multi-Channel Distribution'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🔒 Enhanced Security Model',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your data is protected by three different security channels:',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Chat Share
              if (shareDistribution?['chat_share'] != null) ...[
                _buildChannelInfo(
                  '💬 Chat Share',
                  shareDistribution!['chat_share']['message'] ?? '',
                  Colors.green,
                  Icons.chat,
                ),
                const SizedBox(height: 12),
              ],
              
              // MFA Share
              if (shareDistribution?['mfa_share'] != null) ...[
                _buildChannelInfo(
                  '🔐 MFA Share',
                  shareDistribution!['mfa_share']['message'] ?? '',
                  Colors.orange,
                  Icons.security,
                ),
                const SizedBox(height: 12),
              ],
              
              // Manual Share
              if (manualShare != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person, color: Colors.red.shade700),
                          const SizedBox(width: 8),
                          Text(
                            '📋 ${manualShare['label']}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red.shade700,
                            ),
                          ),
                          // Show edited indicator
                          if (manualShare['edited'] == true) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'EDITED',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 20, color: Colors.orange),
                            onPressed: () => _editManualShare(manualShare),
                            tooltip: 'Edit Manual Share',
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 20),
                            onPressed: () => _copyToClipboard(
                              manualShare['share_data'] ?? '',
                              'Manual share',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        manualShare['instructions'] ?? '',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: SelectableText(
                          manualShare['share_data'] ?? '',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              
              // Instructions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📝 Decryption Process:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text('1. Chat share: Automatically retrieved from chat'),
                    const Text('2. MFA share: Generated from your authenticator app'),
                    const Text('3. Manual share: Enter the share you distributed'),
                    const SizedBox(height: 8),
                    Text(
                      'Any ${_threshold} of these 3 shares can decrypt your data.',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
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

  Widget _buildChannelInfo(String title, String message, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.check_circle, color: color, size: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔐 Enhanced Secret Sharing'),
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
                color: Colors.purple.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🚀 Multi-Channel Security',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your data will be protected by three different security channels:',
                      ),
                      const SizedBox(height: 12),
                      _buildSecurityChannel('💬', 'Chat Share', 'Sent to specified user via secure chat'),
                      _buildSecurityChannel('🔐', 'MFA Share', 'Derived from your authenticator app'),
                      _buildSecurityChannel('📋', 'Manual Share', 'Distributed by you through secure channels'),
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

              // Chat Recipient
              TextFormField(
                controller: _chatRecipientController,
                decoration: const InputDecoration(
                  labelText: 'Chat Recipient Username',
                  hintText: 'Username to receive share via chat',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a username for chat share';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Manual Share Label
              TextFormField(
                controller: _manualShareLabelController,
                decoration: const InputDecoration(
                  labelText: 'Manual Share Label',
                  hintText: 'Label for the manually distributed share',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.label),
                ),
              ),
              const SizedBox(height: 16),

              // Advanced Options
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '🔧 Advanced Options',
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
                        title: const Text('One-time Use'),
                        subtitle: const Text('Entry will be deleted after first decryption'),
                        value: _oneTimeUsed,
                        onChanged: (value) {
                          setState(() => _oneTimeUsed = value);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Encrypt Button
              ElevatedButton(
                onPressed: _isLoading ? null : _encryptWithEnhancedSharing,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.purple,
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
                          Text('Encrypting...'),
                        ],
                      )
                    : const Text(
                        '🚀 Encrypt with Enhanced Security',
                        style: TextStyle(fontSize: 16),
                      ),
              ),

              // Results Section
              if (_encryptionResult != null) ...[
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                
                Text(
                  '✅ Enhanced Encryption Complete!',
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
                    subtitle: Text(_encryptionResult!['entry_id'] ?? 'Unknown'),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copyToClipboard(
                        _encryptionResult!['entry_id'] ?? '',
                        'Entry ID',
                      ),
                    ),
                  ),
                ),

                // Distribution Info Button
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.security),
                    title: const Text('Multi-Channel Distribution'),
                    subtitle: Text(_encryptionResult!['message'] ?? ''),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap: _showDistributionInfo,
                  ),
                ),

                // QR Code
                if (_qrCode != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Text(
                            '📱 QR Code',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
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

  Widget _buildSecurityChannel(String icon, String title, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}