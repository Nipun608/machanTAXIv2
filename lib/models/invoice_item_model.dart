/// Invoice item model representing individual line items in an invoice
class InvoiceItem {
  final String id; // Unique identifier for the item
  final String description;
  final int quantity;
  final double unitPrice;

  InvoiceItem({
    required this.id,
    required this.description,
    required this.quantity,
    required this.unitPrice,
  });

  /// Calculate total for this item
  double get total => quantity * unitPrice;

  /// Create from JSON (for Firestore storage)
  factory InvoiceItem.fromJson(Map<String, dynamic> json) {
    return InvoiceItem(
      id: json['id'] ?? '',
      description: json['description'] ?? '',
      quantity: json['quantity'] ?? 0,
      unitPrice: (json['unitPrice'] ?? 0).toDouble(),
    );
  }

  /// Convert to JSON (for Firestore storage)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'description': description,
      'quantity': quantity,
      'unitPrice': unitPrice,
    };
  }

  /// Create a copy with updated fields
  InvoiceItem copyWith({
    String? id,
    String? description,
    int? quantity,
    double? unitPrice,
  }) {
    return InvoiceItem(
      id: id ?? this.id,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
    );
  }

  /// Format currency value
  String formatCurrency(double value, String currencyCode) {
    final symbol = currencyCode == 'LKR' ? 'Rs. ' : '\$ ';
    return '$symbol${value.toStringAsFixed(2)}';
  }

  /// Get formatted total
  String getFormattedTotal(String currencyCode) {
    return formatCurrency(total, currencyCode);
  }
}
