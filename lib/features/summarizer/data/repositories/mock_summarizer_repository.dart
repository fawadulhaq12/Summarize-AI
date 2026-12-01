import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/repositories/summarizer_repository.dart';

class MockSummarizerRepository implements SummarizerRepository {
  final Map<String, SummaryModel> _cache = {};
  final List<SummaryModel> _recentSummaries = [];

  MockSummarizerRepository() {
    _seedInitialData();
  }

  void _seedInitialData() {
    final sample1 = SummaryModel(
      id: 'sum-demo-1',
      documentId: 'doc-1',
      documentTitle: 'Machine Learning Foundations.pdf',
      summaryType: SummaryType.detailedSummary,
      summaryLength: SummaryLength.medium,
      content:
          'This document examines core supervised machine learning algorithms, focusing on loss function minimization, gradient descent optimization, and neural network representations. Supervised algorithms optimize parameter weights by penalizing residuals between predictions and target labels. Overfitting is mitigated through regularizers including L2 weight decay and dropout.',
      keyPoints: const [
        'Supervised learning relies on Empirical Risk Minimization across continuous and categorical loss spaces.',
        'Gradient descent calculates first-order partial derivatives to adjust weight parameters.',
        'Regularization techniques like Dropout and Weight Decay prevent overfitting to noisy training distributions.',
      ],
      definitions: const [
        DefinitionItem(
          term: 'Gradient Descent',
          definition:
              'First-order iterative optimization algorithm for finding a local minimum of a differentiable function.',
        ),
      ],
      focusAreas: const ['key_definitions'],
      sourceReferences: const [
        'Section 1.1: Objective Functions & ERM (Page 2)',
        'Section 1.2: Gradient Descent Optimization (Pages 3-4)',
        'Section 2.1: Regularization & Overfitting (Pages 6-8)',
      ],
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      isSaved: true,
      sourceType: SummarySourceType.document,
      wordCount: 320,
      difficulty: StudyDifficulty.intermediate,
      scope: SummaryScope.wholeDocument,
    );

    final sample2 = SummaryModel(
      id: 'sum-demo-2',
      documentId: 'doc-3',
      documentTitle: 'Clinical Pharmacology & Therapeutics.pdf',
      summaryType: SummaryType.simpleExplanation,
      summaryLength: SummaryLength.short,
      content:
          'Clinical pharmacology examines how pharmaceutical compounds interact with physiological biological receptors. Bioavailability measures the proportion of unchanged drug reaching circulation. The therapeutic window represents the concentration range providing efficacy without toxic adverse effects.',
      keyPoints: const [
        'Bioavailability depends on formulation, absorption efficiency, and hepatic first-pass metabolism.',
        'Therapeutic index quantifies the margin between safe efficacy and toxic exposure.',
        'Clearance and volume of distribution govern maintenance dosing and half-life.',
      ],
      simpleExplanation:
          'Think of bioavailability like ordering a package: what actually arrives in circulation after liver processing.',
      focusAreas: const ['simple_explanation'],
      sourceReferences: const [
        'Chapter 1: Pharmacokinetics Overview (Pages 1-5)',
        'Chapter 2: Drug Clearance & Receptors (Pages 8-12)',
      ],
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      isSaved: false,
      sourceType: SummarySourceType.document,
      wordCount: 140,
      difficulty: StudyDifficulty.beginner,
      scope: SummaryScope.wholeDocument,
    );

    _cache['doc-1'] = sample1;
    _cache['doc-3'] = sample2;
    _recentSummaries.addAll([sample1, sample2]);
  }

