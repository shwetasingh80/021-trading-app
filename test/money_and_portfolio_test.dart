import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/models/watchlist.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/utils/money.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';
import 'package:trading_app_021/state/watchlist_controller.dart';

import 'support/in_memory_storage.dart';

void main() {
  group('Money precision', () {
    test('avoids floating-point drift on decimal prices', () {
      // ₹100.10 + ₹200.20 = ₹300.30 exact
      final a = Money.fromRupees(100.10);
      final b = Money.fromRupees(200.20);
      expect(a + b, 30030);
      expect(Money.format(a + b), '₹300.30');

      // 3 * ₹478.35 = ₹1,435.05 exact
      expect(Money.multiply(3, 47835), 143505);
      expect(Money.format(Money.multiply(3, 47835)), '₹1,435.05');
    });
  });

  group('PortfolioController', () {
    late InMemoryStorage storage;
    late MarketFeedService feed;
    late PortfolioController portfolio;

    setUp(() async {
      storage = InMemoryStorage();
      feed = MarketFeedService();
      portfolio = PortfolioController(
        feed: feed,
        storage: storage,
        liveResortInterval: Duration.zero,
      );
      await portfolio.init();
    });

    tearDown(() {
      portfolio.dispose();
      feed.dispose();
    });

    test('blocks fractional, zero, negative, and empty quantities', () async {
      for (final bad in ['', '0', '-5', '1.5', 'abc']) {
        final res = await portfolio.placeOrder(
          symbol: 'RELIANCE',
          side: OrderSide.buy,
          rawQuantity: bad,
        );
        expect(res.success, isFalse, reason: 'Expected rejection for "$bad"');
      }
      expect(portfolio.orders, isEmpty);
      expect(
        portfolio.walletBalancePaise,
        StockCatalog.defaultWalletBalancePaise,
      );
    });

    test('blocks Buy exceeding available balance and Sell exceeding held qty',
        () async {
      feed.setTestQuote('TCS', 400000); // ₹4,000.00
      final tooExpensive = await portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        rawQuantity: '300', // ₹12,00,000 > ₹10,00,000
      );
      expect(tooExpensive.success, isFalse);
      expect(tooExpensive.errorMessage, contains('Insufficient balance'));

      final notOwnedSell = await portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(notOwnedSell.success, isFalse);

      await portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      final excessSell = await portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.sell,
        rawQuantity: '3',
      );
      expect(excessSell.success, isFalse);
      expect(excessSell.errorMessage, contains('Insufficient holdings'));
    });

    test('computes weighted average on multiple buys and removes on full sell',
        () async {
      feed.setTestQuote('INFY', 10000); // ₹100.00
      await portfolio.placeOrder(
        symbol: 'INFY',
        side: OrderSide.buy,
        rawQuantity: '2',
      );

      feed.setTestQuote('INFY', 13000); // ₹130.00
      await portfolio.placeOrder(
        symbol: 'INFY',
        side: OrderSide.buy,
        rawQuantity: '2',
      );

      final h = portfolio.holdingFor('INFY')!;
      expect(h.quantity, 4);
      expect(h.totalInvestedPaise, 46000);
      expect(h.avgCostPaise, 11500); // ₹115.00

      // Partial sell keeps remaining avg cost exact
      feed.setTestQuote('INFY', 15000);
      await portfolio.placeOrder(
        symbol: 'INFY',
        side: OrderSide.sell,
        rawQuantity: '2',
      );
      final afterPartial = portfolio.holdingFor('INFY')!;
      expect(afterPartial.quantity, 2);
      expect(afterPartial.totalInvestedPaise, 23000);
      expect(afterPartial.avgCostPaise, 11500);

      // Full sell removes holding
      await portfolio.placeOrder(
        symbol: 'INFY',
        side: OrderSide.sell,
        rawQuantity: '2',
      );
      expect(portfolio.holdingFor('INFY'), isNull);
      expect(portfolio.sortedSymbols.value, isEmpty);
    });

    test('live ticks keep summary equal to row sums and reorder P&L sort',
        () async {
      feed.setTestQuote('SBIN', 50000); // ₹500
      await portfolio.placeOrder(
        symbol: 'SBIN',
        side: OrderSide.buy,
        rawQuantity: '10',
      ); // invested ₹5,000

      feed.setTestQuote('ITC', 50000); // ₹500
      await portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '10',
      ); // invested ₹5,000

      // SBIN goes up (+₹1,000), ITC goes down (-₹500) -> SBIN first
      feed.setTestQuote('SBIN', 60000);
      feed.setTestQuote('ITC', 45000);
      expect(portfolio.sortedSymbols.value, ['SBIN', 'ITC']);
      expect(portfolio.summary.value.totalPnlPaise, 50000); // +₹500

      // Now ITC surges (+₹2,000) -> ITC overtakes SBIN!
      feed.setTestQuote('ITC', 70000);
      expect(portfolio.sortedSymbols.value, ['ITC', 'SBIN']);

      // Summary always matches exact sum of individual rows
      final sbinPnl = portfolio.holdingFor('SBIN')!.pnlPaise(60000);
      final itcPnl = portfolio.holdingFor('ITC')!.pnlPaise(70000);
      expect(portfolio.summary.value.totalPnlPaise, sbinPnl + itcPnl);
    });

    test('persists wallet, holdings, and orders across restarts', () async {
      feed.setTestQuote('LT', 300000);
      await portfolio.placeOrder(
        symbol: 'LT',
        side: OrderSide.buy,
        rawQuantity: '2',
      );

      final restored = PortfolioController(feed: feed, storage: storage);
      await restored.init();
      expect(
        restored.walletBalancePaise,
        StockCatalog.defaultWalletBalancePaise - 600000,
      );
      expect(restored.heldQuantity('LT'), 2);
      expect(restored.orders.length, 1);
      restored.dispose();
    });

    test('rejects hex, signed, oversized, and overflow-prone quantities',
        () async {
      feed.setTestQuote('ITC', 47835);
      // Each of these previously parsed to a valid int; the 15-18 digit ones
      // made qty × LTP wrap around 64 bits and pass the balance check.
      for (final bad in [
        '0x10',
        '+5',
        '1e3',
        '1 0',
        '100001',
        '385632780886580',
        '200000000000000000',
        '99999999999999999999',
      ]) {
        final v = portfolio.validateOrder(
          symbol: 'ITC',
          side: OrderSide.buy,
          rawQuantity: bad,
        );
        expect(v.isValid, isFalse, reason: 'Expected rejection for "$bad"');
        final res = await portfolio.placeOrder(
          symbol: 'ITC',
          side: OrderSide.buy,
          rawQuantity: bad,
        );
        expect(res.success, isFalse, reason: 'Expected rejection for "$bad"');
      }
      expect(portfolio.orders, isEmpty);
      expect(
        portfolio.walletBalancePaise,
        StockCatalog.defaultWalletBalancePaise,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'ITC',
              side: OrderSide.buy,
              rawQuantity: '100001',
            )
            .errorMessage,
        contains('Maximum quantity'),
      );
    });

    test('order IDs stay unique across a demo reset and restarts', () async {
      final ids = <String>{};
      Future<void> buyOne() async {
        final r = await portfolio.placeOrder(
          symbol: 'ITC',
          side: OrderSide.buy,
          rawQuantity: '1',
        );
        expect(r.success, isTrue);
        expect(ids.add(r.order!.id), isTrue, reason: 'duplicate ${r.order!.id}');
      }

      await buyOne();
      await buyOne();
      expect(await portfolio.resetPortfolio(), isTrue);
      await buyOne();

      // A restarted controller continues the sequence rather than restarting.
      final restored = PortfolioController(feed: feed, storage: storage);
      await restored.init();
      final r = await restored.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '1',
      );
      expect(ids.add(r.order!.id), isTrue, reason: 'duplicate ${r.order!.id}');
      expect(ids, ['ORD-000001', 'ORD-000002', 'ORD-000003', 'ORD-000004']);
      restored.dispose();
    });

    test('a failed save executes nothing and leaves state unchanged',
        () async {
      feed.setTestQuote('TCS', 400000);
      storage.failPortfolioWrites = true;
      final res = await portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      expect(res.success, isFalse);
      expect(res.errorMessage, contains('not executed'));
      expect(
        portfolio.walletBalancePaise,
        StockCatalog.defaultWalletBalancePaise,
      );
      expect(portfolio.holdingFor('TCS'), isNull);
      expect(portfolio.orders, isEmpty);
      expect(storage.portfolio, isNull);

      // Recovers once storage works again.
      storage.failPortfolioWrites = false;
      final retry = await portfolio.placeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      expect(retry.success, isTrue);
      expect(storage.portfolio!.walletBalancePaise,
          StockCatalog.defaultWalletBalancePaise - 800000);
      expect(storage.portfolio!.holdings.single.quantity, 2);
      expect(storage.portfolio!.orders, hasLength(1));
    });
  });

  group('WatchlistController', () {
    test('persists create, rename, reorder, remove, and empty delete', () async {
      final storage = InMemoryStorage();
      final wc = WatchlistController(storage);
      await wc.init();

      final custom = wc.createWatchlist('Focus')!;
      wc.addSymbol(custom.id, 'RELIANCE');
      wc.addSymbol(custom.id, 'TCS');
      wc.addSymbol(custom.id, 'INFY');
      wc.reorderSymbol(custom.id, 2, 0); // INFY -> index 0
      wc.removeSymbol(custom.id, 'TCS');
      wc.renameWatchlist(custom.id, 'Top Picks');

      final restored = WatchlistController(storage);
      await restored.init();
      final loaded = restored.watchlists.firstWhere((w) => w.id == custom.id);
      expect(loaded.name, 'Top Picks');
      expect(loaded.symbols, ['INFY', 'RELIANCE']);

      // Deleting all watchlists stays empty on restart instead of re-seeding.
      for (final w in List.of(restored.watchlists)) {
        restored.deleteWatchlist(w.id);
      }
      final afterDeleteAll = WatchlistController(storage);
      await afterDeleteAll.init();
      expect(afterDeleteAll.watchlists, isEmpty);
    });

    test('de-duplicates and drops unknown symbols from stored data', () async {
      final storage = InMemoryStorage()
        ..watchlists = [
          const Watchlist(
            id: 'wl_dup',
            name: 'Corrupt',
            symbols: ['TCS', 'NOPE', 'INFY', 'TCS'],
          ),
        ];
      final wc = WatchlistController(storage);
      await wc.init();
      expect(wc.watchlists.single.symbols, ['TCS', 'INFY']);
    });
  });
}
