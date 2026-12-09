import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/holding.dart';
import 'package:trading_app_021/core/models/portfolio_snapshot.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/services/storage_service.dart';
import 'package:trading_app_021/core/utils/money.dart';

enum HoldingSort {
  pnlDesc('P&L (High to Low)'),
  symbolAsc('Symbol (A–Z)'),
  currentValueDesc('Current Value');

  const HoldingSort(this.label);
  final String label;
}

class PortfolioSummary {
  const PortfolioSummary({
    required this.totalInvestedPaise,
    required this.totalCurrentValuePaise,
  });

  final int totalInvestedPaise;
  final int totalCurrentValuePaise;

  int get totalPnlPaise => totalCurrentValuePaise - totalInvestedPaise;

  double get totalPnlPercent => Money.percentChange(
        deltaPaise: totalPnlPaise,
        basePaise: totalInvestedPaise,
      );

  @override
  bool operator ==(Object other) =>
      other is PortfolioSummary &&
      other.totalInvestedPaise == totalInvestedPaise &&
      other.totalCurrentValuePaise == totalCurrentValuePaise;

  @override
  int get hashCode =>
      Object.hash(totalInvestedPaise, totalCurrentValuePaise);
}

class OrderValidationResult {
  const OrderValidationResult({
    required this.isValid,
    this.quantity,
    this.projectedValuePaise = 0,
    this.errorMessage,
  });

  final bool isValid;
  final int? quantity;
  final int projectedValuePaise;
  final String? errorMessage;
}

class OrderExecutionResult {
  const OrderExecutionResult._({
    required this.success,
    this.order,
    this.errorMessage,
  });

  factory OrderExecutionResult.ok(TradeOrder order) =>
      OrderExecutionResult._(success: true, order: order);

  factory OrderExecutionResult.fail(String message) =>
      OrderExecutionResult._(success: false, errorMessage: message);

  final bool success;
  final TradeOrder? order;
  final String? errorMessage;
}

/// Manages wallet margin, holdings, live P&L aggregation/sorting, and atomic
/// order execution persisted across app restarts.
class PortfolioController extends ChangeNotifier {
  PortfolioController({
    required this._feed,
    required this._storage,
    this.liveResortInterval = const Duration(milliseconds: 750),
  });

  /// Minimum spacing between tick-driven re-sorts of the holdings list.
  ///
  /// Summary totals and row values still update on every tick; only the row
  /// *order* is throttled, so two holdings with near-equal P&L don't swap
  /// places many times a second under stress rates (visual jitter, and taps
  /// landing on a row that just moved). Structural changes (orders, sort
  /// selection, reset) always re-sort immediately. [Duration.zero] disables
  /// throttling.
  final Duration liveResortInterval;
  Timer? _resortTimer;

  /// Guards against a second order validating against the pre-trade wallet
  /// while the first one is still being persisted.
  bool _orderInFlight = false;

  /// Upper bound on shares per order. Keeps `qty × LTP` far inside 64-bit
  /// range and doubles as a fat-finger guard.
  static const int maxOrderQuantity = 100000;

  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');
  static final RegExp _negativeOrZero = RegExp(r'^(-[0-9]*\.?[0-9]+|0+)$');
  static final NumberFormat _qtyFormat = NumberFormat.decimalPattern('en_IN');

  final MarketFeedService _feed;
  final KeyValueStorage _storage;

  int _walletBalancePaise = StockCatalog.defaultWalletBalancePaise;
  final Map<String, Holding> _holdings = {};
  List<TradeOrder> _orders = [];
  int _nextOrderSeq = 1;
  HoldingSort _sortBy = HoldingSort.pnlDesc;

  final Map<String, VoidCallback> _feedListeners = {};

  /// Emits only when the sorted list of held symbols actually changes order.
  final ValueNotifier<List<String>> sortedSymbols = ValueNotifier<List<String>>(
    const [],
  );

