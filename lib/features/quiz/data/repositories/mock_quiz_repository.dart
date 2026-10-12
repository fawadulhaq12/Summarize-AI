import '../../domain/models/question_model.dart';
import '../../domain/models/quiz_session_model.dart';
import '../../domain/repositories/quiz_repository.dart';

class MockQuizRepository implements QuizRepository {
  final Map<String, QuizSession> _sessions = {};

  final List<QuestionModel> _defaultBank = [
    QuestionModel(
      id: 'q-1',
      documentId: 'doc-1',
      text:
          'Which optimization algorithm iteratively adjusts parameters using the negative gradient of the loss function?',
      options: [
        'Gradient Descent',
        'K-Nearest Neighbors',
        'Principal Component Analysis',
        'Random Forest',
      ],
      correctAnswerIndex: 0,
      explanation:
          'Gradient descent computes the gradient of the objective function and updates parameters in the opposite direction to minimize loss.',
      conceptTitle: 'Gradient Descent Optimization',
      sourcePageReference: 'Page 5, Section 2.1',
      difficulty: QuestionDifficulty.medium,
    ),
    QuestionModel(
      id: 'q-2',
      documentId: 'doc-1',
      text:
          'What is the primary function of L2 regularization (Ridge) in linear models?',
      options: [
        'To force weights exactly to zero for feature selection',
        'To penalize large weights proportionally to their squared magnitude',
        'To speed up training by eliminating bias parameters',
        'To replace non-linear activation functions',
      ],
      correctAnswerIndex: 1,
      explanation:
          'L2 regularization adds the sum of squared weights to the loss function, shrinking weight magnitudes to prevent overfitting.',
      conceptTitle: 'Overfitting & Regularization',
      sourcePageReference: 'Page 7, Section 3.4',
      difficulty: QuestionDifficulty.hard,
    ),
    QuestionModel(
      id: 'q-3',
      documentId: 'doc-1',
      text:
          'Which type of learning involves training an algorithm using labeled input-output pairs?',
      options: [
        'Unsupervised Learning',
        'Supervised Learning',
        'Reinforcement Learning',
        'Self-Supervised Learning',
      ],
      correctAnswerIndex: 1,
      explanation:
          'In supervised learning, the model is provided with ground-truth target labels to map inputs to outputs.',
      conceptTitle: 'Supervised Learning',
      sourcePageReference: 'Page 3, Section 1.2',
      difficulty: QuestionDifficulty.easy,
    ),
    QuestionModel(
      id: 'q-4',
      documentId: 'doc-1',
      text:
          'Why is non-linearity introduced in deep neural networks via activation functions like ReLU?',
      options: [
        'To keep matrix multiplication completely linear across layers',
        'To allow the network to approximate arbitrary non-linear functions',
        'To eliminate the need for backpropagation',
        'To prevent input data normalization',
      ],
      correctAnswerIndex: 1,
      explanation:
          'Without non-linear activations, multi-layer networks collapse mathematically into a single linear transformation regardless of depth.',
      conceptTitle: 'Activation Functions',
      sourcePageReference: 'Page 11, Section 5.1',
      difficulty: QuestionDifficulty.medium,
    ),
    QuestionModel(
      id: 'q-5',
      documentId: 'doc-1',
      text:
          'What metric is best suited for evaluating classification performance on an imbalanced dataset?',
      options: [
        'Raw Accuracy',
        'F1-Score / PR-AUC',
        'Mean Squared Error',
        'R-squared',
      ],
      correctAnswerIndex: 1,
      explanation:
          'Raw accuracy is deceptive with class imbalance (e.g. 99% majority class). Precision, Recall, and F1-score evaluate minority class detection accurately.',
      conceptTitle: 'Supervised Learning',
      sourcePageReference: 'Page 4, Section 1.5',
      difficulty: QuestionDifficulty.medium,
    ),
    QuestionModel(
      id: 'q-6',
      documentId: 'doc-1',
      text:
          'Which step in backpropagation calculates gradients of the error with respect to each weight?',
      options: [
        'Forward Inference Pass',
        'Reverse Chain Rule Application',
        'Stochastic Shuffling',
        'Batch Normalization Mean Centering',
      ],
      correctAnswerIndex: 1,
      explanation:
          'Backpropagation propagates errors backwards through the layers using the calculus chain rule to compute partial derivatives.',
      conceptTitle: 'Neural Networks Architecture',
      sourcePageReference: 'Page 10, Section 4.2',
      difficulty: QuestionDifficulty.hard,
    ),
    QuestionModel(
      id: 'q-7',
      documentId: 'doc-1',
      text:
          'What problem occurs when gradients become exponentially small during training of deep architectures?',
      options: [
        'Exploding Gradients',
        'Vanishing Gradient Problem',
        'Underfitting Bias',
        'Collinearity',
      ],
      correctAnswerIndex: 1,
      explanation:
          'Repeated multiplication of derivatives less than 1 across deep layers causes gradients to vanish, preventing early layers from updating.',
      conceptTitle: 'Gradient Descent Optimization',
      sourcePageReference: 'Page 6, Section 2.3',
      difficulty: QuestionDifficulty.medium,
    ),
    QuestionModel(
      id: 'q-8',
      documentId: 'doc-1',
      text:
          'Which regularization technique randomly sets a fraction of input units to 0 at each update during training?',
      options: [
        'Dropout',
        'Early Stopping',
        'Data Augmentation',
        'Weight Decay',
      ],
      correctAnswerIndex: 0,
      explanation:
          'Dropout prevents co-adaptation of feature detectors by probabilistically deactivating neurons during forward passes.',
      conceptTitle: 'Overfitting & Regularization',
      sourcePageReference: 'Page 8, Section 3.7',
      difficulty: QuestionDifficulty.easy,
    ),
    QuestionModel(
      id: 'q-9',
      documentId: 'doc-1',
      text: 'What is the purpose of a validation dataset split?',
      options: [
        'To train model weights directly via backpropagation',
        'To tune hyperparameters and check generalization during development',
        'To store test answers for final production deployment',
        'To replace the training set when data is noisy',
      ],
      correctAnswerIndex: 1,
      explanation:
          'Validation datasets provide an unbiased evaluation of a model fit while tuning hyperparameters, preventing leakage into the final test set.',
      conceptTitle: 'Supervised Learning',
      sourcePageReference: 'Page 4, Section 1.4',
      difficulty: QuestionDifficulty.easy,
    ),
    QuestionModel(
      id: 'q-10',
      documentId: 'doc-1',
      text:
          'Which activation function outputs values in the range (0, 1), often used for binary classification output layers?',
      options: ['Sigmoid', 'Leaky ReLU', 'Tanh', 'Softmax'],
      correctAnswerIndex: 0,
      explanation:
          'The standard logistic sigmoid maps real numbers to a (0, 1) probability range, suitable for single-label binary classification.',
      conceptTitle: 'Activation Functions',
      sourcePageReference: 'Page 11, Section 5.2',
      difficulty: QuestionDifficulty.easy,
    ),
  ];

