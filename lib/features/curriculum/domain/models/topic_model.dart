class TopicModel {
  final String id;
  final String chapterId;
  final String documentId;
  final String subjectId;
  final String title;
  final String summary;
  final String simpleExplanation;
  final List<String> keyConcepts;
  final int progressPercentage;
  final bool isInSmartRecall;

  const TopicModel({
    required this.id,
    required this.chapterId,
    required this.documentId,
    required this.subjectId,
    required this.title,
    required this.summary,
    required this.simpleExplanation,
    this.keyConcepts = const [],
    this.progressPercentage = 0,
    this.isInSmartRecall = false,
  });

  TopicModel copyWith({
    String? id,
    String? chapterId,
    String? documentId,
    String? subjectId,
    String? title,
    String? summary,
    String? simpleExplanation,
    List<String>? keyConcepts,
    int? progressPercentage,
    bool? isInSmartRecall,
  }) {
    return TopicModel(
      id: id ?? this.id,
      chapterId: chapterId ?? this.chapterId,
      documentId: documentId ?? this.documentId,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      simpleExplanation: simpleExplanation ?? this.simpleExplanation,
      keyConcepts: keyConcepts ?? this.keyConcepts,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      isInSmartRecall: isInSmartRecall ?? this.isInSmartRecall,
    );
  }
}
