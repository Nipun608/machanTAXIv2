import 'package:flutter/foundation.dart';
import 'package:taxiapp/models/message_template_model.dart';
import 'package:taxiapp/services/message_template_service.dart';

class MessageTemplateProvider with ChangeNotifier {
  final MessageTemplateService _service = MessageTemplateService();
  List<MessageTemplate> _templates = [];
  bool _isLoading = false;

  List<MessageTemplate> get templates => _templates;
  bool get isLoading => _isLoading;

  Future<void> loadTemplates(String userId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _templates = await _service.getTemplates(userId);
    } catch (e) {
      debugPrint('Error loading templates: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addTemplate(MessageTemplate template) async {
    await _service.createTemplate(template);
    await loadTemplates(template.userId);
  }

  Future<void> updateTemplate(MessageTemplate template) async {
    await _service.updateTemplate(template);
    await loadTemplates(template.userId);
  }

  Future<void> deleteTemplate(String id, String userId) async {
    await _service.deleteTemplate(id);
    await loadTemplates(userId);
  }
}
