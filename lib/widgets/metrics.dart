import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../theme/app_colors.dart';
import 'page_layout.dart';
import 'panel.dart';

Widget dayMetrics(Totals totals, Currency currency) => metricGrid([
  Panel(
    child: summary(
      'Dépôts',
      currency.format(totals.volume(Operation.deposit)),
      Icons.south_west,
      dark: false,
    ),
  ),
  Panel(
    child: summary(
      'Retraits',
      currency.format(totals.volume(Operation.withdrawal)),
      Icons.north_east,
      dark: false,
    ),
  ),
  Panel(
    child: summary(
      'Commissions estimées',
      currency.format(totals.commissions),
      Icons.analytics_outlined,
      dark: false,
    ),
  ),
], minWidth: 205);

Widget summary(String label, String value, IconData icon, {bool dark = true}) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: dark ? const Color(0xff9ce7d6) : teal, size: 22),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(color: dark ? const Color(0xffd5e6ed) : muted),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: dark ? Colors.white : navy,
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
