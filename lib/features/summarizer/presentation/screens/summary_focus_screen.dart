import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';

class SummaryFocusScreen extends StatefulWidget {
  const SummaryFocusScreen({super.key, required this.initial});
  final List<bool> initial;

  @override
  State<SummaryFocusScreen> createState() => _SummaryFocusScreenState();
}

class _SummaryFocusScreenState extends State<SummaryFocusScreen> {
  late final List<bool> _selected = List.of(widget.initial);
  static const _options = [
    ('Key definitions', Icons.menu_book_outlined),
    ('Formulas & math', Icons.calculate_outlined),
    ('Exam key points', Icons.school_outlined),
    ('Simple explanation', Icons.description_outlined),
    ('Step-by-step explanation', Icons.stairs_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final accent = colors.primaryDarkAccent;
    final count = _selected.where((value) => value).length;
    return AppScaffold(
      backgroundColor: colors.surface,
      appBar: AppTransparentAppBar(
        title: 'Focus & concepts',
        iconColor: accent,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: AppButton(
            label: 'Apply · $count selected',
            height: 50,
            backgroundColor: accent,
            textColor: colors.isDark
                ? Theme.of(context).colorScheme.onPrimary
                : Colors.white,
            onPressed: () => Navigator.pop(context, List<bool>.of(_selected)),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        children: [
          Text(
            'Choose what to emphasize',
            style: type.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Select one or more options.',
            style: type.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 24),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: colors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _options.length; i++) ...[
                  if (i != 0) Divider(height: 1, color: colors.border),
                  Semantics(
                    checked: _selected[i],
                    child: ListTile(
                      minTileHeight: 64,
                      leading: Icon(_options[i].$2, size: 27, color: accent),
                      title: Text(_options[i].$1, style: type.titleMedium),
                      trailing: Icon(
                        _selected[i]
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 27,
                        color: _selected[i] ? accent : colors.borderFocus,
                      ),
                      onTap: () => setState(() => _selected[i] = !_selected[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => setState(
                () => _selected.fillRange(0, _selected.length, false),
              ),
              child: Text('Clear selection', style: TextStyle(color: accent)),
            ),
          ),
        ],
      ),
    );
  }
}
