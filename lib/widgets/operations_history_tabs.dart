import 'package:flutter/material.dart';

class OperationsHistoryTabs extends StatefulWidget {
  const OperationsHistoryTabs({
    super.key,
    required this.transactions,
    required this.adjustments,
  });

  final Widget transactions;
  final Widget adjustments;

  @override
  State<OperationsHistoryTabs> createState() => _OperationsHistoryTabsState();
}

class _OperationsHistoryTabsState extends State<OperationsHistoryTabs> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        TabBar(
          onTap: (index) => setState(() => _index = index),
          tabs: const [
            Tab(text: 'Transactions'),
            Tab(text: 'Réapprovisionnements'),
          ],
        ),
        Expanded(
          child: IndexedStack(
            index: _index,
            children: [widget.transactions, widget.adjustments],
          ),
        ),
      ],
    ),
  );
}
