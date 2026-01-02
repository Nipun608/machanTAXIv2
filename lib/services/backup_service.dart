import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:mailer/mailer.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taxiapp/utils/constants.dart';

import 'package:taxiapp/services/email_service.dart';

class BackupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _lastBackupKey = 'last_backup_timestamp';

  /// Check if backup is needed (every 7 days) and perform it
  Future<void> checkAndPerformAutoBackup(String userId) async {
    try {
      // Fetch last backup timestamp from Firestore (Cloud settings)
      final backupDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('backup_info')
          .get();

      DateTime lastBackup = DateTime.fromMillisecondsSinceEpoch(0);

      if (backupDoc.exists &&
          backupDoc.data() != null &&
          backupDoc.data()!.containsKey(_lastBackupKey)) {
        final timestamp = backupDoc.data()![_lastBackupKey];
        if (timestamp is Timestamp) {
          lastBackup = timestamp.toDate();
        } else if (timestamp is int) {
          lastBackup = DateTime.fromMillisecondsSinceEpoch(timestamp);
        }
      }

      // Check if 7 days have passed
      if (DateTime.now().difference(lastBackup).inDays >= 7) {
        debugPrint('Backup required. Last backup: $lastBackup');
        await _performBackup(userId);
      } else {
        debugPrint(
          'Backup not required. Next backup in: ${7 - DateTime.now().difference(lastBackup).inDays} days',
        );
      }
    } catch (e) {
      debugPrint('Failed to check backup status: $e');
    }
  }

  /// Perform the full backup process (Both Invoice and Driver files)
  Future<void> _performBackup(String userId) async {
    try {
      // 1. Generate Data
      final invoiceData = await _generateBackupData(userId, 'invoice');
      final driverData = await _generateBackupData(userId, 'driver');

      // 2. Create JSON Files
      final invoiceFile = await _writeBackupToFile(invoiceData, 'invoice');
      final driverFile = await _writeBackupToFile(driverData, 'driver');

      // (Optional) Generate Notification Backup if needed.
      // Current requirement: "with same way like backup options", likely means auto-backup too.
      final notificationData = await _generateBackupData(
        userId,
        'notification',
      );
      final notificationFile = await _writeBackupToFile(
        notificationData,
        'notification',
      );

      // 3. Email Files
      await _emailBackup([invoiceFile, driverFile, notificationFile]);

      // 4. Update Timestamp in Firestore
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('backup_info')
          .set({
            _lastBackupKey: FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      debugPrint('Auto-backup completed successfully');

      // Cleanup temp files
      if (await invoiceFile.exists()) await invoiceFile.delete();
      if (await driverFile.exists()) await driverFile.delete();
      if (await notificationFile.exists()) await notificationFile.delete();
    } catch (e) {
      debugPrint('Auto-backup failed: $e');
    }
  }

  /// Fetch all relevant data from Firestore based on type
  Future<Map<String, dynamic>> _generateBackupData(
    String userId,
    String type,
  ) async {
    final data = <String, dynamic>{
      'timestamp': DateTime.now().toIso8601String(),
      'version': '1.2',
      'userId': userId,
      'type': type,
    };

    // Common Settings
    final settingsSnapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('settings')
        .get();

    final settings = <String, dynamic>{};
    for (var doc in settingsSnapshot.docs) {
      settings[doc.id] = doc.data();
    }
    data['settings'] = settings;

    if (type == 'invoice') {
      // Fetch Customers
      final customersSnapshot = await _firestore
          .collection(AppConstants.customersCollection)
          .where('userId', isEqualTo: userId)
          .get();
      data['customers'] = customersSnapshot.docs
          .map((doc) => doc.data())
          .toList();

      // Fetch Invoices
      final invoicesSnapshot = await _firestore
          .collection(AppConstants.invoicesCollection)
          .where('userId', isEqualTo: userId)
          .get();
      data['invoices'] = invoicesSnapshot.docs
          .map((doc) => doc.data())
          .toList();
    } else if (type == 'driver') {
      // Fetch Drivers
      final driversSnapshot = await _firestore
          .collection('drivers')
          .where('userId', isEqualTo: userId)
          .get();
      data['drivers'] = driversSnapshot.docs.map((doc) => doc.data()).toList();

      // Fetch Trips
      final tripsSnapshot = await _firestore
          .collection('trips')
          .where('userId', isEqualTo: userId)
          .get();
      data['trips'] = tripsSnapshot.docs.map((doc) => doc.data()).toList();
    } else if (type == 'notification') {
      final notificationSnapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .get();
      data['notifications'] = notificationSnapshot.docs
          .map((doc) => doc.data())
          .toList();
    }

    return data;
  }

  /// Write data to a temporary JSON file
  Future<File> _writeBackupToFile(
    Map<String, dynamic> data,
    String type,
  ) async {
    final dir = await getTemporaryDirectory();
    final dateStr = DateTime.now().toIso8601String().split('T')[0];
    final file = File('${dir.path}/machantaxi_${type}_backup_$dateStr.json');

    final jsonStr = jsonEncode(
      data,
      toEncodable: (dynamic item) {
        if (item is Timestamp) {
          return item.toDate().toIso8601String();
        }
        if (item is DateTime) {
          return item.toIso8601String();
        }
        return item;
      },
    );

    await file.writeAsString(jsonStr);
    return file;
  }

  /// Send the backup files via email
  Future<void> _emailBackup(List<File> files) async {
    // 1. Get SMTP Settings
    final prefs = await SharedPreferences.getInstance();
    final String host = prefs.getString('smtp_host') ?? 'smtp.mailersend.net';
    final int port = prefs.getInt('smtp_port') ?? 587;
    final String username =
        prefs.getString('smtp_username') ?? AppConstants.mailerSendUsername;
    final String password =
        prefs.getString('smtp_password') ?? AppConstants.mailerSendPassword;
    final String senderEmail =
        prefs.getString('smtp_sender_email') ?? AppConstants.emailSender;
    final String senderName =
        prefs.getString('smtp_sender_name') ?? AppConstants.companyName;

    final smtpServer = EmailService.createSmtpServer(
      host,
      port,
      username,
      password,
    );

    final message = Message()
      ..from = Address(senderEmail, senderName)
      ..recipients.add(senderEmail) // Send to self
      ..subject =
          'Data Backup: $senderName - ${DateTime.now().toString().split(' ')[0]}'
      ..text =
          'Attached are the weekly data backups for your records (Invoice & Driver data).\n\nKeep these files safe. To restore, download them strings and use the "Restore Data" feature in the respective section of the app.'
      ..attachments.addAll(files.map((f) => FileAttachment(f)));

    try {
      await send(message, smtpServer);
    } catch (e) {
      debugPrint('Failed to send backup email: $e');
      rethrow;
    }
  }

  /// Restore data from a user-selected JSON file
  /// [expectedType] can be 'invoice' or 'driver' to ensure correct file is used
  Future<bool> restoreData(String userId, {String? expectedType}) async {
    try {
      // 1. Pick File
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result == null || result.files.single.path == null) {
        return false; // User canceled
      }

      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      final data = jsonDecode(content) as Map<String, dynamic>;

      // 2. Validate Type
      if (expectedType != null) {
        if (data['type'] != expectedType) {
          // Fallback check if type is missing (legacy files)
          if (expectedType == 'invoice' &&
              (!data.containsKey('invoices') &&
                  !data.containsKey('customers'))) {
            throw Exception(
              'Invalid file type. Please upload an Invoice backup file.',
            );
          }

          if (expectedType == 'driver' &&
              (!data.containsKey('drivers') && !data.containsKey('trips'))) {
            throw Exception(
              'Invalid file type. Please upload a Driver backup file.',
            );
          }
          if (expectedType == 'notification' &&
              !data.containsKey('notifications')) {
            throw Exception(
              'Invalid file type. Please upload a Notification backup file.',
            );
          }
        }
      }

      // 2b. Validate Keys
      // if (!data.containsKey('customers') && !data.containsKey('drivers')) {
      //   throw Exception('Invalid backup file format');
      // }

      final batch = _firestore.batch();

      // 3. Restore Customers (Insert Only)
      if (data.containsKey('customers')) {
        final customers = (data['customers'] as List)
            .cast<Map<String, dynamic>>();
        for (var docData in customers) {
          // Verify ownership
          if (docData['userId'] != userId) continue;

          final docRef = _firestore
              .collection(AppConstants.customersCollection)
              .doc(docData['id']);

          if (!(await docRef.get()).exists) {
            batch.set(docRef, _convertDatesToTimestamps(docData));
          }
        }
      }

      // 4. Restore Invoices (Insert Only)
      if (data.containsKey('invoices')) {
        final invoices = (data['invoices'] as List)
            .cast<Map<String, dynamic>>();
        for (var docData in invoices) {
          if (docData['userId'] != userId) continue;

          final docRef = _firestore
              .collection(AppConstants.invoicesCollection)
              .doc(docData['id']);

          if (!(await docRef.get()).exists) {
            batch.set(docRef, _convertDatesToTimestamps(docData));
          }
        }
      }

      // Restore Drivers
      if (data.containsKey('drivers')) {
        final drivers = (data['drivers'] as List).cast<Map<String, dynamic>>();
        for (var docData in drivers) {
          if (docData['userId'] != userId) continue;
          final docRef = _firestore.collection('drivers').doc(docData['id']);
          if (!(await docRef.get()).exists) {
            batch.set(docRef, _convertDatesToTimestamps(docData));
          }
        }
      }

      // Restore Trips
      if (data.containsKey('trips')) {
        final trips = (data['trips'] as List).cast<Map<String, dynamic>>();
        for (var docData in trips) {
          if (docData['userId'] != userId) continue;
          final docRef = _firestore.collection('trips').doc(docData['id']);
          if (!(await docRef.get()).exists) {
            batch.set(docRef, _convertDatesToTimestamps(docData));
          }
        }
      }

      // Restore Notifications
      if (data.containsKey('notifications')) {
        final notifications = (data['notifications'] as List)
            .cast<Map<String, dynamic>>();

        for (var docData in notifications) {
          if (docData['userId'] != userId) continue;
          final docRef = _firestore
              .collection('notifications')
              .doc(docData['id']);

          if (!(await docRef.get()).exists) {
            batch.set(docRef, _convertDatesToTimestamps(docData));
          }
        }
      }

      // 5. Restore Settings (Insert Only)
      if (data.containsKey('settings')) {
        final settings = data['settings'] as Map<String, dynamic>;
        for (var entry in settings.entries) {
          final docId = entry.key;
          final docData = entry.value;

          if (docData is Map<String, dynamic>) {
            final docRef = _firestore
                .collection('users')
                .doc(userId)
                .collection('settings')
                .doc(docId);

            if (!(await docRef.get()).exists) {
              batch.set(docRef, _convertDatesToTimestamps(docData));
            }
          }
        }
      }

      // 6. Commit
      await batch.commit();
      return true;
    } catch (e) {
      debugPrint('Restore failed: $e');
      rethrow;
    }
  }

  /// Recursively convert ISO date strings to Firestore Timestamps
  Map<String, dynamic> _convertDatesToTimestamps(Map<String, dynamic> data) {
    final Map<String, dynamic> result = {};

    data.forEach((key, value) {
      if (value is String && _isIso8601(value)) {
        result[key] = Timestamp.fromDate(DateTime.parse(value));
      } else if (value is Map<String, dynamic>) {
        result[key] = _convertDatesToTimestamps(value);
      } else if (value is List) {
        result[key] = value.map((item) {
          if (item is Map<String, dynamic>) {
            return _convertDatesToTimestamps(item);
          }
          return item; // Handle lists of strings? Unlikely for dates here.
        }).toList();
      } else {
        result[key] = value;
      }
    });

    return result;
  }

  bool _isIso8601(String str) {
    // strict regex or just try parse? Try parse is safer but slow.
    // Heuristic: YYYY-MM-DDT...
    if (str.length < 10) return false;
    // Simple check to avoid parsing every string
    return RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(str);
  }
}
