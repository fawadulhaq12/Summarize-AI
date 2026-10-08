import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_concepts_repository.dart';
import '../../domain/models/concept_model.dart';
import '../../domain/repositories/concepts_repository.dart';

final conceptsRepositoryProvider = Provider<ConceptsRepository>((ref) {
  return MockConceptsRepository();
});

final conceptsForDocumentProvider =
    FutureProvider.family<List<ConceptModel>, String>((ref, documentId) async {
      final repo = ref.watch(conceptsRepositoryProvider);
      return repo.getConceptsForDocument(documentId);
    });

final conceptsSearchQueryProvider = StateProvider<String>((ref) => '');

final conceptsImportanceFilterProvider = StateProvider<ConceptImportance?>(
  (ref) => null,
);

final expandedConceptIdsProvider = StateProvider<Set<String>>((ref) => {});

final filteredConceptsProvider = Provider.family<List<ConceptModel>, String>((
  ref,
  documentId,
) {
  final conceptsAsync = ref.watch(conceptsForDocumentProvider(documentId));
  final query = ref.watch(conceptsSearchQueryProvider).trim().toLowerCase();
  final importance = ref.watch(conceptsImportanceFilterProvider);

  return conceptsAsync.when(
    data: (concepts) {
      return concepts.where((concept) {
        final matchesQuery =
            query.isEmpty ||
            concept.title.toLowerCase().contains(query) ||
            concept.explanation.toLowerCase().contains(query) ||
            (concept.category?.toLowerCase().contains(query) ?? false);

        final matchesImportance =
            importance == null || concept.importance == importance;

        return matchesQuery && matchesImportance;
      }).toList();
    },
    loading: () => [],
    error: (_, __) => [],
  );
});
