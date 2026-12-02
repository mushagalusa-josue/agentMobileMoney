import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../theme/app_colors.dart';

Widget badge(Operator operator) {
  final (background, foreground) = operatorsTheme[operator]!;
  return DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        operator.label,
        style: TextStyle(color: foreground, fontWeight: FontWeight.bold),
      ),
    ),
  );
}
