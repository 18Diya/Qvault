import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = 'http://localhost:8000'; // Use localhost, not 127.0.0.1, for CORS to match

  /// POST /api/storage/store
  static Future<Map<String, dynamic>?> storeEncryptedData({
    required String encryptedText,
    required String password,
    bool oneTimeUsed = false,
    bool disguise = false,
    String fakeUrl = 'https://example.com',
    String? expiresAt, // Format: "2025-04-09T20:00:00"
  }) async {
    final url = Uri.parse('$baseUrl/api/storage/store');

    final payload = {
      "encrypted_text": encryptedText,
      "password": password,
      "one_time_used": oneTimeUsed,
      "disguise": disguise,
      "fake_url": fakeUrl,
      if (expiresAt != null) "expires_at": expiresAt,
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body); // Contains id, encrypted_text, used, created_at, qr_code
    } else {
      print("Error storing data: ${response.body}");
      return null;
    }
  }

  /// GET /api/storage/retrieve/{entry_id}
  static Future<Map<String, dynamic>?> retrieveEncryptedData(String entryId) async {
    final url = Uri.parse('$baseUrl/api/storage/retrieve/$entryId');

    final response = await http.get(url);

    if (response.statusCode == 200) {
      return jsonDecode(response.body); // Contains encrypted_text, etc.
    } else {
      print("Error retrieving data: ${response.body}");
      return null;
    }
  }

  /// POST /extract (returns the raw QR payload string)
  static Future<String?> extractQRData(String qrBase64) async {
    final url = Uri.parse('$baseUrl/extract');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'qr_base64': qrBase64}),
    );

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      return json['data'];
    } else {
      print("Error extracting QR data: ${response.body}");
      return null;
    }
  }

  /// POST /api/storage/retrieve (decryption from secret_id)
  static Future<String?> retrieveDecryptedData(String secretId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/storage/retrieve'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'secret_id': secretId}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['decrypted_text'];
      } else {
        print("Retrieve failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error retrieving data: $e");
      return null;
    }
  }

  /// Extract full QR payload (returns JSON object like { real, decoy1, hint... })
  static Future<Map<String, dynamic>?> extractQRPayload(String base64QR) async {
    try {
      // Clean the base64 string - remove data URL prefix if present
      String cleanBase64 = base64QR;
      if (base64QR.startsWith('data:image')) {
        cleanBase64 = base64QR.split(',').last;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/extract'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'qr_base64': cleanBase64}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Extract failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during QR extract: $e");
      return null;
    }
  }

  /// Extract QR payload from uploaded image file
  static Future<Map<String, dynamic>?> extractQRFromImage(List<int> imageBytes) async {
    try {
      // Create multipart request
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/extract-image'),
      );

      // Add the image file
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          imageBytes,
          filename: 'qr_image.jpg',
        ),
      );

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        return jsonDecode(responseBody);
      } else {
        print("Image extract failed: ${response.statusCode} - $responseBody");
        return null;
      }
    } catch (e) {
      print("Error during image QR extract: $e");
      return null;
    }
  }

  /// Decrypt encrypted text using password
  static Future<String?> decryptText(String encryptedText, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/storage/decrypt'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'encrypted_text': encryptedText,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['decrypted_text'];
      } else {
        print("Decryption failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during decryption: $e");
      return null;
    }
  }

  static Future<String?> registerUser(String username, String password) async {
  final response = await http.post(
    Uri.parse('$baseUrl/api/auth/register'), // ✅ updated path
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'username': username, 'password': password}),
  );

  print("Register Response Status: ${response.statusCode}");
  print("Register Response Body: ${response.body}");

  if (response.statusCode == 200) {
    final data = jsonDecode(response.body);
    return data['access_token']; // Save this in memory or local storage
  } else {
    print("Register failed: ${response.body}");
    return null;
  }
}

  static Future<String?> loginUser(String username, String password, {String? mfaToken}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username, 
        'password': password,
        if (mfaToken != null) 'mfa_token': mfaToken,
      }),
    );

    print("Login Response Status: ${response.statusCode}");
    print("Login Response Body: ${response.body}");

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['access_token'];
    } else {
      print("Login failed: ${response.body}");
      return null;
    }
  }

  // Multi-party encryption API calls
  static Future<Map<String, dynamic>?> createAccessRequest({
    required String secretId,
    required String username,
    String? token,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/access/request'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'secret_id': secretId,
        'username': username,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  static Future<bool> approveAccess(String secretId, String token) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/access/approve/$secretId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    return response.statusCode == 200;
  }

  static Future<Map<String, dynamic>?> checkAccessStatus(String secretId, String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/access/status/$secretId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  // Enhanced encryption with multi-party support
  static Future<Map<String, dynamic>?> encryptWithMultiParty({
    required String plaintext,
    required List<String> requiredUsers,
    String? token,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/encrypt'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'plaintext': plaintext,
        'required_users': requiredUsers,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  // MFA-related API calls
  static Future<Map<String, dynamic>?> getMFAStatus(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/auth/mfa/status'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  static Future<Map<String, dynamic>?> setupMFA(String token) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/mfa/setup'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  static Future<bool> verifyMFA(String token, String mfaCode) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/mfa/verify'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'token': mfaCode}),
    );
    return response.statusCode == 200;
  }

  static Future<bool> verifyMFAForReveal(String token, String mfaCode) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/mfa/verify-action'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'token': mfaCode, 'action': 'reveal_secret'}),
    );
    return response.statusCode == 200;
  }

  static Future<bool> deleteAccount(String token, String mfaCode) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/delete-account'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'token': mfaCode}),
    );
    return response.statusCode == 200;
  }

  // === Shares API ===
  static Future<Map<String, dynamic>?> saveGeneratedQR(String qrBase64, String token, {String? decryptionKey}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/shares/generated/save'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'qr_base64': qrBase64, if (decryptionKey != null) 'decryption_key': decryptionKey}),
    );
    if (res.statusCode == 200) return jsonDecode(res.body);
    return null;
  }

  static Future<List<dynamic>> listGeneratedQR(String token) async {
    final res = await http.get(
      Uri.parse('$baseUrl/shares/generated'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    return [];
  }

  static Future<List<dynamic>> listReceivedShares(String token) async {
    final res = await http.get(
      Uri.parse('$baseUrl/shares/received'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    return [];
  }

  static Future<List<dynamic>> listSentShares(String token) async {
    final res = await http.get(
      Uri.parse('$baseUrl/shares/sent'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    return [];
  }

  static Future<bool> sendShare({required String token, int? qrItemId, String? qrBase64, required String recipientUsername, String? decryptionKey}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/shares/send'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        if (qrItemId != null) 'qr_item_id': qrItemId,
        if (qrBase64 != null) 'qr_base64': qrBase64,
        if (decryptionKey != null) 'decryption_key': decryptionKey,
        'recipient_username': recipientUsername,
      }),
    );
    return res.statusCode == 200;
  }

  /// Get unread notification count
  static Future<int> unreadCount(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/shares/unread-count'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['count'] ?? 0;
      } else {
        return 0;
      }
    } catch (e) {
      return 0;
    }
  }

  // Resolves 'real' QR payload which may be an entry id pointer, decrypts using password
  static Future<String?> resolveAndDecrypt(String real, String password) async {
    try {
      // First try to resolve as secret_id pointer
      final res = await http.post(
        Uri.parse('$baseUrl/api/storage/retrieve'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'secret_id': real}),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final encrypted = data['encrypted_text'] as String?;
        if (encrypted == null) return null;
        return await decryptText(encrypted, password);
      }
      // Fallback: treat 'real' as already-encrypted text
      return await decryptText(real, password);
    } catch (e) {
      // Fallback path
      try {
        return await decryptText(real, password);
      } catch (_) {
        return null;
      }
    }
  }

  // Chat Methods
  /// Search for users by username
  static Future<List<Map<String, dynamic>>?> searchUsers(String query, String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/chat/users/search?query=$query'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['users']);
      } else {
        print("Failed to search users: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error searching users: $e");
      return null;
    }
  }

  /// Send a message to another user
  static Future<Map<String, dynamic>?> sendMessage(
    String recipientUsername, 
    String content, 
    String token
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'recipient_username': recipientUsername,
          'content': content,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Failed to send message: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error sending message: $e");
      return null;
    }
  }

  /// Get chat history with another user
  static Future<List<Map<String, dynamic>>?> getChatHistory(
    String otherUsername, 
    String token, 
    {int limit = 50, int offset = 0}
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/chat/history/$otherUsername?limit=$limit&offset=$offset'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['messages']);
      } else {
        print("Failed to get chat history: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting chat history: $e");
      return null;
    }
  }

  /// Get chat rooms for current user
  static Future<List<Map<String, dynamic>>?> getChatRooms(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/chat/rooms'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(jsonDecode(response.body));
      } else {
        print("Failed to get chat rooms: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting chat rooms: $e");
      return null;
    }
  }

  /// Get unread message count for current user
  static Future<int> getUnreadMessageCount(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/chat/unread-count'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['unread_count'] ?? 0;
      } else {
        return 0;
      }
    } catch (e) {
      return 0;
    }
  }

  /// Get unread messages for current user
  static Future<List<Map<String, dynamic>>?> getUnreadMessages(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/chat/unread-messages'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(jsonDecode(response.body));
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Future<bool> markShareRead(String token, int shareId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/shares/$shareId/mark-read'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    return res.statusCode == 200;
  }

  static Future<bool> consumeShare(String token, int shareId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/shares/$shareId/consume'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    return res.statusCode == 200;
  }

  static Future<bool> deleteGenerated(String token, int itemId) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/shares/generated/$itemId'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    return res.statusCode == 200;
  }

  // === SECRET SHARING API ===
  
  /// Encrypt plaintext with secret sharing
  static Future<Map<String, dynamic>?> encryptWithSecretSharing({
    required String plaintext,
    required String token,
    required String mfaToken,
    int threshold = 2,
    int totalShares = 3,
    String? expiresAt,
    bool oneTimeUsed = false,
    String? recipientUsername,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing/encrypt'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'plaintext': plaintext,
          'threshold': threshold,
          'total_shares': totalShares,
          if (expiresAt != null) 'expires_at': expiresAt,
          'one_time_used': oneTimeUsed,
          if (recipientUsername != null && recipientUsername.isNotEmpty) 'recipient_username': recipientUsername,
          'mfa_token': mfaToken,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Secret sharing encryption failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during secret sharing encryption: $e");
      return null;
    }
  }

  /// Encrypt using user-provided manual keys (arbitrary strings)
  static Future<Map<String, dynamic>?> encryptWithManualKeys({
    required String plaintext,
    required List<List<dynamic>> manualKeys,
    required int threshold,
    required String token,
    required String mfaToken,
    String? recipientUsername,
  }) async {
    try {
      print('DEBUG API: Calling encrypt-manual-keys endpoint');
      print('DEBUG API: Manual keys: $manualKeys');
      print('DEBUG API: Threshold: $threshold');
      
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing/encrypt-manual-keys'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'plaintext': plaintext,
          'manual_keys': manualKeys,
          'threshold': threshold,
          if (recipientUsername != null && recipientUsername.isNotEmpty) 'recipient_username': recipientUsername,
          'mfa_token': mfaToken,
        }),
      );

      print('DEBUG API: Response status: ${response.statusCode}');
      print('DEBUG API: Response body: ${response.body}');

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Manual keys encryption failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during manual keys encryption: $e");
      return null;
    }
  }

  /// Decrypt using key shares
  static Future<Map<String, dynamic>?> decryptWithSecretSharing({
    required String entryId,
    required List<List<dynamic>> shares,
    required String token,
    required String mfaToken,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing/decrypt'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'entry_id': entryId,
          'shares': shares,
          'mfa_token': mfaToken,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Secret sharing decryption failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during secret sharing decryption: $e");
      return null;
    }
  }

  /// Get share information for an entry
  static Future<Map<String, dynamic>?> getShareInfo({
    required String entryId,
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/secret-sharing/shares/$entryId'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Failed to get share info: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting share info: $e");
      return null;
    }
  }

  /// Get entry status
  static Future<Map<String, dynamic>?> getSecretSharingEntryStatus({
    required String entryId,
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/secret-sharing/entry/$entryId/status'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Failed to get entry status: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting entry status: $e");
      return null;
    }
  }

  /// List all secret sharing entries for the current user
  static Future<Map<String, dynamic>?> listSecretSharingEntries({
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/secret-sharing/entries/list'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Failed to list entries: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error listing entries: $e");
      return null;
    }
  }

  // === MFA KEY SHARING API ===
  
  /// Share a key with MFA protection
  static Future<Map<String, dynamic>?> shareKeyWithMFA({
    required String keyToShare,
    required String receiverUsername,
    required String senderTotpToken,
    String? expiresAt,
    required String token,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/mfa-key-sharing/share'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'key_to_share': keyToShare,
          'receiver_username': receiverUsername,
          'sender_totp_token': senderTotpToken,
          if (expiresAt != null) 'expires_at': expiresAt,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("MFA key sharing failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during MFA key sharing: $e");
      return null;
    }
  }

  /// Retrieve a shared key using MFA
  static Future<Map<String, dynamic>?> retrieveSharedKey({
    required String entryId,
    required String receiverTotpToken,
    required String token,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/mfa-key-sharing/retrieve'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'entry_id': entryId,
          'receiver_totp_token': receiverTotpToken,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("MFA key retrieval failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during MFA key retrieval: $e");
      return null;
    }
  }

  /// Get MFA key share status
  static Future<Map<String, dynamic>?> getMFAKeyShareStatus({
    required String entryId,
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/mfa-key-sharing/status/$entryId'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Failed to get MFA key share status: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting MFA key share status: $e");
      return null;
    }
  }

  /// Get user's MFA key shares
  static Future<Map<String, dynamic>?> getMyMFAKeyShares({
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/mfa-key-sharing/my-shares'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Failed to get MFA key shares: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting MFA key shares: $e");
      return null;
    }
  }

  // === SECRET SHARING NOTIFICATION API ===
  
  /// Send secret sharing notification with QR code and Entry ID
  static Future<Map<String, dynamic>?> sendSecretSharingNotification({
    required String recipientUsername,
    required String entryId,
    required String qrCode,
    required String sharingMethod,
    required int threshold,
    required int totalShares,
    String? message,
    required String token,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing-notifications/send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'recipient_username': recipientUsername,
          'entry_id': entryId,
          'qr_code': qrCode,
          'sharing_method': sharingMethod,
          'threshold': threshold,
          'total_shares': totalShares,
          if (message != null) 'message': message,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Send notification failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error sending notification: $e");
      return null;
    }
  }

  /// Get received secret sharing notifications
  static Future<Map<String, dynamic>?> getReceivedSecretSharingNotifications({
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/secret-sharing-notifications/received'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Get notifications failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error getting notifications: $e");
      return null;
    }
  }

  /// Mark notification as read
  static Future<bool> markNotificationAsRead({
    required int messageId,
    required String token,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing-notifications/mark-read/$messageId'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      return response.statusCode == 200;
    } catch (e) {
      print("Error marking notification as read: $e");
      return false;
    }
  }

  // === ENHANCED MULTI-CHANNEL SECRET SHARING ===
  
  /// Enhanced encryption with multi-channel share distribution
  static Future<Map<String, dynamic>?> encryptWithEnhancedSharing({
    required String plaintext,
    required String token,
    required String chatRecipient,
    required String mfaToken,
    int threshold = 2,
    int totalShares = 3,
    String? expiresAt,
    bool oneTimeUsed = false,
    String manualShareLabel = "Manual Share",
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing/enhanced/encrypt'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'plaintext': plaintext,
          'threshold': threshold,
          'total_shares': totalShares,
          if (expiresAt != null) 'expires_at': expiresAt,
          'one_time_used': oneTimeUsed,
          'chat_recipient': chatRecipient,
          'manual_share_label': manualShareLabel,
          'mfa_token': mfaToken,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Enhanced secret sharing encryption failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during enhanced secret sharing encryption: $e");
      return null;
    }
  }

  /// Enhanced decryption using multi-channel shares
  static Future<Map<String, dynamic>?> decryptWithEnhancedSharing({
    required String entryId,
    required String manualShare,
    required String mfaToken,
    required String token,
    String? chatShare,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing/enhanced/decrypt'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'entry_id': entryId,
          'manual_share': manualShare,
          'mfa_token': mfaToken,
          if (chatShare != null) 'chat_share': chatShare,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Enhanced secret sharing decryption failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during enhanced secret sharing decryption: $e");
      return null;
    }
  }

  // === SHARE VALIDATION AND CUSTOM SHARES ===
  
  /// Validate custom shares
  static Future<Map<String, dynamic>?> validateShares({
    required List<List<dynamic>> shares,
    required int threshold,
    required String token,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/secret-sharing/validate-shares'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'shares': shares,
          'threshold': threshold,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Share validation failed: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Error during share validation: $e");
      return null;
    }
  }
}