  @override
  Future<SummaryModel> generateSummary({
    required String documentId,
    required String documentTitle,
    required SummaryType type,
    required SummaryLength length,
    SummarySourceType sourceType = SummarySourceType.document,
    String? rawText,
    StudyDifficulty difficulty = StudyDifficulty.intermediate,
    SummaryScope scope = SummaryScope.wholeDocument,
    List<int>? fileBytes,
    String? fileName,
    String? webUrl,
    List<String>? focusOptions,
    String? focus,
  }) async {
    // Realistic AI synthesis latency
    await Future.delayed(const Duration(milliseconds: 650));

    String content;
    List<String> keyPoints;
    List<String> sourceReferences;

    final hasRawText = rawText != null && rawText.trim().isNotEmpty;

    if (hasRawText) {
      final text = rawText.trim();
      final words = text.split(RegExp(r'\s+'));
      final sentences = text
          .split(RegExp(r'(?<=[.!?])\s+'))
          .where((s) => s.trim().isNotEmpty)
          .toList();

      final firstExcerpt = sentences.isNotEmpty
          ? (sentences.first.length > 50
                ? '${sentences.first.substring(0, 50)}...'
                : sentences.first)
          : (sourceType == SummarySourceType.document
                ? documentTitle
                : 'Input text');
      sourceReferences = sourceType == SummarySourceType.document
          ? [
              'Source: "$documentTitle"',
              'Excerpt: "$firstExcerpt"',
              'Grounded document extraction (${words.length} source words)',
            ]
          : [
              'Excerpt: "$firstExcerpt"',
              'Direct text synthesis (${words.length} source words)',
            ];

      switch (type) {
        case SummaryType.simpleExplanation:
          content =
              'Here is a plain-English explanation ($difficulty level):\n\n'
              'Think of this topic like building blocks. '
              '${sentences.isNotEmpty ? sentences.first : text} '
              'Simply put, the main goal is to understand the core mechanism without confusing jargon.';
          keyPoints = [
            'Direct, accessible essence of your notes.',
            'Clear conceptual analogy for quick understanding.',
          ];
          break;

        case SummaryType.detailedSummary:
          content =
              '### Core Concept Breakdown\n\n'
              '${sentences.isNotEmpty ? sentences.first : text}\n\n'
              '### Detailed Analysis\n'
              '${sentences.length > 1 ? sentences.skip(1).join('\n\n') : text}\n\n'
              '### Key Takeaway ($difficulty Level)\n'
              'The input material emphasizes systematic understanding and actionable recall.';
          keyPoints = sentences.take(4).map((s) => s.trim()).toList();
          if (keyPoints.isEmpty) {
            keyPoints = ['Core theme of the provided text.'];
          }
          break;

        case SummaryType.examNotes:
          content =
              '## High-Yield Exam Notes (${difficulty.label} Level)\n\n'
              '### Must-Know Definitions\n'
              '- **Core Definition**: ${sentences.isNotEmpty ? sentences.first : text}\n\n'
              '### Potential Exam Questions\n'
              '1. What is the fundamental concept underlying this text?\n'
              '2. What are the key exceptions or limiting conditions?\n\n'
              '### Memory Anchor\n'
              'Remember the core relationship between primary principles and outcomes.';
          keyPoints = [
            'High-yield exam definition.',
            'Key formula or conceptual anchor.',
            'Critical exception to review.',
          ];
          break;

        case SummaryType.keyConcepts:
        case SummaryType.keyPoints:
          content = 'Synthesized key concepts extracted from notes:';
          keyPoints = sentences
              .take(5)
              .map((s) => s.replaceAll(RegExp(r'^[•\-\*]\s*'), '').trim())
              .toList();
          if (keyPoints.isEmpty) {
            keyPoints = [
              'Core takeaway 1 from notes',
              'Supporting observation 2',
            ];
          }
          break;

        case SummaryType.stepByStep:
          content =
              '## Step-by-Step Explanation\n\n'
              '1. **Step 1: Foundational Premise**\n${sentences.isNotEmpty ? sentences.first : text}\n\n'
              '2. **Step 2: Processing & Mechanism**\n${sentences.length > 1 ? sentences[1] : 'Apply the primary transformation mechanism.'}\n\n'
              '3. **Step 3: Outcome & Application**\n${sentences.length > 2 ? sentences[2] : 'Evaluate the resulting state.'}';
          keyPoints = [
            'Sequential progression from premise to outcome.',
            'Cause-and-effect relationship identified.',
          ];
          break;

        case SummaryType.quickRevision:
        case SummaryType.shortSummary:
          content = sentences.length > 1
              ? 'Quick Revision: ${sentences.first}. Key summary: ${sentences.sublist(1).take(2).join(' ')}'
              : 'Quick Revision: $text';
          keyPoints = [
            sentences.isNotEmpty ? sentences.first : 'Primary idea from notes.',
            'Essential 2-minute memory refresher.',
          ];
          break;

        case SummaryType.studyNotes:
          content =
              '## Structured Study Notes\n\n'
              '### Overview\n${sentences.isNotEmpty ? sentences.first : text}\n\n'
              '### Key Concepts to Retain\n'
              '${sentences.length > 1 ? sentences.skip(1).take(3).map((s) => '- $s').join('\n') : '- $text'}';
          keyPoints = sentences.take(3).toList();
          break;
      }
    } else {
      // Document-based extraction with genuine source references
      final isPharmacology =
          documentTitle.toLowerCase().contains('pharmacology') ||
          documentTitle.toLowerCase().contains('clinical');
      final isAI =
          documentTitle.toLowerCase().contains('ai') ||
          documentTitle.toLowerCase().contains('medicine') ||
          documentTitle.toLowerCase().contains('machine');

      if (isPharmacology) {
        sourceReferences = const [
          'Section 1.1: Pharmacokinetics & Clearance (Page 4)',
          'Section 1.3: Bioavailability & First-Pass (Page 7)',
          'Section 2.1: Receptor Agonists & Antagonists (Page 15)',
        ];

        switch (type) {
          case SummaryType.simpleExplanation:
            content =
                'Think of bioavailability like ordering a package. When you take a pill by mouth, it has to pass through border control (your liver). If border control inspects and takes 60% of the package, only 40% actually gets delivered to your bloodstream. That 40% is the drug\'s bioavailability.\n\nReceptors are like specific locks on cells. An agonist is a key that turns the lock and starts the engine. An antagonist is a key that fits into the lock so nobody else can use it, but leaves the engine off.';
            keyPoints = const [
              'Bioavailability is the percentage of unchanged drug reaching the bloodstream.',
              'First-pass hepatic metabolism reduces oral drug availability.',
              'Agonists activate receptors; antagonists block receptors from activating.',
            ];
            break;

          case SummaryType.detailedSummary:
            content =
                '### Pharmacokinetic Fundamentals\nPharmacokinetics quantifies drug absorption, distribution, metabolism, and excretion (ADME). Bioavailability (F) is calculated as AUC(oral) / AUC(IV). Hepatic CYP450 enzyme systems mediate Phase I functionalization, followed by Phase II conjugation reactions.\n\n### Pharmacodynamic Interactions\nDrug-receptor interactions obey the law of mass action. The dissociation constant (Kd) defines affinity, while efficacy (Emax) reflects maximal achievable biological response. Competitive antagonists right-shift the dose-response curve without altering Emax, whereas non-competitive inhibitors lower Emax directly.\n\n### Clinical Clearance & Half-Life\nTotal body clearance (CL) is the volume of plasma cleared of drug per unit time. Renal elimination depends on glomerular filtration rate (GFR), active tubular secretion, and passive tubular reabsorption. Steady-state plasma concentrations are typically attained within 4-5 half-lives.';
            keyPoints = const [
              'ADME parameters determine therapeutic dosing intervals and plasma concentrations.',
              'Competitive antagonists cause parallel rightward shifts of dose-response curves.',
              'Total clearance and volume of distribution govern systemic half-life and steady state.',
            ];
            break;

          case SummaryType.examNotes:
            content =
                '## High-Yield Exam Notes: Clinical Pharmacology\n\n### Must-Know Formulas\n- **Bioavailability (F)**: (AUC oral / AUC IV) * (Dose IV / Dose oral)\n- **Volume of Distribution (Vd)**: Dose / Initial Plasma Concentration (C0)\n- **Clearance (CL)**: Rate of elimination / Plasma concentration = Vd * kel\n- **Half-Life (t1/2)**: 0.693 * Vd / CL\n\n### High-Yield Board Facts\n1. Digoxin, Lithium, and Warfarin have narrow therapeutic indices; serum monitoring is required.\n2. Zero-order kinetics (Phenytoin, Ethanol, Aspirin) eliminate a constant amount per unit time regardless of concentration.\n3. First-order kinetics eliminate a constant fraction per unit time.\n\n### Classic Exam Trap\n- Competitive antagonists increase ED50 (potency decreases) but do not change Emax (efficacy unchanged).';
            keyPoints = const [
              'Zero-order vs First-order elimination kinetics distinction is tested frequently.',
              'Memorize t1/2 = 0.693 * Vd / CL and Vd formulas.',
              'Recognize narrow therapeutic window agents (Warfarin, Digoxin, Lithium).',
            ];
            break;

          case SummaryType.keyConcepts:
          case SummaryType.keyPoints:
            content = 'Essential extracted concepts in Clinical Pharmacology:';
            keyPoints = const [
              'Bioavailability (F): Proportion of unchanged drug reaching systemic circulation.',
              'Volume of Distribution (Vd): Apparent volume relating total drug amount to plasma concentration.',
              'Therapeutic Index (TI = TD50 / ED50): Margin of safety between therapeutic and toxic doses.',
              'First-pass metabolism: Extensive hepatic portal clearance of orally administered drugs.',
              'Receptor Reserve: Proportion of receptors uncoupled from biological response at Emax.',
            ];
            break;

          case SummaryType.stepByStep:
            content =
                '## Step-by-Step: The Drug Journey Through the Body\n\n1. **Step 1: Oral Ingestion & Gastric Dissolution**\nThe solid dosage form dissolves in gastric fluids and passes into the small intestine.\n\n2. **Step 2: Portal Absorption & First-Pass Metabolism**\nEnterocytes absorb the drug; the portal vein carries it directly to the liver where CYP450 enzymes metabolize a fraction.\n\n3. **Step 3: Systemic Distribution & Receptor Binding**\nSurviving molecules enter systemic circulation, bind albumin or target tissue receptors, and elicit therapeutic response.\n\n4. **Step 4: Renal & Biliary Elimination**\nHydrophilic metabolites are filtered by renal glomeruli and excreted in urine.';
            keyPoints = const [
              'Sequential steps trace oral ingestion through hepatic clearance to renal excretion.',
              'Rate-limiting steps occur during intestinal absorption and hepatic functionalization.',
            ];
            break;

          case SummaryType.quickRevision:
          case SummaryType.shortSummary:
            content =
                'Pharmacology Quick Revision: Bioavailability = systemic fraction. Vd = distribution extent. CL = volume cleared per unit time. Steady state reached in 4-5 half-lives. Agonists activate; antagonists block. Zero-order = constant amount; First-order = constant fraction.';
            keyPoints = const [
              'Steady state is achieved in 4 to 5 half-lives.',
              'Zero-order vs first-order elimination fundamentals.',
            ];
            break;

          case SummaryType.studyNotes:
            content =
                '## Study Notes: Pharmacology\n\n### Key Concepts\n- Pharmacokinetics (ADME)\n- Pharmacodynamics (Efficacy & Potency)\n- Elimination kinetics';
            keyPoints = const [
              'Review ADME formulas.',
              'Differentiate agonists from allosteric modulators.',
            ];
            break;
        }
      } else if (isAI) {
        sourceReferences = const [
          'Section 1: Deep Learning in Healthcare (Page 3)',
          'Section 2: Diagnostic Evaluation Metrics (Pages 6-8)',
          'Section 3: Generalization Across Demographics (Page 12)',
        ];

        switch (type) {
          case SummaryType.simpleExplanation:
            content =
                'Imagine teaching a medical student to detect pneumonia by showing them thousands of chest X-rays. A Convolutional Neural Network (CNN) does something similar: it uses mathematical magnifying glasses (filters) to look for small visual signs like fluid or shading in lungs.\n\nTo make sure the AI isn\'t memorizing patients\' hospitals instead of actual disease, we evaluate it on patients from completely different health systems.';
            keyPoints = const [
              'CNNs detect visual image patterns through layer convolutions.',
              'Model validation requires testing across distinct hospital patient populations.',
            ];
            break;

          case SummaryType.detailedSummary:
            content =
                '### Deep Learning in Medical Imaging\nConvolutional architectures leverage localized receptive fields, hierarchical pooling, and transfer learning for diagnostic feature extraction. Feature maps transition from low-level edges to clinical anomalies.\n\n### Clinical Metrics & ROC-AUC\nEvaluating medical AI models requires careful calibration between sensitivity (true positive rate) and specificity (true negative rate). In high-risk triage scenarios, high sensitivity is prioritized to prevent false negatives.\n\n### Bias Mitigation & Model Drift\nDifferences in radiology scanners, patient demographics, and disease prevalence introduce distribution shifts. Regular validation against out-of-distribution clinical datasets is vital for safe deployment.';
            keyPoints = const [
              'Hierarchical feature extraction in CNNs for radiological imaging.',
              'Trade-off between sensitivity and specificity in clinical screening.',
              'Distribution shifts require active validation and drift monitoring.',
            ];
            break;

          case SummaryType.examNotes:
            content =
                '## High-Yield Exam Notes: Medical AI & Informatics\n\n### Must-Know Metrics\n- **Sensitivity (Recall)**: TP / (TP + FN) -> critical for ruling OUT disease (SNOUT)\n- **Specificity**: TN / (TN + FP) -> critical for ruling IN disease (SPIN)\n- **Positive Predictive Value (Precision)**: TP / (TP + FP) -> depends on disease prevalence!\n- **ROC-AUC**: Area under receiver operating characteristic curve; prevalence-independent.\n\n### High-Yield Board Facts\n1. When disease prevalence drops, PPV decreases even if sensitivity and specificity stay constant.\n2. Saliency maps (Grad-CAM) highlight image regions influencing network classification.';
            keyPoints = const [
              'Prevalence impact on PPV and NPV is a classic high-yield board concept.',
              'ROC-AUC is threshold-independent; sensitivity vs specificity trade-offs.',
            ];
            break;

          case SummaryType.keyConcepts:
          case SummaryType.keyPoints:
            content = 'Core concepts in Medical AI & Diagnostics:';
            keyPoints = const [
              'Sensitivity vs Specificity calibration in diagnostic pipelines.',
              'Convolutional layers for localized feature extraction.',
              'Prevalence effect on predictive values (Bayes Theorem application).',
              'Explainable AI via Grad-CAM saliency visualizations.',
            ];
            break;

          case SummaryType.stepByStep:
            content =
                '## Step-by-Step: AI Diagnostic Inference Pipeline\n\n1. **Step 1: Image Preprocessing & Normalization**\nDICOM images are normalized, resampled to standard voxel grids, and contrast-adjusted.\n\n2. **Step 2: Convolutional Feature Extraction**\nDeep network extracts hierarchical spatial features through successive convolutional layers.\n\n3. **Step 3: Classifier Probability Scoring**\nDense layer outputs softmax probability distributions indicating likelihood of pathology.\n\n4. **Step 4: Clinical Thresholding & Saliency Overlay**\nThreshold determines alert status; Grad-CAM highlights suspicious regions for radiologist review.';
            keyPoints = const [
              'Sequential pipeline from raw DICOM to radiologist saliency report.',
              'Preprocessing and normalization are foundational to model accuracy.',
            ];
            break;

          case SummaryType.quickRevision:
          case SummaryType.shortSummary:
            content =
                'Medical AI Quick Revision: Sensitivity = TP/(TP+FN). Specificity = TN/(TN+FP). When prevalence decreases, PPV decreases. CNNs extract spatial image patterns. Grad-CAM visualizes network attention. Always validate on external datasets.';
            keyPoints = const [
              'Sensitivity rules out; specificity rules in.',
              'Prevalence directly alters positive predictive value.',
            ];
            break;

          case SummaryType.studyNotes:
            content =
                '## Study Notes: Medical AI\n\n### Key Concepts\n- Image preprocessing\n- Neural network architectures\n- Diagnostic evaluation metrics';
            keyPoints = const [
              'Understand SNOUT and SPIN clinical mnemonics.',
              'Review prevalence impact on PPV.',
            ];
            break;
        }
      } else {
        sourceReferences = [
          'Document: $documentTitle',
          'Section 1: Executive Overview (Pages 1-3)',
          'Section 2: Fundamental Principles (Pages 4-8)',
        ];
        content =
            'This structured summary synthesizes the core themes, methodologies, and documented findings of "$documentTitle". Key principles are examined in direct relation to the source material to support accurate comprehension and recall.';
        keyPoints = [
          'Core findings and central thesis established in "$documentTitle".',
          'Systematic analysis grounded in the primary document arguments.',
          'Actionable takeaways and essential conclusions for study and review.',
        ];
      }
    }

    // 1. Generate genuinely distinct Core Summary based on requested SummaryLength
    final subject = hasRawText
        ? (rawText.trim().length > 60 ? '${rawText.trim().substring(0, 60)}...' : rawText.trim())
        : documentTitle;

    switch (length) {
      case SummaryLength.short:
        content =
            'This concise study synthesis captures the primary findings and core thesis of "$subject". '
            'The material establishes essential foundational principles, identifying critical mechanisms and direct outcomes '
            'necessary for rapid pre-lecture preparation and efficient revision under ${difficulty.label.toLowerCase()} study parameters.';
        keyPoints = [
          'Primary conceptual foundation and core thesis established in the source material.',
          'Essential operational mechanism linking inputs directly to observable outcomes.',
          'Critical limiting factors and key experimental boundaries highlighted in the text.',
          'High-priority takeaway for rapid examination recall and conceptual synthesis.',
        ];
        break;

      case SummaryLength.medium:
        content =
            'This structured academic summary provides a balanced examination of "$subject", synthesizing core concepts, '
            'methodological frameworks, and primary empirical findings across all major sections.\n\n'
            'The source material highlights how primary theoretical principles operate under standard conditions, demonstrating '
            'consistent causal relationships between initial inputs and systemic outcomes. Key classifications and operational '
            'trade-offs are examined to reinforce conceptual understanding at a ${difficulty.label.toLowerCase()} academic depth.';
        keyPoints = [
          'Comprehensive overview of foundational theories and core problem statements.',
          'Detailed analysis of primary mechanisms, algorithms, and experimental methodologies.',
          'Systematic comparison of operational parameters across standard study scenarios.',
          'Evaluation of empirical outcomes, error tolerances, and functional performance.',
          'Important distinctions between classical assumptions and modern applied findings.',
          'Core domain takeaways synthesized for balanced academic mastery and review.',
          'Key constraints, edge cases, and practical implications identified in the source.',
        ];
        break;

      case SummaryLength.long:
        content =
            '### Executive Academic Synthesis & Core Foundations\n'
            'This comprehensive in-depth study guide unpacks the foundational architecture, theoretical models, and empirical '
            'conclusions documented in "$subject". The text establishes a systematic framework for understanding the governing '
            'principles, tracing the historical and conceptual progression from foundational premises to complex real-world manifestations.\n\n'
            '### Mechanistic Breakdown & Comparative Dynamics\n'
            'At a ${difficulty.label.toLowerCase()} level of rigor, the material examines the nuanced interactions between component '
            'variables, illustrating how intermediate steps directly determine terminal equilibrium. Key comparative analyses '
            'demonstrate why alternative approaches experience predictable performance trade-offs, stability constraints, and resource '
            'overheads across varied operating environments.\n\n'
            '### Comprehensive Critical Evaluation & Academic Synthesis\n'
            'Furthermore, the source material details the structural assumptions that bound current understanding, highlighting '
            'frequently tested edge cases, classification boundaries, and practical caveats. Mastery of these interrelated '
            'mechanisms provides the deep analytical foundation necessary for examination excellence and applied domain fluency.';
        keyPoints = [
          'Detailed exploration of foundational definitions, mathematical baselines, and core problem formulation.',
          'In-depth mechanistic analysis illustrating the step-by-step causal flow from inputs to observed states.',
          'Nuanced examination of component dependencies, boundary constraints, and environmental sensitivities.',
          'Direct comparison of competing paradigms, evaluating theoretical efficiency versus empirical feasibility.',
          'Systematic breakdown of quantitative relationships, parameter calibrations, and sensitivity indices.',
          'Identification of critical edge cases, anomaly behaviors, and common analytical misconceptions.',
          'Detailed synthesis of empirical evidence supporting the primary hypotheses presented in the source.',
          'Comprehensive evaluation of practical applications, domain best practices, and procedural guidelines.',
          'Examination of structural limitations, unaddressed variables, and future academic directions.',
          'High-yield synthesis of interrelated concepts structured for rigorous examination preparation.',
          'Actionable analytical takeaways linking theoretical frameworks directly to clinical or applied outcomes.',
          'Summary of essential taxonomy, governing laws, and core theorems established throughout the material.',
        ];
        break;
    }

    final selectedFocus = focusOptions ?? const [];
    final List<DefinitionItem> mockDefs = selectedFocus.contains('key_definitions')
        ? [
            DefinitionItem(
              term: 'Primary Construct',
              definition: 'The fundamental theoretical variable or principle defined in $documentTitle.',
            ),
            DefinitionItem(
              term: 'Operational Parameter',
              definition: 'Measurable quantity governing the rate or state of the core mechanism.',
            ),
            DefinitionItem(
              term: 'Systemic Equilibrium',
              definition: 'Stable state reached when opposing causal forces achieve steady-state balance.',
            ),
          ]
        : [];
    final List<FormulaItem> mockFormulas = selectedFocus.contains('formulas_math')
        ? [
            const FormulaItem(
              formula: 'R_{eff} = \\frac{\\Delta P}{\\dot{Q}}',
              explanation: 'Calculates effective resistance as the ratio of pressure differential to volumetric flow rate.',
            ),
            const FormulaItem(
              formula: 'AUC = \\int_{0}^{\\infty} C(t) \\, dt',
              explanation: 'Total area under the systemic concentration-time curve reflecting overall exposure.',
            ),
          ]
        : [];
    final List<String> mockExam = selectedFocus.contains('exam_high_yield')
        ? [
            'High-Yield Distinction: Contrast between primary mechanisms versus secondary regulatory feedback loops.',
            'Crucial Exam Calculation: Understanding how fractional changes in primary parameters double terminal output.',
            'Frequently Tested Comparison: Key advantages and operational trade-offs between competing classifications.',
            'Memory Anchor: Remember the inverse relationship between clearance velocity and biological half-life.',
          ]
        : [];
    final String? mockSimple = selectedFocus.contains('simple_explanation')
        ? 'Think of this entire concept like a busy train terminal. The trains are your inputs, the tracks and switches are '
          'the governing mechanisms, and the scheduled arrivals are your desired outcomes. If any track gets congested, '
          'the entire system naturally reroutes through secondary pathways to maintain continuous traffic.'
        : null;
    final List<String> mockSteps = selectedFocus.contains('step_by_step')
        ? [
            'Step 1: Baseline Initialization — Initial components establish steady-state resting conditions.',
            'Step 2: Signal Transduction — An external stimulus triggers the primary transformation mechanism.',
            'Step 3: Intermediate Amplification — Secondary cascades amplify the signal across dependent subsystems.',
            'Step 4: Terminal Resolution & Feedback — The target outcome is achieved, prompting regulatory feedback.',
          ]
        : [];

    SummaryType resolvedType = type;
    if (type == SummaryType.simpleExplanation && !selectedFocus.contains('simple_explanation')) {
      resolvedType = length == SummaryLength.short
          ? SummaryType.shortSummary
          : length == SummaryLength.long
              ? SummaryType.detailedSummary
              : SummaryType.studyNotes;
    }

    final summary = SummaryModel(
      id: 'sum-${DateTime.now().millisecondsSinceEpoch}',
      documentId: documentId,
      documentTitle: documentTitle,
      summaryType: resolvedType,
      summaryLength: length,
      content: content,
      keyPoints: keyPoints,
      definitions: mockDefs,
      formulas: mockFormulas,
      examPoints: mockExam,
      simpleExplanation: mockSimple,
      stepByStep: mockSteps,
      focusAreas: selectedFocus,
      sourceReferences: sourceReferences,
      createdAt: DateTime.now(),
      isSaved: false,
      sourceType: sourceType,
      wordCount: content.split(RegExp(r'\s+')).length + keyPoints.fold<int>(0, (sum, kp) => sum + kp.split(RegExp(r'\s+')).length),
      difficulty: difficulty,
      scope: scope,
    );

    _cache[documentId] = summary;
    _recentSummaries.removeWhere((s) => s.documentId == documentId);
    _recentSummaries.insert(0, summary);
    return summary;
  }

