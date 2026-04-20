import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class MFASetupScreen extends StatefulWidget {
  const MFASetupScreen({Key? key}) : super(key: key);

  @override
  _MFASetupScreenState createState() => _MFASetupScreenState();
}

class _MFASetupScreenState extends State<MFASetupScreen> {
  final TextEditingController _verifyController = TextEditingController();
  
  Map<String, dynamic>? _mfaStatus;
  Map<String, dynamic>? _setupData;
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _loadMFAStatus();
  }

  Future<void> _loadMFAStatus() async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    setState(() => _isLoading = true);
    
    try {
      final status = await ApiService.getMFAStatus(token);
      setState(() {
        _mfaStatus = status;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = "Error loading MFA status: $e";
        _isLoading = false;
      });
    }
  }

  Future<void> _setupMFA() async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    setState(() => _isLoading = true);
    
    try {
      final setup = await ApiService.setupMFA(token);
      setState(() {
        _setupData = setup;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = "Error setting up MFA: $e";
        _isLoading = false;
      });
    }
  }

  Future<void> _verifyAndEnable() async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    setState(() => _isLoading = true);
    
    try {
      final success = await ApiService.verifyMFA(token, _verifyController.text.trim());
      
      if (success) {
        setState(() {
          _successMessage = "MFA enabled successfully!";
          _setupData = null;
          _isLoading = false;
        });
        await _loadMFAStatus(); // Refresh status
      } else {
        setState(() {
          _errorMessage = "Invalid code. Please try again.";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "Error verifying MFA: $e";
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Multi-Factor Authentication"),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _mfaStatus?['mfa_enabled'] == true 
                                      ? Icons.security 
                                      : Icons.security_outlined,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  "MFA Status: ${_mfaStatus?['mfa_enabled'] == true ? 'Enabled' : 'Disabled'}",
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (_mfaStatus?['mfa_enabled'] == true)
                              Text("Backup codes remaining: ${_mfaStatus?['backup_codes_remaining'] ?? 0}"),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Setup Section
                    if (_mfaStatus?['mfa_enabled'] != true) ...[
                      const Text(
                        "Setup Multi-Factor Authentication",
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Add an extra layer of security to your account. You'll need an authenticator app like Google Authenticator or Authy.",
                      ),
                      const SizedBox(height: 16),
                      
                      if (_setupData == null)
                        ElevatedButton(
                          onPressed: _setupMFA,
                          child: const Text("Start MFA Setup"),
                        )
                      else ...[
                        // QR Code and Setup
                        const Text(
                          "1. Scan this QR code with your authenticator app:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                            child: Image.memory(
                              base64Decode(_setupData!['qr_code']),
                              width: 200,
                              height: 200,
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 12),
                        
                        const Text(
                          "2. Or enter this key manually:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _setupData!['secret'],
                                  style: const TextStyle(fontFamily: 'monospace'),
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: _setupData!['secret']));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text("Secret copied to clipboard")),
                                  );
                                },
                                icon: const Icon(Icons.copy),
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 12),
                        
                        const Text(
                          "3. Enter the 6-digit code from your app:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _verifyController,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                decoration: const InputDecoration(
                                  labelText: "Verification Code",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: _verifyAndEnable,
                              child: const Text("Verify & Enable"),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 12),
                        
                        // Backup Codes
                        const Text(
                          "4. Save these backup codes safely:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "⚠️ Important: Save these backup codes in a safe place. You can use them to access your account if you lose your phone.",
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              ...(_setupData!['backup_codes'] as List).map(
                                (code) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Text(
                                    code,
                                    style: const TextStyle(fontFamily: 'monospace'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    
                    // Messages
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                        child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                      ),
                    ],
                    
                    if (_successMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                        child: Text(_successMessage!, style: const TextStyle(color: Colors.green)),
                      ),
                    ],
                  ],
                ),
              ),
    );
  }

  @override
  void dispose() {
    _verifyController.dispose();
    super.dispose();
  }
}