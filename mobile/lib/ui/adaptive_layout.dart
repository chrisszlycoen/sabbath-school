import 'package:flutter/material.dart';

/// Natural-height cards use the available tablet width without clipping big text.
class AdaptiveTiles extends StatelessWidget {
  const AdaptiveTiles({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
      final columns = constraints.maxWidth >= (largeText ? 1500 : 1200)
          ? 3
          : constraints.maxWidth >= (largeText ? 900 : 700)
          ? 2
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 18) / columns;
      return Wrap(
        spacing: 18,
        runSpacing: 4,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
