import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../widgets/mfa_dialog.dart';
import '../widgets/theme_toggle_button.dart';
import 'reveal.dart'; // Import the reveal screen
import 'qr_scanner_screen.dart'; // Import the QR scanner screen

class DecryptScreen extends StatefulWidget {
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const DecryptScreen({super.key, this.onToggleTheme, this.isDarkMode = false});

  @override
  State<DecryptScreen> createState() => _DecryptScreenState();
}

class _DecryptScreenState extends State<DecryptScreen> with TickerProviderStateMixin {
  final TextEditingController _qrBase64Controller = TextEditingController();
  final TextEditingController _secretIdController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _qrFocusNode = FocusNode();
  
  bool _loading = false;
  String? _error;
  String? _successMessage;
  // Removed secret ID flow; always use QR
  String? _previewQRImage;
  int? _pendingShareId;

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

    // Listen for paste events (text-only)
    _qrFocusNode.addListener(_onFocusChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      if (args['qr_base64'] is String) {
        final qr = args['qr_base64'] as String;
        _qrBase64Controller.text = qr;
        _previewQRIfPossible(qr);
      }
      if (args['decryption_key'] is String) {
        _passwordController.text = args['decryption_key'] as String;
      }
      if (args['share_id'] is int) {
        // keep share_id in state to consume after decrypt
        _pendingShareId = args['share_id'] as int;
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _qrBase64Controller.dispose();
    _secretIdController.dispose();
    _passwordController.dispose();
    _qrFocusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_qrFocusNode.hasFocus) {
      _checkClipboard();
    }
  }

