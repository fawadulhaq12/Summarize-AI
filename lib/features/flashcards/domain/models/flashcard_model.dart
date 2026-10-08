enum FlashcardReviewFeedback {
  again('Again', 1),
  hard('Hard', 2),
  good('Good', 4),
  easy('Easy', 7);

  final String label;
  final int baseDays;
  const FlashcardReviewFeedback(this.label, this.baseDays);
}

class FlashcardModel {
  final String id;
  final String documentId;
  final String front;
  final String back;
  final String conceptTitle;
  final String? pageReference;
  final bool isBookmarked;
  final int intervalDays;
  final int repetitionCount;
  final double easeFactor;
  final DateTime nextReviewDate;

  FlashcardModel({
    required this.id,
    required this.documentId,
    required this.front,
    required this.back,
    required this.conceptTitle,
    this.pageReference,
    this.isBookmarked = false,
    this.intervalDays = 1,
    this.repetitionCount = 0,
    this.easeFactor = 2.5,
    DateTime? nextReviewDate,
  }) : nextReviewDate =
           nextReviewDate ?? DateTime.now().add(const Duration(days: 1));

  FlashcardModel copyWith({
    String? id,
    String? documentId,
    String? front,
    String? back,
    String? conceptTitle,
    String? pageReference,
    bool? isBookmarked,
    int? intervalDays,
    int? repetitionCount,
    double? easeFactor,
    DateTime? nextReviewDate,
  }) {
    return FlashcardModel(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      front: front ?? this.front,
      back: back ?? this.back,
      conceptTitle: conceptTitle ?? this.conceptTitle,
      pageReference: pageReference ?? this.pageReference,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      intervalDays: intervalDays ?? this.intervalDays,
      repetitionCount: repetitionCount ?? this.repetitionCount,
      easeFactor: easeFactor ?? this.easeFactor,
      nextReviewDate: nextReviewDate ?? this.nextReviewDate,
    );
  }
}
