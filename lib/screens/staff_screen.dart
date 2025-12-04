import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/staff_provider.dart';
import '../providers/auth_provider.dart';
import '../models/staff.dart';

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => context.read<StaffProvider>().loadStaffs());
  }

  void _openForm(BuildContext context, [Staff? staff]) {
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
        child: _StaffForm(
          staff: staff,
          // allow owner to edit role/username; others will pass flags when opening
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StaffProvider>();
    final auth = context.watch<AuthProvider>();
    final isOwner = auth.role == 'owner';

    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null) {
      return Center(child: Text(provider.error!));
    }

    final staffs = provider.staffs;

    // If not owner, show only personal info (if available)
    if (!isOwner) {
      Staff? me;
      for (var s in staffs) {
        if (s.username != null && s.username == auth.username) {
          me = s;
          break;
        }
      }

      if (me == null) {
        return Center(child: Text('Không tìm thấy thông tin cá nhân.'));
      }

      return Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Column(
                  key: ValueKey(me.id),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          child: Text(
                            me.name.isNotEmpty
                                ? me.name
                                    .split(' ')
                                    .map((e) => e.isNotEmpty ? e[0] : '')
                                    .take(2)
                                    .join()
                                : '?',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(me.name,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text('Chức vụ: ${me.role}'),
                              Text('SĐT: ${me.phone}'),
                              if (me.username != null)
                                Text('Tài khoản: ${me.username}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => Padding(
                              padding: EdgeInsets.only(
                                bottom:
                                    MediaQuery.of(context).viewInsets.bottom,
                                left: 16,
                                right: 16,
                                top: 24,
                              ),
                              child: _StaffForm(
                                staff: me,
                                allowEditRole: false,
                                allowEditUsername: false,
                                allowEditPassword: false,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.edit),
                          label: const Text('Sửa thông tin'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Owner: full list with actions
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: provider.loadStaffs,
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: staffs.length,
          itemBuilder: (_, i) {
            final s = staffs[i];
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 2,
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(s.name.isNotEmpty
                      ? s.name
                          .split(' ')
                          .map((e) => e.isNotEmpty ? e[0] : '')
                          .take(2)
                          .join()
                      : '?'),
                ),
                title: Text(s.name),
                subtitle: Text('Chức vụ: ${s.role} | SĐT: ${s.phone}' +
                    (s.username != null ? ' | TK: ${s.username}' : '')),
                trailing: PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (value) async {
                    if (value == 'edit') {
                      _openForm(context, s);
                    } else if (value == 'delete') {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Xoá nhân viên'),
                          content: Text('Bạn chắc chắn xoá "${s.name}"?'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Huỷ')),
                            ElevatedButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Xoá')),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        try {
                          await context
                              .read<StaffProvider>()
                              .deleteStaff(s.id!);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())));
                          }
                        }
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Sửa')),
                    PopupMenuItem(value: 'delete', child: Text('Xoá')),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Thêm nhân viên'),
      ),
    );
  }
}

class _StaffForm extends StatefulWidget {
  final Staff? staff;
  final bool allowEditRole;
  final bool allowEditUsername;

  final bool allowEditPassword;

  const _StaffForm({
    this.staff,
    this.allowEditRole = true,
    this.allowEditUsername = true,
    this.allowEditPassword = true,
  });

  @override
  State<_StaffForm> createState() => _StaffFormState();
}

class _StaffFormState extends State<_StaffForm> {
  final _formKey = GlobalKey<FormState>();
  late String _name;
  late String _role;
  late String _phone;
  String? _username;
  String? _password;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _name = widget.staff?.name ?? '';
    _role = widget.staff?.role ?? '';
    _phone = widget.staff?.phone ?? '';
    _username = widget.staff?.username ?? '';
    _password = '';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _isSaving = true);
    final provider = context.read<StaffProvider>();
    try {
      final staff = Staff(
        id: widget.staff?.id,
        name: _name,
        role: _role,
        phone: _phone,
        username: _username,
        password: _password,
      );
      if (widget.staff == null) {
        await provider.addStaff(staff);
      } else {
        await provider.updateStaff(staff);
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
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            Text(
              widget.staff == null ? 'Thêm nhân viên' : 'Sửa nhân viên',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thông tin cá nhân',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: _name,
                    decoration: InputDecoration(
                      labelText: 'Họ tên',
                      prefixIcon: const Icon(Icons.person),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Nhập họ tên' : null,
                    onSaved: (v) => _name = v!.trim(),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: _role,
                    enabled: widget.allowEditRole,
                    decoration: InputDecoration(
                      labelText: 'Chức vụ',
                      prefixIcon: const Icon(Icons.work),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Nhập chức vụ' : null,
                    onSaved: (v) => _role = v!.trim(),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: _phone,
                    decoration: InputDecoration(
                      labelText: 'Số điện thoại',
                      prefixIcon: const Icon(Icons.phone),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Nhập SĐT' : null,
                    onSaved: (v) => _phone = v!.trim(),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Thông tin tài khoản',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: _username,
                    enabled: widget.allowEditUsername,
                    decoration: InputDecoration(
                      labelText: 'Tài khoản (username)',
                      prefixIcon: const Icon(Icons.account_circle),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      helperText: 'Tuỳ chọn (không bắt buộc)',
                    ),
                    onSaved: (v) {
                      final s = v?.trim() ?? '';
                      _username = s.isEmpty ? null : s;
                    },
                  ),
                  const SizedBox(height: 16),
                  if (widget.allowEditPassword)
                    TextFormField(
                      initialValue: _password,
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        prefixIcon: const Icon(Icons.lock),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        helperText: 'Để trống nếu không thay đổi',
                      ),
                      obscureText: true,
                      onSaved: (v) {
                        final s = v?.trim() ?? '';
                        _password = s.isEmpty ? null : s;
                      },
                    ),
                  const SizedBox(height: 28),
                  _isSaving
                      ? const Center(child: CircularProgressIndicator())
                      : SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _submit,
                            icon: const Icon(Icons.save),
                            label: const Text('Lưu nhân viên',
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
