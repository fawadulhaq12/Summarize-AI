import 'dart:async';
import '../../domain/models/concept_model.dart';
import '../../domain/repositories/concepts_repository.dart';

class MockConceptsRepository implements ConceptsRepository {
  @override
  Future<List<ConceptModel>> getConceptsForDocument(String documentId) async {
    await Future.delayed(const Duration(milliseconds: 150));

    if (documentId.contains('doc-2')) {
      // Cellular Biology
      return [
        const ConceptModel(
          id: 'c-bio-1',
          documentId: 'doc-2',
          title: 'Cellular Respiration & ATP Synthase',
          explanation:
              'A multi-stage metabolic pathway whereby glucose is systematically catabolized into carbon dioxide and water, releasing energy captured as ATP via oxidative phosphorylation across the mitochondrial matrix.',
          importance: ConceptImportance.high,
          sourcePage: 2,
          category: 'Bioenergetics',
        ),
        const ConceptModel(
          id: 'c-bio-2',
          documentId: 'doc-2',
          title: 'Central Dogma of Molecular Biology',
          explanation:
              'The fundamental biological framework describing directional genetic transcription from DNA into messenger RNA (mRNA) by RNA polymerase, followed by ribosomal translation into functional protein polypeptides.',
          importance: ConceptImportance.high,
          sourcePage: 5,
          category: 'Genetics',
        ),
        const ConceptModel(
          id: 'c-bio-3',
          documentId: 'doc-2',
          title: 'Phospholipid Bilayer Membrane Fluidity',
          explanation:
              'The amphipathic structural matrix containing hydrophobic fatty acid tails and hydrophilic phosphate heads that regulates selective cellular barrier transport and ion homeostasis.',
          importance: ConceptImportance.medium,
          sourcePage: 1,
          category: 'Cell Structure',
        ),
        const ConceptModel(
          id: 'c-bio-4',
          documentId: 'doc-2',
          title: 'Glycolysis Net Energy Yield',
          explanation:
              'An anaerobic cytosolic enzymatic sequence that splits one 6-carbon glucose molecule into two 3-carbon pyruvates, generating a net profit of 2 ATP and 2 NADH molecules.',
          importance: ConceptImportance.medium,
          sourcePage: 3,
          category: 'Metabolism',
        ),
        const ConceptModel(
          id: 'c-bio-5',
          documentId: 'doc-2',
          title: 'tRNA Anticodon Recognition',
          explanation:
              'The complementary base-pairing mechanism whereby transfer RNA molecules deliver specific amino acids corresponding to triplet mRNA codons during ribosome-mediated translation.',
          importance: ConceptImportance.low,
          sourcePage: 7,
          category: 'Translation',
        ),
      ];
    } else if (documentId.contains('doc-3')) {
      // Organic Chemistry
      return [
        const ConceptModel(
          id: 'c-chem-1',
          documentId: 'doc-3',
          title: 'SN1 Unimolecular Substitution',
          explanation:
              'A two-step nucleophilic substitution mechanism involving a rate-limiting carbocation intermediate. Governed by first-order kinetics and resulting in racemization of chiral centers.',
          importance: ConceptImportance.high,
          sourcePage: 8,
          category: 'Reaction Mechanisms',
        ),
        const ConceptModel(
          id: 'c-chem-2',
          documentId: 'doc-3',
          title: 'SN2 Concerted Walden Inversion',
          explanation:
              'A one-step bimolecular substitution where the incoming nucleophile attacks from the backside simultaneously with leaving group departure, causing a stereochemical inversion.',
          importance: ConceptImportance.high,
          sourcePage: 9,
          category: 'Stereochemistry',
        ),
        const ConceptModel(
          id: 'c-chem-3',
          documentId: 'doc-3',
          title: 'Markovnikov Electrophilic Addition',
          explanation:
              'A regiochemical rule stating that when HX adds to an asymmetrical alkene, the proton attaches to the carbon atom already bonded to more hydrogen atoms, forming the more stable carbocation.',
          importance: ConceptImportance.medium,
          sourcePage: 4,
          category: 'Alkenes',
        ),
      ];
    }

    // Default / ML Foundations
    return [
      const ConceptModel(
        id: 'c-ml-1',
        documentId: 'doc-1',
        title: 'Empirical Risk Minimization (ERM)',
        explanation:
            'A statistical learning principle where optimal model parameters are computed by minimizing average loss over a known training set, approximating true population risk under independent and identically distributed (i.i.d.) assumptions.',
        importance: ConceptImportance.high,
        sourcePage: 2,
        category: 'Foundations',
      ),
      const ConceptModel(
        id: 'c-ml-2',
        documentId: 'doc-1',
        title: 'Gradient Descent & Learning Rate Dynamics',
        explanation:
            'An iterative first-order optimization algorithm that steps weights in the negative gradient direction of the loss function. The learning rate alpha controls convergence speed and stability near local minima.',
        importance: ConceptImportance.high,
        sourcePage: 3,
        category: 'Optimization',
      ),
      const ConceptModel(
        id: 'c-ml-3',
        documentId: 'doc-1',
        title: 'Non-linear Activation Functions (ReLU)',
        explanation:
            'Element-wise mathematical transformations (e.g. max(0, x)) applied at each neuron. Without non-linearities, any deep multi-layer neural network collapses into an equivalent single-layer linear model.',
        importance: ConceptImportance.high,
        sourcePage: 5,
        category: 'Architectures',
      ),
      const ConceptModel(
        id: 'c-ml-4',
        documentId: 'doc-1',
        title: 'Overfitting & L2 Weight Regularization',
        explanation:
            'The phenomenon where a high-capacity model memorizes training noise rather than true underlying functions. L2 weight decay regularizes training by adding quadratic parameter penalties to the objective loss.',
        importance: ConceptImportance.medium,
        sourcePage: 7,
        category: 'Regularization',
      ),
      const ConceptModel(
        id: 'c-ml-5',
        documentId: 'doc-1',
        title: 'Dropout Stochastic Regularization',
        explanation:
            'A regularization technique where random neuron activations are set to zero with probability p during training passes, preventing co-adaptation of features across layers.',
        importance: ConceptImportance.medium,
        sourcePage: 8,
        category: 'Regularization',
      ),
      const ConceptModel(
        id: 'c-ml-6',
        documentId: 'doc-1',
        title: 'Cross-Entropy Loss for Classification',
        explanation:
            'A loss metric measuring divergence between predicted probability distributions and true categorical labels. Formally equivalent to negative log-likelihood under multinomial distribution.',
        importance: ConceptImportance.low,
        sourcePage: 3,
        category: 'Loss Functions',
      ),
    ];
  }
}
