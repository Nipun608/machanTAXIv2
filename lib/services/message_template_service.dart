import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:taxiapp/models/message_template_model.dart';

class MessageTemplateService {
  final CollectionReference _templateCollection = FirebaseFirestore.instance
      .collection('message_templates');

  Future<List<MessageTemplate>> getTemplates(String userId) async {
    final snapshot = await _templateCollection
        .where('userId', isEqualTo: userId)
        .orderBy('title')
        .get();

    return snapshot.docs
        .map(
          (doc) => MessageTemplate.fromFirestore(
            doc.id,
            doc.data() as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<String> createTemplate(MessageTemplate template) async {
    final docRef = await _templateCollection.add(template.toFirestore());
    return docRef.id;
  }

  Future<void> updateTemplate(MessageTemplate template) async {
    await _templateCollection.doc(template.id).update(template.toFirestore());
  }

  Future<void> deleteTemplate(String id) async {
    await _templateCollection.doc(id).delete();
  }
}