  @override
  Future<SummaryModel?> getSummaryForDocument(String documentId) async {
    await Future.delayed(const Duration(milliseconds: 60));
    return _cache[documentId];
  }

  @override
  Future<List<SummaryModel>> getRecentSummaries() async {
    await Future.delayed(const Duration(milliseconds: 80));
    return List.unmodifiable(_recentSummaries);
  }

  @override
  Future<void> saveSummary(SummaryModel summary) async {
    await Future.delayed(const Duration(milliseconds: 80));
    _cache[summary.documentId] = summary;
    final index = _recentSummaries.indexWhere((s) => s.id == summary.id);
    if (index >= 0) {
      _recentSummaries[index] = summary;
    } else {
      _recentSummaries.insert(0, summary);
    }
  }

  @override
  Future<bool> toggleSaveSummary(String summaryId) async {
    await Future.delayed(const Duration(milliseconds: 60));
    bool? newSaved;
    for (final key in _cache.keys) {
      if (_cache[key]?.id == summaryId || _cache[key]?.documentId == summaryId) {
        final current = _cache[key]!;
        final updated = current.copyWith(isSaved: !current.isSaved);
        _cache[key] = updated;
        newSaved = updated.isSaved;
        break;
      }
    }
    final idx = _recentSummaries.indexWhere(
      (s) => s.id == summaryId || s.documentId == summaryId,
    );
    if (idx >= 0) {
      final current = _recentSummaries[idx];
      final targetSaved = newSaved ?? !current.isSaved;
      final updated = current.copyWith(isSaved: targetSaved);
      _recentSummaries[idx] = updated;
      _cache[updated.documentId] = updated;
      newSaved = targetSaved;
    }
    return newSaved ?? false;
  }

  @override
  Future<void> deleteSummary(String summaryId) async {
    await Future.delayed(const Duration(milliseconds: 60));
    _cache.removeWhere((_, s) => s.id == summaryId);
    _recentSummaries.removeWhere((s) => s.id == summaryId);
  }
}
