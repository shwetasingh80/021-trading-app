import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';

import 'support/in_memory_storage.dart';

void main() {
  group('MarketFeedService tick distribution', () {
    for (final preset in TickRatePreset.values) {
      testWidgets(
          '${preset.label}: every stock gets ${preset.ticksPerStockPerSec}/s '
          'and the total matches ${preset.totalTicksPerSec}/s', (tester) async {
        final feed = MarketFeedService();
        addTearDown(feed.dispose);
        final counts = {for (final s in StockCatalog.allSymbols) s: 0};
        for (final s in StockCatalog.allSymbols) {
          feed.listenableFor(s).addListener(() => counts[s] = counts[s]! + 1);
        }

        feed.applyPreset(preset);
        feed.start();
        const seconds = 20;
        await tester.pump(const Duration(seconds: seconds));
        feed.stop();

        final expectedPerStock = preset.ticksPerStockPerSec * seconds;
        for (final entry in counts.entries) {
          // Fair round-robin: within one sweep of the target.
          expect(
            entry.value,
            inInclusiveRange(expectedPerStock - 1, expectedPerStock + 1),
            reason: '${entry.key} ticked ${entry.value} times, '
                'expected ~$expectedPerStock',
          );
        }
        final total = counts.values.reduce((a, b) => a + b);
        expect(
          total,
          inInclusiveRange(
            preset.totalTicksPerSec * seconds - StockCatalog.stocks.length,
            preset.totalTicksPerSec * seconds,
          ),
        );
      });
    }
  });

  group('Holdings live re-sort throttling', () {
    testWidgets(
        'summary updates every tick, rank changes apply at most once per '
        'interval, structural changes apply immediately', (tester) async {
      final feed = MarketFeedService();
      final portfolio = PortfolioController(
        feed: feed,
        storage: InMemoryStorage(),
        liveResortInterval: const Duration(milliseconds: 750),
      );
      addTearDown(() {
        portfolio.dispose();
        feed.dispose();
      });
      await portfolio.init();

      feed.setTestQuote('SBIN', 50000);
      feed.setTestQuote('ITC', 50000);
      await portfolio.placeOrder(
        symbol: 'SBIN',
        side: OrderSide.buy,
        rawQuantity: '10',
      );
      await portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '10',
      );
      feed.setTestQuote('SBIN', 60000);
      await tester.pump(const Duration(seconds: 1));
      expect(portfolio.sortedSymbols.value, ['SBIN', 'ITC']);

      var orderChanges = 0;
      portfolio.sortedSymbols.addListener(() => orderChanges++);

      // ITC overtakes SBIN, then the lead flips back and forth rapidly.
      feed.setTestQuote('ITC', 70000);
      // Summary is immediate and always equals the row sums.
      expect(portfolio.summary.value.totalPnlPaise, 100000 + 200000);
      // Row order is not changed synchronously by the tick.
      expect(portfolio.sortedSymbols.value, ['SBIN', 'ITC']);

      for (var i = 0; i < 10; i++) {
        feed.setTestQuote('ITC', i.isEven ? 55000 : 70000);
        await tester.pump(const Duration(milliseconds: 50));
      }
      // ITC ends at 70000 (ahead). After the interval, a single re-sort lands
      // using the *current* prices.
      await tester.pump(const Duration(milliseconds: 750));
      expect(portfolio.sortedSymbols.value, ['ITC', 'SBIN']);
      expect(orderChanges, 1);

      // Changing the sort is structural: applied immediately.
      portfolio.setSort(HoldingSort.symbolAsc);
      expect(portfolio.sortedSymbols.value, ['ITC', 'SBIN']);
      portfolio.setSort(HoldingSort.currentValueDesc);
      expect(portfolio.sortedSymbols.value, ['ITC', 'SBIN']);
      expect(orderChanges, 1);

      // Selling out is structural too: the row disappears immediately.
      await portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.sell,
        rawQuantity: '10',
      );
      expect(portfolio.sortedSymbols.value, ['SBIN']);
    });
  });
}