  /// Emits aggregate portfolio totals synced to live prices at every tick.
  final ValueNotifier<PortfolioSummary> summary =
      ValueNotifier<PortfolioSummary>(
    const PortfolioSummary(totalInvestedPaise: 0, totalCurrentValuePaise: 0),
  );

  int get walletBalancePaise => _walletBalancePaise;
  HoldingSort get sortBy => _sortBy;
  List<TradeOrder> get orders => List.unmodifiable(_orders);

  Holding? holdingFor(String symbol) => _holdings[symbol];
  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  Future<void> init() async {
    final saved = await _storage.loadPortfolio();
    _walletBalancePaise =
        saved?.walletBalancePaise ?? StockCatalog.defaultWalletBalancePaise;

    _holdings.clear();
    for (final h in saved?.holdings ?? const <Holding>[]) {
      if (h.quantity > 0) {
        _holdings[h.symbol] = h;
      }
    }

    _orders = List.of(saved?.orders ?? const <TradeOrder>[]);
    _nextOrderSeq = saved?.nextOrderSeq ?? 1;
    _syncFeedSubscriptions();
    _recomputeLiveMetrics();
    notifyListeners();
  }

  void setSort(HoldingSort sort) {
    if (_sortBy == sort) return;
    _sortBy = sort;
    _recomputeLiveMetrics();
    notifyListeners();
  }

