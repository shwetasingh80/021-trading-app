import 'package:flutter/material.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';

/// Top aggregate summary card displaying Total Invested, Current Value, and
/// live Total P&L (₹ and %) strictly equal to the sum of all holding rows.
class PortfolioSummaryCard extends StatelessWidget {
  const PortfolioSummaryCard({
    super.key,
    required this.portfolio,
  });

  final PortfolioController portfolio;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PortfolioSummary>(
      valueListenable: portfolio.summary,
      builder: (context, sum, _) {
        final pnl = sum.totalPnlPaise;
        final pnlPct = sum.totalPnlPercent;
        final pnlColor = pnl >= 0 ? AppTheme.gain : AppTheme.loss;
        final pnlBg = pnl >= 0 ? AppTheme.gainSoft : AppTheme.lossSoft;

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MetricBlock(
                      label: 'Invested',
                      value: Money.format(sum.totalInvestedPaise),
                    ),
                  ),
                  Expanded(
                    child: _MetricBlock(
                      label: 'Current Value',
                      value: Money.format(sum.totalCurrentValuePaise),
                      alignEnd: true,
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total P&L',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkSecondary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: pnlBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${Money.format(pnl, showPlus: true)} (${Money.formatPercent(pnlPct)})',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: pnlColor,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
      ],
    );
  }
}
