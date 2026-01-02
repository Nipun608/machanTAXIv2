import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/driver_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/driver_provider.dart';
import 'package:taxiapp/services/cloudinary_service.dart'; // Changed from driver_service
import 'package:taxiapp/services/sms_service.dart';

class AddEditDriverScreen extends StatefulWidget {
  final Driver? driver;

  const AddEditDriverScreen({super.key, this.driver});

  @override
  State<AddEditDriverScreen> createState() => _AddEditDriverScreenState();
}

class _AddEditDriverScreenState extends State<AddEditDriverScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _contactController = TextEditingController();
  final _idNumberController = TextEditingController();

  // New Photo Files
  File? _driverSelfie;
  File? _licenseFront;
  File? _licenseBack;
  File? _vehicleFront;
  File? _vehicleBack;
  File? _vehicleSide;

  // Existing Photo URLs (for edit mode)
  String? _existingSelfieUrl;
  String? _existingLicenseFrontUrl;
  String? _existingLicenseBackUrl;
  String? _existingVehicleFrontUrl;
  String? _existingVehicleBackUrl;
  String? _existingVehicleSideUrl;

  bool _isLoading = false;
  final _imagePicker = ImagePicker();
  final _smsService = SmsService();

  @override
  void initState() {
    super.initState();
    if (widget.driver != null) {
      _nameController.text = widget.driver!.name;
      _addressController.text = widget.driver!.address;
      _contactController.text = widget.driver!.contact;
      _idNumberController.text = widget.driver!.idNumber;

      _existingSelfieUrl = widget.driver!.driverSelfieUrl;
      _existingLicenseFrontUrl = widget.driver!.licenseFrontUrl;
      _existingLicenseBackUrl = widget.driver!.licenseBackUrl;
      _existingVehicleFrontUrl = widget.driver!.vehicleFrontUrl;
      _existingVehicleBackUrl = widget.driver!.vehicleBackUrl;
      _existingVehicleSideUrl = widget.driver!.vehicleSideUrl;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _contactController.dispose();
    _idNumberController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(String photoType) async {
    final pickedFile = await _imagePicker.pickImage(
      source: ImageSource.gallery, // Or ImageSource.camera
      imageQuality: 70, // Built-in simple compression
    );

    if (pickedFile != null) {
      setState(() {
        switch (photoType) {
          case 'selfie':
            _driverSelfie = File(pickedFile.path);
            break;
          case 'licenseFront':
            _licenseFront = File(pickedFile.path);
            break;
          case 'licenseBack':
            _licenseBack = File(pickedFile.path);
            break;
          case 'vehicleFront':
            _vehicleFront = File(pickedFile.path);
            break;
          case 'vehicleBack':
            _vehicleBack = File(pickedFile.path);
            break;
          case 'vehicleSide':
            _vehicleSide = File(pickedFile.path);
            break;
        }
      });
    }
  }

  Future<void> _saveDriver() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Require selfie for new drivers
    if (widget.driver == null && _driverSelfie == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload a driver selfie')),
      );
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.userId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final driverProvider = Provider.of<DriverProvider>(
        context,
        listen: false,
      );
      final cloudinaryService = CloudinaryService();

      // If updating, perform update logic (omitted for brevity, assume new/update flow handled by provider)
      // But here we handle photos manually usually via service.
      // Wait! The DriverProvider usually handles basic data, but for photos we might need to handle upload here
      // OR pass files to provider. Let's look at how provider is implemented.
      // Provider likely calls DriverService.createDriver/updateDriver with a Driver object.
      // So we need to upload photos FIRST, get URLs, then create Driver object.

      // Upload Photos
      // We need a driver ID to upload photos to correct folder.
      // For new driver, generate ID or let upload handle it?
      // CloudinaryService.uploadDriverPhotos requires driverId.
      // If new, we can generate a temp one or use timestamp, OR create driver first then upload?
      // Better: Create driver object with temp ID/urls, upload, then update?
      // Let's generate a new ID if creating.

      final String driverId =
          widget.driver?.id ?? DateTime.now().millisecondsSinceEpoch.toString();

      final photoUrls = await cloudinaryService.uploadDriverPhotos(
        userId: authProvider.userId!,
        driverId: driverId,
        driverSelfie: _driverSelfie,
        licenseFront: _licenseFront,
        licenseBack: _licenseBack,
        vehicleFront: _vehicleFront,
        vehicleBack: _vehicleBack,
        vehicleSide: _vehicleSide,
      );

      final newDriver = Driver(
        id:
            widget.driver?.id ??
            '', // Provider/Service might ignore this for create
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
        contact: _contactController.text.trim(),
        idNumber: _idNumberController.text.trim(),

        // Use new URL if uploaded, else keep existing
        driverSelfieUrl: photoUrls['driverSelfieUrl'] ?? _existingSelfieUrl,
        licenseFrontUrl:
            photoUrls['licenseFrontUrl'] ?? _existingLicenseFrontUrl,
        licenseBackUrl: photoUrls['licenseBackUrl'] ?? _existingLicenseBackUrl,
        vehicleFrontUrl:
            photoUrls['vehicleFrontUrl'] ?? _existingVehicleFrontUrl,
        vehicleBackUrl: photoUrls['vehicleBackUrl'] ?? _existingVehicleBackUrl,
        vehicleSideUrl: photoUrls['vehicleSideUrl'] ?? _existingVehicleSideUrl,

        createdAt: widget.driver?.createdAt ?? DateTime.now(),
        userId: authProvider.userId!,
      );

      if (widget.driver == null) {
        await driverProvider.addDriver(newDriver);
      } else {
        await driverProvider.updateDriver(newDriver);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.driver == null
                ? 'Driver added successfully'
                : 'Driver updated successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );

      // Send registration SMS for NEW drivers
      if (widget.driver == null) {
        try {
          await _smsService.sendRichmoSms(
            phoneNumber: newDriver.contact,
            message: """Welcome to machanTAXI Service! 
You are successfully registered. 
Terms and Conditions 
https://machantaxi.com/tos.html .""",
          );
        } catch (smsError) {
          debugPrint('Failed to send registration SMS: $smsError');
          // Don't show error to user as driver is already created
        }
      }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.driver == null ? 'Add Driver' : 'Edit Driver'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Personal Information Section
                  const Text(
                    'Personal Information',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  Center(
                    child: GestureDetector(
                      onTap: () => _pickImage('selfie'),
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.grey[200],
                        backgroundImage: _driverSelfie != null
                            ? FileImage(_driverSelfie!)
                            : (_existingSelfieUrl != null
                                  ? NetworkImage(_existingSelfieUrl!)
                                        as ImageProvider
                                  : null),
                        child:
                            _driverSelfie == null && _existingSelfieUrl == null
                            ? const Icon(Icons.camera_alt, size: 40)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Center(child: Text('Driver Selfie *')),
                  const SizedBox(height: 24),

                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) => v!.isEmpty ? 'Enter name' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _idNumberController,
                    decoration: const InputDecoration(
                      labelText: 'ID Number *',
                      prefixIcon: Icon(Icons.badge),
                    ),
                    validator: (v) => v!.isEmpty ? 'Enter ID number' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _contactController,
                    decoration: const InputDecoration(
                      labelText: 'Contact Number *',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        v!.isEmpty ? 'Enter contact number' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: 'Address *',
                      prefixIcon: Icon(Icons.location_on),
                    ),
                    validator: (v) => v!.isEmpty ? 'Enter address' : null,
                  ),
                  const SizedBox(height: 32),

                  // License Photos Section
                  const Text(
                    'License Photos',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildPhotoUpload(
                          'License Front',
                          'licenseFront',
                          _licenseFront,
                          _existingLicenseFrontUrl,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildPhotoUpload(
                          'License Back',
                          'licenseBack',
                          _licenseBack,
                          _existingLicenseBackUrl,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Vehicle Photos Section
                  const Text(
                    'Vehicle Photos',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildPhotoUpload(
                          'Front',
                          'vehicleFront',
                          _vehicleFront,
                          _existingVehicleFrontUrl,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildPhotoUpload(
                          'Back',
                          'vehicleBack',
                          _vehicleBack,
                          _existingVehicleBackUrl,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildPhotoUpload(
                          'Side',
                          'vehicleSide',
                          _vehicleSide,
                          _existingVehicleSideUrl,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),

                  ElevatedButton(
                    onPressed: _saveDriver,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.blue[800],
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      widget.driver == null ? 'Add Driver' : 'Update Driver',
                    ),
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _buildPhotoUpload(
    String label,
    String type,
    File? file,
    String? mUrl,
  ) {
    return Column(
      children: [
        GestureDetector(
          onTap: () => _pickImage(type),
          child: Container(
            height: 100,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey[200],
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(8),
            ),
            child: file != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(file, fit: BoxFit.cover),
                  )
                : (mUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(mUrl, fit: BoxFit.cover),
                        )
                      : const Icon(Icons.add_a_photo, color: Colors.grey)),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
