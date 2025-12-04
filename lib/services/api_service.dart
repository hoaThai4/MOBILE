import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'dart:io';

import '../models/product.dart';
import '../models/staff.dart';
import '../models/sale.dart';

class ApiService {
  // Đổi IP này thành IP máy chạy backend của bạn trong cùng mạng LAN
  static const String baseUrl = 'http://10.0.2.2:3000/api';

  // Singleton instance so all providers share the same token/client
  static final ApiService _instance = ApiService._internal();

  factory ApiService() => _instance;

  late final http.Client _client;
  String? _token;

  ApiService._internal() {
    _client = http.Client();
  }

  void setToken(String? token) {
    _token = token;
  }

  Map<String, String> _getHeaders() {
    final headers = {'Content-Type': 'application/json'};
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
      // debug token presence (not the token value)
      // ignore: avoid_print
      print('ApiService: sending Authorization header');
    }
    return headers;
  }

  Future<Map<String, dynamic>?> login(String username, String password) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      final msg = response.body.isNotEmpty
          ? response.body
          : response.reasonPhrase ?? 'Sai tài khoản hoặc mật khẩu';
      throw Exception(msg);
    } on SocketException catch (e) {
      throw Exception('Không kết nối tới server: ${e.message}');
    } on TimeoutException {
      throw Exception('Yêu cầu đăng nhập quá thời gian. Vui lòng thử lại.');
    } catch (e) {
      rethrow;
    }
  }

  // Products
  Future<List<Product>> fetchProducts() async {
    final response = await _client.get(
      Uri.parse('$baseUrl/products'),
      headers: _getHeaders(),
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Không tải được danh sách sản phẩm');
  }

  Future<Product> createProduct(Product product) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/products'),
      headers: _getHeaders(),
      body: jsonEncode(product.toJson()),
    );
    if (response.statusCode == 201) {
      return Product.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    }
    String msg = response.body.isNotEmpty
        ? response.body
        : response.reasonPhrase ?? 'Unknown';
    throw Exception('Không thêm được sản phẩm: $msg');
  }

  Future<Product> updateProduct(Product product) async {
    final response = await _client.put(
      Uri.parse('$baseUrl/products/${product.id}'),
      headers: _getHeaders(),
      body: jsonEncode(product.toJson()),
    );
    if (response.statusCode == 200) {
      return Product.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    }
    throw Exception('Không sửa được sản phẩm');
  }

  Future<Product> uploadProductImage(int productId, String filePath) async {
    final uri = Uri.parse('$baseUrl/products/$productId/image');
    final request = http.MultipartRequest('POST', uri);
    if (_token != null && _token!.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $_token';
    }
    final file = File(filePath);
    final multipartFile = await http.MultipartFile.fromPath('image', file.path);
    request.files.add(multipartFile);
    final streamed = await request.send();
    final resp = await http.Response.fromStream(streamed);
    if (resp.statusCode == 200) {
      return Product.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
    }
    throw Exception('Không upload được ảnh sản phẩm');
  }

  Future<void> deleteProduct(int id) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/products/$id'),
      headers: _getHeaders(),
    );
    if (response.statusCode != 204) {
      throw Exception('Không xoá được sản phẩm');
    }
  }

  // Staff
  Future<List<Staff>> fetchStaffs() async {
    final response = await _client.get(
      Uri.parse('$baseUrl/staff'),
      headers: _getHeaders(),
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((e) => Staff.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Không tải được danh sách nhân viên');
  }

  Future<Staff> createStaff(Staff staff) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/staff'),
      headers: _getHeaders(),
      body: jsonEncode(staff.toJson()),
    );
    if (response.statusCode == 201) {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body.containsKey('staff')) {
        return Staff.fromJson(body['staff'] as Map<String, dynamic>);
      }
      return Staff.fromJson(body as Map<String, dynamic>);
    }
    String msg = response.body.isNotEmpty
        ? response.body
        : response.reasonPhrase ?? 'Unknown';
    throw Exception('Không thêm được nhân viên: $msg');
  }

  Future<Staff> updateStaff(Staff staff) async {
    final response = await _client.put(
      Uri.parse('$baseUrl/staff/${staff.id}'),
      headers: _getHeaders(),
      body: jsonEncode(staff.toJson()),
    );
    if (response.statusCode == 200) {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body.containsKey('staff')) {
        return Staff.fromJson(body['staff'] as Map<String, dynamic>);
      }
      return Staff.fromJson(body as Map<String, dynamic>);
    }
    throw Exception('Không sửa được nhân viên');
  }

  Future<void> deleteStaff(int id) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/staff/$id'),
      headers: _getHeaders(),
    );
    if (response.statusCode != 204) {
      throw Exception('Không xoá được nhân viên');
    }
  }

  // Sales
  Future<List<Sale>> fetchSales() async {
    final response = await _client.get(
      Uri.parse('$baseUrl/sales'),
      headers: _getHeaders(),
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data.map((e) => Sale.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw Exception('Không tải được danh sách hoá đơn');
  }

  Future<Sale> createSale(Sale sale) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/sales'),
      headers: _getHeaders(),
      body: jsonEncode(sale.toJson()),
    );
    if (response.statusCode == 201) {
      return Sale.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    String msg = response.body.isNotEmpty
        ? response.body
        : response.reasonPhrase ?? 'Unknown';
    throw Exception('Không tạo được hoá đơn: $msg');
  }

  Future<Sale> updateSale(int id, Sale sale) async {
    final response = await _client.put(
      Uri.parse('$baseUrl/sales/$id'),
      headers: _getHeaders(),
      body: jsonEncode({
        'product_id': sale.productId,
        'quantity': sale.quantity,
        'total': sale.total,
      }),
    );
    if (response.statusCode == 200) {
      return Sale.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    String msg = response.body.isNotEmpty
        ? response.body
        : response.reasonPhrase ?? 'Unknown';
    throw Exception('Không sửa được hoá đơn: $msg');
  }

  Future<void> deleteSale(int id) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl/sales/$id'),
      headers: _getHeaders(),
    );
    if (response.statusCode != 204) {
      String msg = response.body.isNotEmpty
          ? response.body
          : response.reasonPhrase ?? 'Unknown';
      throw Exception('Không xoá được hoá đơn: $msg');
    }
  }

  Future<Sale> payInvoice(int id) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/sales/$id/pay'),
      headers: _getHeaders(),
    );
    if (response.statusCode == 200) {
      return Sale.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    }
    String msg = response.body.isNotEmpty
        ? response.body
        : response.reasonPhrase ?? 'Unknown';
    throw Exception('Thanh toán thất bại: $msg');
  }

  // Reports
  Future<List<Map<String, dynamic>>> fetchDailyRevenue({int days = 30}) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/reports/daily-revenue'),
      headers: _getHeaders(),
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data.map((e) => e as Map<String, dynamic>).toList();
    }
    throw Exception('Không tải được báo cáo doanh thu');
  }

  Future<List<Map<String, dynamic>>> fetchTopProducts({int limit = 10}) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/reports/top-products?limit=$limit'),
      headers: _getHeaders(),
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data.map((e) => e as Map<String, dynamic>).toList();
    }
    throw Exception('Không tải được báo cáo sản phẩm');
  }
}
