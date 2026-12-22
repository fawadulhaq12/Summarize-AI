import 'package:flutter/widgets.dart';

/// The approved app mark. Use beside the live text title to preserve typography.
class AppBrandMark extends StatelessWidget {
  const AppBrandMark({super.key, required this.size});

  static const asset = 'assets/branding/logo-mark.png';
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}
