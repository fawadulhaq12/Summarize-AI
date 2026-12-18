import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/models/flashcard_model.dart';

class FlashcardWidget extends StatefulWidget {
  final FlashcardModel card;
  final bool isFlipped;
  final VoidCallback onFlip;
  final VoidCallback onToggleBookmark;

  const FlashcardWidget({
    super.key,
    required this.card,
    required this.isFlipped,
    required this.onFlip,
    required this.onToggleBookmark,
  });

  @override
  State<FlashcardWidget> createState() => _FlashcardWidgetState();
}

class _FlashcardWidgetState extends State<FlashcardWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _animation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    if (widget.isFlipped) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant FlashcardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isFlipped != oldWidget.isFlipped) {
      if (widget.isFlipped) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final angle = _animation.value * pi;
        final isBack = angle > (pi / 2);

        return Transform(
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001) // 3D Perspective
            ..rotateY(angle),
          alignment: Alignment.center,
          child: GestureDetector(
            onTap: widget.onFlip,
            child: isBack
                ? Transform(
                    transform: Matrix4.identity()..rotateY(pi),
                    alignment: Alignment.center,
                    child: _buildCardContent(
                      isBack: true,
                      header: 'ANSWER / EXPLANATION',
                      headerColor: AppColors.of(context).success,
                      bodyText: widget.card.back,
                    ),
                  )
                : _buildCardContent(
                    isBack: false,
                    header: 'PROMPT / CONCEPT',
                    headerColor: AppColors.primary,
                    bodyText: widget.card.front,
                  ),
          ),
        );
      },
    );
  }

  Widget _buildCardContent({
    required bool isBack,
    required String header,
    required Color headerColor,
    required String bodyText,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 280, maxHeight: 380),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedLg,
        border: Border.all(
          color: isBack
              ? AppColors.of(context).success.withValues(alpha: 0.4)
              : AppColors.primary.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row with Concept Badge & Bookmark Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: headerColor.withValues(alpha: 0.12),
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: Text(
                      header,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: headerColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Row(
                children: [
                  if (widget.card.pageReference != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.of(context).background,
                        borderRadius: AppSpacing.roundedSm,
                        border: Border.all(color: AppColors.of(context).border),
                      ),
                      child: Text(
                        widget.card.pageReference!,
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.of(context).textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  IconButton(
                    icon: Icon(
                      widget.card.isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: widget.card.isBookmarked
                          ? AppColors.of(context).primaryAccent
                          : AppColors.of(context).textTertiary,
                    ),
                    onPressed: widget.onToggleBookmark,
                    tooltip: 'Bookmark Flashcard',
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ],
          ),

          const Spacer(),

          // Main Prompt / Answer Text
          Center(
            child: SingleChildScrollView(
              child: Text(
                bodyText,
                style: isBack
                    ? AppTypography.of(context).bodyLarge!.copyWith(
                        fontSize: 17,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      )
                    : AppTypography.of(context).titleLarge!.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                textAlign: TextAlign.center,
              ),
            ),
          ),

          const Spacer(),

          // Footer Hint
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.touch_app_outlined,
                size: 14,
                color: AppColors.of(context).textTertiary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  isBack
                      ? 'Tap card to review prompt'
                      : 'Tap card to reveal answer',
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(context).textTertiary,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
