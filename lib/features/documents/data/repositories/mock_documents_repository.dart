import 'dart:async';
import '../../domain/models/document_model.dart';
import '../../domain/models/upload_file_info.dart';
import '../../domain/repositories/documents_repository.dart';

class MockDocumentsRepository implements DocumentsRepository {
  final List<DocumentModel> _documents = [
    DocumentModel(
      id: 'doc-1',
      title: 'Machine Learning Foundations.pdf',
      type: DocumentType.pdf,
      sizeBytes: 2450000,
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      pageCount: 12,
      status: DocumentStatus.ready,
      isDemo: true,
      extractedText:
          '''# Machine Learning Foundations: Supervised Learning & Neural Architectures

## Chapter 1: Foundations of Statistical Learning
Machine Learning (ML) is a branch of artificial intelligence focused on building algorithms that learn patterns from empirical data rather than relying exclusively on explicit programming instructions. In supervised learning, our objective is to approximate an unknown mapping function f: X -> Y, given an observed dataset D = {(x_i, y_i)} where x_i represents feature vectors in R^d and y_i represents ground-truth labels.

### 1.1 Objective Functions & Empirical Risk Minimization
To train an estimator f_theta parameterized by weights theta, we formulate an empirical risk minimization (ERM) problem using a loss function L(f_theta(x), y). For regression, the mean squared error (MSE) is commonly used:
MSE = (1/N) * sum_{i=1}^N (y_i - f_theta(x_i))^2

For classification across C discrete classes, categorical cross-entropy loss provides maximum likelihood estimation:
CrossEntropy = - sum_{c=1}^C y_c * log(p_c)

### 1.2 Gradient Descent Optimization
Optimization of the objective function J(theta) is conducted via first-order gradient descent:
theta_{t+1} = theta_t - alpha * nabla_theta J(theta_t)
where alpha is the learning rate hyperparameter. In Stochastic Gradient Descent (SGD) and adaptive variants such as Adam (Adaptive Moment Estimation), exponential moving averages of gradients and squared gradients adjust individual parameter updates.

## Chapter 2: Deep Artificial Neural Networks
Deep learning leverages hierarchical feature extraction across layered compositions of non-linear affine transformations:
h^{(l)} = sigma(W^{(l)} * h^{(l-1)} + b^{(l)})

Here W represents weight matrices, b denotes bias vectors, and sigma is an element-wise activation function such as ReLU (Rectified Linear Unit), GeLU, or Leaky ReLU. Without non-linear activations, multi-layer networks collapse mathematically into single linear transformations.

### 2.1 Overfitting and Regularization
Overfitting occurs when an over-parameterized model memorizes high-frequency noise in training samples, failing to generalize to unseen evaluation sets. Key regularization techniques include:
- L2 Regularization (Ridge / Weight Decay): Penalizes large parameter norms.
- Dropout: Randomly deactivates neurons during forward propagation with probability p.
- Early Stopping: Halts training when validation loss stops improving.
''',
    ),
    DocumentModel(
      id: 'doc-2',
      title: 'Cellular Biology & Genetics.docx',
      type: DocumentType.docx,
      sizeBytes: 1150000,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      pageCount: 8,
      status: DocumentStatus.ready,
      isDemo: true,
      extractedText:
          '''# Cellular Biology & Genetics: Principles of Molecular Inheritance

## Section 1: The Eukaryotic Cell Architecture
Eukaryotic organisms are characterized by membrane-bound intracellular organelles that compartmentalize biochemical pathways. The cell membrane consists of an amphipathic phospholipid bilayer embedded with integral and peripheral proteins that regulate transport, signal transduction, and structural integrity.

### 1.1 Cellular Respiration and ATP Generation
Mitochondria generate cellular energy in the form of Adenosine Triphosphate (ATP) through three linked phases:
1. Glycolysis (occurring in the cytosol): Converts glucose into two pyruvate molecules, yielding a net 2 ATP and 2 NADH.
2. The Citric Acid (Krebs) Cycle (mitochondrial matrix): Oxidizes acetyl-CoA into carbon dioxide, producing electron carriers (NADH, FADH2).
3. Oxidative Phosphorylation: The electron transport chain pumps protons across the inner mitochondrial membrane, generating an electrochemical gradient that drives ATP synthase to produce ~30-32 ATP per glucose molecule.

## Section 2: DNA Replication & Molecular Genetics
Deoxyribonucleic acid (DNA) stores genetic hereditary instructions as an anti-parallel double helix composed of adenine, thymine, cytosine, and guanine nucleotide bases. Semi-conservative replication is orchestrated by DNA helicase, primase, DNA polymerase III, and DNA ligase.

### 2.1 Protein Synthesis: Transcription & Translation
Central Dogma dictates the flow of genetic information: DNA -> mRNA -> Protein.
- Transcription: RNA Polymerase II synthesizes precursor messenger RNA from template DNA inside the nucleus.
- Translation: In the ribosomes, transfer RNA (tRNA) anticodons read mRNA codons to assemble polypeptide chains.
''',
    ),
    DocumentModel(
      id: 'doc-3',
      title: 'Organic Chemistry Reactions.txt',
      type: DocumentType.txt,
      sizeBytes: 320000,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      pageCount: 15,
      status: DocumentStatus.ready,
      isDemo: true,
      extractedText:
          '''ORGANIC CHEMISTRY STUDY NOTES: HYDROCARBONS & REACTION MECHANISMS

============================================================
1. FUNCTIONAL GROUPS AND NOMENCLATURE
============================================================
Organic molecules are categorized by functional groups that dictate their physical properties and chemical reactivity:
- Alkanes (C-C single bonds): Saturated hydrocarbons, unreactive except combustion and free-radical halogenation.
- Alkenes (C=C double bonds): Unsaturated, undergo electrophilic addition (Markovnikov's rule).
- Alcohols (-OH): Polar, hydrogen-bonding, undergo oxidation to aldehydes, ketones, or carboxylic acids.
- Carbonyls (C=O): Electrophilic carbon center susceptible to nucleophilic addition.

============================================================
2. NUCLEOPHILIC SUBSTITUTION MECHANISMS
============================================================
Nucleophilic substitutions occur via two principal competitive pathways:
SN1 Mechanism:
- Two-step unimolecular kinetics: Rate = k[Substrate]
- Favored by tertiary carbocation intermediates and polar protic solvents.
- Results in carbocation rearrangement and racemic stereochemical mixture.

SN2 Mechanism:
- One-step bimolecular concerted kinetics: Rate = k[Substrate][Nucleophile]
- Favored by primary carbons, strong nucleophiles, and polar aprotic solvents.
- Results in complete stereochemical Walden inversion of configuration.
''',
    ),
    DocumentModel(
      id: 'doc-4',
      title: 'Modern World History.pdf',
      type: DocumentType.pdf,
      sizeBytes: 3800000,
      createdAt: DateTime.now().subtract(const Duration(days: 7)),
      pageCount: 20,
      status: DocumentStatus.ready,
      isDemo: true,
      extractedText:
          '''# Modern World History: Technological Revolutions and Global Systems

## Chapter 1: The Industrial Revolution
Beginning in Britain during the mid-18th century, the transition from agrarian economies to mechanized manufacturing reshaped human civilization. Key drivers included the mechanization of textiles, coal-fired steam engines pioneered by James Watt, and expansion of iron smelting techniques.

### 1.1 Social and Demographic Transformations
Urbanization accelerated as agricultural workers migrated to industrial centers. New socioeconomic classes emerged: the industrial bourgeoisie and the urban working proletariat. Labor reform acts and early trade unionism arose to address factory safety and working hours.

## Chapter 2: The Age of Empire and Diplomacy
Global trade routes catalyzed geopolitical rivalries leading to the alliance systems of the late 19th and early 20th centuries. The balance of power doctrine sought to prevent singular European hegemony, culminating in systemic shifts after 1914.
''',
    ),
    DocumentModel(
      id: 'doc-5',
      title: 'AI Ethics & Algorithmic Fairness.pdf',
      type: DocumentType.pdf,
      sizeBytes: 4200000,
      createdAt: DateTime.now().subtract(const Duration(days: 12)),
      pageCount: 18,
      status: DocumentStatus.ready,
      isDemo: true,
      extractedText:
          '''# AI Ethics & Algorithmic Fairness: Governance in Automated Systems

## 1. Introduction to Machine Learning Fairness
As predictive machine learning models are deployed in high-stakes domains—including loan underwriting, healthcare diagnostics, and automated hiring—algorithmic bias has become a critical governance priority. Bias can emerge from historical disparities in training data, sample selection bias, or unmodeled confounders.

### 1.1 Mathematical Formulations of Fairness
- Demographic Parity: P(Y_hat = 1 | A = 0) = P(Y_hat = 1 | A = 1)
- Equalized Odds: Equal true positive and false positive rates across protected attribute classes.
- Predictive Parity: Equal positive predictive value across groups.
''',
    ),
    DocumentModel(
      id: 'doc-6',
      title: 'Data Structures & Algorithms.docx',
      type: DocumentType.docx,
      sizeBytes: 850000,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
      pageCount: 10,
      status: DocumentStatus.ready,
      isDemo: true,
      extractedText: '''# Data Structures and Computational Complexity

## 1. Asymptotic Complexity and Big-O Notation
Asymptotic analysis quantifies algorithm efficiency as input size N scales towards infinity:
- O(1): Constant time operations (Hash table lookups).
- O(log N): Logarithmic time (Binary search).
- O(N): Linear traversal.
- O(N log N): Optimal comparison-based sorting (MergeSort, QuickSort average case).
- O(N^2): Quadratic algorithms (BubbleSort, SelectionSort).

## 2. Tree and Graph Structures
- Balanced Search Trees (AVL, Red-Black Trees): Guarantee O(log N) search, insertion, and deletion.
- Graph Traversals: Breadth-First Search (BFS) computes shortest paths in unweighted graphs; Depth-First Search (DFS) identifies topological sorts and connected components.
''',
    ),
  ];

