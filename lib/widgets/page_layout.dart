import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

Widget heading(String title, String subtitle, Widget action) => Wrap(
  spacing: 24,
  runSpacing: 14,
  crossAxisAlignment: WrapCrossAlignment.center,
  alignment: WrapAlignment.spaceBetween,
  children: [
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 6),
        Text(subtitle, style: const TextStyle(color: muted)),
      ],
    ),
    action,
  ],
);

Widget sectionTitle(String label) => Text(
  label,
  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
);

Widget metricGrid(List<Widget> children, {required double minWidth}) =>
    LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
            .floor()
            .clamp(1, children.length);
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