  /// Validates an order input against current LTP, wallet balance (Buy), or
  /// held quantity (Sell).
  OrderValidationResult validateOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
    int? overrideLtpPaise,
  }) {
    final trimmed = rawQuantity.trim();
    if (trimmed.isEmpty) {
      return const OrderValidationResult(
        isValid: false,
        errorMessage: 'Enter quantity to place an order.',
      );
    }

    // Negative or zero whole numbers get a dedicated message; everything else
    // that is not plain ASCII digits (decimals, "+5", hex like "0x10",
    // exponents, spaces) is rejected outright. `int.tryParse` alone would
    // accept "0x10" and 64-bit values whose order value silently overflows.
    if (_negativeOrZero.hasMatch(trimmed)) {
      return const OrderValidationResult(
        isValid: false,
        errorMessage: 'Quantity must be greater than zero.',
      );
    }
    if (!_digitsOnly.hasMatch(trimmed)) {
      return const OrderValidationResult(
        isValid: false,
        errorMessage: 'Quantity must be a whole positive number.',
      );
    }
    // Bound the length before parsing so the value always fits in an int.
    final parsedInt = trimmed.length > 9 ? null : int.parse(trimmed);
    if (parsedInt == null || parsedInt > maxOrderQuantity) {
      return OrderValidationResult(
        isValid: false,
        errorMessage:
            'Maximum quantity per order is ${_qtyFormat.format(maxOrderQuantity)} shares.',
      );
    }

    final ltpPaise = overrideLtpPaise ?? _feed.quoteOf(symbol).ltpPaise;
    final orderValue = Money.multiply(parsedInt, ltpPaise);

    if (side == OrderSide.buy) {
      if (orderValue > _walletBalancePaise) {
        return OrderValidationResult(
          isValid: false,
          quantity: parsedInt,
          projectedValuePaise: orderValue,
          errorMessage:
              'Insufficient balance. Need ${Money.format(orderValue)}, available ${Money.format(_walletBalancePaise)}.',
        );
      }
    } else {
      final owned = heldQuantity(symbol);
      if (owned <= 0) {
        return OrderValidationResult(
          isValid: false,
          quantity: parsedInt,
          projectedValuePaise: orderValue,
          errorMessage: 'You do not hold any shares of $symbol.',
        );
      }
      if (parsedInt > owned) {
        return OrderValidationResult(
          isValid: false,
          quantity: parsedInt,
          projectedValuePaise: orderValue,
          errorMessage:
              'Insufficient holdings. You own $owned share${owned == 1 ? '' : 's'} of $symbol.',
        );
      }
    }

    return OrderValidationResult(
      isValid: true,
      quantity: parsedInt,
      projectedValuePaise: orderValue,
    );
  }

  /// Executes a market order at the exact live LTP at submission time.
  Future<OrderExecutionResult> placeOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
  }) async {
    if (_orderInFlight) {
      return OrderExecutionResult.fail(
        'Another order is still being processed. Please wait.',
      );
    }
    final liveLtpPaise = _feed.quoteOf(symbol).ltpPaise;
    final validation = validateOrder(
      symbol: symbol,
      side: side,
      rawQuantity: rawQuantity,
      overrideLtpPaise: liveLtpPaise,
    );

    if (!validation.isValid || validation.quantity == null) {
      return OrderExecutionResult.fail(
        validation.errorMessage ?? 'Invalid order.',
      );
    }

    final qty = validation.quantity!;
    final orderValuePaise = Money.multiply(qty, liveLtpPaise);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    // Build the post-trade state on copies; nothing in memory changes until
    // the whole snapshot has been persisted successfully.
    var nextWallet = _walletBalancePaise;
    final nextHoldings = Map<String, Holding>.of(_holdings);

    if (side == OrderSide.buy) {
      nextWallet -= orderValuePaise;
      final existing = nextHoldings[symbol];
      nextHoldings[symbol] = Holding(
        symbol: symbol,
        quantity: (existing?.quantity ?? 0) + qty,
        totalInvestedPaise:
            (existing?.totalInvestedPaise ?? 0) + orderValuePaise,
      );
    } else {
      final existing = nextHoldings[symbol]!;
      nextWallet += orderValuePaise;
      final remainingQty = existing.quantity - qty;
      if (remainingQty <= 0) {
        nextHoldings.remove(symbol);
      } else {
        nextHoldings[symbol] = Holding(
          symbol: symbol,
          quantity: remainingQty,
          totalInvestedPaise: Money.proportionalValue(
            totalPaise: existing.totalInvestedPaise,
            partQty: remainingQty,
            totalQty: existing.quantity,
          ),
        );
      }
    }

    final order = TradeOrder(
      id: 'ORD-${_nextOrderSeq.toString().padLeft(6, '0')}',
      symbol: symbol,
      side: side,
      quantity: qty,
      executionPricePaise: liveLtpPaise,
      totalValuePaise: orderValuePaise,
      executedAtEpochMs: nowMs,
    );
    final nextOrders = [order, ..._orders];

    _orderInFlight = true;
    try {
      await _storage.savePortfolio(
        PortfolioSnapshot(
          walletBalancePaise: nextWallet,
          holdings: nextHoldings.values.toList(growable: false),
          orders: nextOrders,
          nextOrderSeq: _nextOrderSeq + 1,
        ),
      );
    } catch (error) {
      debugPrint('placeOrder: failed to persist order: $error');
      return OrderExecutionResult.fail(
        'Could not save the order, so it was not executed. Please try again.',
      );
    } finally {
      _orderInFlight = false;
    }

    _walletBalancePaise = nextWallet;
    _holdings
      ..clear()
      ..addAll(nextHoldings);
    _orders = nextOrders;
    _nextOrderSeq++;

    _syncFeedSubscriptions();
    _recomputeLiveMetrics();
    notifyListeners();
    return OrderExecutionResult.ok(order);
  }

  /// Resets demo wallet/holdings/orders back to starting capital.
  ///
  /// Returns false (and leaves the current portfolio untouched) if the reset
  /// could not be persisted.
  Future<bool> resetPortfolio() async {
    try {
      await _storage.savePortfolio(
        PortfolioSnapshot(
          walletBalancePaise: StockCatalog.defaultWalletBalancePaise,
          holdings: const [],
          orders: const [],
          // Deliberately not reset: IDs stay unique across demo resets.
          nextOrderSeq: _nextOrderSeq,
        ),
      );
    } catch (error) {
      debugPrint('resetPortfolio: failed to persist reset: $error');
      return false;
    }
    _walletBalancePaise = StockCatalog.defaultWalletBalancePaise;
    _holdings.clear();
    _orders = [];
    _syncFeedSubscriptions();
    _recomputeLiveMetrics();
    notifyListeners();
    return true;
  }

  void _syncFeedSubscriptions() {
    // Unsubscribe from stocks no longer held.
    final toRemove = _feedListeners.keys
        .where((s) => !_holdings.containsKey(s))
        .toList();
    for (final symbol in toRemove) {
      _feed.listenableFor(symbol).removeListener(_feedListeners[symbol]!);
      _feedListeners.remove(symbol);
    }

    // Subscribe only to currently held stocks so summary & dynamic P&L rank
    // stay strictly synchronized with live ticks.
    for (final symbol in _holdings.keys) {
      if (_feedListeners.containsKey(symbol)) continue;
      void listener() => _recomputeLiveMetrics(fromTick: true);
      _feedListeners[symbol] = listener;
      _feed.listenableFor(symbol).addListener(listener);
    }
  }

  void _recomputeLiveMetrics({bool fromTick = false}) {
    if (!fromTick) {
      // Structural change: any pending throttled re-sort is superseded by the
      // immediate one below.
      _resortTimer?.cancel();
      _resortTimer = null;
    }

    if (_holdings.isEmpty) {
      summary.value = const PortfolioSummary(
        totalInvestedPaise: 0,
        totalCurrentValuePaise: 0,
      );
      if (sortedSymbols.value.isNotEmpty) {
        sortedSymbols.value = const [];
      }
      return;
    }

    var investedSum = 0;
    var currentSum = 0;
    final items = <({String symbol, int pnlPaise, int currentValPaise})>[];

    for (final entry in _holdings.entries) {
      final h = entry.value;
      final ltp = _feed.quoteOf(h.symbol).ltpPaise;
      final curVal = h.currentValuePaise(ltp);
      final pnl = curVal - h.totalInvestedPaise;
      investedSum += h.totalInvestedPaise;
      currentSum += curVal;
      items.add((symbol: h.symbol, pnlPaise: pnl, currentValPaise: curVal));
    }

    summary.value = PortfolioSummary(
      totalInvestedPaise: investedSum,
      totalCurrentValuePaise: currentSum,
    );

    items.sort((a, b) {
      switch (_sortBy) {
        case HoldingSort.pnlDesc:
          final cmp = b.pnlPaise.compareTo(a.pnlPaise);
          return cmp != 0 ? cmp : a.symbol.compareTo(b.symbol);
        case HoldingSort.symbolAsc:
          return a.symbol.compareTo(b.symbol);
        case HoldingSort.currentValueDesc:
          final cmp = b.currentValPaise.compareTo(a.currentValPaise);
          return cmp != 0 ? cmp : a.symbol.compareTo(b.symbol);
      }
    });

    final nextOrder = items.map((e) => e.symbol).toList(growable: false);
    if (listEquals(sortedSymbols.value, nextOrder)) return;

    if (!fromTick || liveResortInterval == Duration.zero) {
      sortedSymbols.value = nextOrder;
      return;
    }
    // Tick-driven rank change: apply at most once per interval, re-reading
    // live prices when the timer fires so the order is never stale.
    _resortTimer ??= Timer(liveResortInterval, () {
      _resortTimer = null;
      _recomputeLiveMetrics();
    });
  }

  @override
  void dispose() {
    _resortTimer?.cancel();
    _resortTimer = null;
    for (final entry in _feedListeners.entries) {
      _feed.listenableFor(entry.key).removeListener(entry.value);
    }
    _feedListeners.clear();
    sortedSymbols.dispose();
    summary.dispose();
    super.dispose();
  }
}
