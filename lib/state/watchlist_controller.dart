import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/watchlist.dart';
import 'package:trading_app_021/core/services/storage_service.dart';

/// Manages multiple persisted watchlists (create, rename, delete, reorder,
/// add/remove stocks).
class WatchlistController extends ChangeNotifier {
  WatchlistController(this._storage);

  final KeyValueStorage _storage;

  List<Watchlist> _watchlists = [];
  String? _activeWatchlistId;

  List<Watchlist> get watchlists => List.unmodifiable(_watchlists);

  String? get activeWatchlistId => _activeWatchlistId;

  Watchlist? get activeWatchlist {
    if (_watchlists.isEmpty) return null;
    for (final w in _watchlists) {
      if (w.id == _activeWatchlistId) return w;
    }
    return _watchlists.first;
  }

  Future<void> init() async {
    final saved = await _storage.loadWatchlists();
    if (saved == null) {
      // Seed two starter watchlists on first launch; HDFCBANK appears in both
      // to demonstrate identical live tick propagation across watchlists.
      _watchlists = [
        const Watchlist(
          id: 'wl_core',
          name: 'Nifty Core',
          symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK'],
        ),
        const Watchlist(
          id: 'wl_banks',
          name: 'Banking Picks',
          symbols: ['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK'],
        ),
      ];
      _activeWatchlistId = _watchlists.first.id;
      await _persistAll();
    } else {
      // Filter out unknown symbols and de-duplicate (keeping first-seen
      // order); duplicate symbols would produce duplicate row keys in the
      // ReorderableListView and crash it.
      _watchlists = saved
          .map(
            (w) => w.copyWith(
              symbols: w.symbols
                  .where(StockCatalog.bySymbol.containsKey)
                  .toSet()
                  .toList(),
            ),
          )
          .toList();
      final savedActiveId = await _storage.loadActiveWatchlistId();
      if (_watchlists.any((w) => w.id == savedActiveId)) {
        _activeWatchlistId = savedActiveId;
      } else {
        _activeWatchlistId =
            _watchlists.isNotEmpty ? _watchlists.first.id : null;
      }
    }
    notifyListeners();
  }

  void selectWatchlist(String id) {
    if (_activeWatchlistId == id) return;
    if (!_watchlists.any((w) => w.id == id)) return;
    _activeWatchlistId = id;
    unawaited(_storage.saveActiveWatchlistId(id));
    notifyListeners();
  }

  Watchlist? createWatchlist(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return null;
    final created = Watchlist(
      id: 'wl_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      symbols: const [],
    );
    _watchlists = [..._watchlists, created];
    _activeWatchlistId = created.id;
    notifyListeners();
    unawaited(_persistAll());
    return created;
  }

  bool renameWatchlist(String id, String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return false;
    final idx = _watchlists.indexWhere((w) => w.id == id);
    if (idx == -1) return false;
    final updated = List<Watchlist>.from(_watchlists);
    updated[idx] = updated[idx].copyWith(name: name);
    _watchlists = updated;
    notifyListeners();
    unawaited(_storage.saveWatchlists(_watchlists));
    return true;
  }

  void deleteWatchlist(String id) {
    final idx = _watchlists.indexWhere((w) => w.id == id);
    if (idx == -1) return;
    final updated = List<Watchlist>.from(_watchlists)..removeAt(idx);
    _watchlists = updated;
    if (_activeWatchlistId == id) {
      _activeWatchlistId =
          _watchlists.isNotEmpty ? _watchlists.first.id : null;
    }
    notifyListeners();
    unawaited(_persistAll());
  }

  void addSymbol(String watchlistId, String symbol) {
    if (!StockCatalog.bySymbol.containsKey(symbol)) return;
    final idx = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (idx == -1) return;
    final current = _watchlists[idx];
    if (current.symbols.contains(symbol)) return;
    final updated = List<Watchlist>.from(_watchlists);
    updated[idx] = current.copyWith(symbols: [...current.symbols, symbol]);
    _watchlists = updated;
    notifyListeners();
    unawaited(_storage.saveWatchlists(_watchlists));
  }

  void removeSymbol(String watchlistId, String symbol) {
    final idx = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (idx == -1) return;
    final current = _watchlists[idx];
    if (!current.symbols.contains(symbol)) return;
    final updatedSymbols = List<String>.from(current.symbols)..remove(symbol);
    final updated = List<Watchlist>.from(_watchlists);
    updated[idx] = current.copyWith(symbols: updatedSymbols);
    _watchlists = updated;
    notifyListeners();
    unawaited(_storage.saveWatchlists(_watchlists));
  }

  void reorderSymbol(String watchlistId, int oldIndex, int newIndex) {
    final idx = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (idx == -1) return;
    final current = _watchlists[idx];
    final symbols = List<String>.from(current.symbols);
    if (oldIndex < 0 || oldIndex >= symbols.length) return;
    if (newIndex < 0 || newIndex >= symbols.length || newIndex == oldIndex) {
      return;
    }

    final moved = symbols.removeAt(oldIndex);
    symbols.insert(newIndex, moved);

    final updated = List<Watchlist>.from(_watchlists);
    updated[idx] = current.copyWith(symbols: symbols);
    _watchlists = updated;
    notifyListeners();
    unawaited(_storage.saveWatchlists(_watchlists));
  }

  Future<void> _persistAll() async {
    await _storage.saveWatchlists(_watchlists);
    await _storage.saveActiveWatchlistId(_activeWatchlistId);
  }
}
