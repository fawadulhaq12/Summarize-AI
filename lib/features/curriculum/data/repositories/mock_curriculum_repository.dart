import '../../domain/models/chapter_model.dart';
import '../../domain/models/subject_model.dart';
import '../../domain/models/topic_model.dart';
import '../../domain/repositories/curriculum_repository.dart';

class MockCurriculumRepository implements CurriculumRepository {
  final List<SubjectModel> _subjects = [
    SubjectModel(
      id: 'sub-1',
      name: 'Pharmacology & Therapeutics',
      description:
          'Drug mechanisms, clinical kinetics, and receptor pharmacology',
      colorValue: 0xFF3B82F6,
      documentCount: 1,
      progressPercentage: 68,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
    ),
    SubjectModel(
      id: 'sub-2',
      name: 'Medical AI & Informatics',
      description:
          'Machine learning algorithms in clinical diagnostics and medicine',
      colorValue: 0xFF10B981,
      documentCount: 1,
      progressPercentage: 45,
      createdAt: DateTime.now().subtract(const Duration(days: 10)),
    ),
    SubjectModel(
      id: 'sub-3',
      name: 'Physics & Quantum Computing',
      description: 'Foundations of quantum mechanics, qubits, and algorithms',
      colorValue: 0xFF8B5CF6,
      documentCount: 1,
      progressPercentage: 30,
      createdAt: DateTime.now().subtract(const Duration(days: 7)),
    ),
    SubjectModel(
      id: 'sub-4',
      name: 'Biochemistry & Molecular Biology',
      description:
          'Metabolic pathways, enzyme kinetics, and cellular signaling',
      colorValue: 0xFFF59E0B,
      documentCount: 0,
      progressPercentage: 15,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  final List<ChapterModel> _chapters = [
    // doc-3 / Pharmacology
    const ChapterModel(
      id: 'chap-101',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      chapterNumber: 1,
      title: 'Principles of Pharmacokinetics',
      pageRange: 'pp. 1-28',
      topicCount: 3,
      progressPercentage: 85,
      isAiGenerated: true,
    ),
    const ChapterModel(
      id: 'chap-102',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      chapterNumber: 2,
      title: 'Pharmacodynamics & Receptor Theory',
      pageRange: 'pp. 29-64',
      topicCount: 2,
      progressPercentage: 60,
      isAiGenerated: true,
    ),
    const ChapterModel(
      id: 'chap-103',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      chapterNumber: 3,
      title: 'Antimicrobial Chemotherapy',
      pageRange: 'pp. 65-110',
      topicCount: 2,
      progressPercentage: 20,
      isAiGenerated: true,
    ),

    // doc-1 / Medical AI
    const ChapterModel(
      id: 'chap-201',
      documentId: 'doc-1',
      subjectId: 'sub-2',
      chapterNumber: 1,
      title: 'Deep Learning in Clinical Imaging',
      pageRange: 'pp. 1-34',
      topicCount: 2,
      progressPercentage: 70,
      isAiGenerated: true,
    ),
    const ChapterModel(
      id: 'chap-202',
      documentId: 'doc-1',
      subjectId: 'sub-2',
      chapterNumber: 2,
      title: 'Clinical Diagnostic Algorithms',
      pageRange: 'pp. 35-78',
      topicCount: 2,
      progressPercentage: 35,
      isAiGenerated: true,
    ),
  ];

  final List<TopicModel> _topics = [
    // chap-101
    const TopicModel(
      id: 'top-101-1',
      chapterId: 'chap-101',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      title: 'Bioavailability & First-Pass Metabolism',
      summary:
          'Bioavailability (F) is the fraction of an administered dose of unchanged drug that reaches systemic circulation. High first-pass hepatic metabolism dramatically reduces oral bioavailability.',
      simpleExplanation:
          'When you swallow a pill, it goes to the stomach and liver before reaching your blood. If the liver cleans out 70% of it, only 30% actually works in your body.',
      keyConcepts: [
        'Bioavailability formula: AUC oral / AUC iv',
        'Hepatic portal circulation',
        'Cytochrome P450 enzyme clearance',
      ],
      progressPercentage: 90,
      isInSmartRecall: true,
    ),
    const TopicModel(
      id: 'top-101-2',
      chapterId: 'chap-101',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      title: 'Volume of Distribution & Half-Life',
      summary:
          'Volume of distribution (Vd) relates drug quantity in the body to plasma concentration. Half-life (t1/2) determines dosage intervals and steady-state kinetics.',
      simpleExplanation:
          'Vd tells you whether a medicine stays in the bloodstream or hides inside fat and tissues. Half-life is how long it takes for half the medicine to leave.',
      keyConcepts: [
        'Vd = Total Dose / Plasma Concentration',
        'Steady state achieved after 4-5 half-lives',
        'Plasma protein binding',
      ],
      progressPercentage: 80,
      isInSmartRecall: true,
    ),
    const TopicModel(
      id: 'top-101-3',
      chapterId: 'chap-101',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      title: 'Renal Clearance & GFR Adjustment',
      summary:
          'Renal drug elimination involves glomerular filtration, active tubular secretion, and passive reabsorption. Dosage adjustments are critical in renal impairment.',
      simpleExplanation:
          'Kidneys filter out drug waste. When kidneys are slow, medicine builds up to toxic levels unless doses are lowered.',
      keyConcepts: [
        'Cockcroft-Gault formula',
        'Creatinine clearance',
        'Tubular secretion inhibitors',
      ],
      progressPercentage: 65,
      isInSmartRecall: false,
    ),

    // chap-102
    const TopicModel(
      id: 'top-102-1',
      chapterId: 'chap-102',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      title: 'Agonists, Antagonists, & Allosteric Modulators',
      summary:
          'Agonists bind and activate receptors producing maximal or partial response. Competitive antagonists shift the dose-response curve to the right without lowering Emax.',
      simpleExplanation:
          'An agonist is a key that unlocks and turns the engine on. An antagonist jams the keyhole so nothing else can get in.',
      keyConcepts: [
        'Efficacy vs Potency',
        'Competitive vs Non-competitive inhibition',
        'EC50 and IC50',
      ],
      progressPercentage: 75,
      isInSmartRecall: true,
    ),
    const TopicModel(
      id: 'top-102-2',
      chapterId: 'chap-102',
      documentId: 'doc-3',
      subjectId: 'sub-1',
      title: 'Therapeutic Index & Margin of Safety',
      summary:
          'Therapeutic Index (TI = TD50 / ED50) quantifies the relative safety margin between clinical efficacy and lethal or adverse toxicity.',
      simpleExplanation:
          'TI tells how safe a medicine is. A narrow margin means taking just two pills instead of one could make you very sick.',
      keyConcepts: [
        'TD50 / ED50',
        'Narrow therapeutic window drugs (Warfarin, Digoxin, Lithium)',
      ],
      progressPercentage: 45,
      isInSmartRecall: false,
    ),

    // chap-201
    const TopicModel(
      id: 'top-201-1',
      chapterId: 'chap-201',
      documentId: 'doc-1',
      subjectId: 'sub-2',
      title: 'Convolutional Neural Networks for Chest Radiographs',
      summary:
          'CNN architectures leverage localized kernel convolutions, max pooling, and transfer learning on ImageNet/CheXNet for pulmonary lesion classification.',
      simpleExplanation:
          'The computer slides small mathematical magnifying glasses over X-ray pictures to find shapes like tumors or pneumonia.',
      keyConcepts: [
        'Feature maps',
        'Transfer learning',
        'Grad-CAM saliency maps',
      ],
      progressPercentage: 80,
      isInSmartRecall: true,
    ),
    const TopicModel(
      id: 'top-201-2',
      chapterId: 'chap-201',
      documentId: 'doc-1',
      subjectId: 'sub-2',
      title: 'Clinical Transformers & EHR Processing',
      summary:
          'Attention-based Transformer architectures process longitudinal patient electronic health records to forecast adverse clinical events.',
      simpleExplanation:
          'Instead of reading word by word, the AI links patient symptoms across months using self-attention.',
      keyConcepts: [
        'Self-attention mechanism',
        'ClinicalBERT embeddings',
        'Temporal risk prediction',
      ],
      progressPercentage: 60,
      isInSmartRecall: false,
    ),
  ];

  @override
  Future<List<SubjectModel>> getSubjects() async {
    return List.unmodifiable(_subjects);
  }

  @override
  Future<SubjectModel?> getSubjectById(String id) async {
    try {
      return _subjects.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<SubjectModel> createSubject({
    required String name,
    String description = '',
    int colorValue = 0xFF3B82F6,
  }) async {
    final newSubject = SubjectModel(
      id: 'sub-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      description: description,
      colorValue: colorValue,
      documentCount: 0,
      progressPercentage: 0,
      createdAt: DateTime.now(),
    );
    _subjects.add(newSubject);
    return newSubject;
  }

  @override
  Future<SubjectModel> updateSubject(SubjectModel subject) async {
    final index = _subjects.indexWhere((s) => s.id == subject.id);
    if (index != -1) {
      _subjects[index] = subject;
      return subject;
    }
    return subject;
  }

  @override
  Future<void> deleteSubject(String subjectId) async {
    _subjects.removeWhere((s) => s.id == subjectId);
  }

  @override
  Future<List<ChapterModel>> getChaptersForDocument(String documentId) async {
    final matches = _chapters.where((c) => c.documentId == documentId).toList();
    if (matches.isNotEmpty) return matches;

    // Fallback demonstration chapters for newly uploaded or selected documents
    return [
      ChapterModel(
        id: 'chap-$documentId-1',
        documentId: documentId,
        subjectId: 'sub-1',
        chapterNumber: 1,
        title: 'Fundamental Principles & Overview',
        pageRange: 'pp. 1-25',
        topicCount: 2,
        progressPercentage: 35,
        isAiGenerated: true,
      ),
      ChapterModel(
        id: 'chap-$documentId-2',
        documentId: documentId,
        subjectId: 'sub-1',
        chapterNumber: 2,
        title: 'Core Methodologies & Applications',
        pageRange: 'pp. 26-58',
        topicCount: 2,
        progressPercentage: 10,
        isAiGenerated: true,
      ),
    ];
  }

  @override
  Future<ChapterModel?> getChapterById(String chapterId) async {
    try {
      return _chapters.firstWhere((c) => c.id == chapterId);
    } catch (_) {
      // Dynamic fallback
      return ChapterModel(
        id: chapterId,
        documentId: 'doc-1',
        subjectId: 'sub-1',
        chapterNumber: 1,
        title: 'Fundamental Principles & Overview',
        pageRange: 'pp. 1-25',
        topicCount: 2,
        progressPercentage: 50,
      );
    }
  }

  @override
  Future<List<TopicModel>> getTopicsForChapter(String chapterId) async {
    final matches = _topics.where((t) => t.chapterId == chapterId).toList();
    if (matches.isNotEmpty) return matches;

    return [
      TopicModel(
        id: 'top-$chapterId-1',
        chapterId: chapterId,
        documentId: 'doc-1',
        subjectId: 'sub-1',
        title: 'Core Concepts & Mechanisms',
        summary:
            'A structured breakdown of foundational mechanisms, clinical criteria, and primary formulas.',
        simpleExplanation:
            'A simplified overview breaking down difficult terms into plain English.',
        keyConcepts: const [
          'Primary definition',
          'Underlying mechanism',
          'Clinical significance',
        ],
        progressPercentage: 50,
        isInSmartRecall: false,
      ),
      TopicModel(
        id: 'top-$chapterId-2',
        chapterId: chapterId,
        documentId: 'doc-1',
        subjectId: 'sub-1',
        title: 'Practical Scenarios & Applications',
        summary:
            'Clinical and practical examples illustrating how theoretical concepts apply in practice.',
        simpleExplanation:
            'Real-world problems solved using the core principles covered in this chapter.',
        keyConcepts: const ['Diagnostic evaluation', 'Case study review'],
        progressPercentage: 20,
        isInSmartRecall: false,
      ),
    ];
  }

  @override
  Future<TopicModel?> getTopicById(String topicId) async {
    try {
      return _topics.firstWhere((t) => t.id == topicId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> toggleTopicSmartRecall(
    String topicId,
    bool inSmartRecall,
  ) async {
    final index = _topics.indexWhere((t) => t.id == topicId);
    if (index != -1) {
      _topics[index] = _topics[index].copyWith(isInSmartRecall: inSmartRecall);
    }
  }
}
