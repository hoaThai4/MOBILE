import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../providers/product_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../models/product.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => context.read<ProductProvider>().loadProducts());
  }

  Future<void> _pickImageForProduct(Product p) async {
    final ImagePicker picker = ImagePicker();
    final XFile? file =
        await picker.pickImage(source: ImageSource.gallery, maxWidth: 1200);
    if (file == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      messenger
          .showSnackBar(const SnackBar(content: Text('Đang upload ảnh...')));
      await ApiService().uploadProductImage(p.id!, file.path);
      await context.read<ProductProvider>().loadProducts();
      messenger.hideCurrentSnackBar();
      messenger
          .showSnackBar(const SnackBar(content: Text('Upload ảnh thành công')));
    } catch (e) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text('Upload thất bại: $e')));
    }
  }

  void _openForm(BuildContext context, [Product? product]) {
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
        child: _ProductForm(product: product),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();

    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.error != null) {
      return Center(child: Text(provider.error!));
    }

    final products = provider.products;
    final role = context.watch<AuthProvider>().role;
    final isOwner = role == 'owner';
    final lowStockProducts = products.where((p) => p.isLowStock).toList();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: provider.loadProducts,
        child: CustomScrollView(
          slivers: [
            if (lowStockProducts.isNotEmpty)
              SliverAppBar(
                floating: true,
                snap: true,
                elevation: 0,
                backgroundColor: Colors.red.shade50,
                toolbarHeight: 80,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    color: Colors.red.shade50,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.warning, color: Colors.red),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${lowStockProducts.length} sản phẩm sắp hết hàng',
                                style: const TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          lowStockProducts.map((p) => p.name).join(', '),
                          style:
                              const TextStyle(fontSize: 12, color: Colors.red),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) {
                  final p = products[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            SizedBox(
                              width: 56,
                              height: 56,
                              child: Hero(
                                tag: 'product-image-${p.id}',
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 300),
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  child: p.imageUrl != null
                                      ? CircleAvatar(
                                          key: ValueKey(p.imageUrl),
                                          radius: 24,
                                          backgroundImage: NetworkImage(
                                              ApiService.baseUrl.replaceFirst(
                                                      '/api', '') +
                                                  p.imageUrl!),
                                        )
                                      : CircleAvatar(
                                          key: ValueKey('placeholder-${p.id}'),
                                          radius: 24,
                                          child: const Icon(Icons.store),
                                        ),
                                ),
                              ),
                            ),
                            if (isOwner)
                              Positioned(
                                right: -6,
                                bottom: -6,
                                child: Material(
                                  color: Colors.green,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _pickImageForProduct(p),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6.0),
                                      child: Icon(Icons.add,
                                          size: 18, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        title: Row(
                          children: [
                            Expanded(child: Text(p.name)),
                            if (p.isLowStock)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.red),
                                ),
                                child: const Text(
                                  'Cần nhập',
                                  style: TextStyle(
                                      color: Colors.red,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'Mã: ${p.sku} | Giá: ${p.price.toStringAsFixed(0)} đ | Tồn: ${p.stock}'),
                            if (p.isLowStock)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '⚠️ Mặt hàng sắp hết, cần nhập thêm',
                                  style: TextStyle(
                                      color: Colors.red,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                          ],
                        ),
                        trailing: isOwner
                            ? PopupMenuButton<String>(
                                onSelected: (value) async {
                                  if (value == 'edit') {
                                    _openForm(context, p);
                                  } else if (value == 'delete') {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: const Text('Xoá sản phẩm'),
                                        content: Text(
                                            'Bạn chắc chắn xoá "${p.name}"?'),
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
                                            .read<ProductProvider>()
                                            .deleteProduct(p.id!);
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content: Text(e.toString())));
                                        }
                                      }
                                    }
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'edit', child: Text('Sửa')),
                                  PopupMenuItem(
                                      value: 'delete', child: Text('Xoá')),
                                ],
                              )
                            : null,
                      ),
                    ),
                  );
                },
                childCount: products.length,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Thêm sản phẩm'),
            )
          : null,
    );
  }
}

