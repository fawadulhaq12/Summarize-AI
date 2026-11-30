import 'package:flutter/material.dart';
import '../../domain/models/summary_source.dart';
import 'summary_workspace_screen.dart';

/// Legacy adapter for backward compatibility: delegates directly to the unified Text Summarizer screen.
class SummaryOptionsScreen extends StatelessWidget {
  final String documentId;
  final SummarySource? initialSource;

  const SummaryOptionsScreen({
    super.key,
    required this.documentId,
    this.initialSource,
  });

  @override
  Widget build(BuildContext context) {
    return SummaryWorkspaceScreen(
      initialDocumentId: documentId,
      initialSource: initialSource,
    );
  }
}
