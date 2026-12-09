import 'package:trading_app_021/core/utils/money.dart';

/// Persisted portfolio holding for a single stock.
///
/// Tracks [totalInvestedPaise] as an exact integer so aggregate sums and P&L
/// never accumulate floating-point rounding drift.
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.totalInvestedPaise,
  });

  final String symbol;
  final int quantity;
  final int totalInvestedPaise;

  /// Rounded average purchase cost per share in paise for display.
  int get avgCostPaise => Money.averagePricePaise(
        totalInvestedPaise: totalInvestedPaise,
        quantity: quantity,
      );

  int currentValuePaise(int ltpPaise) => Money.multiply(quantity, ltpPaise);

  int pnlPaise(int ltpPaise) => currentValuePaise(ltpPaise) - totalInvestedPaise;

  double pnlPercent(int ltpPaise) => Money.percentChange(
        deltaPaise: pnlPaise(ltpPaise),
        basePaise: totalInvestedPaise,
      );

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'quantity': quantity,
        'totalInvestedPaise': totalInvestedPaise,
      };

  factory Holding.fromJson(Map<String, dynamic> json) {
    return Holding(
      symbol: json['symbol'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      totalInvestedPaise: (json['totalInvestedPaise'] as num?)?.toInt() ?? 0,
    );
  }
}
