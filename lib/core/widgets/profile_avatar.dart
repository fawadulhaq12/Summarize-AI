import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    required this.url,
    required this.size,
  });

  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final initials = words
        .take(2)
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    final fallback = ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: colors.onPrimaryContainer,
            fontSize: size * .34,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
        ),
      ),
    );
    final source = url?.trim() ?? '';
    Widget image = fallback;
    if (source.startsWith('data:image/')) {
      try {
        image = Image.memory(
          Uri.parse(source).data!.contentAsBytes(),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
      } on FormatException {
        image = fallback;
      }
    } else if (source.startsWith('https://') || source.startsWith('http://')) {
      image = CachedNetworkImage(
        key: ValueKey(source),
        imageUrl: source,
        fit: BoxFit.cover,
        placeholder: (_, _) => ColoredBox(color: colors.primaryContainer),
        errorWidget: (_, _, _) => fallback,
      );
    }
    return SizedBox.square(
      dimension: size,
      child: ClipOval(child: image),
    );
  }
}
