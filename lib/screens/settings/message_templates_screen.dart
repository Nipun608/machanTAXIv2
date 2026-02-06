import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taxiapp/models/message_template_model.dart';
import 'package:taxiapp/providers/auth_provider.dart';
import 'package:taxiapp/providers/message_template_provider.dart';

class MessageTemplatesScreen extends StatefulWidget {
  const MessageTemplatesScreen({super.key});

  @override
  State<MessageTemplatesScreen> createState() => _MessageTemplatesScreenState();
}

class _MessageTemplatesScreenState extends State<MessageTemplatesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.userId != null) {
        Provider.of<MessageTemplateProvider>(
          context,
          listen: false,
        ).loadTemplates(authProvider.userId!);
      }
    });
  }

  void _showAddEditDialog([MessageTemplate? template]) {
    final titleController = TextEditingController(text: template?.title);
    final contentController = TextEditingController(text: template?.content);
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(template == null ? 'Add Template' : 'Edit Template'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Greeting or Terms',
                ),
                validator: (v) => v!.isEmpty ? 'Enter title' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: contentController,
                decoration: const InputDecoration(
                  labelText: 'Message Body',
                  hintText: 'Type your message template here...',
                  alignLabelWithHint: true,
                ),
                maxLines: 5,
                validator: (v) => v!.isEmpty ? 'Enter message' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                final authProvider = Provider.of<AuthProvider>(
                  context,
                  listen: false,
                );
                final provider = Provider.of<MessageTemplateProvider>(
                  context,
                  listen: false,
                );

                final title = titleController.text.trim();
                final content = contentController.text.trim();

                // Check for duplicates
                final isTitleDuplicate = provider.templates.any(
                  (t) =>
                      t.title.toLowerCase() == title.toLowerCase() &&
                      t.id != (template?.id ?? ''),
                );

                if (isTitleDuplicate) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'A template with this title already exists.',
                      ),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                final isContentDuplicate = provider.templates.any(
                  (t) =>
                      t.content.toLowerCase() == content.toLowerCase() &&
                      t.id != (template?.id ?? ''),
                );

                if (isContentDuplicate) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'A template with this content already exists.',
                      ),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                final newTemplate = MessageTemplate(
                  id: template?.id ?? '',
                  title: title,
                  content: content,
                  userId: authProvider.userId!,
                );

                if (template == null) {
                  await provider.addTemplate(newTemplate);
                } else {
                  await provider.updateTemplate(newTemplate);
                }

                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Message Templates')),
      body: Consumer<MessageTemplateProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.templates.isEmpty) {
            return const Center(child: Text('No templates saved yet.'));
          }

          return ListView.builder(
            itemCount: provider.templates.length,
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 100, // Fixed bottom overlap
            ),
            itemBuilder: (context, index) {
              final template = provider.templates[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(
                    template.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    template.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showAddEditDialog(template),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          final authProvider = Provider.of<AuthProvider>(
                            context,
                            listen: false,
                          );
                          provider.deleteTemplate(
                            template.id,
                            authProvider.userId!,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddEditDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
