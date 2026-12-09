import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/services/storage_service.dart';
import 'package:trading_app_021/main.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';
import 'package:trading_app_021/state/watchlist_controller.dart';

void main() {
  testWidgets('App boots cleanly, updates stress tick rate, and validates order ticket',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final feed = MarketFeedService();
    final watchlist = WatchlistController(storage);
    final portfolio = PortfolioController(feed: feed, storage: storage);
    await Future.wait([watchlist.init(), portfolio.init()]);

    await tester.pumpWidget(
      TradingApp(
        feed: feed,
        watchlistController: watchlist,
        portfolioController: portfolio,
      ),
    );
    await tester.pumpAndSettle();

    // Verify all 10 required stocks appear in Market tab
    expect(find.text('Live Market'), findsOneWidget);
    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('TCS'), findsOneWidget);
    expect(StockCatalog.allSymbols.length, 10);

    // Toggle stress preset (60 ticks/s)
    await tester.tap(find.text('Stress (60/s)'));
    await tester.pump();
    expect(feed.ticksPerStockPerSec.value, 6);

    // Tap RELIANCE to open Buy/Sell Ticket
    await tester.tap(find.text('RELIANCE'));
    await tester.pumpAndSettle();
    expect(find.text('Place BUY Order'), findsOneWidget);

    // Enter fractional quantity -> inline validation error shown
    await tester.enterText(find.byType(TextField), '1.5');
    await tester.pump();
    expect(
      find.text('Quantity must be a whole positive number.'),
      findsOneWidget,
    );

    // Valid quantity executes order and navigates to confirmation
    await tester.enterText(find.byType(TextField), '2');
    await tester.pump();
    await tester.tap(find.text('Place BUY Order'));
    await tester.pumpAndSettle();

    expect(find.text('Order Confirmation'), findsOneWidget);
    expect(find.text('BUY Order Executed'), findsOneWidget);

    // Return to shell and switch to Holdings tab to verify live holding row
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();
    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('Total P&L'), findsOneWidget);

    // Switch to Watchlist tab and create a new watchlist (verifies dialog disposal)
    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'My Picks');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('My Picks (0)'), findsOneWidget);

    feed.dispose();
    portfolio.dispose();
  });
}
