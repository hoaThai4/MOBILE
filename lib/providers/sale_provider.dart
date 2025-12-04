import 'package:flutter/material.dart';
import '../models/sale.dart';
import '../services/api_service.dart';

class SaleProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Sale> _sales = [];
  bool _isLoading = false;
  String? _error;

  List<Sale> get sales => _sales;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadSales() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _sales = await _apiService.fetchSales();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addSale(Sale sale) async {
    try {
      await _apiService.createSale(sale);
      await loadSales();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateSale(int saleId, Sale newSale) async {
    try {
      await _apiService.updateSale(saleId, newSale);
      await loadSales();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteSale(int saleId) async {
    try {
      await _apiService.deleteSale(saleId);
      await loadSales();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> payInvoice(int saleId) async {
    try {
      await _apiService.payInvoice(saleId);
      await loadSales();
    } catch (e) {
      rethrow;
    }
  }

  double get todayRevenue {
    final now = DateTime.now();
    return _sales
        .where((s) =>
            s.status == 'active' &&
            s.isPaid &&
            // compare in local time to avoid timezone mismatches from server timestamps
            s.createdAt.toLocal().year == now.year &&
            s.createdAt.toLocal().month == now.month &&
            s.createdAt.toLocal().day == now.day)
        .fold(0.0, (sum, s) => sum + s.total);
  }
}
