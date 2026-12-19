import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/api_documents_repository.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../study_plan/presentation/providers/study_plan_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';
import '../../../summarizer/presentation/providers/summary_provider.dart';
import '../../domain/models/document_model.dart';
import '../../domain/models/upload_file_info.dart';
import '../../domain/repositories/documents_repository.dart';

final documentsRepositoryProvider = Provider<DocumentsRepository>((ref) {
  final repository = ApiDocumentsRepository(ref.watch(dioClientProvider), owner: ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id)));
  ref.onDispose(repository.cancelUpload);
  return repository;
});

class DocumentsNotifier extends AsyncNotifier<List<DocumentModel>> {
  @override
  Future<List<DocumentModel>> build() async {
    final repo = ref.watch(documentsRepositoryProvider);
    return repo.getDocuments();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(documentsRepositoryProvider);
      return repo.getDocuments();
    });
  }

  Future<void> renameDocument(String id, String newTitle) async {
    final repo = ref.read(documentsRepositoryProvider);
    await repo.renameDocument(id, newTitle);
    await refresh();
  }

  Future<void> deleteDocument(String id) async {
    final repo = ref.read(documentsRepositoryProvider);
    await repo.deleteDocument(id);
    await refresh();
  }

  Future<void> deleteConfirmed(List<String>? ids, Map<String, dynamic> expected) async {
    final repo = ref.read(documentsRepositoryProvider);
    if (repo is! ApiDocumentsRepository) throw StateError('Library deletion is unavailable.');
    await repo.deleteConfirmed(ids, expected);
    ref.invalidate(calendarEventsProvider);
    ref.invalidate(notificationsListProvider);
    ref.invalidate(recentSummariesProvider);
    for (final document in expected['documents'] as List) {
      ref.invalidate(documentDetailsProvider(document['id'] as String));
    }
    await refresh();
  }
}

final documentsNotifierProvider =
    AsyncNotifierProvider<DocumentsNotifier, List<DocumentModel>>(
      DocumentsNotifier.new,
    );

final selectedDocumentFilterProvider = StateProvider<String>((ref) => 'All');
final documentSearchQueryProvider = StateProvider<String>((ref) => '');

final filteredDocumentsProvider = Provider<List<DocumentModel>>((ref) {
  final docsAsync = ref.watch(documentsNotifierProvider);
  final filter = ref.watch(selectedDocumentFilterProvider);
  final query = ref.watch(documentSearchQueryProvider).trim().toLowerCase();

  return docsAsync.when(
    data: (docs) {
      return docs.where((doc) {
        bool matchesFilter = false;
        if (filter == 'All') {
          matchesFilter = true;
        } else if (filter == 'Summaries') {
          matchesFilter = doc.summaryId != null || doc.materials.any((item) => item.mode == 'summary');
        } else {
          matchesFilter = doc.materials.any((item) => item.label == filter);
        }

        final matchesQuery =
            query.isEmpty || doc.title.toLowerCase().contains(query) || doc.materials.any((item) => item.title.toLowerCase().contains(query) || item.label.toLowerCase().contains(query));
        return matchesFilter && matchesQuery;
      }).toList();
    },
    loading: () => [],
    error: (_, __) => [],
  );
});

final documentDetailsProvider = FutureProvider.family<DocumentModel?, String>((
  ref,
  id,
) async {
  final repo = ref.watch(documentsRepositoryProvider);
  return repo.getDocumentById(id);
});

// Upload Notifier State
class UploadState {
  final UploadFileInfo? selectedFile;
  final bool isUploading;
  final double progress;
  final DocumentModel? uploadedDocument;
  final String? error;

  const UploadState({
    this.selectedFile,
    this.isUploading = false,
    this.progress = 0.0,
    this.uploadedDocument,
    this.error,
  });

  UploadState copyWith({
    UploadFileInfo? selectedFile,
    bool? isUploading,
    double? progress,
    DocumentModel? uploadedDocument,
    String? error,
    bool clearSelectedFile = false,
  }) {
    return UploadState(
      selectedFile: clearSelectedFile
          ? null
          : (selectedFile ?? this.selectedFile),
      isUploading: isUploading ?? this.isUploading,
      progress: progress ?? this.progress,
      uploadedDocument: uploadedDocument ?? this.uploadedDocument,
      error: error,
    );
  }
}

