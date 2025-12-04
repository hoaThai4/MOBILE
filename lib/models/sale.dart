class Sale {
  final int? id;
  final int productId;
  final int quantity;
  final double total;
  final String status; // 'active' or 'replaced'
  final String paymentStatus; // 'pending' or 'paid'
  final DateTime createdAt;
  final DateTime? paidAt;
  final int? staffId;

  Sale({
    this.id,
    required this.productId,
    required this.quantity,
    required this.total,
    this.status = 'active',
    this.paymentStatus = 'pending',
    required this.createdAt,
    this.paidAt,
    this.staffId,
  });

  factory Sale.fromJson(Map<String, dynamic> json) {
    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    double parseDouble(dynamic v) {
      if (v == null) return 0.0;
      if (v is double) return v;
      if (v is int) return v.toDouble();
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0.0;
      return 0.0;
    }

    DateTime parseDate(dynamic v) {
      if (v == null) return DateTime.now();
      if (v is DateTime) return v;
      if (v is String) return DateTime.parse(v);
      return DateTime.now();
    }

    DateTime? parseDateNullable(dynamic v) {
      if (v == null) return null;
      if (v is DateTime) return v;
      if (v is String) return DateTime.parse(v);
      return null;
    }

    return Sale(
      id: parseInt(json['id']),
      productId: parseInt(json['product_id']) ?? 0,
      quantity: parseInt(json['quantity']) ?? 0,
      total: parseDouble(json['total']),
      status: (json['status'] ?? 'active') as String,
      paymentStatus: (json['payment_status'] ?? 'pending') as String,
      createdAt: parseDate(json['created_at']),
      paidAt: parseDateNullable(json['paid_at']),
      staffId: parseInt(json['staff_id']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'product_id': productId,
      'quantity': quantity,
      'total': total,
      'status': status,
      'payment_status': paymentStatus,
      'created_at': createdAt.toIso8601String(),
      if (paidAt != null) 'paid_at': paidAt!.toIso8601String(),
      if (staffId != null) 'staff_id': staffId,
    };
  }

  bool get isPaid => paymentStatus == 'paid';

  Sale copyWith({
    int? id,
    int? productId,
    int? quantity,
    double? total,
    String? status,
    String? paymentStatus,
    DateTime? createdAt,
    DateTime? paidAt,
    int? staffId,
  }) {
    return Sale(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      quantity: quantity ?? this.quantity,
      total: total ?? this.total,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      createdAt: createdAt ?? this.createdAt,
      paidAt: paidAt ?? this.paidAt,
      staffId: staffId ?? this.staffId,
    );
  }
}
