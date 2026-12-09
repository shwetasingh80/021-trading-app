import 'package:flutter/material.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/services/storage_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/features/holdings/holdings_screen.dart';
import 'package:trading_app_021/features/market/market_screen.dart';
import 'package:trading_app_021/features/order_ticket/order_ticket_sheet.dart';
import 'package:trading_app_021/features/order_ticket/orders_screen.dart';
import 'package:trading_app_021/features/watchlist/watchlist_screen.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';
import 'package:trading_app_021/state/watchlist_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await StorageService.create();
  final feed = MarketFeedService();
  final watchlistController = WatchlistController(storage);
  final portfolioController = PortfolioController(feed: feed, storage: storage);

  await Future.wait([
    watchlistController.init(),
    portfolioController.init(),
  ]);
  feed.start();

  runApp(
    TradingApp(
      feed: feed,
      watchlistController: watchlistController,
      portfolioController: portfolioController,
    ),
  );
}

class TradingApp extends StatelessWidget {
  const TradingApp({
    super.key,
    required this.feed,
    required this.watchlistController,
    required this.portfolioController,
  });

  final MarketFeedService feed;
  final WatchlistController watchlistController;
  final PortfolioController portfolioController;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '021 Trading App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: _TradingShell(
        feed: feed,
        watchlistController: watchlistController,
        portfolioController: portfolioController,
      ),
    );
  }
}

class _TradingShell extends StatefulWidget {
  const _TradingShell({
    required this.feed,
    required this.watchlistController,
    required this.portfolioController,
  });

  final MarketFeedService feed;
  final WatchlistController watchlistController;
  final PortfolioController portfolioController;

  @override
  State<_TradingShell> createState() => _TradingShellState();
}

class _TradingShellState extends State<_TradingShell> {
  int _tabIndex = 0;

  late final AppLifecycleListener _lifecycle;

  /// True only when *we* stopped the feed because the app went to the
  /// background, so a feed the user paused manually stays paused on return.
  bool _pausedForBackground = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: _onAppHidden,
      onShow: _onAppShown,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onAppHidden() {
    // No one can see prices while hidden; stop ticking to save CPU/battery.
    if (widget.feed.isRunning.value) {
      _pausedForBackground = true;
      widget.feed.stop();
    }
  }

  void _onAppShown() {
    if (_pausedForBackground) {
      _pausedForBackground = false;
      widget.feed.start();
    }
  }

  void _openTicket(String symbol, {OrderSide side = OrderSide.buy}) {
    OrderTicketSheet.show(
      context,
      symbol: symbol,
      initialSide: side,
      feed: widget.feed,
      portfolio: widget.portfolioController,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget page = switch (_tabIndex) {
      0 => MarketScreen(
          feed: widget.feed,
          onSelectStock: (symbol) => _openTicket(symbol),
        ),
      1 => WatchlistScreen(
          controller: widget.watchlistController,
          feed: widget.feed,
          onSelectStock: (symbol) => _openTicket(symbol),
        ),
      2 => HoldingsScreen(
          portfolio: widget.portfolioController,
          feed: widget.feed,
          onSelectHolding: (symbol) =>
              _openTicket(symbol, side: OrderSide.sell),
          onBrowseMarket: () => setState(() => _tabIndex = 0),
        ),
      _ => OrdersScreen(portfolio: widget.portfolioController),
    };

    return Scaffold(
      body: page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        backgroundColor: AppTheme.surface,
        indicatorColor: AppTheme.brandSoft,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.show_chart_rounded),
            selectedIcon: Icon(Icons.show_chart_rounded, color: AppTheme.brand),
            label: 'Market',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded, color: AppTheme.brand),
            label: 'Watchlist',
          ),
          NavigationDestination(
            icon: Icon(Icons.work_outline_rounded),
            selectedIcon: Icon(Icons.work_rounded, color: AppTheme.brand),
            label: 'Holdings',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long, color: AppTheme.brand),
            label: 'Orders',
          ),
        ],
      ),
    );
  }
}
