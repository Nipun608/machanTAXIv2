import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/driver_model.dart';
import 'package:taxiapp/models/trip_model.dart';
import 'package:taxiapp/services/driver_service.dart';

/// Provider for managing driver state
class DriverProvider with ChangeNotifier {
  final DriverService _driverService = DriverService();

  List<Driver> _allDrivers = [];
  List<Driver> _filteredDrivers = [];
  bool _isLoading = false;
  String _searchQuery = '';

  List<Driver> get drivers => _filteredDrivers;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;

  /// Load all drivers for the current user
  Future<void> loadDrivers(String userId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _allDrivers = await _driverService.getDrivers(userId);
      _filteredDrivers = _allDrivers;
    } catch (e) {
      debugPrint('Error loading drivers: $e');
      _allDrivers = [];
      _filteredDrivers = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Search drivers by name, contact, or passenger contact
  void searchDrivers(String query, {List<Trip>? allTrips}) {
    _searchQuery = query.toLowerCase();

    if (_searchQuery.isEmpty) {
      _filteredDrivers = _allDrivers;
    } else {
      _filteredDrivers = _allDrivers.where((driver) {
        // 1. Search by driver name or contact
        final matchesDriver =
            driver.name.toLowerCase().contains(_searchQuery) ||
            driver.contact.toLowerCase().contains(_searchQuery);

        if (matchesDriver) return true;

        // 2. Search by passenger contact in their trips
        if (allTrips != null) {
          final driverTrips = allTrips.where((t) => t.driverId == driver.id);
          final matchesPassenger = driverTrips.any((t) {
            final contact = t.passengerContact?.toLowerCase() ?? '';
            return contact.contains(_searchQuery);
          });
          if (matchesPassenger) return true;
        }

        return false;
      }).toList();
    }

    notifyListeners();
  }

  /// Clear search and show all drivers
  void clearSearch() {
    _searchQuery = '';
    _filteredDrivers = _allDrivers;
    notifyListeners();
  }

  /// Add a new driver
  Future<void> addDriver(Driver driver) async {
    await _driverService.createDriver(driver);
    await loadDrivers(driver.userId);
  }

  /// Update an existing driver
  Future<void> updateDriver(Driver driver) async {
    await _driverService.updateDriver(driver);
    await loadDrivers(driver.userId);
  }

  /// Delete a driver
  Future<void> deleteDriver(String driverId, String userId) async {
    await _driverService.deleteDriver(driverId, userId);
    await loadDrivers(userId);
  }
}
