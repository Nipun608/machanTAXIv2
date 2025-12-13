import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/invoice_item_model.dart';
import 'package:taxiapp/services/onepay_service.dart';

/// Invoice model for managing customer invoices
class Invoice {
  final String id;
  final String invoiceNumber; // e.g., INV-000001
  final String customerId;
  final String customerName; // Denormalized for easier display
  final String customerEmail;
  final String? customerPhone; // Customer phone number for payments
  final DateTime date;
  final DateTime? dueDate;
  final String? billingAddress;
  final String? note; // New field for invoice note
  final List<InvoiceItem> items;
  final String currency; // 'LKR' or 'USD'
  final DateTime createdAt;
  final String userId; // User who created this invoice

  Invoice({
    required this.id,
    required this.invoiceNumber,
    required this.customerId,
    required this.customerName,
    required this.customerEmail,
    this.customerPhone,
    required this.date,
    this.dueDate,
    this.billingAddress,
    this.note,
    required this.items,
    required this.currency,
    required this.createdAt,
    required this.userId,
  });

  /// Calculate subtotal from all items
  double get subtotal {
    return items.fold(0.0, (total, item) => total + item.total);
  }

  /// Get formatted subtotal with currency
  String get formattedSubtotal {
    final symbol = currency == 'LKR' ? 'Rs. ' : '\$ ';
    return '$symbol${subtotal.toStringAsFixed(2)}';
  }

  /// Get formatted date
  String get formattedDate {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  /// Get formatted due date
  String? get formattedDueDate {
    if (dueDate == null) return null;
    return '${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}';
  }

  /// Check if invoice is overdue
  bool get isOverdue {
    if (dueDate == null) return false;
    return DateTime.now().isAfter(dueDate!);
  }

  /// Create Invoice from Firestore document
  factory Invoice.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Parse items from JSON array
    final itemsList =
        (data['items'] as List<dynamic>?)
            ?.map((item) => InvoiceItem.fromJson(item as Map<String, dynamic>))
            .toList() ??
        [];

    return Invoice(
      id: doc.id,
      invoiceNumber: data['invoiceNumber'] ?? '',
      customerId: data['customerId'] ?? '',
      customerName: data['customerName'] ?? '',
      customerEmail: data['customerEmail'] ?? '',
      customerPhone: data['customerPhone'],
      date: (data['date'] as Timestamp).toDate(),
      dueDate: data['dueDate'] != null
          ? (data['dueDate'] as Timestamp).toDate()
          : null,
      billingAddress: data['billingAddress'],
      note: data['note'],
      items: itemsList,
      currency: data['currency'] ?? 'LKR',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      userId: data['userId'] ?? '',
    );
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'invoiceNumber': invoiceNumber,
      'customerId': customerId,
      'customerName': customerName,
      'customerEmail': customerEmail,
      'customerPhone': customerPhone,
      'date': Timestamp.fromDate(date),
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
      'billingAddress': billingAddress,
      'note': note,
      'items': items.map((item) => item.toJson()).toList(),
      'currency': currency,
      'subtotal': subtotal, // Store calculated value for queries
      'createdAt': Timestamp.fromDate(createdAt),
      'userId': userId,
    };
  }

  /// Create a copy with updated fields
  Invoice copyWith({
    String? id,
    String? invoiceNumber,
    String? customerId,
    String? customerName,
    String? customerEmail,
    String? customerPhone,
    DateTime? date,
    DateTime? dueDate,
    String? billingAddress,
    String? note,
    List<InvoiceItem>? items,
    String? currency,
    DateTime? createdAt,
    String? userId,
  }) {
    return Invoice(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerEmail: customerEmail ?? this.customerEmail,
      customerPhone: customerPhone ?? this.customerPhone,
      date: date ?? this.date,
      dueDate: dueDate ?? this.dueDate,
      billingAddress: billingAddress ?? this.billingAddress,
      note: note ?? this.note,
      items: items ?? this.items,
      currency: currency ?? this.currency,
      createdAt: createdAt ?? this.createdAt,
      userId: userId ?? this.userId,
    );
  }

  /// Generate payment URL for OnePay
  /// Calls OnePay API to create transaction and get payment URL
  Future<String> generatePaymentUrl() async {
    final onePayService = OnePayService();

    try {
      final paymentUrl = await onePayService.createTransaction(
        invoiceNumber: invoiceNumber,
        amount: subtotal,
        currency: currency,
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone ?? '',
      );

      return paymentUrl;
    } catch (e) {
      throw Exception('Failed to generate payment URL: $e');
    }
  }
}