  @override
  Future<QuizSession> generateQuizSession({
    required String documentId,
    required String documentTitle,
    required int questionCount,
    required String difficulty,
    List<String>? selectedConcepts,
  }) async {
    await Future.delayed(
      const Duration(milliseconds: 600),
    ); // Simulate generation

    List<QuestionModel> pool;
    final isCustomDoc = documentId != 'doc-1' &&
        !documentTitle.toLowerCase().contains('machine learning');

    if (isCustomDoc) {
      final cleanTitle = documentTitle
          .replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')
          .replaceAll(RegExp(r'[-_]'), ' ')
          .trim();

      final concepts =
          (selectedConcepts != null && selectedConcepts.isNotEmpty)
              ? selectedConcepts
              : [
                  '$cleanTitle Principles',
                  'Mechanisms of $cleanTitle',
                  'Applications & Diagnostic Insights',
                  'High-Yield Exam Synthesis',
                ];

      pool = [
        QuestionModel(
          id: 'q-custom-1',
          documentId: documentId,
          text:
              'What is the primary foundational principle outlined in "$cleanTitle"?',
          options: [
            'Systematic understanding of core operational mechanisms and definitions',
            'Arbitrary heuristics without empirical validation',
            'Uncorrelated peripheral observations',
            'Deprecated legacy assumptions',
          ],
          correctAnswerIndex: 0,
          explanation:
              'The provided document emphasizes a systematic understanding of primary operational mechanisms and foundational principles.',
          conceptTitle: concepts[0],
          sourcePageReference: 'Page 1, Section 1',
          difficulty: QuestionDifficulty.easy,
        ),
        QuestionModel(
          id: 'q-custom-2',
          documentId: documentId,
          text:
              'Which of the following describes the key mechanism or methodology discussed in "$cleanTitle"?',
          options: [
            'Iterative analysis linking theoretical principles to measurable outcomes',
            'Isolated memorization without conceptual integration',
            'Static assumptions that cannot adapt to new conditions',
            'Complete omission of causal relationships',
          ],
          correctAnswerIndex: 0,
          explanation:
              'The source material demonstrates iterative synthesis connecting core premises with measurable outcomes.',
          conceptTitle: concepts.length > 1 ? concepts[1] : concepts[0],
          sourcePageReference: 'Page 2, Section 2',
          difficulty: QuestionDifficulty.medium,
        ),
        QuestionModel(
          id: 'q-custom-3',
          documentId: documentId,
          text:
              'In "$cleanTitle", what is the primary consideration for practical application and diagnostic evaluation?',
          options: [
            'Evaluating limiting constraints and boundary conditions systematically',
            'Disregarding environmental variables and clinical parameters',
            'Relying solely on intuition rather than structured evidence',
            'Avoiding quantitative or qualitative verification',
          ],
          correctAnswerIndex: 0,
          explanation:
              'Practical application in $cleanTitle requires systematic evaluation of limiting constraints and structured evidence.',
          conceptTitle: concepts.length > 2 ? concepts[2] : concepts[0],
          sourcePageReference: 'Page 3, Section 3',
          difficulty: QuestionDifficulty.hard,
        ),
        QuestionModel(
          id: 'q-custom-4',
          documentId: documentId,
          text:
              'What is a critical takeaway or high-yield exam anchor derived from "$cleanTitle"?',
          options: [
            'Structured conceptual mastery enhances retention and problem-solving speed',
            'Superficial review is sufficient for long-term retention',
            'Ignoring primary definitions does not impact analytical accuracy',
            'Isolated facts replace overarching models',
          ],
          correctAnswerIndex: 0,
          explanation:
              'The high-yield synthesis reinforces structured conceptual anchors to optimize retention and exam readiness.',
          conceptTitle: concepts.length > 3 ? concepts[3] : concepts[0],
          sourcePageReference: 'Page 4, Summary',
          difficulty: QuestionDifficulty.medium,
        ),
      ];
    } else {
      pool = List.from(_defaultBank);
    }

    // Filter by concept if specified
    if (selectedConcepts != null && selectedConcepts.isNotEmpty) {
      final filtered = pool
          .where((q) => selectedConcepts.contains(q.conceptTitle))
          .toList();
      if (filtered.isNotEmpty) {
        pool = filtered;
      }
    }

    // Filter by difficulty if not mixed
    if (difficulty.toLowerCase() != 'mixed') {
      final diffFiltered = pool
          .where(
            (q) => q.difficulty.label.toLowerCase() == difficulty.toLowerCase(),
          )
          .toList();
      if (diffFiltered.isNotEmpty) {
        pool = diffFiltered;
      }
    }

    // Expand or slice to target questionCount
    final List<QuestionModel> selected = [];
    int index = 0;
    while (selected.length < questionCount) {
      final base = pool[index % pool.length];
      selected.add(
        QuestionModel(
          id: '${base.id}-${selected.length + 1}',
          documentId: documentId,
          text: selected.length < pool.length
              ? base.text
              : '${base.text} (Variation ${selected.length ~/ pool.length + 1})',
          options: base.options,
          correctAnswerIndex: base.correctAnswerIndex,
          explanation: base.explanation,
          conceptTitle: base.conceptTitle,
          sourcePageReference: base.sourcePageReference,
          difficulty: base.difficulty,
        ),
      );
      index++;
    }

    final sessionId = 'quiz-${DateTime.now().millisecondsSinceEpoch}';
    final session = QuizSession(
      id: sessionId,
      documentId: documentId,
      documentTitle: documentTitle,
      questions: selected,
      startedAt: DateTime.now(),
    );

    _sessions[sessionId] = session;
    return session;
  }

  @override
  Future<QuizSession?> getQuizSession(String sessionId) async {
    return _sessions[sessionId];
  }

  @override
  Future<void> saveQuizSession(QuizSession session) async {
    _sessions[session.id] = session;
  }

  @override
  Future<QuizSession> retryQuizSession(String sessionId) async {
    final existing = _sessions[sessionId];
    if (existing == null) {
      throw Exception('Session $sessionId not found');
    }

    final resetSession = existing.copyWith(
      userAnswers: {},
      currentIndex: 0,
      isSubmitted: false,
      timeSpentSeconds: 0,
      startedAt: DateTime.now(),
      completedAt: null,
    );

    _sessions[sessionId] = resetSession;
    return resetSession;
  }
}
