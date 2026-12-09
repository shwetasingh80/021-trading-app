import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/main.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';
import 'package:trading_app_021/state/watchlist_controller.dart';

import 'support/in_memory_storage.dart';

Future<MarketFeedService> _pumpApp(WidgetTester tester) async {
  final storage = InMemoryStorage();
  final feed = MarketFeedService();
  final watchlist = WatchlistController(storage);
  final portfolio = PortfolioController(feed: feed, storage: storage);
  await Future.wait([watchlist.init(), portfolio.init()]);
  addTearDown(() {
    portfolio.dispose();
    watchlist.dispose();
    feed.dispose();
  });
  await tester.pumpWidget(
    TradingApp(
      feed: feed,
      watchlistController: watchlist,
      portfolioController: portfolio,
    ),
  );
  return feed;
}

void _goToBackground(WidgetTester tester) {
  for (final s in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

void _returnToForeground(WidgetTester tester) {
  for (final s in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

void main() {
  testWidgets('feed pauses in the background and resumes on return',
      (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final feed = await _pumpApp(tester);
    feed.start();
    expect(feed.isRunning.value, isTrue);

    _goToBackground(tester);
    expect(feed.isRunning.value, isFalse);

    _returnToForeground(tester);
    expect(feed.isRunning.value, isTrue);

    // A feed the user paused manually stays paused after a round trip.
    feed.stop();
    _goToBackground(tester);
    _returnToForeground(tester);
    expect(feed.isRunning.value, isFalse);
  });

  testWidgets('tabs keep their scroll position across tab switches',
      (tester) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpApp(tester);
    await tester.pumpAndSettle();

    ScrollPosition marketPosition() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(const PageStorageKey<String>('market_list')),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    await tester.drag(
      find.byKey(const PageStorageKey<String>('market_list')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    final scrolledTo = marketPosition().pixels;
    expect(scrolledTo, greaterThan(0));

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();

    expect(marketPosition().pixels, scrolledTo);
  });
}
