import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/customer_model.dart';
import 'package:taxiapp/services/customer_service.dart';
import 'package:taxiapp/services/invoice_service.dart';

/// Provider for managing customer state
class CustomerProvider with ChangeNotifier {
  final CustomerService _customerService = CustomerService();
  final InvoiceService _invoiceService = InvoiceService();

  List<Customer> _customers = [];
  List<Customer> _filteredCustomers = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _searchQuery = '';

  // Getters
  List<Customer> get customers =>
      _filteredCustomers.isNotEmpty || _searchQuery.isNotEmpty
      ? _filteredCustomers
      : _customers;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  int get customerCount => _customers.length;

  /// Load customers for a user
  /// Load customers for a user
  Future<void> loadCustomers(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _customers = await _customerService.getCustomers(userId);
      _filteredCustomers = _customers;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Search customers
  void searchCustomers(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredCustomers = _customers;
    } else {
      final lowerQuery = query.toLowerCase();
      _filteredCustomers = _customers.where((customer) {
        return customer.name.toLowerCase().contains(lowerQuery) ||
            customer.email.toLowerCase().contains(lowerQuery) ||
            customer.contactNumber.contains(query);
      }).toList();
    }

    notifyListeners();
  }

  /// Add a new customer
  Future<bool> addCustomer(Customer customer) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final customerId = await _customerService.addCustomer(customer);
      final newCustomer = customer.copyWith(id: customerId);
      _customers.insert(0, newCustomer);
      searchCustomers(_searchQuery); // Refresh filtered list
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Update a customer
  Future<bool> updateCustomer(Customer customer) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _customerService.updateCustomer(customer);

      // Cascade update to all invoices for this customer
      await _invoiceService.updateCustomerInInvoices(
        customer.id,
        customer.name,
        customer.email,
        customer.contactNumber,
      );

      final index = _customers.indexWhere((c) => c.id == customer.id);
      if (index != -1) {
        _customers[index] = customer;
      }
      searchCustomers(_searchQuery); // Refresh filtered list
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Delete a customer
  Future<bool> deleteCustomer(String customerId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // First, delete all invoices for this customer (cascade delete)
      await _invoiceService.deleteCustomerInvoices(customerId);

      // Then delete the customer
      await _customerService.deleteCustomer(customerId);
      _customers.removeWhere((c) => c.id == customerId);
      searchCustomers(_searchQuery); // Refresh filtered list
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Get a single customer by ID
  Customer? getCustomerById(String customerId) {
    try {
      return _customers.firstWhere((c) => c.id == customerId);
    } catch (e) {
      return null;
    }
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Clear search
  void clearSearch() {
    _searchQuery = '';
    _filteredCustomers = _customers;
    notifyListeners();
  }
}
