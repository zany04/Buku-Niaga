import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class FinanceComparisonChart extends StatelessWidget {
  final double initialBudget;
  final double totalExpenses;
  final double totalSales;
  final bool isFilteredByMonth;

  const FinanceComparisonChart({
    super.key,
    required this.initialBudget,
    required this.totalExpenses,
    required this.totalSales,
    this.isFilteredByMonth = false,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = math.max(
      1.0,
      math.max(initialBudget, math.max(totalExpenses, totalSales)),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.bar_chart_rounded,
                  color: AppTheme.maroon,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Perbandingan Kewangan',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                  ),
                ),
                if (isFilteredByMonth)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.maroonTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Bulanan',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.maroon,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _ComparisonBar(
              label: isFilteredByMonth
                  ? 'Modal Awal (Rujukan)'
                  : 'Modal Awal',
              amount: initialBudget,
              maxValue: maxValue,
              color: AppTheme.gold,
            ),
            const SizedBox(height: 14),
            _ComparisonBar(
              label: isFilteredByMonth
                  ? 'Belanja Bahan (Bulan Ini)'
                  : 'Belanja Bahan',
              amount: totalExpenses,
              maxValue: maxValue,
              color: AppTheme.statusCancelled,
            ),
            const SizedBox(height: 14),
            _ComparisonBar(
              label: isFilteredByMonth
                  ? 'Hasil Jualan (Bulan Ini)'
                  : 'Hasil Jualan',
              amount: totalSales,
              maxValue: maxValue,
              color: AppTheme.statusCompleted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonBar extends StatelessWidget {
  final String label;
  final double amount;
  final double maxValue;
  final Color color;

  const _ComparisonBar({
    required this.label,
    required this.amount,
    required this.maxValue,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final safeAmount = amount < 0 ? 0.0 : amount;
    final rawRatio = safeAmount / maxValue;
    final widthFactor = safeAmount == 0
        ? 0.0
        : rawRatio.clamp(0.03, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              AppFormatters.rm(safeAmount),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 16,
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.creamDark,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.border, width: 0.7),
          ),
          alignment: Alignment.centerLeft,
          child: widthFactor > 0
              ? FractionallySizedBox(
                  widthFactor: widthFactor,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
