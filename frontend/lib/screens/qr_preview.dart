import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';

class QRPreviewScreen extends StatefulWidget {
  const QRPreviewScreen({super.key});

  @override
  State<QRPreviewScreen> createState() => _QRPreviewScreenState();
}

class _QRPreviewScreenState extends State<QRPreviewScreen> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _hintController = TextEditingController();
  final TextEditingController _decoy1Controller = TextEditingController();
  final TextEditingController _decoy2Controller = TextEditingController();
  final TextEditingController _fakeUrlController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  String? _qrCodeBase64;
  bool _isLoading = false;
  bool _disguiseEnabled = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Set default values
    _textController.text = "This is a secret message!";
    _hintController.text = "Personal note";
    _decoy1Controller.text = "Meeting at 3 PM";
    _decoy2Controller.text = "Don't forget to buy milk";
    _fakeUrlController.text = "https://example.com/meeting-notes";
    _passwordController.text = "preview123"; // Default password for preview
  }

  Future<void> _generatePreview() async {
    if (_textController.text.trim().isEmpty) {
      setState(() => _errorMessage = "Please enter some text to preview");
      return;
    }

    if (_passwordController.text.trim().length < 6) {
      setState(() => _errorMessage = "Password must be at least 6 characters long");
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Create the disguised payload
      final payload = {
        "real": _textController.text.trim(),
        "hint": _hintController.text.trim().isEmpty ? "Preview" : _hintController.text.trim(),
        "decoy1": _decoy1Controller.text.trim().isEmpty ? "Sample decoy 1" : _decoy1Controller.text.trim(),
        "decoy2": _decoy2Controller.text.trim().isEmpty ? "Sample decoy 2" : _decoy2Controller.text.trim(),
        "fake_url": _fakeUrlController.text.trim().isEmpty ? "https://example.com" : _fakeUrlController.text.trim(),
      };

      // Store the encrypted data to get a QR code
      final result = await ApiService.storeEncryptedData(
        encryptedText: jsonEncode(payload),
        password: _passwordController.text.trim(),
        disguise: _disguiseEnabled,
        fakeUrl: _fakeUrlController.text.trim(),
      );

      if (result != null && result['qr_code'] != null) {
        setState(() {
          _qrCodeBase64 = result['qr_code'];
        });
      } else {
        setState(() => _errorMessage = "Failed to generate QR code preview");
      }
    } catch (e) {
      setState(() => _errorMessage = "Error generating preview: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _copyQRCode() {
    if (_qrCodeBase64 != null) {
      Clipboard.setData(ClipboardData(text: _qrCodeBase64!));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("QR code data copied to clipboard"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Preview & Testing'),
        backgroundColor: Colors.purple.shade400,
        foregroundColor: Colors.white,
        actions: [
          if (_qrCodeBase64 != null)
            IconButton(
              onPressed: _copyQRCode,
              icon: const Icon(Icons.copy),
              tooltip: "Copy QR Data",
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.purple.shade50, Colors.blue.shade50],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.purple.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.qr_code_2, color: Colors.purple.shade600, size: 24),
                      const SizedBox(width: 8),
                      const Text(
                        "QR Code Preview & Testing",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Test how your encrypted content will look as a QR code with disguise options.",
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Input Section
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Content to Encrypt",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),

                    // Main text field
                    TextField(
                      controller: _textController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: "Secret Text",
                        hintText: "Enter the text you want to encrypt and hide in QR code",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.lock),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Password field
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: "Encryption Password",
                        hintText: "Enter a password for encryption (min 6 characters)",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.key),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "This password will be used to encrypt your content. Remember it for decryption!",
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 16),

                    // Disguise toggle
                    SwitchListTile(
                      title: const Text("Enable Disguise"),
                      subtitle: const Text("Hide real content with decoy information"),
                      value: _disguiseEnabled,
                      onChanged: (value) => setState(() => _disguiseEnabled = value),
                      activeColor: Colors.purple.shade400,
                    ),

                    if (_disguiseEnabled) ...[
                      const SizedBox(height: 16),
                      const Text(
                        "Disguise Settings",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),

                      // Hint field
                      TextField(
                        controller: _hintController,
                        decoration: InputDecoration(
                          labelText: "Hint",
                          hintText: "Brief description of the content",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.lightbulb_outline),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Decoy fields
                      TextField(
                        controller: _decoy1Controller,
                        decoration: InputDecoration(
                          labelText: "Decoy Text 1",
                          hintText: "Fake content to show initially",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.visibility_off),
                        ),
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: _decoy2Controller,
                        decoration: InputDecoration(
                          labelText: "Decoy Text 2",
                          hintText: "Another fake content option",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.visibility_off),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Fake URL field
                      TextField(
                        controller: _fakeUrlController,
                        decoration: InputDecoration(
                          labelText: "Fake URL",
                          hintText: "URL that QR code appears to link to",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.link),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Generate button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _generatePreview,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple.shade400,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.qr_code_2),
                                  SizedBox(width: 8),
                                  Text("Generate QR Preview"),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Error message
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade600, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // QR Code Preview
            if (_qrCodeBase64 != null) ...[
              const SizedBox(height: 24),
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.qr_code_scanner, color: Colors.green.shade600),
                          const SizedBox(width: 8),
                          const Text(
                            "Generated QR Code",
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // QR Code Image
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Image.memory(
                          base64Decode(_qrCodeBase64!),
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 16),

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
                            Row(
                              children: [
                                Icon(Icons.info_outline, color: Colors.blue.shade600, size: 16),
                                const SizedBox(width: 8),
                                const Text(
                                  "How to test:",
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text("1. Take a screenshot of this QR code"),
                            const Text("2. Go to the Decrypt screen"),
                            const Text("3. Paste the QR code data to test decryption"),
                            const Text("4. See how the disguise and reveal works"),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Action buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _copyQRCode,
                              icon: const Icon(Icons.copy),
                              label: const Text("Copy QR Data"),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.purple.shade400,
                                side: BorderSide(color: Colors.purple.shade400),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pushNamed(context, '/decrypt');
                              },
                              icon: const Icon(Icons.lock_open),
                              label: const Text("Test Decrypt"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade400,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Tips section
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.tips_and_updates, color: Colors.orange.shade600),
                        const SizedBox(width: 8),
                        const Text(
                          "QR Preview Tips",
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildTip("💡", "Use realistic decoy text that matches your use case"),
                    _buildTip("🔗", "Fake URLs should look legitimate to avoid suspicion"),
                    _buildTip("📝", "Keep hints brief but meaningful for easy identification"),
                    _buildTip("🧪", "Test different combinations to see what works best"),
                    _buildTip("📱", "QR codes work best when printed or displayed clearly"),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTip(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _hintController.dispose();
    _decoy1Controller.dispose();
    _decoy2Controller.dispose();
    _fakeUrlController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
