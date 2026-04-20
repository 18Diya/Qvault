import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import '../widgets/mfa_dialog.dart';
import '../services/api_service.dart';
import '../widgets/copyable_text.dart';

class RevealScreen extends StatefulWidget {
  final String hint;
  final String decoy1;
  final String decoy2;
  final String real;
  final String? authToken;

  const RevealScreen({
    Key? key,
    required this.hint,
    required this.decoy1,
    required this.decoy2,
    required this.real,
    this.authToken,
  }) : super(key: key);

  @override
  _RevealScreenState createState() => _RevealScreenState();
}

class _RevealScreenState extends State<RevealScreen> with TickerProviderStateMixin {
  bool _revealed = false;
  bool _mfaRequired = false;
  bool _checkingMFA = false;
  
  late AnimationController _animationController;
  late AnimationController _revealAnimationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _revealAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _revealAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );
    _revealAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _revealAnimationController, curve: Curves.easeInOut),
    );
    
    _animationController.forward();
    _checkMFAStatus();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _revealAnimationController.dispose();
    super.dispose();
  }

  Future<void> _checkMFAStatus() async {
    if (widget.authToken == null) {
      setState(() => _mfaRequired = false);
      return;
    }

    setState(() => _checkingMFA = true);
    
    try {
      final mfaStatus = await ApiService.getMFAStatus(widget.authToken!);
      setState(() {
        _mfaRequired = mfaStatus?['mfa_enabled'] ?? false;
        _checkingMFA = false;
      });
    } catch (e) {
      setState(() {
        _mfaRequired = false;
        _checkingMFA = false;
      });
    }
  }

  void _handleRevealPress() {
    if (_mfaRequired && widget.authToken != null) {
      // Show MFA dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => MFADialog(
          authToken: widget.authToken!,
          onSuccess: () {
            _performReveal();
          },
        ),
      );
    } else {
      // No MFA required, reveal directly
      _performReveal();
    }
  }

  void _performReveal() {
    setState(() => _revealed = true);
    _revealAnimationController.forward();
  }

  void _openImageViewer(Uint8List bytes) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 5,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDecryptedContent() {
    // Try to parse the decrypted string as JSON bundle { type: 'bundle', text?, images: [{data, mime}] }
    try {
      final dynamic decoded = jsonDecode(widget.real);
      if (decoded is Map && decoded['type'] == 'bundle') {
        final String? text = decoded['text'] is String ? decoded['text'] as String : null;
        final List<dynamic> images = decoded['images'] is List ? decoded['images'] as List : const [];

        final List<Widget> children = [];
        if (text != null && text.isNotEmpty) {
          children.add(CopyableText(
            text,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
            copyMessage: 'Secret text copied to clipboard!',
          ));
          if (images.isNotEmpty) {
            children.add(const SizedBox(height: 12));
          }
        }

        if (images.isNotEmpty) {
          children.add(Wrap(
            spacing: 8,
            runSpacing: 8,
            children: images.map((img) {
              try {
                final String b64 = (img is Map && img['data'] is String) ? img['data'] as String : '';
                if (b64.isEmpty) return const SizedBox.shrink();
                final bytes = base64Decode(b64);
                return GestureDetector(
                  onTap: () => _openImageViewer(bytes),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      bytes,
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              } catch (_) {
                return const SizedBox.shrink();
              }
            }).toList(),
          ));
        }

        if (children.isEmpty) {
          // Fallback to raw text if bundle is empty
          return CopyableText(
            widget.real,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
            copyMessage: 'Secret content copied to clipboard!',
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
      }
    } catch (_) {
      // Not a JSON bundle, fall through to raw text
    }

    return CopyableText(
      widget.real,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        height: 1.4,
      ),
      copyMessage: 'Secret content copied to clipboard!',
    );
  }

  void _copySecret() {
    Clipboard.setData(ClipboardData(text: widget.real));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Secret copied to clipboard!"),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _hideSecret() {
    setState(() => _revealed = false);
    _revealAnimationController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.indigo.shade50,
              Colors.purple.shade50,
              Colors.pink.shade50,
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Column(
                children: [
                  // Custom App Bar
                  Container(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.9),
                            foregroundColor: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Encrypted Content",
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              if (widget.hint.isNotEmpty)
                                Text(
                                  widget.hint,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_mfaRequired)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.orange.shade300),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.security, size: 16, color: Colors.orange.shade700),
                                const SizedBox(width: 4),
                                Text(
                                  "MFA Protected",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Content Area
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          // Disguise Content (shown initially)
                          if (!_revealed) ...[
                            Expanded(
                              child: Card(
                                elevation: 8,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Colors.grey.shade50,
                                        Colors.grey.shade100,
                                      ],
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.visibility_off, color: Colors.grey.shade600),
                                          const SizedBox(width: 8),
                                          Text(
                                            "Disguised Content",
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      
                                      if (widget.decoy1.isNotEmpty) ...[
                                        Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "Content 1:",
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey.shade600,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                widget.decoy1,
                                                style: const TextStyle(fontSize: 16),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      
                                      if (widget.decoy2.isNotEmpty) ...[
                                        Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.grey.shade300),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "Content 2:",
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey.shade600,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                widget.decoy2,
                                                style: const TextStyle(fontSize: 16),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      
                                      const Spacer(),
                                      
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade50,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.blue.shade200),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.info_outline, color: Colors.blue.shade600, size: 16),
                                            const SizedBox(width: 8),
                                            const Expanded(
                                              child: Text(
                                                "This is disguised content. Click 'Reveal Secret' to see the real encrypted data.",
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],

                          // Real Content (shown after reveal)
                          if (_revealed) ...[
                            Expanded(
                              child: AnimatedBuilder(
                                animation: _revealAnimation,
                                builder: (context, child) {
                                  return Transform.scale(
                                    scale: 0.8 + (0.2 * _revealAnimation.value),
                                    child: Opacity(
                                      opacity: _revealAnimation.value,
                                      child: Card(
                                        elevation: 12,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(24),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(20),
                                            gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                Colors.green.shade50,
                                                Colors.teal.shade50,
                                              ],
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.all(8),
                                                    decoration: BoxDecoration(
                                                      color: Colors.green.shade400,
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: const Icon(Icons.lock_open, color: Colors.white, size: 20),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  const Expanded(
                                                    child: Text(
                                                      "Decrypted Secret",
                                                      style: TextStyle(
                                                        fontSize: 18,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.black87,
                                                      ),
                                                    ),
                                                  ),
                                                  IconButton(
                                                    onPressed: _hideSecret,
                                                    icon: const Icon(Icons.visibility_off),
                                                    tooltip: "Hide Secret",
                                                    style: IconButton.styleFrom(
                                                      backgroundColor: Colors.grey.shade200,
                                                      foregroundColor: Colors.grey.shade700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 20),
                                              
                                              Expanded(
                                                child: Container(
                                                  width: double.infinity,
                                                  padding: const EdgeInsets.all(20),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius: BorderRadius.circular(16),
                                                    border: Border.all(color: Colors.green.shade200, width: 2),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.green.shade100,
                                                        blurRadius: 8,
                                                        offset: const Offset(0, 4),
                                                      ),
                                                    ],
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        "Your Secret:",
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          color: Colors.green.shade700,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 12),
                                                      Expanded(
                                                        child: SingleChildScrollView(
                                                          child: _buildDecryptedContent(),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              
                                              const SizedBox(height: 16),
                                              
                                              // Action Buttons
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: OutlinedButton.icon(
                                                      onPressed: _copySecret,
                                                      icon: const Icon(Icons.copy),
                                                      label: const Text("Copy Secret"),
                                                      style: OutlinedButton.styleFrom(
                                                        foregroundColor: Colors.green.shade600,
                                                        side: BorderSide(color: Colors.green.shade400),
                                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: ElevatedButton.icon(
                                                      onPressed: () => Navigator.pop(context),
                                                      icon: const Icon(Icons.check),
                                                      label: const Text("Done"),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Colors.green.shade400,
                                                        foregroundColor: Colors.white,
                                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],

                          // Bottom Action Area
                          const SizedBox(height: 20),
                          
                          if (_checkingMFA)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  SizedBox(width: 12),
                                  Text("Checking security settings..."),
                                ],
                              ),
                            ),
                          
                          if (!_checkingMFA && !_revealed)
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed: _handleRevealPress,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _mfaRequired ? Colors.orange.shade400 : Colors.indigo.shade400,
                                  foregroundColor: Colors.white,
                                  elevation: 8,
                                  shadowColor: _mfaRequired ? Colors.orange.shade200 : Colors.indigo.shade200,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (_mfaRequired) ...[
                                      const Icon(Icons.security, size: 20),
                                      const SizedBox(width: 8),
                                    ] else ...[
                                      const Icon(Icons.lock_open, size: 20),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      _mfaRequired ? "Authenticate & Reveal Secret" : "Reveal Secret",
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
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
}
