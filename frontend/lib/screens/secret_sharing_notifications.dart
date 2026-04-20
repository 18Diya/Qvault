import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class SecretSharingNotificationsScreen extends StatefulWidget {
  const SecretSharingNotificationsScreen({super.key});

  @override
  State<SecretSharingNotificationsScreen> createState() => _SecretSharingNotificationsScreenState();
}

class _SecretSharingNotificationsScreenState extends State<SecretSharingNotificationsScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    setState(() => _isLoading = true);

    try {
      final result = await ApiService.getReceivedSecretSharingNotifications(token: token);
      if (result != null) {
        setState(() {
          _notifications = List<Map<String, dynamic>>.from(result['notifications'] ?? []);
        });
      }
    } catch (e) {
      _showSnackBar('Error loading notifications: $e', isError: true);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(int messageId) async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    try {
      final success = await ApiService.markNotificationAsRead(
        messageId: messageId,
        token: token,
      );
      
      if (success) {
        setState(() {
          final index = _notifications.indexWhere((n) => n['message_id'] == messageId);
          if (index != -1) {
            _notifications[index]['is_read'] = true;
          }
        });
      }
    } catch (e) {
      _showSnackBar('Error marking as read: $e', isError: true);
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

  void _showNotificationDetails(Map<String, dynamic> notification) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('🔐 Secret Sharing from ${notification['sender_username']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Message
              Text(
                notification['message'] ?? 'Secret shared with you',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 16),
              
              // Entry ID
              const Text(
                'Entry ID:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        notification['entry_id'],
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copyToClipboard(
                        notification['entry_id'],
                        'Entry ID',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Sharing details
              Text(
                'Sharing Method: ${notification['sharing_method']}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                'Threshold: ${notification['threshold']}/${notification['total_shares']} shares needed',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 16),
              
              // QR Code
              const Text(
                'QR Code:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Image.memory(
                    base64Decode(notification['qr_code']),
                    width: 200,
                    height: 200,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Timestamps
              Text(
                'Received: ${_formatDateTime(notification['received_at'])}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigate to decrypt screen with the entry ID
              Navigator.pushNamed(
                context,
                '/secret-sharing-decrypt',
                arguments: {'entry_id': notification['entry_id']},
              );
            },
            child: const Text('Go to Decrypt'),
          ),
          ElevatedButton(
            onPressed: () => _showInlineDecryptDialog(notification),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Decrypt Here'),
          ),
          ElevatedButton(
            onPressed: () => _saveQRToDecryptFolder(notification),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save to Decrypt Folder'),
          ),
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

  Future<void> _saveQRToDecryptFolder(Map<String, dynamic> notification) async {
    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    try {
      // Save the QR code to the user's generated QR list for easy access
      final result = await ApiService.saveGeneratedQR(
        notification['qr_code'],
        token,
        decryptionKey: 'Received from ${notification['sender_username']} - Entry: ${notification['entry_id']}',
      );

      if (result != null) {
        Navigator.pop(context); // Close the dialog
        _showSnackBar('✅ QR code saved to your decrypt folder!');
      } else {
        _showSnackBar('Failed to save QR code', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error saving QR code: $e', isError: true);
    }
  }

  void _quickShareQR(Map<String, dynamic> notification) {
    final shareRecipientController = TextEditingController();
    final shareMessageController = TextEditingController(
      text: 'Forwarding a secret that was shared with me. Entry ID: ${notification['entry_id']}',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📤 Forward QR Code'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Forward this QR code from ${notification['sender_username']} to another user.',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              
              // Recipient username
              TextFormField(
                controller: shareRecipientController,
                decoration: const InputDecoration(
                  labelText: 'Recipient Username',
                  hintText: 'Enter username to forward to',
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
            onPressed: () => _forwardQRCode(
              notification,
              shareRecipientController.text.trim(),
              shareMessageController.text.trim(),
              shareRecipientController,
              shareMessageController,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Forward'),
          ),
        ],
      ),
    );
  }

  Future<void> _forwardQRCode(
    Map<String, dynamic> notification,
    String recipientUsername,
    String message,
    TextEditingController recipientController,
    TextEditingController messageController,
  ) async {
    if (recipientUsername.isEmpty) {
      _showSnackBar('Please enter a recipient username', isError: true);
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
        entryId: notification['entry_id'],
        qrCode: notification['qr_code'],
        sharingMethod: '${notification['sharing_method']} (Forwarded)',
        threshold: notification['threshold'],
        totalShares: notification['total_shares'],
        message: message.isEmpty ? 'Forwarded from ${notification['sender_username']}' : message,
        token: token,
      );

      if (result != null) {
        // Close the dialog
        recipientController.dispose();
        messageController.dispose();
        Navigator.pop(context);
        
        _showSnackBar('✅ QR code forwarded successfully to $recipientUsername!');
      } else {
        _showSnackBar('Failed to forward QR code', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error forwarding QR code: $e', isError: true);
    }
  }

  void _showInlineDecryptDialog(Map<String, dynamic> notification) {
    final share1Controller = TextEditingController();
    final share2Controller = TextEditingController();
    final share3Controller = TextEditingController();
    final mfaController = TextEditingController();
    bool isDecrypting = false;
    String? decryptedMessage;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('🔓 Decrypt Secret Here'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Instructions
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
                          '🔑 Decryption Requirements:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text('• Entry ID: ${notification['entry_id']}'),
                        Text('• Need ${notification['threshold']} of ${notification['total_shares']} shares'),
                        const Text('• Your Google Authenticator MFA code'),
                        const SizedBox(height: 8),
                        const Text(
                          'Enter the shares that were distributed when this secret was created, plus your current MFA code.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Share inputs
                  const Text(
                    '🔐 Enter Shares:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  
                  // Share 1
                  TextFormField(
                    controller: share1Controller,
                    decoration: const InputDecoration(
                      labelText: 'Share 1 (Chat/Manual)',
                      hintText: 'Enter the first share...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.key),
                    ),
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 12),
                  
                  // Share 2
                  TextFormField(
                    controller: share2Controller,
                    decoration: const InputDecoration(
                      labelText: 'Share 2 (MFA-derived)',
                      hintText: 'Enter the second share...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.security),
                    ),
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 12),
                  
                  // Share 3
                  TextFormField(
                    controller: share3Controller,
                    decoration: const InputDecoration(
                      labelText: 'Share 3 (Manual/Backup)',
                      hintText: 'Enter the third share...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.backup),
                    ),
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 16),
                  
                  // MFA Code input
                  const Text(
                    '🔐 MFA Authentication:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: mfaController,
                    decoration: const InputDecoration(
                      labelText: 'Google Authenticator Code',
                      hintText: 'Enter 6-digit MFA code',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone_android),
                    ),
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                  ),
                  const SizedBox(height: 16),
                  
                  // Decrypted message display
                  if (decryptedMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.green.shade700),
                              const SizedBox(width: 8),
                              const Text(
                                '✅ Decryption Successful!',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Decrypted Message:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            decryptedMessage!,
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _copyToClipboard(decryptedMessage!, 'Decrypted message'),
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy Message'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                share1Controller.dispose();
                share2Controller.dispose();
                share3Controller.dispose();
                mfaController.dispose();
                Navigator.pop(context);
              },
              child: const Text('Close'),
            ),
            if (decryptedMessage == null)
              ElevatedButton(
                onPressed: isDecrypting ? null : () => _performInlineDecryption(
                  notification,
                  share1Controller,
                  share2Controller,
                  share3Controller,
                  mfaController,
                  setDialogState,
                  (message) => setDialogState(() {
                    decryptedMessage = message;
                    isDecrypting = false;
                  }),
                  () => setDialogState(() => isDecrypting = false),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  foregroundColor: Colors.white,
                ),
                child: isDecrypting
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text('Decrypting...'),
                        ],
                      )
                    : const Text('🔓 Decrypt Now'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _performInlineDecryption(
    Map<String, dynamic> notification,
    TextEditingController share1Controller,
    TextEditingController share2Controller,
    TextEditingController share3Controller,
    TextEditingController mfaController,
    StateSetter setDialogState,
    Function(String) onSuccess,
    Function() onError,
  ) async {
    // Validate inputs
    final shares = [
      share1Controller.text.trim(),
      share2Controller.text.trim(),
      share3Controller.text.trim(),
    ];
    
    final nonEmptyShares = shares.where((s) => s.isNotEmpty).toList();
    final mfaCode = mfaController.text.trim();
    
    if (nonEmptyShares.length < notification['threshold']) {
      _showSnackBar('Please enter at least ${notification['threshold']} shares', isError: true);
      onError();
      return;
    }
    
    if (mfaCode.isEmpty || mfaCode.length != 6) {
      _showSnackBar('Please enter a valid 6-digit MFA code', isError: true);
      onError();
      return;
    }

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      onError();
      return;
    }

    setDialogState(() {});

    try {
      // Prepare shares for API call
      List<List<dynamic>> sharesList = [];
      for (int i = 0; i < shares.length; i++) {
        if (shares[i].isNotEmpty) {
          sharesList.add([i + 1, shares[i]]);
        }
      }

      // Check if this is enhanced sharing (with MFA)
      final isEnhancedSharing = notification['sharing_method']?.toString().contains('Enhanced') ?? false;
      
      Map<String, dynamic>? result;
      
      if (isEnhancedSharing) {
        // Use enhanced decryption with MFA
        result = await ApiService.decryptWithEnhancedSharing(
          entryId: notification['entry_id'],
          manualShare: shares[2], // Share 3 as manual share
          mfaToken: mfaCode,
          token: token,
          chatShare: shares[0], // Share 1 as chat share
        );
      } else {
        // Use regular secret sharing decryption
        result = await ApiService.decryptWithSecretSharing(
          entryId: notification['entry_id'],
          shares: sharesList,
          token: token,
          mfaToken: mfaCode,
        );
      }

      if (result != null && result['plaintext'] != null) {
        onSuccess(result['plaintext']);
        _showSnackBar('✅ Successfully decrypted the secret!');
      } else {
        _showSnackBar('Failed to decrypt. Please check your shares and MFA code.', isError: true);
        onError();
      }
    } catch (e) {
      _showSnackBar('Decryption error: $e', isError: true);
      onError();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🔐 Secret Sharing Notifications'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadNotifications,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.notifications_none,
                        size: 64,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'No secret sharing notifications',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'When someone shares a secret with you,\nit will appear here',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                      final notification = _notifications[index];
                      final isRead = notification['is_read'] ?? false;
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: isRead ? 1 : 3,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isRead ? Colors.grey : Colors.blue,
                            child: Icon(
                              Icons.security,
                              color: Colors.white,
                              size: isRead ? 20 : 24,
                            ),
                          ),
                          title: Text(
                            '🔐 Secret from ${notification['sender_username']}',
                            style: TextStyle(
                              fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notification['message'] ?? 'Secret shared with you',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${notification['sharing_method']} • ${notification['threshold']}/${notification['total_shares']} shares',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              Text(
                                _formatDateTime(notification['received_at']),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Quick decrypt button
                              IconButton(
                                icon: const Icon(Icons.lock_open, color: Colors.purple),
                                onPressed: () => _showInlineDecryptDialog(notification),
                                tooltip: 'Decrypt Here',
                              ),
                              // Quick share button
                              IconButton(
                                icon: const Icon(Icons.forward, color: Colors.green),
                                onPressed: () => _quickShareQR(notification),
                                tooltip: 'Forward QR Code',
                              ),
                              if (!isRead)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_ios),
                            ],
                          ),
                          onTap: () {
                            if (!isRead) {
                              _markAsRead(notification['message_id']);
                            }
                            _showNotificationDetails(notification);
                          },
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}