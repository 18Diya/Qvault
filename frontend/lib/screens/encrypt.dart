import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../widgets/theme_toggle_button.dart';

class EncryptScreen extends StatefulWidget {
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const EncryptScreen({super.key, this.onToggleTheme, this.isDarkMode = false});

  @override
  State<EncryptScreen> createState() => _EncryptScreenState();
}

class _EncryptScreenState extends State<EncryptScreen> with TickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _hintController = TextEditingController();
  final TextEditingController _decoy1Controller = TextEditingController();
  final TextEditingController _decoy2Controller = TextEditingController();
  final TextEditingController _fakeUrlController = TextEditingController();
  final TextEditingController _encryptionKeyController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final List<Uint8List> _imageBytesList = [];

  bool _oneTimeUse = false;
  bool _disguiseQR = true;
  bool _loading = false;
  String? _qrBase64;
  String? _encryptedId;
  String? _errorMessage;
  String? _successMessage;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );
    _animationController.forward();

    // Set default values
    _hintController.text = "Secure note";
    _decoy1Controller.text = "Meeting scheduled for 3 PM";
    _decoy2Controller.text = "Remember to submit the report";
    _fakeUrlController.text = "https://company-announcements.com";
  }

  @override
  void dispose() {
    _animationController.dispose();
    _textController.dispose();
    _hintController.dispose();
    _decoy1Controller.dispose();
    _decoy2Controller.dispose();
    _fakeUrlController.dispose();
    _encryptionKeyController.dispose();

    super.dispose();
  }

  String? _validateText(String? value) {
    final hasImages = _imageBytesList.isNotEmpty;
    final hasText = value != null && value.trim().isNotEmpty;
    if (!hasImages && !hasText) {
      return 'Enter text or add at least one image';
    }
    if (!hasImages && hasText && value!.trim().length < 3) {
      return 'Text must be at least 3 characters';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final text = _textController.text.trim();
      // Bundle text and/or images into a JSON payload string
      final Map<String, dynamic> contentPayload = {
        'type': 'bundle',
        if (text.isNotEmpty) 'text': text,
        if (_imageBytesList.isNotEmpty)
          'images': _imageBytesList
              .map((bytes) => {
                    'data': base64Encode(bytes),
                    'mime': 'image/png',
                  })
              .toList(),
      };
      final String encryptedContent = jsonEncode(contentPayload);

      final response = await ApiService.storeEncryptedData(
        encryptedText: encryptedContent,
        password: _encryptionKeyController.text.trim(),
        oneTimeUsed: _oneTimeUse,
        disguise: _disguiseQR,
        fakeUrl: _fakeUrlController.text.trim(),
      );

      if (response != null) {
        setState(() {
          _qrBase64 = response['qr_code'];
          _encryptedId = response['id'];
          _successMessage = "Successfully encrypted and generated QR code!";
        });
        final token = AuthStorage.getToken();
        final qr = response['qr_code'] as String?;
        if (token != null && qr != null) {
          // Fire and forget; no need to await strictly
          ApiService.saveGeneratedQR(qr, token, decryptionKey: _encryptionKeyController.text.trim());
        }
      } else {
        setState(() => _errorMessage = "Failed to encrypt data. Please try again.");
      }
    } catch (e) {
      setState(() => _errorMessage = "Encryption failed: $e");
    } finally {
      setState(() => _loading = false);
    }
  }

  void _copyQRCode() {
    if (_qrBase64 != null) {
      Clipboard.setData(ClipboardData(text: _qrBase64!));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("QR code data copied to clipboard!"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _clearForm() {
    _textController.clear();
    _hintController.text = "Secure note";
    _decoy1Controller.text = "Meeting scheduled for 3 PM";
    _decoy2Controller.text = "Remember to submit the report";
    _fakeUrlController.text = "https://company-announcements.com";
    _encryptionKeyController.clear();
    setState(() {
      _qrBase64 = null;
      _encryptedId = null;
      _errorMessage = null;
      _successMessage = null;
      _oneTimeUse = false;
      _imageBytesList.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Encrypt & Secure'),
        actions: [
          if (widget.onToggleTheme != null)
            ThemeToggleIconButton(
              isDarkMode: widget.isDarkMode,
              onToggle: widget.onToggleTheme!,
            ),
          if (_qrBase64 != null)
            IconButton(
              onPressed: _clearForm,
              icon: const Icon(Icons.refresh),
              tooltip: "New Encryption",
            ),
        ],
      ),
      body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: const Padding(
                          padding: EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Icon(Icons.lock, color: Colors.green, size: 28),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Encrypt Your Data",
                                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      "Create secure QR codes with disguised content",
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Main Content Input
                      Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Secret Content",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _textController,
                                validator: _validateText,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  labelText: 'Enter your secret text',
                                  hintText: 'e.g., WiFi password, bank details, private notes...',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  prefixIcon: const Icon(Icons.security),
                                  filled: true,
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Image attachments
                              Row(
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () async {
                                      final picker = ImagePicker();
                                      final images = await picker.pickMultiImage(
                                        maxWidth: 1600,
                                        maxHeight: 1600,
                                        imageQuality: 85,
                                      );
                                      if (images.isNotEmpty) {
                                        final futures = images.map((x) => x.readAsBytes());
                                        final bytesList = await Future.wait(futures);
                                        setState(() {
                                          _imageBytesList.addAll(bytesList);
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.image),
                                    label: const Text('Add Images'),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final picker = ImagePicker();
                                      final shot = await picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 1600, maxHeight: 1600);
                                      if (shot != null) {
                                        final bytes = await shot.readAsBytes();
                                        setState(() => _imageBytesList.add(bytes));
                                      }
                                    },
                                    icon: const Icon(Icons.camera_alt),
                                    label: const Text('Camera'),
                                  ),
                                  const SizedBox(width: 8),
                                  if (_imageBytesList.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: () => setState(() => _imageBytesList.clear()),
                                      icon: const Icon(Icons.delete_sweep),
                                      label: const Text('Clear Images'),
                                    ),
                                ],
                              ),
                              if (_imageBytesList.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: List.generate(_imageBytesList.length, (i) {
                                    return Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Image.memory(
                                            _imageBytesList[i],
                                            width: 72,
                                            height: 72,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          right: 0,
                                          top: 0,
                                          child: GestureDetector(
                                            onTap: () => setState(() => _imageBytesList.removeAt(i)),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              padding: const EdgeInsets.all(2),
                                              child: const Icon(Icons.close, color: Colors.white, size: 14),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }),
                                ),
                              ],
                              const SizedBox(height: 16),

                              // Encryption Key
                              TextFormField(
                                controller: _encryptionKeyController,
                                obscureText: true,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter an encryption key';
                                  }
                                  if (value.trim().length < 6) {
                                    return 'Key must be at least 6 characters';
                                  }
                                  return null;
                                },
                                decoration: InputDecoration(
                                  labelText: 'Encryption Key',
                                  hintText: 'Enter a strong key to encrypt your data',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  prefixIcon: const Icon(Icons.lock),
                                  filled: true,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Security Options
                              const Text(
                                "Security Options",
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),

                              SwitchListTile(
                                title: const Text('One-time use'),
                                subtitle: const Text('QR code becomes invalid after first use'),
                                value: _oneTimeUse,
                                onChanged: (val) => setState(() => _oneTimeUse = val),
                                activeColor: Colors.green.shade400,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Disguise Settings
                      Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    "Disguise Settings",
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  const Spacer(),
                                  Switch(
                                    value: _disguiseQR,
                                    onChanged: (val) => setState(() => _disguiseQR = val),
                                    activeColor: Colors.purple.shade400,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _disguiseQR 
                                    ? "QR code will show fake content to hide your secret"
                                    : "QR code will contain raw encrypted data",
                                style: TextStyle(
                                  color: Theme.of(context).textTheme.bodySmall?.color,
                                  fontSize: 12,
                                ),
                              ),

                              if (_disguiseQR) ...[
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _hintController,
                                  decoration: InputDecoration(
                                    labelText: 'Hint',
                                    hintText: 'Brief description for identification',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    prefixIcon: const Icon(Icons.lightbulb_outline),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _decoy1Controller,
                                  decoration: InputDecoration(
                                    labelText: 'Decoy Text 1',
                                    hintText: 'Fake content to show initially',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    prefixIcon: const Icon(Icons.visibility_off),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _decoy2Controller,
                                  decoration: InputDecoration(
                                    labelText: 'Decoy Text 2',
                                    hintText: 'Another fake content option',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    prefixIcon: const Icon(Icons.visibility_off),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _fakeUrlController,
                                  decoration: InputDecoration(
                                    labelText: 'Fake URL',
                                    hintText: 'URL that QR code appears to link to',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    prefixIcon: const Icon(Icons.link),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Messages
                      if (_errorMessage != null) ...[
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
                        const SizedBox(height: 16),
                      ],

                      if (_successMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_outline, color: Colors.green.shade600, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _successMessage!,
                                  style: TextStyle(color: Colors.green.shade700),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Encrypt Button
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade400,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          child: _loading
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
                                    Icon(Icons.lock),
                                    SizedBox(width: 8),
                                    Text(
                                      "Encrypt & Generate QR",
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                        ),
                      ),

                      // QR Code Result
                      if (_qrBase64 != null) ...[
                        const SizedBox(height: 32),
                        Card(
                          elevation: 8,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.qr_code_2, color: Colors.green.shade600, size: 24),
                                    const SizedBox(width: 8),
                                    const Text(
                                      "Your Secure QR Code",
                                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),

                                // QR Code Image
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.grey.shade300),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Image.memory(
                                    base64Decode(_qrBase64!),
                                    width: 200,
                                    height: 200,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // QR Info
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
                                            "QR Code Details:",
                                            style: TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      if (_encryptedId != null)
                                        Text("ID: $_encryptedId", style: const TextStyle(fontSize: 12)),
                                      Text("One-time use: ${_oneTimeUse ? 'Yes' : 'No'}", style: const TextStyle(fontSize: 12)),
                                      Text("Disguised: ${_disguiseQR ? 'Yes' : 'No'}", style: const TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Action Buttons
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _copyQRCode,
                                        icon: const Icon(Icons.copy),
                                        label: const Text("Copy QR Data"),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.green.shade400,
                                          side: BorderSide(color: Colors.green.shade400),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () => Navigator.pushNamed(context, '/decrypt'),
                                        icon: const Icon(Icons.lock_open),
                                        label: const Text("Test Decrypt"),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.purple.shade400,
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
  }
}
