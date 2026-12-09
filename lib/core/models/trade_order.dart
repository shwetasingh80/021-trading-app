enum OrderSide { buy, sell }

/// Persisted executed market order record.
class TradeOrder {
  const TradeOrder({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPricePaise,
    required this.totalValuePaise,
    required this.executedAtEpochMs,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final int executionPricePaise;
  final int totalValuePaise;
  final int executedAtEpochMs;

  DateTime get executedAt =>
      DateTime.fromMillisecondsSinceEpoch(executedAtEpochMs);

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'quantity': quantity,
        'executionPricePaise': executionPricePaise,
        'totalValuePaise': totalValuePaise,
        'executedAtEpochMs': executedAtEpochMs,
      };

  factory TradeOrder.fromJson(Map<String, dynamic> json) {
    final sideStr = json['side'] as String? ?? 'buy';
    return TradeOrder(
      id: json['id'] as String? ?? '',
      symbol: json['symbol'] as String? ?? '',
      side: sideStr == 'sell' ? OrderSide.sell : OrderSide.buy,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      executionPricePaise: (json['executionPricePaise'] as num?)?.toInt() ?? 0,
      totalValuePaise: (json['totalValuePaise'] as num?)?.toInt() ?? 0,
      executedAtEpochMs: (json['executedAtEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}
