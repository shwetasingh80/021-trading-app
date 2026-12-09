import 'package:trading_app_021/core/utils/money.dart';

enum TickDirection { flat, up, down }

/// Immutable live quote snapshot for a single stock.
class StockQuote {
  const StockQuote({
    required this.symbol,
    required this.ltpPaise,
    required this.prevClosePaise,
    required this.lastDirection,
    required this.updatedAtEpochMs,
    this.tickSeq = 0,
  });

  final String symbol;
  final int ltpPaise;
  final int prevClosePaise;
  final TickDirection lastDirection;
  final int updatedAtEpochMs;

  /// Monotonically increasing tick sequence for triggering flash animations even
  /// when two consecutive ticks move in the same direction.
  final int tickSeq;

  int get changePaise => ltpPaise - prevClosePaise;

  double get changePercent =>
      Money.percentChange(deltaPaise: changePaise, basePaise: prevClosePaise);

  bool get isDayPositive => changePaise >= 0;

  StockQuote copyWithTick({
    required int nextLtpPaise,
    required int timestampMs,
  }) {
    final TickDirection dir;
    if (nextLtpPaise > ltpPaise) {
      dir = TickDirection.up;
    } else if (nextLtpPaise < ltpPaise) {
      dir = TickDirection.down;
    } else {
      dir = TickDirection.flat;
    }
    return StockQuote(
      symbol: symbol,
      ltpPaise: nextLtpPaise,
      prevClosePaise: prevClosePaise,
      lastDirection: dir,
      updatedAtEpochMs: timestampMs,
      tickSeq: tickSeq + 1,
    );
  }
}
