import 'package:flutter/material.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/widgets/live_price_tile.dart';

/// Feature 2: Live Market Overview showing all 10 NSE stocks powered by the
/// single-source [MarketFeedService], with configurable tick rates including
/// 50+ ticks/sec stress testing.
class MarketScreen extends StatelessWidget {
  const MarketScreen({
    super.key,
    required this.feed,
    required this.onSelectStock,
  });

  final MarketFeedService feed;
  final ValueChanged<String> onSelectStock;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Live Market',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            Text(
              '10 NSE Equities · Tap any stock to trade',
              style: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: feed.isRunning,
            builder: (context, running, _) {
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton.icon(
                  onPressed: running ? feed.stop : feed.start,
                  icon: Icon(
                    running ? Icons.pause_circle_outline : Icons.play_circle_outline,
                    size: 18,
                    color: running ? AppTheme.gain : AppTheme.warning,
                  ),
                  label: Text(
                    running ? 'LIVE' : 'PAUSED',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: running ? AppTheme.gain : AppTheme.warning,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor:
                        running ? AppTheme.gainSoft : AppTheme.warningSoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _TickRateBar(feed: feed),
          Container(
            color: AppTheme.surfaceAlt,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'INSTRUMENT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppTheme.inkMuted,
                  ),
                ),
                Text(
                  'LTP / DAY CHG',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppTheme.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              // Restores scroll offset when returning to this tab.
              key: const PageStorageKey<String>('market_list'),
              itemCount: StockCatalog.stocks.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final symbol = StockCatalog.stocks[index].symbol;
                return LivePriceTile(
                  key: ValueKey('market_$symbol'),
                  symbol: symbol,
                  feed: feed,
                  onTap: () => onSelectStock(symbol),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TickRateBar extends StatelessWidget {
  const _TickRateBar({required this.feed});

  final MarketFeedService feed;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: feed.ticksPerStockPerSec,
      builder: (context, rate, _) {
        final totalPerSec = rate * StockCatalog.stocks.length;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Column(
            // Stretch so the Wrap below spans the full width and can space
            // its two labels apart.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Wrap (not Row) so the rate summary drops to a second line on
              // narrow screens / large text instead of overflowing.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 2,
                children: [
                  const Text(
                    'Feed Tick Rate',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkSecondary,
                    ),
                  ),
                  Text(
                    '$rate/s per stock · $totalPerSec ticks/s total',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brand,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: TickRatePreset.values.map((preset) {
                    final selected = rate == preset.ticksPerStockPerSec;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          '${preset.label} (${preset.totalTicksPerSec}/s)',
                        ),
                        selected: selected,
                        onSelected: (_) => feed.applyPreset(preset),
                        visualDensity: VisualDensity.compact,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : AppTheme.inkSecondary,
                        ),
                        selectedColor: AppTheme.brand,
                        backgroundColor: AppTheme.surfaceAlt,
                        side: BorderSide(
                          color: selected ? AppTheme.brand : AppTheme.border,
                        ),
                        showCheckmark: false,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