class _ProductForm extends StatefulWidget {
  final Product? product;

  const _ProductForm({this.product});

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late String _name;
  late String _sku;
  late double _price;
  late int _stock;
  bool _isSaving = false;
  XFile? _pickedImage;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _name = widget.product?.name ?? '';
    _sku = widget.product?.sku ?? '';
    _price = widget.product?.price ?? 0;
    _stock = widget.product?.stock ?? 0;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _isSaving = true);
    final provider = context.read<ProductProvider>();
    try {
      final product = Product(
        id: widget.product?.id,
        name: _name,
        sku: _sku,
        price: _price,
        stock: _stock,
      );
      Product result;
      if (widget.product == null) {
        result = await provider.addProduct(product);
      } else {
        result = await provider.updateProduct(product);
      }

      // If user picked an image, upload it
      if (_pickedImage != null && result.id != null) {
        try {
          await ApiService().uploadProductImage(result.id!, _pickedImage!.path);
          await provider.loadProducts();
        } catch (e) {
          // ignore upload error here but show message
          if (mounted)
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('Ảnh chưa upload: $e')));
        }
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

  Future<void> _pickImage() async {
    final XFile? file =
        await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1200);
    if (file != null) setState(() => _pickedImage = file);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            Text(
              widget.product == null ? 'Thêm sản phẩm' : 'Sửa sản phẩm',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: _pickImage,
                      child: Hero(
                        tag: 'product-image-${widget.product?.id ?? 'new'}',
                        child: AnimatedCrossFade(
                          duration: const Duration(milliseconds: 300),
                          firstChild: _pickedImage != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.file(File(_pickedImage!.path),
                                      height: 140,
                                      width: 140,
                                      fit: BoxFit.cover),
                                )
                              : Container(),
                          secondChild: widget.product?.imageUrl != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    '${ApiService.baseUrl.replaceFirst('/api', '')}${widget.product!.imageUrl}',
                                    height: 140,
                                    width: 140,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Container(
                                  height: 140,
                                  width: 140,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: Colors.grey.shade300, width: 2),
                                  ),
                                  child: const Icon(Icons.photo, size: 50),
                                ),
                          crossFadeState: _pickedImage != null
                              ? CrossFadeState.showFirst
                              : CrossFadeState.showSecond,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    initialValue: _name,
                    decoration: InputDecoration(
                      labelText: 'Tên sản phẩm',
                      prefixIcon: const Icon(Icons.production_quantity_limits),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Nhập tên' : null,
                    onSaved: (v) => _name = v!.trim(),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: _sku,
                    decoration: InputDecoration(
                      labelText: 'Mã sản phẩm',
                      prefixIcon: const Icon(Icons.qr_code),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) => v == null || v.isEmpty ? 'Nhập mã' : null,
                    onSaved: (v) => _sku = v!.trim(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: _price.toString(),
                          decoration: InputDecoration(
                            labelText: 'Giá bán',
                            prefixIcon: const Icon(Icons.attach_money),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          keyboardType: TextInputType.number,
                          validator: (v) =>
                              v == null || double.tryParse(v) == null
                                  ? 'Nhập số'
                                  : null,
                          onSaved: (v) => _price = double.parse(v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: _stock.toString(),
                          decoration: InputDecoration(
                            labelText: 'Tồn kho',
                            prefixIcon: const Icon(Icons.inventory),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          keyboardType: TextInputType.number,
                          validator: (v) => v == null || int.tryParse(v) == null
                              ? 'Nhập số'
                              : null,
                          onSaved: (v) => _stock = int.parse(v!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _isSaving
                      ? const CircularProgressIndicator()
                      : SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _submit,
                            icon: const Icon(Icons.save),
                            label: const Text('Lưu sản phẩm',
                                style: TextStyle(fontSize: 16)),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
