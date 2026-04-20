class AuthStorage {
  static String? _currentToken;
  static String? _currentUsername;

  static void setToken(String token, String username) {
    _currentToken = token;
    _currentUsername = username;
  }

  static String? getToken() => _currentToken;
  static String? getUsername() => _currentUsername;

  static void clearToken() {
    _currentToken = null;
    _currentUsername = null;
  }

  static bool isLoggedIn() => _currentToken != null;
}