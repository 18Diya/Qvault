import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../widgets/theme_toggle_button.dart';

class SecretSharingDecryptScreen extends StatefulWidget {
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const SecretSharingDecryptScreen({super.key, this.onToggleTheme, this.isDarkMode = false});

  @override
  State<SecretSharingDecryptScreen> createState() => _SecretSharingDecryptScreenState();
}

class _SecretSharingDecryptScreenState extends State<SecretSharingDecryptScreen> {
  final _formKey = GlobalKey<FormState>();
  final _entryIdController = TextEditingController();
  final _mfaController = TextEditingController();
  
  bool _isLoading = false;
  bool _isLoadingShares = false;
  bool _isLoadingNotifications = false;
  
  Map<String, dynamic>? _shareInfo;
  Map<String, dynamic>? _decryptionResult;
  List<ManualShareInput> _manualShareInputs = [];
  List<Map<String, dynamic>> _receivedNotifications = [];
  bool _isManualMode = false;

  @override
  void initState() {
    super.initState();
    _loadReceivedNotifications();
  }

  @override
  void dispose() {
    _entryIdController.dispose();
    _mfaController.dispose();
    for (var input in _manualShareInputs) {
      input.dispose();
    }
    super.dispose();
  }

  Future<void> _loadShareInfo() async {
    if (_entryIdController.text.trim().isEmpty) {
      _showSnackBar('Please enter an Entry ID', isError: true);
      return;
    }

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    setState(() => _isLoadingShares = true);

    try {
      final result = await ApiService.getShareInfo(
        entryId: _entryIdController.text.trim(),
        token: token,
      );

      if (result != null) {
        setState(() {
          _shareInfo = result;
          _isManualMode = result['distribution_method'] == 'manual_external';
          if (_isManualMode) {
            _initializeManualShareInputs();
          } else {
            _initializeShareInputs();
          }
        });
        _showSnackBar('✅ Share information loaded!');
      } else {
        _showSnackBar('Failed to load share information', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error: $e', isError: true);
    } finally {
      setState(() => _isLoadingShares = false);
    }
  }

  Future<void> _loadReceivedNotifications() async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    setState(() => _isLoadingNotifications = true);

    try {
      final result = await ApiService.getReceivedSecretSharingNotifications(token: token);
      if (result != null) {
        setState(() {
          _receivedNotifications = List<Map<String, dynamic>>.from(result['notifications'] ?? []);
        });
      }
    } catch (e) {
      print('Error loading notifications: $e');
    } finally {
      setState(() => _isLoadingNotifications = false);
    }
  }

  void _selectNotificationEntry(Map<String, dynamic> notification) {
    setState(() {
      _entryIdController.text = notification['entry_id'];
    });
    _loadShareInfo();
  }

  void _initializeManualShareInputs() {
    // Clear existing inputs
    for (var input in _manualShareInputs) {
      input.dispose();
    }
    _manualShareInputs.clear();

    if (_shareInfo == null) return;

    final threshold = _shareInfo!['threshold'] as int? ?? 2;
    final totalShares = _shareInfo!['total_shares'] as int? ?? 3;

    // Create empty input fields for manual entry
    for (int i = 1; i <= totalShares; i++) {
      _manualShareInputs.add(ManualShareInput(
        index: i,
        label: 'Share $i',
      ));
    }

    setState(() {});
  }

  void _initializeShareInputs() {
    // Legacy method for demo/stored shares
    if (_shareInfo == null) return;

    final shares = _shareInfo!['shares'] as Map<String, dynamic>?;
    if (shares == null) return;

    // This is for backward compatibility with stored shares
    // In manual mode, we don't use this
  }

  Future<void> _decryptWithShares() async {
    if (!_formKey.currentState!.validate()) return;

    final token = AuthStorage.getToken();
    if (token == null) {
      _showSnackBar('Please log in first', isError: true);
      return;
    }

    // Get selected shares
    List<List<dynamic>> selectedShares;
    
    if (_isManualMode) {
      selectedShares = _manualShareInputs
          .where((input) => input.isSelected && input.shareValue.trim().isNotEmpty)
          .map((input) => [input.index, input.shareValue.trim()])
          .toList();
    } else {
      // Legacy mode for stored shares
      selectedShares = [];
    }

    if (selectedShares.isEmpty) {
      _showSnackBar('Please enter at least one share', isError: true);
      return;
    }

    final threshold = _shareInfo?['threshold'] ?? 2;
    if (selectedShares.length < threshold) {
      _showSnackBar('Need at least $threshold shares to decrypt', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await ApiService.decryptWithSecretSharing(
        entryId: _entryIdController.text.trim(),
        shares: selectedShares,
        token: token,
        mfaToken: _mfaController.text.trim(),
      );

      if (result != null) {
        setState(() => _decryptionResult = result);
        _showSnackBar('✅ Successfully decrypted!');
      } else {
        _showSnackBar('Failed to decrypt with provided shares', isError: true);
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
        title: const Text('🔓 Secret Sharing Decrypt'),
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
                        '🔓 Decrypt with Secret Shares',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Enter the Entry ID to load available shares, then provide the required number of shares to decrypt the data.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Entry ID Input
              TextFormField(
                controller: _entryIdController,
                decoration: InputDecoration(
                  labelText: 'Entry ID',
                  hintText: 'Enter the encrypted entry ID...',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.key),
                  suffixIcon: IconButton(
                    icon: _isLoadingShares 
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                    onPressed: _isLoadingShares ? null : _loadShareInfo,
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter an Entry ID';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _loadShareInfo(),
              ),
              const SizedBox(height: 16),

              // Received Notifications Section
              if (_receivedNotifications.isNotEmpty) ...[
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.inbox, color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              '📥 Received QR Codes',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            if (_isLoadingNotifications)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'QR codes and Entry IDs received from other users:',
                          style: TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        ...(_receivedNotifications.take(5).map((notification) => 
                          _buildNotificationItem(notification)
                        ).toList()),
                        if (_receivedNotifications.length > 5) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => Navigator.pushNamed(context, '/secret-sharing-notifications'),
                            child: Text('View all ${_receivedNotifications.length} notifications'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Load Shares Button
              ElevatedButton(
                onPressed: _isLoadingShares ? null : _loadShareInfo,
                child: _isLoadingShares
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Loading Shares...'),
                        ],
                      )
                    : const Text('🔍 Load Share Information'),
              ),

              // Share Information
              if (_shareInfo != null) ...[
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '📊 Entry Information',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildInfoRow('Threshold', '${_shareInfo!['threshold']} shares needed'),
                        _buildInfoRow('Total Shares', '${_shareInfo!['total_shares']} shares generated'),
                        _buildInfoRow('Distribution', _shareInfo!['distribution_method'] ?? 'unknown'),
                        if (_shareInfo!['shares_stored'] == false) ...[
                          _buildInfoRow('Shares Stored', 'No (Manual Distribution)'),
                        ] else ...[
                          _buildInfoRow('Available', '${_shareInfo!['available_shares']} shares available'),
                        ],
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _isManualMode ? Colors.orange.shade50 : Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _isManualMode ? Colors.orange.shade200 : Colors.blue.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_isManualMode) ...[
                                const Text(
                                  '🔐 Manual Share Entry Required',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange,
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              Text(
                                _shareInfo!['message'] ?? _shareInfo!['instructions'] ?? 'No instructions available',
                                style: const TextStyle(fontSize: 14),
                              ),
                              if (_shareInfo!['next_steps'] != null) ...[
                                const SizedBox(height: 8),
                                ...(_shareInfo!['next_steps'] as List<dynamic>).map((step) => 
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Text('• $step', style: const TextStyle(fontSize: 12)),
                                  )
                                ).toList(),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Share Inputs
                if (_isManualMode && _manualShareInputs.isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '🔑 Enter Shares Manually',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Enter at least ${_shareInfo!['threshold']} shares that were distributed when this entry was created:',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 16),
                          ..._manualShareInputs.map((input) => _buildManualShareInput(input)),
                          
                          // MFA Code input
                          const SizedBox(height: 16),
                          const Text(
                            '🔐 MFA Authentication (Required):',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _mfaController,
                            decoration: const InputDecoration(
                              labelText: 'Google Authenticator Code',
                              hintText: 'Enter 6-digit MFA code for security',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.phone_android),
                              helperText: 'Required: Provide MFA code for security during decryption',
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
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Decrypt Button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _decryptWithShares,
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
                              Text('Decrypting...'),
                            ],
                          )
                        : const Text(
                            '🔓 Decrypt with Selected Shares',
                            style: TextStyle(fontSize: 16),
                          ),
                  ),
                ] else if (!_isManualMode) ...[
                  // Legacy stored shares UI (for backward compatibility)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '🔑 Legacy Entry',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'This entry uses stored shares (legacy mode):',
                            style: TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Legacy entries with stored shares are not supported in this interface. Please use the original decryption method.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],

              // Decryption Result
              if (_decryptionResult != null) ...[
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                
                Text(
                  '✅ Decryption Successful!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Sender/Receiver Information
                if (_decryptionResult!['sender_username'] != null || _decryptionResult!['receiver_username'] != null) ...[
                  Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.info_outline, color: Colors.blue),
                              SizedBox(width: 8),
                              Text(
                                'Sharing Information',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_decryptionResult!['sender_username'] != null) ...[
                            _buildInfoRow('Shared by', _decryptionResult!['sender_username']),
                          ],
                          if (_decryptionResult!['receiver_username'] != null) ...[
                            _buildInfoRow('Intended for', _decryptionResult!['receiver_username']),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Decrypted Text
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.message, color: Colors.green),
                            const SizedBox(width: 8),
                            const Text(
                              'Decrypted Message',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.copy),
                              onPressed: () => _copyToClipboard(
                                _decryptionResult!['plaintext'] ?? '',
                                'Decrypted message',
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
                          child: Text(
                            _decryptionResult!['plaintext'] ?? 'No content',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Success Message
                if (_decryptionResult!['message'] != null) ...[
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
                              _decryptionResult!['message'],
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

  Widget _buildManualShareInput(ManualShareInput input) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Checkbox(
                    value: input.isSelected,
                    onChanged: (value) {
                      setState(() => input.isSelected = value ?? false);
                    },
                  ),
                  Text(
                    '${input.label} (Index: ${input.index})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (input.isSelected) ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: input.controller,
                  decoration: const InputDecoration(
                    labelText: 'Enter Share Value',
                    hintText: 'Paste the share data here...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  maxLines: 3,
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  validator: (value) {
                    if (input.isSelected && (value == null || value.trim().isEmpty)) {
                      return 'Please enter the share value';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Paste the share data that was distributed for this index.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShareInput(ShareInput input) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Checkbox(
                    value: input.isSelected,
                    onChanged: (value) {
                      setState(() => input.isSelected = value ?? false);
                    },
                  ),
                  Text(
                    '${input.label} (Index: ${input.index})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (input.isSelected) ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: input.controller,
                  decoration: const InputDecoration(
                    labelText: 'Share Value',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  readOnly: true, // Pre-filled from API
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem(Map<String, dynamic> notification) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Card(
        elevation: 1,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.green.shade100,
            child: Icon(Icons.qr_code, color: Colors.green.shade700, size: 20),
          ),
          title: Text(
            'From: ${notification['sender_username']}',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Entry ID: ${notification['entry_id']}',
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              ),
              Text(
                '${notification['sharing_method']} • ${notification['threshold']}/${notification['total_shares']} shares',
                style: const TextStyle(fontSize: 11),
              ),
              Text(
                _formatDateTime(notification['received_at']),
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.input, color: Colors.blue),
                onPressed: () => _selectNotificationEntry(notification),
                tooltip: 'Use this Entry ID',
              ),
              IconButton(
                icon: const Icon(Icons.lock_open, color: Colors.purple),
                onPressed: () => _quickDecryptFromNotification(notification),
                tooltip: 'Quick Decrypt',
              ),
            ],
          ),
          onTap: () => _selectNotificationEntry(notification),
        ),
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

  void _quickDecryptFromNotification(Map<String, dynamic> notification) {
    // Pre-fill the entry ID and load share info
    setState(() {
      _entryIdController.text = notification['entry_id'];
    });
    
    // Load share info and then show quick decrypt dialog
    _loadShareInfo().then((_) {
      if (_shareInfo != null) {
        _showQuickDecryptDialog(notification);
      }
    });
  }

  void _showQuickDecryptDialog(Map<String, dynamic> notification) {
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
          title: Text('🔓 Quick Decrypt: ${notification['sender_username']}'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Entry info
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
                          '📋 Entry Information:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text('Entry ID: ${notification['entry_id']}'),
                        Text('From: ${notification['sender_username']}'),
                        Text('Method: ${notification['sharing_method']}'),
                        Text('Threshold: ${notification['threshold']}/${notification['total_shares']} shares needed'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Share inputs
                  const Text(
                    '🔐 Enter Your Shares:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  
                  // Share 1
                  TextFormField(
                    controller: share1Controller,
                    decoration: const InputDecoration(
                      labelText: 'Share 1',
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
                      labelText: 'Share 2',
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
                      labelText: 'Share 3',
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
                    '🔐 MFA Authentication (Required):',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: mfaController,
                    decoration: const InputDecoration(
                      labelText: 'Google Authenticator Code',
                      hintText: 'Enter 6-digit MFA code for security',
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
                onPressed: isDecrypting ? null : () => _performQuickDecryption(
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

  Future<void> _performQuickDecryption(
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
    
    if (mfaCode.isEmpty) {
      _showSnackBar('MFA code is required', isError: true);
      onError();
      return;
    }
    
    if (mfaCode.length != 6) {
      _showSnackBar('MFA code must be 6 digits', isError: true);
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
      
      if (isEnhancedSharing && mfaCode.isNotEmpty) {
        // Use enhanced decryption with MFA
        result = await ApiService.decryptWithEnhancedSharing(
          entryId: notification['entry_id'],
          manualShare: shares[2], // Share 3 as manual share
          mfaToken: mfaCode,
          token: token,
          chatShare: shares[0], // Share 1 as chat share
        );
      } else {
        // Use regular secret sharing decryption (now with MFA support)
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
}

class ManualShareInput {
  final int index;
  final String label;
  final TextEditingController controller;
  bool isSelected;
  
  ManualShareInput({
    required this.index,
    required this.label,
  }) : controller = TextEditingController(),
       isSelected = false;

  String get shareValue => controller.text;

  void dispose() {
    controller.dispose();
  }
}

class ShareInput {
  final int index;
  final String label;
  final TextEditingController controller;
  bool isSelected;
  
  ShareInput({
    required this.index,
    required this.label,
    String? initialValue,
  }) : controller = TextEditingController(text: initialValue ?? ''),
       isSelected = false;

  String get shareValue => controller.text;

  void dispose() {
    controller.dispose();
  }
}