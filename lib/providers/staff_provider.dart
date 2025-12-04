import 'package:flutter/material.dart';
import '../models/staff.dart';
import '../services/api_service.dart';

class StaffProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Staff> _staffs = [];
  bool _isLoading = false;
  String? _error;

  List<Staff> get staffs => _staffs;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadStaffs() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _staffs = await _apiService.fetchStaffs();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addStaff(Staff staff) async {
    try {
      await _apiService.createStaff(staff);
      await loadStaffs();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateStaff(Staff staff) async {
    try {
      await _apiService.updateStaff(staff);
      await loadStaffs();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteStaff(int id) async {
    try {
      await _apiService.deleteStaff(id);
      await loadStaffs();
    } catch (e) {
      rethrow;
    }
  }
}
