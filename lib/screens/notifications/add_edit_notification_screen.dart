import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/notification_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/notification_provider.dart';
import 'package:uuid/uuid.dart';

class AddEditNotificationScreen extends StatefulWidget {
  final NotificationModel? notification;

  const AddEditNotificationScreen({super.key, this.notification});

  @override
  State<AddEditNotificationScreen> createState() =>
      _AddEditNotificationScreenState();
}

class _AddEditNotificationScreenState extends State<AddEditNotificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _headingController = TextEditingController();
  final _messageController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.notification != null) {
      _headingController.text = widget.notification!.heading;
      _messageController.text = widget.notification!.message;
    }
  }

  @override
  void dispose() {
    _headingController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _saveNotification() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final notificationProvider = Provider.of<NotificationProvider>(
        context,
        listen: false,
      );

      final notification = NotificationModel(
        id: widget.notification?.id ?? const Uuid().v4(),
        heading: _headingController.text.trim(),
        message: _messageController.text.trim(),
        createdAt: widget.notification?.createdAt ?? DateTime.now(),
        userId: authProvider.userId!,
      );

      if (widget.notification == null) {
        await notificationProvider.addNotification(notification);
      } else {
        await notificationProvider.updateNotification(notification);
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.notification == null
                  ? 'Notification added'
                  : 'Notification updated',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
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
        title: Text(
          widget.notification == null
              ? 'Add Notification'
              : 'Edit Notification',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _headingController,
                    decoration: const InputDecoration(
                      labelText: 'Heading',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        value!.isEmpty ? 'Please enter a heading' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      labelText: 'Message',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 5,
                    validator: (value) =>
                        value!.isEmpty ? 'Please enter a message' : null,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _saveNotification,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator()
                          : Text(
                              widget.notification == null ? 'Save' : 'Update',
                            ),
                    ),
                  ),
                  const SizedBox(
                    height: 50,
                  ), // Added spacing for navigation bar
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
