import '../models/concept_model.dart';

abstract class ConceptsRepository {
  Future<List<ConceptModel>> getConceptsForDocument(String documentId);
}
