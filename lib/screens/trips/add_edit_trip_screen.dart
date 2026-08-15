import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/driver_model.dart';
import 'package:taxiapp/models/trip_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/trip_provider.dart';
import 'package:taxiapp/services/sms_service.dart';
import 'package:taxiapp/utils/theme.dart';

/// Screen for adding or editing a trip
class AddEditTripScreen extends StatefulWidget {
  final Driver driver;
  final Trip? trip; // Null if adding new trip

  const AddEditTripScreen({super.key, required this.driver, this.trip});

  @override
  State<AddEditTripScreen> createState() => _AddEditTripScreenState();
}

class _AddEditTripScreenState extends State<AddEditTripScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullPriceController = TextEditingController();
  final _commissionController = TextEditingController();
  final _tripMessageController = TextEditingController();

  // New Controllers
  final _pickupLocationController = TextEditingController();
  final _dropLocationController = TextEditingController();
  final _paxCountController = TextEditingController();
  final _bagCountController = TextEditingController();
  final _customNoteController = TextEditingController();
  final _passengerNameController = TextEditingController();
  final _passengerContactController = TextEditingController();

  // Pax Management
  String _selectedPaxType = 'Adult';
  List<Map<String, dynamic>> _paxGroups = []; // [{type: 'Adult', count: 1}]

  DateTime? _pickupDate;
  TimeOfDay? _pickupTime;
  bool _surfBoardAvailable = false;

  String _paymentType = 'cash';
  bool _isLoading = false;
  final _smsService = SmsService();

  double get _driverPrice {
    final fullPrice = double.tryParse(_fullPriceController.text) ?? 0;
    final commission = double.tryParse(_commissionController.text) ?? 0;
    return fullPrice - commission;
  }

  double get _appOwnerPrice {
    return double.tryParse(_commissionController.text) ?? 0;
  }

  @override
  void initState() {
    super.initState();
    if (widget.trip != null) {
      _fullPriceController.text = widget.trip!.fullPrice.toString();
      _commissionController.text = widget.trip!.commission.toString();
      _paymentType = widget.trip!.paymentType;
      _tripMessageController.text = widget.trip!.smsMessage;

      // Load new fields
      _pickupLocationController.text = widget.trip!.pickupLocation ?? '';
      _dropLocationController.text = widget.trip!.dropLocation ?? '';
      _pickupDate = widget.trip!.pickupDate;
      _paxCountController.text = widget.trip!.paxCount?.toString() ?? '';
      _bagCountController.text = widget.trip!.bagCount?.toString() ?? '';
      _passengerNameController.text = widget.trip!.passengerName ?? '';
      _passengerContactController.text = widget.trip!.passengerContact ?? '';
      _pickupTime = TimeOfDay.fromDateTime(_pickupDate ?? DateTime.now());

      // Parse pax details if available, otherwise default to total count if > 0
      if (widget.trip!.paxDetails != null &&
          widget.trip!.paxDetails!.isNotEmpty) {
        // Simple parsing logic or just leave empty if complex?
        // For now, let's just parse manual string if it matches formatting
        // "2 Adults, 1 Kids" -> split by comma
        try {
          final parts = widget.trip!.paxDetails!.split(', ');
          for (var part in parts) {
            final subParts = part.trim().split(' ');
            if (subParts.length >= 2) {
              int count = int.tryParse(subParts[0]) ?? 1;
              String type = subParts
                  .sublist(1)
                  .join(' ')
                  .replaceAll('s', ''); // Remove 's' roughly
              // Normalize type
              if (type.toLowerCase() == 'kid' || type.toLowerCase() == 'child')
                type = 'Child';
              else
                type = 'Adult';

              _paxGroups.add({'type': type, 'count': count});
            }
          }
        } catch (e) {
          debugPrint('Error parsing pax details: $e');
        }
      } else if ((widget.trip!.paxCount ?? 0) > 0) {
        // Legacy: Assume Adults if no details
        _paxGroups.add({'type': 'Adult', 'count': widget.trip!.paxCount!});
      }
      _customNoteController.text = widget.trip!.customNote ?? '';
      _surfBoardAvailable = widget.trip!.surfBoardAvailable;
    } else {
      // Default date to now for new trips
      _pickupDate = DateTime.now();
      _pickupTime = TimeOfDay.now();
    }

    // Listen to price changes to update messages
    _fullPriceController.addListener(_updateMessages);
    _commissionController.addListener(_updateMessages);

    // Listen to other fields to update message
    _pickupLocationController.addListener(_updateMessages);
    _dropLocationController.addListener(_updateMessages);
    _dropLocationController.addListener(_updateMessages);
    _paxCountController.addListener(_updateMessages);
    _bagCountController.addListener(_updateMessages);
    _customNoteController.addListener(_updateMessages);
    _passengerNameController.addListener(_updateMessages);
  }

  @override
  void dispose() {
    _fullPriceController.dispose();
    _commissionController.dispose();
    _tripMessageController.dispose();
    _pickupLocationController.dispose();
    _dropLocationController.dispose();
    _paxCountController.dispose();
    _bagCountController.dispose();
    _customNoteController.dispose();
    _passengerNameController.dispose();
    _passengerContactController.dispose();
    super.dispose();
  }

  void _updateMessages() {
    final fullPrice = double.tryParse(_fullPriceController.text) ?? 0;
    final commission = double.tryParse(_commissionController.text) ?? 0;
    final driverPrice = fullPrice - commission;

    _tripMessageController.text = Trip.generateTripDetailsMessage(
      fullPrice: fullPrice,
      commission: commission,
      driverPrice: driverPrice,
      paymentType: _paymentType,
      pickupLocation: _pickupLocationController.text,
      dropLocation: _dropLocationController.text,
      pickupDate: _pickupDate,
      paxCount: int.tryParse(_paxCountController.text),
      paxDetails: _generatePaxDetailsString(),
      bagCount: int.tryParse(_bagCountController.text),
      passengerName: _passengerNameController.text,
      pickupTime: _pickupTime?.format(context),
      surfBoardAvailable: _surfBoardAvailable,
      customNote: _customNoteController.text,
    );
  }

  Future<void> _saveTrip() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.userId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      DateTime? finalCombine;
      if (_pickupDate != null && _pickupTime != null) {
        finalCombine = DateTime(
          _pickupDate!.year,
          _pickupDate!.month,
          _pickupDate!.day,
          _pickupTime!.hour,
          _pickupTime!.minute,
        );
      }

      final newTrip = Trip(
        id: widget.trip?.id ?? '',
        driverId: widget.driver.id,
        driverName: widget.driver.name,
        tripDetails: _customNoteController.text.trim(),
        fullPrice: double.parse(_fullPriceController.text),
        commission: double.parse(_commissionController.text),
        paymentType: _paymentType,
        status: widget.trip?.status ?? 'pending',
        smsMessage: _tripMessageController.text,
        paymentMessage: '',
        createdAt: widget.trip?.createdAt ?? DateTime.now(),
        userId: authProvider.userId!,
        pickupLocation: _pickupLocationController.text.trim(),
        dropLocation: _dropLocationController.text.trim(),
        pickupDate: finalCombine ?? _pickupDate,
        paxCount: int.tryParse(_paxCountController.text),
        bagCount: int.tryParse(_bagCountController.text),
        customNote: _customNoteController.text.trim(),
        passengerName: _passengerNameController.text.trim(),
        passengerContact: _passengerContactController.text.trim(),
        paxDetails: _generatePaxDetailsString(),
        surfBoardAvailable: _surfBoardAvailable,
        driverPhone: widget.driver.contact,
      );

      final tripProvider = Provider.of<TripProvider>(context, listen: false);

      if (widget.trip == null) {
        await tripProvider.addTrip(newTrip);
      } else {
        await tripProvider.updateTrip(newTrip);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.trip == null
                ? 'Trip added successfully'
                : 'Trip updated successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteTrip() async {
    if (widget.trip == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Trip'),
        content: const Text('Are you sure you want to delete this trip?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final tripProvider = Provider.of<TripProvider>(context, listen: false);

      if (authProvider.userId != null) {
        await tripProvider.deleteTrip(
          widget.trip!.id,
          widget.driver.id,
          authProvider.userId!,
        );

        if (!mounted) return;
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trip deleted'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _sendSMS(String message) async {
    try {
      await _smsService.sendRichmoSms(
        phoneNumber: widget.driver.contact,
        message: message,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SMS Sent via Richmo'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error sending SMS: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _shareWhatsApp(String message) async {
    try {
      await _smsService.shareViaWhatsApp(
        phoneNumber: widget.driver.contact,
        message: message,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening WhatsApp: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    if (widget.trip == null) return;

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final tripProvider = Provider.of<TripProvider>(context, listen: false);

      if (authProvider.userId != null) {
        await tripProvider.updateTripStatus(
          widget.trip!.id,
          newStatus,
          widget.driver.id,
          authProvider.userId!,
          driverPhone: widget.driver.contact,
        );

        if (!mounted) return;
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Trip marked as ${newStatus.split('_').map((str) => str[0].toUpperCase() + str.substring(1)).join(' ')}',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _addPaxGroup() {
    setState(() {
      // Check if type already exists
      final existingIndex = _paxGroups.indexWhere(
        (g) => g['type'] == _selectedPaxType,
      );
      if (existingIndex == -1) {
        _paxGroups.add({'type': _selectedPaxType, 'count': 1});
      }
      _updatePaxCalculations();
    });
  }

  void _removePaxGroup(int index) {
    setState(() {
      _paxGroups.removeAt(index);
      _updatePaxCalculations();
    });
  }

  void _updatePaxCount(int index, String value) {
    final count = int.tryParse(value) ?? 0;
    setState(() {
      _paxGroups[index]['count'] = count;
      _updatePaxCalculations();
    });
  }

  void _updatePaxCalculations() {
    int total = 0;
    for (var group in _paxGroups) {
      total += (group['count'] as int);
    }
    _paxCountController.text = total.toString();
    _updateMessages(); // Update message with new details
  }

  String _generatePaxDetailsString() {
    if (_paxGroups.isEmpty) return '';
    return _paxGroups
        .map((g) => '${g['count']} ${g['type']}${g['count'] > 1 ? 's' : ''}')
        .join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trip == null ? 'Add Trip' : 'Edit Trip'),
        actions: widget.trip != null
            ? [
                if (widget.trip!.status == 'pending')
                  IconButton(
                    icon: const Icon(Icons.check_circle_outline),
                    onPressed: () => _updateStatus('done'),
                    tooltip: 'Mark as Complete',
                  ),
                if (widget.trip!.status == 'done')
                  IconButton(
                    icon: const Icon(Icons.price_check),
                    onPressed: () => _updateStatus('payment_received'),
                    tooltip: 'Mark Payment Received',
                  ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: _deleteTrip,
                ),
              ]
            : null,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: 60,
          ),
          children: [
            // Status Indicator
            if (widget.trip != null)
              Container(
                padding: const EdgeInsets.all(8),
                color: widget.trip!.status == 'done'
                    ? Colors.green[100]
                    : (widget.trip!.status == 'payment_received'
                          ? Colors.blue[100]
                          : Colors.amber[100]),
                child: Text(
                  'Status: ${widget.trip!.status.toUpperCase().replaceAll('_', ' ')}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 16),

            // DATE PICKER
            GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _pickupDate ?? DateTime.now(),
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2030),
                );
                if (picked != null) {
                  setState(() {
                    _pickupDate = picked;
                    _updateMessages();
                  });
                }
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date (Current/Pickup) *',
                  prefixIcon: Icon(Icons.calendar_today),
                  border: OutlineInputBorder(),
                ),
                child: Text(
                  _pickupDate != null
                      ? _pickupDate.toString().split(' ')[0]
                      : 'Select Date',
                ),
              ),
            ),
            const SizedBox(height: 16),

            // TIME PICKER
            GestureDetector(
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: _pickupTime ?? TimeOfDay.now(),
                );
                if (picked != null) {
                  setState(() {
                    _pickupTime = picked;
                    _updateMessages();
                  });
                }
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Time (Pickup) *',
                  prefixIcon: Icon(Icons.access_time),
                  border: OutlineInputBorder(),
                ),
                child: Text(
                  _pickupTime != null
                      ? _pickupTime!.format(context)
                      : 'Select Time',
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Passenger Info
            const Text(
              'Passenger Info',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _passengerNameController,
                    decoration: const InputDecoration(
                      labelText: 'Passenger Name',
                      prefixIcon: Icon(Icons.person),
                    ),
                    onChanged: (_) => _updateMessages(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _passengerContactController,
                    decoration: const InputDecoration(
                      labelText: 'Contact Number',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.text,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Locations
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _pickupLocationController,
                    decoration: const InputDecoration(
                      labelText: 'Pickup Location',
                      prefixIcon: Icon(Icons.location_on),
                    ),
                    onChanged: (_) => _updateMessages(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _dropLocationController,
                    decoration: const InputDecoration(
                      labelText: 'Drop Location',
                      prefixIcon: Icon(Icons.location_off),
                    ),
                    onChanged: (_) => _updateMessages(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Pax Management Table
            const Text(
              'Passenger Count',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  // Add Row
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedPaxType,
                          decoration: const InputDecoration(
                            labelText: 'Type',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 0,
                            ),
                            border: OutlineInputBorder(),
                          ),
                          items: ['Adult', 'Child']
                              .map(
                                (t) =>
                                    DropdownMenuItem(value: t, child: Text(t)),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null)
                              setState(() => _selectedPaxType = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _addPaxGroup,
                        icon: const Icon(Icons.add),
                        label: const Text('Add'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // List Rows
                  if (_paxGroups.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text(
                        'No passengers added',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ..._paxGroups.asMap().entries.map((entry) {
                      final index = entry.key;
                      final group = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                group['type'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: DropdownButtonFormField<int>(
                                value: group['count'],
                                decoration: const InputDecoration(
                                  labelText: 'Count',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: List.generate(
                                  10,
                                  (i) => DropdownMenuItem(
                                    value: i + 1,
                                    child: Text('${i + 1}'),
                                  ),
                                ),
                                onChanged: (val) {
                                  if (val != null) {
                                    _updatePaxCount(index, val.toString());
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _removePaxGroup(index),
                            ),
                          ],
                        ),
                      );
                    }).toList(),

                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Pax:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        _paxCountController.text.isEmpty
                            ? '0'
                            : _paxCountController.text,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _bagCountController,
                    decoration: const InputDecoration(
                      labelText: 'Bag Count',
                      prefixIcon: Icon(Icons.luggage),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _updateMessages(),
                  ),
                ),
              ],
            ),
            CheckboxListTile(
              title: const Text('Surf Board Available'),
              value: _surfBoardAvailable,
              onChanged: (val) {
                setState(() {
                  _surfBoardAvailable = val ?? false;
                  _updateMessages();
                });
              },
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),

            TextFormField(
              controller: _customNoteController,
              decoration: const InputDecoration(
                labelText: 'Custom Note',
                prefixIcon: Icon(Icons.note),
              ),
              maxLines: 2,
              onChanged: (_) => _updateMessages(),
            ),
            const SizedBox(height: 16),

            const SizedBox(height: 16),

            // Full Price
            TextFormField(
              controller: _fullPriceController,
              decoration: const InputDecoration(
                labelText: 'Full Amount (Rs.) *',
                prefixIcon: Icon(Icons.attach_money),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter full price';
                }
                if (double.tryParse(value) == null) {
                  return 'Please enter a valid number';
                }
                return null;
              },
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),

            // Commission
            TextFormField(
              controller: _commissionController,
              decoration: const InputDecoration(
                labelText: 'Service Fee (Rs.) *',
                prefixIcon: Icon(Icons.money_off),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter commission';
                }
                if (double.tryParse(value) == null) {
                  return 'Please enter a valid number';
                }
                final fullPrice =
                    double.tryParse(_fullPriceController.text) ?? 0;
                final commission = double.parse(value);
                if (commission > fullPrice) {
                  return 'Commission cannot exceed full price';
                }
                return null;
              },
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),

            // Calculated Prices
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Driver Amount:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Rs. ${_driverPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Service fee:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Rs. ${_appOwnerPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Payment Type
            const Text(
              'Payment Type *',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text('Online'),
                    value: 'online',
                    groupValue: _paymentType,
                    onChanged: (value) {
                      setState(() {
                        _paymentType = value!;
                        _updateMessages();
                      });
                    },
                  ),
                ),
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text('Cash to Driver'),
                    value: 'cash',
                    groupValue: _paymentType,
                    onChanged: (value) {
                      setState(() {
                        _paymentType = value!;
                        _updateMessages();
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Trip Details Message
            const Text(
              'Trip Details Message',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _tripMessageController,
              decoration: const InputDecoration(
                hintText: 'Edit message...',
                border: OutlineInputBorder(),
              ),
              maxLines: 6,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        _shareWhatsApp(_tripMessageController.text),
                    icon: const Icon(Icons.chat),
                    label: const Text('WhatsApp'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _sendSMS(_tripMessageController.text),
                    icon: const Icon(Icons.sms),
                    label: const Text('Send SMS'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Save Button
            ElevatedButton(
              onPressed: _isLoading ? null : _saveTrip,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(widget.trip == null ? 'Create Trip' : 'Update Trip'),
            ),
          ],
        ),
      ),
    );
  }
}
