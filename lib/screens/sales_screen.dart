import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/sale_provider.dart';
import '../providers/product_provider.dart';
import '../providers/auth_provider.dart';
import '../models/sale.dart';
import '../models/product.dart';
import 'payment_confirmation_screen.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => context.read<SaleProvider>().loadSales());
  }

  void _openForm(BuildContext context, [Sale? sale]) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 24,
        ),
        child: _SaleForm(sale: sale),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SaleProvider>();

    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null) {
      return Center(child: Text(provider.error!));
    }

    final sales = provider.sales;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: provider.loadSales,
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: sales.length,
          itemBuilder: (_, i) {
            final s = sales[i];
            final isActive = s.status == 'active';
            final authProvider = context.read<AuthProvider>();
            final role = authProvider.role;
            final isOwner = role == 'owner';

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 2,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 300),
                opacity: isActive ? 1.0 : 0.7,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isActive ? Colors.teal : Colors.grey,
                    child: const Icon(Icons.receipt_long, color: Colors.white),
                  ),
                  title: Row(
                    children: [
                      Expanded(child: Text('Hoá đơn #${s.id ?? ''}')),
                      if (!isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('Đã thay thế',
                              style: TextStyle(color: Colors.red)),
                        ),
                      if (isActive && !s.isPaid)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange),
                          ),
                          child: const Text('Chờ thanh toán',
                              style: TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11)),
                        ),
                      if (isActive && s.isPaid)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.green),
                          ),
                          child: const Text('Đã thanh toán',
                              style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11)),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'SL: ${s.quantity} | Tổng: ${s.total.toStringAsFixed(0)} đ | ${s.createdAt.toLocal()}'),
                      if (!s.isPaid)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.payment, size: 14),
                            label: const Text('Thanh toán'),
                            onPressed: () async {
                              try {
                                await context
                                    .read<SaleProvider>()
                                    .payInvoice(s.id!);
                                if (context.mounted) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PaymentConfirmationScreen(
                                        sale: s.copyWith(paymentStatus: 'paid'),
                                        onConfirm: () {},
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content:
                                              Text('Thanh toán thất bại: $e')));
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              backgroundColor: Colors.green,
                            ),
                          ),
                        ),
                    ],
                  ),
                  isThreeLine: !s.isPaid,
                  trailing: isActive
                      ? PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert),
                          onSelected: (value) async {
                            if (value == 'edit') {
                              _openForm(context, s);
                              return;
                            }
                            if (value == 'replace') {
                              _openForm(context, s);
                              return;
                            }
                            if (value == 'delete') {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text('Xoá hoá đơn'),
                                  content: const Text(
                                      'Bạn chắc chắn xoá hoá đơn này?'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Huỷ')),
                                    ElevatedButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Xoá')),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                try {
                                  await context
                                      .read<SaleProvider>()
                                      .deleteSale(s.id!);
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(e.toString())));
                                  }
                                }
                              }
                            }
                          },
                          itemBuilder: (_) {
                            if (isOwner) {
                              return const [
                                PopupMenuItem(
                                    value: 'edit', child: Text('Sửa')),
                                PopupMenuItem(
                                    value: 'delete', child: Text('Xoá')),
                              ];
                            }
                            return const [
                              PopupMenuItem(
                                  value: 'replace', child: Text('Thay thế')),
                            ];
                          },
                        )
                      : null,
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Tạo hoá đơn'),
      ),
    );
  }
}

class _SaleForm extends StatefulWidget {
  final Sale? sale;

  const _SaleForm({this.sale});

  @override
  State<_SaleForm> createState() => _SaleFormState();
}

class _SaleFormState extends State<_SaleForm> {
  final _formKey = GlobalKey<FormState>();
  Product? _selectedProduct;
  int _quantity = 1;
  bool _isSaving = false;

  bool _initializedFromSale = false;

  Future<void> _submit() async {
    if (_selectedProduct == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Chọn sản phẩm')));
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final product = _selectedProduct!;

    // Double-check stock before submit
    if (_quantity > product.stock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Tồn kho không đủ! Chỉ còn ${product.stock} cái')),
      );
      return;
    }

    final total = product.price * _quantity;

    setState(() => _isSaving = true);
    try {
      final sale = Sale(
        productId: product.id!,
        quantity: _quantity,
        total: total,
        createdAt: DateTime.now(),
      );
      if (widget.sale != null && widget.sale!.id != null) {
        await context.read<SaleProvider>().updateSale(widget.sale!.id!, sale);
      } else {
        await context.read<SaleProvider>().addSale(sale);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>().products;

    // If we're editing an existing sale, prefill selected product and quantity
    if (!_initializedFromSale && widget.sale != null && products.isNotEmpty) {
      final sale = widget.sale!;
      Product? prod;
      try {
        prod = products.firstWhere((p) => p.id == sale.productId);
      } catch (_) {
        prod = products.isNotEmpty ? products.first : null;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          if (prod != null) _selectedProduct = prod;
          _quantity = sale.quantity;
          _initializedFromSale = true;
        });
      });
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            const Text(
              'Tạo hoá đơn bán hàng',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chọn sản phẩm',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Product>(
                    value: _selectedProduct,
                    isExpanded: true,
                    items: products
                        .map(
                          (p) => DropdownMenuItem<Product>(
                            value: p,
                            child: Text(
                              '${p.name} - ${p.price.toStringAsFixed(0)} đ (Tồn: ${p.stock})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedProduct = v;
                        _quantity = 1; // reset quantity when product changes
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Sản phẩm',
                      prefixIcon: const Icon(Icons.shopping_cart),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) => v == null ? 'Chọn sản phẩm' : null,
                  ),
                  if (_selectedProduct != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Giá: ${_selectedProduct!.price.toStringAsFixed(0)} đ',
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                              if (_selectedProduct!.isLowStock)
                                const Chip(
                                  label: Text('Cần nhập',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 12)),
                                  backgroundColor: Colors.red,
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                )
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tồn kho: ${_selectedProduct!.stock} cái',
                            style: const TextStyle(
                                fontSize: 14, color: Colors.grey),
                          ),
                          if (_selectedProduct!.isLowStock) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.warning,
                                    color: Colors.red, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Mặt hàng này sắp hết, cần nhập thêm',
                                    style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    'Nhập số lượng',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: _quantity.toString(),
                    decoration: InputDecoration(
                      labelText: 'Số lượng',
                      prefixIcon: const Icon(Icons.production_quantity_limits),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || int.tryParse(v) == null)
                        return 'Nhập số';
                      final qty = int.parse(v);
                      if (_selectedProduct != null &&
                          qty > _selectedProduct!.stock) {
                        return 'Tồn kho không đủ (chỉ còn ${_selectedProduct!.stock})';
                      }
                      if (qty <= 0) return 'Số lượng phải > 0';
                      return null;
                    },
                    onSaved: (v) => _quantity = int.parse(v!),
                  ),
                  const SizedBox(height: 28),
                  _isSaving
                      ? const Center(child: CircularProgressIndicator())
                      : SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _submit,
                            icon: const Icon(Icons.add),
                            label: const Text('Tạo hoá đơn',
                                style: TextStyle(fontSize: 16)),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
