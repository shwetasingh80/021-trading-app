import 'package:flutter/material.dart';
import 'package:trading_app_021/core/models/holding.dart';
import 'package:trading_app_021/core/models/stock_quote.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';
import 'package:trading_app_021/features/holdings/widgets/portfolio_summary_card.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';

/// Feature 4: Portfolio Holdings view showing live per-holding P&L, top
/// aggregate summary, and dynamic sorting (default: P&L descending).
class HoldingsScreen extends StatelessWidget {
  const HoldingsScreen({
    super.key,
    required this.portfolio,
    required this.feed,
    required this.onSelectHolding,
    required this.onBrowseMarket,
  });

  final PortfolioController portfolio;
  final MarketFeedService feed;
  final ValueChanged<String> onSelectHolding;
  final VoidCallback onBrowseMarket;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: portfolio,
          builder: (context, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Holdings',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Available Cash: ${Money.format(portfolio.walletBalancePaise)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.brand,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            );
          },
        ),
      ),
      body: ValueListenableBuilder<List<String>>(
        valueListenable: portfolio.sortedSymbols,
        builder: (context, symbols, _) {
          if (symbols.isEmpty) {
            return _EmptyHoldings(
              walletPaise: portfolio.walletBalancePaise,
              onBrowseMarket: onBrowseMarket,
            );
          }

          return Column(
            children: [
              PortfolioSummaryCard(portfolio: portfolio),
              _SortBar(portfolio: portfolio),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  // Restores scroll offset when returning to this tab.
                  key: const PageStorageKey<String>('holdings_list'),
                  itemCount: symbols.length,
                  // Lets the sliver move existing row elements (keyed by
                  // symbol) when ranks change, instead of tearing them down
                  // and rebuilding them by position.
                  findItemIndexCallback: (key) {
                    if (key is! ValueKey<String>) return null;
                    final idx = symbols.indexOf(
                      key.value.replaceFirst('holding_', ''),
                    );
                    return idx < 0 ? null : idx;
                  },
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final symbol = symbols[index];
                    return ListenableBuilder(
                      key: ValueKey('holding_$symbol'),
                      listenable: portfolio,
                      builder: (context, _) {
                        final holding = portfolio.holdingFor(symbol);
                        if (holding == null) return const SizedBox.shrink();
                        return _HoldingRow(
                          holding: holding,
                          feed: feed,
                          onTap: () => onSelectHolding(symbol),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.portfolio});

  final PortfolioController portfolio;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: portfolio,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            children: [
              const Text(
                'Sort:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkMuted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: HoldingSort.values.map((sort) {
                      final selected = portfolio.sortBy == sort;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(sort.label),
                          selected: selected,
                          onSelected: (_) => portfolio.setSort(sort),
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                          selectedColor: AppTheme.brand,
                          backgroundColor: AppTheme.surface,
                          side: BorderSide(
                            color: selected ? AppTheme.brand : AppTheme.border,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : AppTheme.inkSecondary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({
    required this.holding,
    required this.feed,
    required this.onTap,
  });

  final Holding holding;
  final MarketFeedService feed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              // Static holding position details — only changes on Buy/Sell.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      holding.symbol,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${holding.quantity} Qty · Avg ${Money.format(holding.avgCostPaise)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkSecondary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Invested ${Money.format(holding.totalInvestedPaise)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.inkMuted,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Isolated live value & P&L — only this stock's ticks rebuild it.
              ValueListenableBuilder<StockQuote>(
                valueListenable: feed.listenableFor(holding.symbol),
                builder: (context, quote, _) {
                  final currentVal = holding.currentValuePaise(quote.ltpPaise);
                  final pnl = holding.pnlPaise(quote.ltpPaise);
                  final pnlPct = holding.pnlPercent(quote.ltpPaise);
                  final pnlColor = pnl >= 0 ? AppTheme.gain : AppTheme.loss;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${Money.format(pnl, showPlus: true)} (${Money.formatPercent(pnlPct)})',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: pnlColor,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Cur ${Money.format(currentVal)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'LTP ${Money.format(quote.ltpPaise)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.inkMuted,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHoldings extends StatelessWidget {
  const _EmptyHoldings({
    required this.walletPaise,
    required this.onBrowseMarket,
  });

  final int walletPaise;
  final VoidCallback onBrowseMarket;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.pie_chart_outline_rounded,
              size: 52,
              color: AppTheme.inkMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No holdings yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'You have ${Money.format(walletPaise)} available in margin. Buy stocks from Market or Watchlist to build your portfolio.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onBrowseMarket,
              icon: const Icon(Icons.show_chart_rounded),
              label: const Text('Browse Market'),
            ),
          ],
        ),
      ),
    );
  }
}