class UploadNotifier extends StateNotifier<UploadState> {
  final Ref _ref;
  int _attempt = 0;

  UploadNotifier(this._ref) : super(const UploadState());

  void selectFile(UploadFileInfo file) {
    if (!file.isValid) {
      state = state.copyWith(
        selectedFile: file,
        error: file.errorMessage ?? 'Invalid file selected',
      );
    } else {
      state = state.copyWith(selectedFile: file, error: null);
    }
  }

  void clearSelection() {
    state = const UploadState();
  }

  Future<DocumentModel?> startUpload() async {
    if (state.isUploading) return null;
    final file = state.selectedFile;
    if (file == null || !file.isValid) {
      state = state.copyWith(error: 'Please select a valid file to upload.');
      return null;
    }

    state = state.copyWith(isUploading: true, progress: 0.1, error: null);
    final attempt = ++_attempt;

    try {
      final repo = _ref.read(documentsRepositoryProvider);
      final newDoc = await repo.uploadDocument(file);
      if (!mounted || attempt != _attempt) return null;

      state = state.copyWith(
        isUploading: false,
        progress: 1.0,
        uploadedDocument: newDoc,
      );

      // Refresh documents list
      _ref.read(documentsNotifierProvider.notifier).refresh();
      return newDoc;
    } catch (e) {
      if (!mounted || attempt != _attempt) return null;
      state = state.copyWith(isUploading: false, error: 'Upload failed: $e');
      return null;
    }
  }

  void cancelUpload() {
    _attempt++;
    final repository = _ref.read(documentsRepositoryProvider);
    if (repository is ApiDocumentsRepository) repository.cancelUpload();
    state = state.copyWith(
      isUploading: false,
      progress: 0.0,
      error: 'Upload was cancelled by user.',
    );
  }
}

final uploadNotifierProvider =
    StateNotifierProvider<UploadNotifier, UploadState>((ref) {
      return UploadNotifier(ref);
    });

// Processing State Notifier
class ProcessingState {
  final DocumentStatus status;
  final double progress;
  final String? errorMessage;

  const ProcessingState({
    required this.status,
    required this.progress,
    this.errorMessage,
  });
}

class DocumentProcessingNotifier extends StateNotifier<ProcessingState> {
  final Ref _ref;
  final String _documentId;
  StreamSubscription<DocumentStatus>? _subscription;

  DocumentProcessingNotifier(this._ref, this._documentId)
    : super(
        const ProcessingState(status: DocumentStatus.uploading, progress: 0.25),
      ) {
    _startListening();
  }

  void _startListening() {
    final repo = _ref.read(documentsRepositoryProvider);
    _subscription?.cancel();
    _subscription = repo
        .processDocumentStream(_documentId)
        .listen(
          (status) {
            double progress = 0.25;
            if (status == DocumentStatus.uploading) progress = 0.25;
            if (status == DocumentStatus.extracting) progress = 0.50;
            if (status == DocumentStatus.indexing) progress = 0.75;
            if (status == DocumentStatus.ready) progress = 1.0;

            state = ProcessingState(status: status, progress: progress);

            if (status == DocumentStatus.ready) {
              _ref.read(documentsNotifierProvider.notifier).refresh();
              _ref.invalidate(documentDetailsProvider(_documentId));
            }
          },
          onError: (err) {
            state = ProcessingState(
              status: DocumentStatus.failed,
              progress: 0.0,
              errorMessage: err.toString(),
            );
          },
        );
  }

  Future<void> retry() async {
    state = const ProcessingState(
      status: DocumentStatus.pending,
      progress: 0.1,
    );
    final repo = _ref.read(documentsRepositoryProvider);
    await repo.retryProcessing(_documentId);
    _startListening();
  }

  Future<void> cancel() async {
    final repo = _ref.read(documentsRepositoryProvider);
    await repo.cancelProcessing(_documentId);
    _subscription?.cancel();
    state = const ProcessingState(
      status: DocumentStatus.cancelled,
      progress: 0.0,
    );
    _ref.read(documentsNotifierProvider.notifier).refresh();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final documentProcessingNotifierProvider =
    StateNotifierProvider.family<
      DocumentProcessingNotifier,
      ProcessingState,
      String
    >((ref, id) {
      return DocumentProcessingNotifier(ref, id);
    });