  final Map<String, StreamController<DocumentStatus>> _processingControllers =
      {};

  @override
  Future<List<DocumentModel>> getDocuments() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return List.unmodifiable(_documents);
  }

  @override
  Future<DocumentModel?> getDocumentById(String id) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final index = _documents.indexWhere((doc) => doc.id == id);
    if (index != -1) {
      return _documents[index];
    }
    return null;
  }

  @override
  Future<DocumentModel> uploadDocument(UploadFileInfo file) async {
    await Future.delayed(const Duration(milliseconds: 200));

    DocumentType docType;
    switch (file.extension.toLowerCase()) {
      case 'docx':
        docType = DocumentType.docx;
        break;
      case 'txt':
        docType = DocumentType.txt;
        break;
      case 'pdf':
      default:
        docType = DocumentType.pdf;
        break;
    }

    final newDoc = DocumentModel(
      id: 'doc-${DateTime.now().millisecondsSinceEpoch}',
      title: file.name,
      type: docType,
      sizeBytes: file.sizeBytes,
      createdAt: DateTime.now(),
      pageCount: docType == DocumentType.pdf
          ? 6
          : (docType == DocumentType.docx ? 4 : 8),
      status: DocumentStatus.uploading,
      filePath: file.path,
      extractedText: file.bytes != null
          ? String.fromCharCodes(file.bytes!.take(1000))
          : 'Extracted content for ${file.name}.\n\nThis document was uploaded as a demo file and parsed locally by RecallAI.',
      isDemo: true,
    );

    _documents.insert(0, newDoc);
    return newDoc;
  }

  @override
  Stream<DocumentStatus> processDocumentStream(String documentId) {
    if (_processingControllers.containsKey(documentId)) {
      _processingControllers[documentId]?.close();
    }

    final controller = StreamController<DocumentStatus>.broadcast();
    _processingControllers[documentId] = controller;

    // Simulate multi-stage background processing
    Timer(const Duration(milliseconds: 600), () {
      if (!controller.isClosed) {
        _updateDocumentStatus(documentId, DocumentStatus.uploading);
        controller.add(DocumentStatus.uploading);
      }
    });

    Timer(const Duration(milliseconds: 1600), () {
      if (!controller.isClosed) {
        _updateDocumentStatus(documentId, DocumentStatus.extracting);
        controller.add(DocumentStatus.extracting);
      }
    });

    Timer(const Duration(milliseconds: 2800), () {
      if (!controller.isClosed) {
        _updateDocumentStatus(documentId, DocumentStatus.indexing);
        controller.add(DocumentStatus.indexing);
      }
    });

    Timer(const Duration(milliseconds: 4000), () {
      if (!controller.isClosed) {
        _updateDocumentStatus(documentId, DocumentStatus.ready);
        controller.add(DocumentStatus.ready);
        controller.close();
      }
    });

    return controller.stream;
  }

  void _updateDocumentStatus(String documentId, DocumentStatus status) {
    final index = _documents.indexWhere((d) => d.id == documentId);
    if (index != -1) {
      _documents[index] = _documents[index].copyWith(status: status);
    }
  }

  @override
  Future<void> retryProcessing(String documentId) async {
    await Future.delayed(const Duration(milliseconds: 150));
    _updateDocumentStatus(documentId, DocumentStatus.pending);
    processDocumentStream(documentId);
  }

  @override
  Future<void> cancelProcessing(String documentId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    if (_processingControllers.containsKey(documentId)) {
      _processingControllers[documentId]?.add(DocumentStatus.cancelled);
      _processingControllers[documentId]?.close();
      _processingControllers.remove(documentId);
    }
    _updateDocumentStatus(documentId, DocumentStatus.cancelled);
  }

  @override
  Future<void> renameDocument(String id, String newTitle) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final index = _documents.indexWhere((doc) => doc.id == id);
    if (index != -1) {
      _documents[index] = _documents[index].copyWith(title: newTitle);
    }
  }

  @override
  Future<void> deleteDocument(String id) async {
    await Future.delayed(const Duration(milliseconds: 100));
    _documents.removeWhere((doc) => doc.id == id);
  }
}
