import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/customer_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/customer_provider.dart';
import 'package:taxiapp/utils/validators.dart';

/// Screen for adding or editing a customer
class AddEditCustomerScreen extends StatefulWidget {
  final Customer? customer; // null for add, populated for edit

  const AddEditCustomerScreen({super.key, this.customer});

  @override
  State<AddEditCustomerScreen> createState() => _AddEditCustomerScreenState();
}

class _AddEditCustomerScreenState extends State<AddEditCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _contactController = TextEditingController();

  bool get isEditing => widget.customer != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      _nameController.text = widget.customer!.name;
      _emailController.text = widget.customer!.email;
      _contactController.text = widget.customer!.contactNumber;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final customerProvider = Provider.of<CustomerProvider>(
      context,
      listen: false,
    );

    if (authProvider.userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User not authenticated'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String contactNumber = _contactController.text.trim();
    // Start with + if not present, as requested for country codes -- REMOVED as per user request
    // if (contactNumber.isNotEmpty && !contactNumber.startsWith('+')) {
    //   contactNumber = '+$contactNumber';
    // }

    final customer = isEditing
        ? widget.customer!.copyWith(
            name: _nameController.text.trim(),
            email: _emailController.text.trim(),
            contactNumber: contactNumber,
            updatedAt: DateTime.now(),
          )
        : Customer(
            id: '', // Will be set by Firestore
            name: _nameController.text.trim(),
            email: _emailController.text.trim(),
            contactNumber: contactNumber,
            createdAt: DateTime.now(),
            userId: authProvider.userId!,
          );

    final success = isEditing
        ? await customerProvider.updateCustomer(customer)
        : await customerProvider.addCustomer(customer);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing
                ? 'Customer updated successfully'
                : 'Customer added successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            customerProvider.errorMessage?.replaceAll('Exception: ', '') ??
                'Failed to save customer',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Customer' : 'Add Customer')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Name Field
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Customer Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      Validators.validateName(value, 'Customer Name'),
                ),
                const SizedBox(height: 16),

                // Email Field
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: Validators.validateEmail,
                ),
                const SizedBox(height: 16),

                // Contact Number Field
                TextFormField(
                  controller: _contactController,
                  decoration: const InputDecoration(
                    labelText: 'Contact Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                    hintText: '+94771234567',
                  ),
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  validator: Validators.validatePhoneNumber,
                  onFieldSubmitted: (_) => _handleSubmit(),
                ),
                const SizedBox(height: 32),

                // Submit Button
                Consumer<CustomerProvider>(
                  builder: (context, customerProvider, child) {
                    return ElevatedButton(
                      onPressed: customerProvider.isLoading
                          ? null
                          : _handleSubmit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: customerProvider.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                isEditing ? 'Update Customer' : 'Add Customer',
                              ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
