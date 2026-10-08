import 'dart:math';
import '../models/flashcard_model.dart';

abstract class FlashcardScheduler {
  FlashcardModel scheduleNextReview(
    FlashcardModel card,
    FlashcardReviewFeedback feedback,
  );
}

class RuleBasedFlashcardScheduler implements FlashcardScheduler {
  const RuleBasedFlashcardScheduler();

  @override
  FlashcardModel scheduleNextReview(
    FlashcardModel card,
    FlashcardReviewFeedback feedback,
  ) {
    int nextInterval;
    int nextRepetitions = card.repetitionCount + 1;
    double nextEase = card.easeFactor;

    switch (feedback) {
      case FlashcardReviewFeedback.again:
        nextInterval = 1;
        nextRepetitions = 0;
        nextEase = max(1.3, card.easeFactor - 0.2);
        break;
      case FlashcardReviewFeedback.hard:
        nextInterval = max(1, (card.intervalDays * 1.2).round());
        nextEase = max(1.3, card.easeFactor - 0.15);
        break;
      case FlashcardReviewFeedback.good:
        if (card.repetitionCount == 0) {
          nextInterval = 1;
        } else if (card.repetitionCount == 1) {
          nextInterval = 3;
        } else {
          nextInterval = max(1, (card.intervalDays * card.easeFactor).round());
        }
        break;
      case FlashcardReviewFeedback.easy:
        if (card.repetitionCount == 0) {
          nextInterval = 4;
        } else {
          nextInterval = max(
            4,
            (card.intervalDays * card.easeFactor * 1.3).round(),
          );
        }
        nextEase = min(3.0, card.easeFactor + 0.15);
        break;
    }

    final nextDate = DateTime.now().add(Duration(days: nextInterval));

    return card.copyWith(
      intervalDays: nextInterval,
      repetitionCount: nextRepetitions,
      easeFactor: nextEase,
      nextReviewDate: nextDate,
    );
  }
}
