import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/api_documents_repository.dart';
import '../providers/documents_provider.dart';

Future<bool> confirmLibraryDeletion(BuildContext context, WidgetRef ref, {String? documentId}) async {
  final repository = ref.read(documentsRepositoryProvider);
  final account = ref.read(authNotifierProvider).valueOrNull;
  final ids = documentId == null ? null : [documentId];
  if (repository is! ApiDocumentsRepository || account == null) {
    context.showSnackBar('Sign in to manage your saved Library.');
    return false;
  }
  try {
    final preview = await repository.deletionPreview(ids);
    if (!context.mounted) return false;
    if (preview['owner'] != account.id) return false;
    final documents = preview['documents'] as List;
    if (documents.isEmpty) {
      context.showSnackBar('Your Library is already empty.');
      return false;
    }
    final plans = preview['plans'] as List;
    final sessions = plans.fold<int>(0, (sum, plan) => sum + (plan['session_count'] as int));
    final accepted = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text(documentId == null ? 'Clear Library?' : 'Delete document?'),
      content: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('Account: ${account.email}'),
        const SizedBox(height: 12),
        Text('${documents.length} documents, ${(preview['summaries'] as List).length} summaries, ${(preview['practice'] as List).length} practice sets, ${plans.length} study plans ($sessions sessions).'),
        const SizedBox(height: 8),
        for (final doc in documents) Text('• ${doc['title']}'),
        const SizedBox(height: 12),
        const Text('Linked learning history will be deleted permanently and future study reminders will be cancelled. Personal tasks will be kept.'),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Theme.of(dialog).colorScheme.error, foregroundColor: Theme.of(dialog).colorScheme.onError), onPressed: () => Navigator.pop(dialog, true), child: Text(documentId == null ? 'Clear Library' : 'Delete')),
      ],
    ));
    if (accepted != true || !context.mounted || ref.read(authNotifierProvider).valueOrNull?.id != account.id) return false;
    await ref.read(documentsNotifierProvider.notifier).deleteConfirmed(ids, preview);
    if (context.mounted) context.showSnackBar(documentId == null ? 'Library cleared.' : 'Document deleted.', tone: FeedbackTone.success);
    return true;
  } catch (_) {
    if (context.mounted) context.showSnackBar('Could not complete Library deletion. Refresh and review the affected records again.', isError: true);
    return false;
  }
}
