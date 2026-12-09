import 'package:trading_app_021/core/models/portfolio_snapshot.dart';
import 'package:trading_app_021/core/models/watchlist.dart';
import 'package:trading_app_021/core/services/storage_service.dart';

/// Platform-free [KeyValueStorage] fake shared by unit and widget tests.
class InMemoryStorage implements KeyValueStorage {
  List<Watchlist>? watchlists;
  String? activeWatchlistId;
  PortfolioSnapshot? portfolio;

  /// When true, portfolio writes throw to simulate a storage failure.
  bool failPortfolioWrites = false;

  @override
  Future<String?> loadActiveWatchlistId() async => activeWatchlistId;

  @override
  Future<List<Watchlist>?> loadWatchlists() async =>
      watchlists == null ? null : List.from(watchlists!);

  @override
  Future<void> saveActiveWatchlistId(String? id) async =>
      activeWatchlistId = id;

  @override
  Future<void> saveWatchlists(List<Watchlist> w) async =>
      watchlists = List.from(w);

  @override
  Future<PortfolioSnapshot?> loadPortfolio() async => portfolio;

  @override
  Future<void> savePortfolio(PortfolioSnapshot snapshot) async {
    if (failPortfolioWrites) throw StateError('disk full');
    portfolio = snapshot;
  }
}
