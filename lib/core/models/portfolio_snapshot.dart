import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/holding.dart';
import 'package:trading_app_021/core/models/trade_order.dart';

/// Wallet balance, holdings, and order history persisted together as a single
/// value, so a crash or failed write can never leave them inconsistent (e.g.
/// wallet debited but the holding missing).
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.walletBalancePaise,
    required this.holdings,
    required this.orders,
    required this.nextOrderSeq,
  });

  final int walletBalancePaise;
  final List<Holding> holdings;
  final List<TradeOrder> orders;

  /// Next order sequence number. Only ever increases (a portfolio reset keeps
  /// it), so order IDs are never reused.
  final int nextOrderSeq;

  Map<String, dynamic> toJson() => {
        'walletBalancePaise': walletBalancePaise,
        'holdings': holdings.map((h) => h.toJson()).toList(),
        'orders': orders.map((o) => o.toJson()).toList(),
        'nextOrderSeq': nextOrderSeq,
      };

  factory PortfolioSnapshot.fromJson(Map<String, dynamic> json) {
    final rawHoldings = json['holdings'];
    final rawOrders = json['orders'];
    final orders = rawOrders is List
        ? rawOrders
            .whereType<Map<String, dynamic>>()
            .map(TradeOrder.fromJson)
            .toList()
        : <TradeOrder>[];
    return PortfolioSnapshot(
      walletBalancePaise: (json['walletBalancePaise'] as num?)?.toInt() ??
          StockCatalog.defaultWalletBalancePaise,
      holdings: rawHoldings is List
          ? rawHoldings
              .whereType<Map<String, dynamic>>()
              .map(Holding.fromJson)
              .where(
                (h) =>
                    h.quantity > 0 &&
                    StockCatalog.bySymbol.containsKey(h.symbol),
              )
              .toList()
          : const [],
      orders: orders,
      nextOrderSeq:
          (json['nextOrderSeq'] as num?)?.toInt() ?? orders.length + 1,
    );
  }
}