  Future<void> _checkClipboard() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboardData?.text != null && clipboardData!.text!.isNotEmpty) {
        final text = clipboardData.text!;
        if (_isValidQRData(text) && _qrBase64Controller.text.isEmpty) {
          _showPasteDialog(text);
        }
      }
    } catch (e) {
      // Clipboard access failed, ignore
    }
  }

  bool _isValidQRData(String text) {
    // Check if it looks like base64 QR data
    return text.length > 100 && 
           (text.startsWith('data:image') || 
            text.contains('iVBORw0KGgo') || 
            RegExp(r'^[A-Za-z0-9+/=]+$').hasMatch(text));
  }

  void _showPasteDialog(String clipboardText) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.content_paste, color: Colors.blue),
            SizedBox(width: 8),
            Text("Paste QR Data?"),
          ],
        ),
        content: const Text("We detected QR code data in your clipboard. Would you like to paste it?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              _qrBase64Controller.text = clipboardText;
              _previewQRIfPossible(clipboardText);
              Navigator.pop(context);
            },
            child: const Text("Paste"),
          ),
        ],
      ),
    );
  }

  void _previewQRIfPossible(String qrData) {
    try {
      // Try to decode and preview the QR image
      String base64String = qrData;
      if (qrData.startsWith('data:image')) {
        base64String = qrData.split(',').last;
      }
      
      // Test if it's valid base64
      base64Decode(base64String);
      setState(() {
        _previewQRImage = base64String;
      });
    } catch (e) {
      // Not a valid image, that's okay
      setState(() {
        _previewQRImage = null;
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;
      if (text != null && text.isNotEmpty) {
        _qrBase64Controller.text = text;
        _previewQRIfPossible(text);
        setState(() {
          _successMessage = "Pasted from clipboard";
          _error = null;
        });
      } else {
        setState(() {
          _error = "No text found in clipboard";
          _successMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _error = "Failed to paste from clipboard";
        _successMessage = null;
      });
    }
  }

  void _clearInput() {
    _qrBase64Controller.clear();
    _secretIdController.clear();
    _passwordController.clear();
    setState(() {
      _error = null;
      _successMessage = null;
      _previewQRImage = null;
    });
  }

  void _scanQRCode() {
    // Navigate to QR scanner screen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QRScannerScreen(
          onQRCodeScanned: (String qrData) {
            // Set the scanned QR data in the input field
            setState(() {
              _qrBase64Controller.text = qrData;
              _previewQRIfPossible(qrData);
              _successMessage = "QR code scanned successfully!";
              _error = null;
            });
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  void _uploadQRImage() async {
    try {
      // Show image source selection dialog
      final ImageSource? source = await showDialog<ImageSource>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Select Image Source"),
          content: const Text("Choose where to pick the QR code image from:"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, ImageSource.gallery),
              child: const Text("Gallery"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, ImageSource.camera),
              child: const Text("Camera"),
            ),
          ],
        ),
      );

      if (source == null) return;

      // Pick image
      final XFile? image = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _loading = true;
          _error = null;
          _successMessage = null;
        });

        try {
          // Read image bytes
          final bytes = await image.readAsBytes();
          
          // Try to extract QR data from the image using the backend API
          final qrData = await ApiService.extractQRFromImage(bytes);
          
          if (qrData != null) {
            // Convert the extracted data back to base64 for storage
            final base64String = base64Encode(bytes);
            
            setState(() {
              _qrBase64Controller.text = base64String;
              _previewQRIfPossible(base64String);
              _successMessage = "QR code extracted from image successfully!";
              _error = null;
            });
          } else {
            // Fallback: just store the image as base64
            final base64String = base64Encode(bytes);
            
            setState(() {
              _qrBase64Controller.text = base64String;
              _previewQRIfPossible(base64String);
              _successMessage = "Image uploaded successfully!";
              _error = null;
            });
          }
        } catch (e) {
          // Fallback: just store the image as base64
          final bytes = await image.readAsBytes();
          final base64String = base64Encode(bytes);
          
          setState(() {
            _qrBase64Controller.text = base64String;
            _previewQRIfPossible(base64String);
            _successMessage = "Image uploaded successfully!";
            _error = null;
          });
        } finally {
          setState(() {
            _loading = false;
          });
        }
      }
    } catch (e) {
      setState(() {
        _error = "Failed to upload image: $e";
        _successMessage = null;
        _loading = false;
      });
    }
  }

  void _pasteQRImage() async {
    try {
      setState(() {
        _loading = true;
        _error = null;
        _successMessage = null;
      });

      // Flutter clipboard only supports text data
      // Try to get text data that might be base64 image or QR data
      final textData = await Clipboard.getData(Clipboard.kTextPlain);
      
      if (textData?.text != null && textData!.text!.isNotEmpty) {
        final text = textData.text!;
        
        // Check if it looks like base64 image data or QR data
        if (_isValidQRData(text)) {
          setState(() {
            _qrBase64Controller.text = text;
            _previewQRIfPossible(text);
            _successMessage = "QR data pasted from clipboard!";
            _error = null;
          });
        } else {
          setState(() {
            _error = "No valid QR data found in clipboard. Please paste base64 encoded QR data.";
            _successMessage = null;
          });
        }
      } else {
        setState(() {
          _error = "No data found in clipboard. Please copy QR data or base64 image data first.";
          _successMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _error = "Failed to paste from clipboard: $e";
        _successMessage = null;
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _handleDecryptWithMFA() async {
    // Check if MFA is required before decryption
    final token = AuthStorage.getToken();
    if (token != null) {
      try {
        final mfaStatus = await ApiService.getMFAStatus(token);
        final mfaEnabled = mfaStatus?['mfa_enabled'] ?? false;
        
        if (mfaEnabled) {
          // Show MFA dialog before decryption
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => MFADialog(
              authToken: token,
              onSuccess: () {
                _handleDecrypt();
              },
            ),
          );
          return;
        }
      } catch (e) {
        // If MFA check fails, proceed without MFA (fallback)
        print("MFA check failed: $e");
      }
    }
    
    // No MFA required or not logged in, proceed with decryption
    _handleDecrypt();
  }

  Future<void> _handleDecrypt() async {
    setState(() {
      _loading = true;
      _error = null;
      _successMessage = null;
    });

    try {
      {
        // QR code decryption
        final base64String = _qrBase64Controller.text.trim();
        if (base64String.isEmpty) {
          setState(() => _error = "Please enter QR code data");
          return;
        }

        final password = _passwordController.text.trim(); // decryption key
        if (password.isEmpty) {
          setState(() => _error = "Please enter the decryption key");
          return;
        }

        // Step 1: Extract disguised payload from QR
        final extractResult = await ApiService.extractQRPayload(base64String);
        if (extractResult == null) {
          setState(() => _error = "Failed to extract QR data. Invalid QR code format.");
          return;
        }

        // The QR contains the disguised payload directly
        final realData = extractResult['real'];
        final hint = extractResult['hint'] ?? 'Encrypted content';
        final decoy1 = extractResult['decoy1'] ?? '';
        final decoy2 = extractResult['decoy2'] ?? '';

        if (realData == null) {
          setState(() => _error = "QR code does not contain valid encrypted data.");
          return;
        }

        // Step 2: Resolve pointer (entry id) and decrypt using the password
        final decryptedText = await ApiService.resolveAndDecrypt(realData.toString(), password);
        if (decryptedText == null) {
          setState(() => _error = "Decryption failed. Incorrect key or corrupted data.");
          return;
        }

        // Step 3: Optionally consume the share (remove from recipient list)
        try {
          if (_pendingShareId != null) {
            final token = AuthStorage.getToken();
            if (token != null) {
              await ApiService.consumeShare(token, _pendingShareId!);
            }
            _pendingShareId = null;
          }
        } catch (_) {}

        // Navigate to RevealScreen with the decrypted data
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RevealScreen(
              real: decryptedText,
              hint: hint.toString(),
              decoy1: decoy1.toString(),
              decoy2: decoy2.toString(),
              authToken: AuthStorage.getToken(),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _error = "Decryption failed: $e");
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Decrypt & Reveal'),
        actions: [
          if (widget.onToggleTheme != null)
            ThemeToggleIconButton(
              isDarkMode: widget.isDarkMode,
              onToggle: widget.onToggleTheme!,
            ),
          IconButton(
            onPressed: _clearInput,
            icon: const Icon(Icons.clear),
            tooltip: "Clear Input",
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
                            Icon(Icons.lock_open, size: 28),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Decrypt & Reveal",
                                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    "Unlock your encrypted secrets safely",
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

                    // Removed method toggle; always QR
                    const SizedBox(height: 16),

                    // Input Section
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ...[
                              // QR Code Input
                              Row(
                                children: [
                                  const Text(
                                    "QR Code Data",
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  const Spacer(),
                                  TextButton.icon(
                                    onPressed: _pasteFromClipboard,
                                    icon: const Icon(Icons.content_paste, size: 16),
                                    label: const Text("Paste"),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.orange.shade600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _qrBase64Controller,
                                focusNode: _qrFocusNode,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  labelText: "QR Code Base64 Data",
                                  hintText: "Paste your QR code data here...",
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  prefixIcon: const Icon(Icons.qr_code_scanner),
                                  filled: true,
                                ),
                                onChanged: (value) => _previewQRIfPossible(value),
                              ),
                              const SizedBox(height: 12),

                              // QR Preview
                              if (_previewQRImage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.blue.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.grey.shade300),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Image.memory(
                                            base64Decode(_previewQRImage!),
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "QR Code Detected",
                                              style: TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                            Text(
                                              "Ready to decrypt",
                                              style: TextStyle(fontSize: 12, color: Colors.grey),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(Icons.check_circle, color: Colors.green.shade600),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],

                              // Quick Actions for QR
                              Wrap(
                                spacing: 8,
                                children: [
                                  ActionChip(
                                    avatar: const Icon(Icons.camera_alt, size: 16),
                                    label: const Text("Scan QR"),
                                    onPressed: _scanQRCode,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Removed image paste/upload help

                              // Decryption Key Input
                              const Text(
                                "Decryption Key",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _passwordController,
                                obscureText: true,
                                decoration: InputDecoration(
                                  labelText: "Enter decryption key",
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  prefixIcon: const Icon(Icons.vpn_key),
                                  filled: true,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "This key is required to decrypt the encrypted content.",
                                style: TextStyle(
                                  fontSize: 12, 
                                  color: Theme.of(context).textTheme.bodySmall?.color,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Messages
                    if (_error != null) ...[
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
                                _error!,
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

                    // Decrypt Button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _handleDecryptWithMFA,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade400,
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
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.lock_open),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Decrypt QR Code",
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Help Section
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
                                Icon(Icons.help_outline, color: Colors.blue.shade600),
                                const SizedBox(width: 8),
                                const Text(
                                  "How to Decrypt",
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildHelpItem("📱", "QR Code: Paste the base64 QR data or scan with camera"),
                            _buildHelpItem("🔒", "MFA: You may need authenticator code for protected content"),
                            _buildHelpItem("👥", "Multi-party: Some secrets require multiple user approvals"),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  }

  Widget _buildHelpItem(String emoji, String text) {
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
              style: TextStyle(
                color: Theme.of(context).textTheme.bodyMedium?.color, 
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
