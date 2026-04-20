import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class MFAStatusWidget extends StatefulWidget {
  const MFAStatusWidget({Key? key}) : super(key: key);

  @override
  _MFAStatusWidgetState createState() => _MFAStatusWidgetState();
}

class _MFAStatusWidgetState extends State<MFAStatusWidget> {
  bool? _mfaEnabled;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkMFAStatus();
  }

  Future<void> _checkMFAStatus() async {
    final token = AuthStorage.getToken();
    if (token == null) {
      setState(() {
        _isLoading = false;
        _mfaEnabled = false;
      });
      return;
    }

    try {
      final status = await ApiService.getMFAStatus(token);
      setState(() {
        _mfaEnabled = status?['mfa_enabled'] ?? false;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _mfaEnabled = false;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          _mfaEnabled == true ? Icons.security : Icons.security_outlined,
          size: 16,
          color: _mfaEnabled == true ? Colors.green : Colors.grey,
        ),
        const SizedBox(width: 4),
        Text(
          _mfaEnabled == true ? "MFA On" : "MFA Off",
          style: TextStyle(
            fontSize: 12,
            color: _mfaEnabled == true ? Colors.green : Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}