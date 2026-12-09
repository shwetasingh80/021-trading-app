import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/stock_quote.dart';

/// Preset feed frequencies so normal usage and 50+ ticks/sec stress testing can
/// be toggled seamlessly.
enum TickRatePreset {
  normal(label: 'Normal', ticksPerStockPerSec: 1),
  fast(label: 'Fast', ticksPerStockPerSec: 3),
  stress(label: 'Stress', ticksPerStockPerSec: 6),
  extreme(label: 'Extreme', ticksPerStockPerSec: 10);

  const TickRatePreset({
    required this.label,
    required this.ticksPerStockPerSec,
  });

  final String label;
  final int ticksPerStockPerSec;

  int get totalTicksPerSec => StockCatalog.stocks.length * ticksPerStockPerSec;
}

/// Single source of truth for live market prices across the entire app.
///
/// Uses an independent [ValueNotifier] per stock symbol so ticking one stock
/// rebuilds only the widgets bound to that specific stock.
class MarketFeedService {
  MarketFeedService({Random? random}) : _random = random ?? Random() {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final stock in StockCatalog.stocks) {
      _notifiers[stock.symbol] = ValueNotifier<StockQuote>(
        StockQuote(
          symbol: stock.symbol,
          ltpPaise: stock.initialPricePaise,
          prevClosePaise: stock.prevClosePaise,
          lastDirection: stock.initialPricePaise >= stock.prevClosePaise
              ? TickDirection.up
              : TickDirection.down,
          updatedAtEpochMs: now,
        ),
      );
    }
  }

  final Random _random;
  final Map<String, ValueNotifier<StockQuote>> _notifiers = {};
  final ValueNotifier<int> ticksPerStockPerSec = ValueNotifier<int>(1);
  final ValueNotifier<bool> isRunning = ValueNotifier<bool>(false);

  Timer? _timer;
  final List<String> _sweepOrder = [];
  int _cursor = 0;

  /// Returns the reactive [ValueListenable] for a single [symbol].
  ValueListenable<StockQuote> listenableFor(String symbol) {
    final notifier = _notifiers[symbol];
    if (notifier == null) {
      throw ArgumentError('Unknown stock symbol: $symbol');
    }
    return notifier;
  }

  /// Synchronous snapshot of the current quote for [symbol].
  StockQuote quoteOf(String symbol) {
    final notifier = _notifiers[symbol];
    if (notifier == null) {
      throw ArgumentError('Unknown stock symbol: $symbol');
    }
    return notifier.value;
  }

  /// Starts emitting continuous live price ticks at [ticksPerStockPerSec].
  void start() {
    if (isRunning.value) return;
    isRunning.value = true;
    _scheduleTimer();
  }

  /// Stops emitting price ticks.
  void stop() {
    _timer?.cancel();
    _timer = null;
    isRunning.value = false;
  }

  /// Updates the tick rate (`1..15` ticks/sec per stock) immediately.
  void setTicksPerStockPerSec(int rate) {
    final clamped = rate.clamp(1, 15);
    if (ticksPerStockPerSec.value == clamped) return;
    ticksPerStockPerSec.value = clamped;
    if (isRunning.value) {
      _scheduleTimer();
    }
  }

  void applyPreset(TickRatePreset preset) =>
      setTicksPerStockPerSec(preset.ticksPerStockPerSec);

  void _scheduleTimer() {
    _timer?.cancel();
    final totalPerSec = StockCatalog.stocks.length * ticksPerStockPerSec.value;
    // One tick per timer fire at low rates; at stress rates (> ~60/s) fire on
    // a ~16ms frame cadence and emit a small batch per fire, so the event loop
    // is never flooded with sub-frame timers.
    final periodUs = max(_minPeriodUs, Duration.microsecondsPerSecond ~/ totalPerSec);
    final maxBurst = max(1, totalPerSec ~/ 10);
    var emitted = 0;
    _timer = Timer.periodic(Duration(microseconds: periodUs), (timer) {
      // Derive how many ticks are due from elapsed timer periods so the
      // measured rate matches the configured rate exactly instead of drifting
      // with batch rounding. `timer.tick` also counts missed periods.
      final due = timer.tick * periodUs * totalPerSec ~/ Duration.microsecondsPerSecond;
      var count = due - emitted;
      if (count <= 0) return;
      // After a stall (e.g. app suspended), drop the backlog rather than
      // replaying it as a burst: emit at most ~100ms worth of ticks.
      if (count > maxBurst) count = maxBurst;
      emitted = due;
      _emitBatch(count);
    });
  }

  static const int _minPeriodUs = 16000;

  void _emitBatch(int count) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < count; i++) {
      _tickSymbol(_nextSymbol(), now);
    }
  }

  /// Fair round-robin: every stock ticks exactly once per sweep, so each one
  /// receives the configured per-stock rate. The order is reshuffled between
  /// sweeps so updates don't ripple down the list in a fixed pattern.
  String _nextSymbol() {
    if (_cursor >= _sweepOrder.length) {
      _sweepOrder
        ..clear()
        ..addAll(StockCatalog.allSymbols)
        ..shuffle(_random);
      _cursor = 0;
    }
    return _sweepOrder[_cursor++];
  }

  void _tickSymbol(String symbol, int timestampMs) {
    final notifier = _notifiers[symbol]!;
    final current = notifier.value;

    // Move by 0.05% to 0.35% rounded to NSE's ₹0.05 (5 paise) tick size.
    final stepBps = 5 + _random.nextInt(31);
    final rawDelta = ((current.ltpPaise * stepBps) / 10000).round();
    final snappedDelta = max(5, ((rawDelta + 2) ~/ 5) * 5);

    // Slight mean reversion toward prevClose so prices wander realistically.
    final driftFromClose = current.ltpPaise - current.prevClosePaise;
    final upProbability = driftFromClose > current.prevClosePaise * 0.04
        ? 0.42
        : driftFromClose < -current.prevClosePaise * 0.04
            ? 0.58
            : 0.50;
    final isUp = _random.nextDouble() < upProbability;
    final nextLtp = max(100, current.ltpPaise + (isUp ? snappedDelta : -snappedDelta));

    notifier.value = current.copyWithTick(
      nextLtpPaise: nextLtp,
      timestampMs: timestampMs,
    );
  }

  /// Directly sets a stock's LTP — primarily for deterministic unit tests.
  @visibleForTesting
  void setTestQuote(String symbol, int ltpPaise) {
    final notifier = _notifiers[symbol];
    if (notifier == null) {
      throw ArgumentError('Unknown stock symbol: $symbol');
    }
    notifier.value = notifier.value.copyWithTick(
      nextLtpPaise: max(100, ltpPaise),
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  void dispose() {
    stop();
    for (final notifier in _notifiers.values) {
      notifier.dispose();
    }
    ticksPerStockPerSec.dispose();
    isRunning.dispose();
  }
}
