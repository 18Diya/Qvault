import 'package:flutter/material.dart';
import '../services/api_service.dart';

class MFADialog extends StatefulWidget {
  final String authToken;
  final VoidCallback onSuccess;
  final Future<bool> Function(String code)? onVerify; // Optional custom verifier

  const MFADialog({
    Key? key,
    required this.authToken,
    required this.onSuccess,
    this.onVerify,
  }) : super(key: key);

  @override
  _MFADialogState createState() => _MFADialogState();
}

class _MFADialogState extends State<MFADialog> {
  final TextEditingController _mfaController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _verifyMFA() async {
    if (_mfaController.text.trim().isEmpty) {
      setState(() => _errorMessage = "Please enter MFA code");
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      bool isValid;
      if (widget.onVerify != null) {
        isValid = await widget.onVerify!(_mfaController.text.trim());
      } else {
        isValid = await ApiService.verifyMFAForReveal(
          widget.authToken,
          _mfaController.text.trim(),
        );
      }

      if (isValid) {
        Navigator.of(context).pop();
        widget.onSuccess();
      } else {
        setState(() => _errorMessage = "Invalid MFA code. Please try again.");
      }
    } catch (e) {
      setState(() => _errorMessage = "Error verifying MFA: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.security, color: Colors.orange),
          SizedBox(width: 8),
          Text("MFA Required"),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.8,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "This action requires multi-factor authentication. Please enter your MFA code:",
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _mfaController,
              keyboardType: TextInputType.number,
              maxLength: 8,
              decoration: const InputDecoration(
                labelText: "MFA Code",
                hintText: "Enter 6-digit code or backup code",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
              onSubmitted: (_) => _verifyMFA(),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              "💡 Use your authenticator app or a backup code",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _verifyMFA,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text("Verify"),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _mfaController.dispose();
    super.dispose();
  }
}