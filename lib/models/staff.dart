class Staff {
  final int? id;
  final String name;
  final String role;
  final String phone;
  final String? username;
  final String? password; // write-only when creating/updating

  Staff({
    this.id,
    required this.name,
    required this.role,
    required this.phone,
    this.username,
    this.password,
  });

  factory Staff.fromJson(Map<String, dynamic> json) {
    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    return Staff(
      id: parseInt(json['id']),
      name: (json['name'] ?? '') as String,
      role: (json['role'] ?? '') as String,
      phone: (json['phone'] ?? '') as String,
      username: json['username'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'role': role,
      'phone': phone,
      if (username != null) 'username': username,
      if (password != null) 'password': password,
    };
  }
}
