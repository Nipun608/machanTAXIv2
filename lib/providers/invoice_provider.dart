import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/invoice_model.dart';
import 'package:taxiapp/models/invoice_item_model.dart';
import 'package:taxiapp/services/invoice_service.dart';
import 'package:taxiapp/utils/constants.dart';
import 'package:uuid/uuid.dart';

/// Provider for managing invoice state
class InvoiceProvider with ChangeNotifier {
  final InvoiceService _invoiceService = InvoiceService();
  final _uuid = const Uuid();

  List<Invoice> _invoices = [];
  List<InvoiceItem> _currentInvoiceItems = [];
  String _selectedCurrency = AppConstants.currencyLKR;
  String _selectedPaymentGateway = 'OnePay';
  bool _isLoading = false;
  String? _errorMessage;

  // Getters
  List<Invoice> get invoices => _invoices;
  List<InvoiceItem> get currentInvoiceItems => _currentInvoiceItems;
  String get selectedCurrency => _selectedCurrency;
  String get selectedPaymentGateway => _selectedPaymentGateway;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  double get currentSubtotal {
    return _currentInvoiceItems.fold(0.0, (sum, item) => sum + item.total);
  }

  String get formattedSubtotal {
    final symbol = AppConstants.currencySymbols[_selectedCurrency] ?? '';
    return '$symbol${currentSubtotal.toStringAsFixed(2)}';
  }

  /// Load invoices for a customer
  Future<void> loadCustomerInvoices(String customerId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _invoices = await _invoiceService.getCustomerInvoices(customerId);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  /// Set selected currency
  void setSelectedCurrency(String currency) {
    _selectedCurrency = currency;
    notifyListeners();
  }

  /// Set selected payment gateway
  void setSelectedPaymentGateway(String gateway) {
    _selectedPaymentGateway = gateway;
    notifyListeners();
  }

  /// Add item to current invoice
  void addInvoiceItem(InvoiceItem item) {
    _currentInvoiceItems.add(item);
    notifyListeners();
  }

  /// Remove item from current invoice
  void removeInvoiceItem(String itemId) {
    _currentInvoiceItems.removeWhere((item) => item.id == itemId);
    notifyListeners();
  }

  /// Update an item in current invoice
  void updateInvoiceItem(InvoiceItem updatedItem) {
    final index = _currentInvoiceItems.indexWhere(
      (item) => item.id == updatedItem.id,
    );
    if (index != -1) {
      _currentInvoiceItems[index] = updatedItem;
      notifyListeners();
    }
  }

  /// Create a new invoice item
  InvoiceItem createNewItem({
    required String description,
    required int quantity,
    required double unitPrice,
  }) {
    return InvoiceItem(
      id: _uuid.v4(),
      description: description,
      quantity: quantity,
      unitPrice: unitPrice,
    );
  }

  /// Create and save invoice
  Future<Invoice?> createInvoice({
    required String customerId,
    required String customerName,
    required String customerEmail,
    String? customerPhone,
    required String userId,
    required DateTime date,
    DateTime? dueDate,
    String? billingAddress,
    String? note,
    String paymentGateway = 'OnePay',
  }) async {
    if (_currentInvoiceItems.isEmpty) {
      _errorMessage = 'Please add at least one item to the invoice';
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Generate invoice number
      final invoiceNumber = await _invoiceService.generateInvoiceNumber(userId);

      // Create invoice
      final invoice = Invoice(
        id: '', // Will be set by Firestore
        invoiceNumber: invoiceNumber,
        customerId: customerId,
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone,
        date: date,
        dueDate: dueDate,
        billingAddress: billingAddress,
        note: note,
        items: List.from(_currentInvoiceItems),
        currency: _selectedCurrency,
        createdAt: DateTime.now(),
        userId: userId,
        paymentGateway: paymentGateway,
      );

      // Save to Firestore
      final invoiceId = await _invoiceService.addInvoice(invoice);
      final savedInvoice = invoice.copyWith(id: invoiceId);

      // Add to local list
      _invoices.insert(0, savedInvoice);

      // Clear current invoice
      clearCurrentInvoice();

      _isLoading = false;
      notifyListeners();

      return savedInvoice;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  /// Clear current invoice items
  void clearCurrentInvoice() {
    _currentInvoiceItems = [];
    _selectedCurrency = AppConstants.currencyLKR;
    _selectedPaymentGateway = 'OnePay';
    notifyListeners();
  }

  /// Get invoice by ID
  Invoice? getInvoiceById(String invoiceId) {
    try {
      return _invoices.firstWhere((invoice) => invoice.id == invoiceId);
    } catch (e) {
      return null;
    }
  }

  /// Delete invoice
  Future<bool> deleteInvoice(String invoiceId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _invoiceService.deleteInvoice(invoiceId);
      _invoices.removeWhere((invoice) => invoice.id == invoiceId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Populate current invoice for editing
  void populateCurrentInvoice(Invoice invoice) {
    _currentInvoiceItems = List.from(invoice.items);
    _selectedCurrency = invoice.currency;
    _selectedPaymentGateway = invoice.paymentGateway;
    notifyListeners();
  }

  /// Update existing invoice
  Future<Invoice?> updateInvoice({
    required Invoice originalInvoice,
    required DateTime date,
    DateTime? dueDate,
    String? billingAddress,
    String? note,
    String? paymentGateway,
  }) async {
    if (_currentInvoiceItems.isEmpty) {
      _errorMessage = 'Please add at least one item to the invoice';
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Create updated invoice object
      final updatedInvoice = originalInvoice.copyWith(
        date: date,
        dueDate: dueDate,
        billingAddress: billingAddress,
        note: note,
        items: List.from(_currentInvoiceItems),
        currency: _selectedCurrency,
        paymentGateway: paymentGateway ?? originalInvoice.paymentGateway,
        // Keep original fields
        invoiceNumber: originalInvoice.invoiceNumber,
        customerId: originalInvoice.customerId,
        customerName: originalInvoice.customerName,
        customerEmail: originalInvoice.customerEmail,
        customerPhone: originalInvoice.customerPhone,
        userId: originalInvoice.userId,
        createdAt: originalInvoice.createdAt,
      );

      // Update in Firestore
      await _invoiceService.updateInvoice(updatedInvoice);

      // Update in local list
      final index = _invoices.indexWhere((inv) => inv.id == updatedInvoice.id);
      if (index != -1) {
        _invoices[index] = updatedInvoice;
      }

      // Clear current invoice
      clearCurrentInvoice();

      _isLoading = false;
      notifyListeners();

      return updatedInvoice;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
