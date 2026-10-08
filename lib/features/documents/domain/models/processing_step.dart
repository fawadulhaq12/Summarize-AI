import 'package:flutter/material.dart';
import 'document_model.dart';

class ProcessingStep {
  final DocumentStatus status;
  final String title;
  final String description;
  final IconData icon;

  const ProcessingStep({
    required this.status,
    required this.title,
    required this.description,
    required this.icon,
  });

  static const List<ProcessingStep> standardSteps = [
    ProcessingStep(
      status: DocumentStatus.uploading,
      title: 'Uploading Document',
      description: 'Transferring file securely to local processing storage',
      icon: Icons.cloud_upload_rounded,
    ),
    ProcessingStep(
      status: DocumentStatus.extracting,
      title: 'Extracting Content & Text',
      description: 'Parsing pages, formatting paragraphs, and reading metadata',
      icon: Icons.text_snippet_rounded,
    ),
    ProcessingStep(
      status: DocumentStatus.indexing,
      title: 'AI Indexing & Analysis',
      description: 'Generating semantic vectors and identifying key themes',
      icon: Icons.auto_awesome_rounded,
    ),
    ProcessingStep(
      status: DocumentStatus.ready,
      title: 'Ready for Study & Recall',
      description:
          'Document is fully processed and ready for summaries & concepts',
      icon: Icons.check_circle_rounded,
    ),
  ];
}
