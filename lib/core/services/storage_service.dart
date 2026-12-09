import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_021/core/models/portfolio_snapshot.dart';
import 'package:trading_app_021/core/models/watchlist.dart';

/// Abstraction over persistent storage so controllers are testable without
/// platform channels.
abstract class KeyValueStorage {
  Future<List<Watchlist>?> loadWatchlists();
  Future<void> saveWatchlists(List<Watchlist> watchlists);

  Future<String?> loadActiveWatchlistId();
  Future<void> saveActiveWatchlistId(String? id);

  /// Returns null when nothing has been saved yet (first launch).
  Future<PortfolioSnapshot?> loadPortfolio();

  /// Persists wallet, holdings, and orders in a single atomic write.
  Future<void> savePortfolio(PortfolioSnapshot snapshot);
}

/// [SharedPreferences]-backed persistence for watchlists, wallet, holdings,
/// and executed orders across app restarts.
class StorageService implements KeyValueStorage {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static const String _watchlistsKey = 'trading021_watchlists_v1';
  static const String _activeWatchlistKey = 'trading021_active_watchlist_v1';
  static const String _portfolioKey = 'trading021_portfolio_v2';

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  @override
  Future<List<Watchlist>?> loadWatchlists() async {
    final raw = _prefs.getString(_watchlistsKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Watchlist.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveWatchlists(List<Watchlist> watchlists) async {
    final encoded = jsonEncode(watchlists.map((w) => w.toJson()).toList());
    await _prefs.setString(_watchlistsKey, encoded);
  }

  @override
  Future<String?> loadActiveWatchlistId() async =>
      _prefs.getString(_activeWatchlistKey);

  @override
  Future<void> saveActiveWatchlistId(String? id) async {
    if (id == null || id.isEmpty) {
      await _prefs.remove(_activeWatchlistKey);
    } else {
      await _prefs.setString(_activeWatchlistKey, id);
    }
  }

  @override
  Future<PortfolioSnapshot?> loadPortfolio() async {
    final raw = _prefs.getString(_portfolioKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PortfolioSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> savePortfolio(PortfolioSnapshot snapshot) async {
    final ok = await _prefs.setString(
      _portfolioKey,
      jsonEncode(snapshot.toJson()),
    );
    if (!ok) {
      throw StateError('Failed to persist portfolio.');
    }
  }
}
