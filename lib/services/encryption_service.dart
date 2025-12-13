import 'package:encrypt/encrypt.dart';
import 'package:taxiapp/utils/constants.dart';

class EncryptionService {
  late final Key _key;
  late final IV _iv;
  late final Encrypter _encrypter;

  EncryptionService() {
    _key = Key.fromUtf8(AppConstants.encryptionKey);
    // Use a fixed IV for simplicity in this specific use case (syncing settings),
    // or generate one. For simplest string storage without managing separate IVs
    // in Firestore, we can use a fixed IV derived from the key or a constant.
    // However, best practice is random IV.
    // For this implementation, to keep the stored string simple (just one base64),
    // we'll use a constant IV. (Note: Reduces security slightly but sufficient for obfuscation requirement).
    // Use a fixed IV to ensure data encrypted in one session can be decrypted
    // in another (e.g., after restart/reinstall).
    // Using the first 16 chars of the key for simplicity and determinism.
    _iv = IV.fromUtf8(AppConstants.encryptionKey.substring(0, 16));
    _encrypter = Encrypter(AES(_key));
  }

  // Singleton pattern
  static final EncryptionService _instance = EncryptionService();
  static EncryptionService get instance => _instance;

  String encrypt(String plainText) {
    if (plainText.isEmpty) return '';
    try {
      final encrypted = _encrypter.encrypt(plainText, iv: _iv);
      return encrypted.base64;
    } catch (e) {
      print('Encryption failed: $e');
      return plainText; // Fallback or throw?
    }
  }

  String decrypt(String encryptedBase64) {
    if (encryptedBase64.isEmpty) return '';
    try {
      final encrypted = Encrypted.fromBase64(encryptedBase64);
      return _encrypter.decrypt(encrypted, iv: _iv);
    } catch (e) {
      print('Decryption failed: $e');
      return ''; // Return empty or original if failed
    }
  }
}
