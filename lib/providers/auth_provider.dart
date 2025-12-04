import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  bool _isAuthenticated = false;
  String? _token;
  String? _username;
  String? _role;

  bool get isAuthenticated => _isAuthenticated;
  String? get token => _token;
  String? get username => _username;
  String? get role => _role;

  AuthProvider() {
    _loadToken();
  }

  Future<void> _loadToken() async {
    try {
      final token = await _secureStorage.read(key: 'auth_token');
      if (token != null && token.isNotEmpty) {
        _token = token;
        _username = await _secureStorage.read(key: 'auth_username');
        _role = await _secureStorage.read(key: 'auth_role');
        _isAuthenticated = true;
        _apiService.setToken(_token);
        notifyListeners();
      }
    } catch (e) {
      print('Error loading token: $e');
    }
  }

  Future<void> login(String username, String password) async {
    final result = await _apiService.login(username, password);
    _token = result?['token'] as String?;
    _role = result?['user']?['role'] as String?;

    if (_token != null) {
      _apiService.setToken(_token);
      _isAuthenticated = true;
      _username = username;

      // Persist securely
      await _secureStorage.write(key: 'auth_token', value: _token!);
      await _secureStorage.write(key: 'auth_username', value: username);
      if (_role != null) {
        await _secureStorage.write(key: 'auth_role', value: _role!);
      }

      notifyListeners();
    } else {
      throw Exception('Login failed: No token received');
    }
  }

  Future<void> logout() async {
    _isAuthenticated = false;
    _username = null;
    _token = null;
    _role = null;
    await _secureStorage.delete(key: 'auth_token');
    await _secureStorage.delete(key: 'auth_username');
    await _secureStorage.delete(key: 'auth_role');
    _apiService.setToken(null);
    notifyListeners();
  }
}
