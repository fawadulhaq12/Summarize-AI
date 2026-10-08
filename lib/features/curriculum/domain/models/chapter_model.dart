class ChapterModel {
  final String id;
  final String documentId;
  final String subjectId;
  final int chapterNumber;
  final String title;
  final String? pageRange;
  final int topicCount;
  final int progressPercentage;
  final bool isAiGenerated;

  const ChapterModel({
    required this.id,
    required this.documentId,
    required this.subjectId,
    required this.chapterNumber,
    required this.title,
    this.pageRange,
    this.topicCount = 0,
    this.progressPercentage = 0,
    this.isAiGenerated = true,
  });

  ChapterModel copyWith({
    String? id,
    String? documentId,
    String? subjectId,
    int? chapterNumber,
    String? title,
    String? pageRange,
    int? topicCount,
    int? progressPercentage,
    bool? isAiGenerated,
  }) {
    return ChapterModel(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      subjectId: subjectId ?? this.subjectId,
      chapterNumber: chapterNumber ?? this.chapterNumber,
      title: title ?? this.title,
      pageRange: pageRange ?? this.pageRange,
      topicCount: topicCount ?? this.topicCount,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      isAiGenerated: isAiGenerated ?? this.isAiGenerated,
    );
  }
}
