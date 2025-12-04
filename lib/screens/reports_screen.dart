import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final ApiService _api = ApiService();
  bool _loading = true;
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _top = [];
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final daily = await _api.fetchDailyRevenue();
      final top = await _api.fetchTopProducts(limit: 10);
      setState(() {
        _daily = daily.reversed.map((e) => e).toList(); // so oldest -> newest
        _top = top;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Báo cáo doanh thu'),
        elevation: 2,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : (_error.isNotEmpty
              ? Center(child: Text(_error))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.teal.shade600,
                                Colors.teal.shade400,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.trending_up,
                                  color: Colors.white, size: 32),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Báo cáo chi tiết',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'Doanh thu và sản phẩm bán chạy',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.white.withOpacity(0.8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text('Doanh thu theo ngày (30 ngày gần nhất)',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        _buildDailyChart(),
                        const SizedBox(height: 16),
                        const Text('Top sản phẩm theo số lượng',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        _buildTopProducts(),
                      ],
                    ),
                  ),
                )),
    );
  }

  Widget _buildDailyChart() {
    if (_daily.isEmpty) return const Text('Không có dữ liệu');
    final max = _daily
        .map((e) => (e['revenue'] as num).toDouble())
        .fold<double>(0.0, (a, b) => a > b ? a : b);
    final format = DateFormat('MM-dd');
    return Column(
      children: _daily.map((e) {
        final day = DateTime.parse(e['day'].toString());
        final revenue = (e['revenue'] as num).toDouble();
        final pct = max == 0 ? 0.0 : (revenue / max);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(width: 64, child: Text(format.format(day))),
              const SizedBox(width: 8),
              Expanded(
                child: Stack(
                  children: [
                    Container(
                        height: 20,
                        decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(6))),
                    FractionallySizedBox(
                        widthFactor: pct,
                        child: Container(
                            height: 20,
                            decoration: BoxDecoration(
                                color: Colors.blue,
                                borderRadius: BorderRadius.circular(6)))),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                  width: 100,
                  child: Text('${revenue.toStringAsFixed(0)} đ',
                      textAlign: TextAlign.right)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTopProducts() {
    if (_top.isEmpty) return const Text('Không có dữ liệu');
    return Column(
      children: _top.map((p) {
        final name = p['name'] as String? ?? '';
        final qty = (p['total_qty'] as num).toInt();
        final rev = (p['total_revenue'] as num).toDouble();
        return ListTile(
          title: Text(name),
          subtitle: Text('Số lượng: $qty'),
          trailing: Text('${rev.toStringAsFixed(0)} đ'),
        );
      }).toList(),
    );
  }
}
