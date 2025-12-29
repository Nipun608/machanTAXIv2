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

  /// Perform the full backup process
  Future<void> _performBackup(String userId) async {
    try {
      // 1. Fetch Data
      final data = await _generateBackupData(userId);

      // 2. Create JSON File
      final file = await _writeBackupToFile(data);

      // 3. Email File
      await _emailBackup(file);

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

      // Cleanup temp file
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Auto-backup failed: $e');
    }
  }

  /// Fetch all relevant data from Firestore
  Future<Map<String, dynamic>> _generateBackupData(String userId) async {
    // Fetch Customers
    final customersSnapshot = await _firestore
        .collection(AppConstants.customersCollection)
        .where('userId', isEqualTo: userId)
        .get();
    final customers = customersSnapshot.docs.map((doc) => doc.data()).toList();

    // Fetch Invoices
    final invoicesSnapshot = await _firestore
        .collection(AppConstants.invoicesCollection)
        .where('userId', isEqualTo: userId)
        .get();
    final invoices = invoicesSnapshot.docs.map((doc) => doc.data()).toList();

    // Fetch Settings
    final settingsSnapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('settings')
        .get();

    // Map settings by doc ID
    final settings = <String, dynamic>{};
    for (var doc in settingsSnapshot.docs) {
      settings[doc.id] = doc.data();
    }

    return {
      'timestamp': DateTime.now().toIso8601String(),
      'version': '1.1',
      'userId': userId,
      'customers': customers,
      'invoices': invoices,
      'settings': settings,
    };
  }

  /// Write data to a temporary JSON file
  Future<File> _writeBackupToFile(Map<String, dynamic> data) async {
    final dir = await getTemporaryDirectory();
    final dateStr = DateTime.now().toIso8601String().split('T')[0];
    final file = File('${dir.path}/machantaxi_backup_$dateStr.json');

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

  /// Send the backup file via email
  Future<void> _emailBackup(File file) async {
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
      ..recipients.add(senderEmail) // Send to self (the configured sender)
      ..subject =
          'Data Backup: $senderName - ${DateTime.now().toString().split(' ')[0]}'
      ..text =
          'Attached is the weekly data backup for your records.\n\nKeep this file safe. To restore, download it and use the "Restore Data" feature in the app.'
      ..attachments.add(FileAttachment(file));

    try {
      await send(message, smtpServer);
    } catch (e) {
      debugPrint('Failed to send backup email: $e');
      rethrow;
    }
  }

  /// Restore data from a user-selected JSON file
  Future<bool> restoreData(String userId) async {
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

      // 2. Validate
      if (!data.containsKey('customers') || !data.containsKey('invoices')) {
        throw Exception('Invalid backup file format');
      }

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

      // 5. Commit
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
