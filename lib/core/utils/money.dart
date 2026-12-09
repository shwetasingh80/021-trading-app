import 'package:intl/intl.dart';

/// Exact integer-paise monetary helpers (`1 rupee = 100 paise`).
///
/// Storing and computing all prices, order values, and P&L in integer paise
/// prevents binary floating-point drift (such as `0.1 + 0.2 = 0.30000000000000004`).
class Money {
  const Money._();

  static final NumberFormat _inNumber = NumberFormat('#,##,##0.00', 'en_IN');

  /// Converts a rupee decimal (e.g. from static seed config) to exact paise.
  static int fromRupees(double rupees) => (rupees * 100).round();

  /// Computes `quantity * unitPricePaise` exactly in integer paise.
  ///
  /// Plain `int` multiplication wraps silently on overflow, so callers must
  /// bound their inputs (order quantity is capped by
  /// `PortfolioController.maxOrderQuantity`). The assert catches any wrap in
  /// debug builds.
  static int multiply(int quantity, int unitPricePaise) {
    final result = quantity * unitPricePaise;
    assert(
      quantity == 0 || result ~/ quantity == unitPricePaise,
      'Money.multiply overflowed: $quantity × $unitPricePaise',
    );
    return result;
  }

  /// Calculates proportional remaining invested paise when partially selling.
  ///
  /// Uses [BigInt] intermediate multiplication to avoid 64-bit overflow on large
  /// portfolios while keeping average cost per remaining share exact.
  static int proportionalValue({
    required int totalPaise,
    required int partQty,
    required int totalQty,
  }) {
    if (totalQty <= 0 || partQty <= 0) return 0;
    if (partQty == totalQty) return totalPaise;
    final scaled =
        (BigInt.from(totalPaise) * BigInt.from(partQty) * BigInt.from(2) +
                BigInt.from(totalQty)) ~/
            (BigInt.from(totalQty) * BigInt.from(2));
    return scaled.toInt();
  }

  /// Calculates average price per unit in integer paise (rounded half-up).
  static int averagePricePaise({
    required int totalInvestedPaise,
    required int quantity,
  }) {
    if (quantity <= 0) return 0;
    return ((totalInvestedPaise * 2 + quantity) ~/ (quantity * 2));
  }

  /// Formats paise in Indian Rupee notation, e.g. `₹1,24,560.50` or `-₹450.25`.
  static String format(int paise, {bool showPlus = false}) {
    final isNegative = paise < 0;
    final absRupees = paise.abs() / 100.0;
    final formatted = _inNumber.format(absRupees);
    if (isNegative) return '-₹$formatted';
    if (showPlus && paise > 0) return '+₹$formatted';
    return '₹$formatted';
  }

  /// Formats price without currency symbol, e.g. `2,485.50`.
  static String formatNumber(int paise) {
    final isNegative = paise < 0;
    final absRupees = paise.abs() / 100.0;
    final formatted = _inNumber.format(absRupees);
    return isNegative ? '-$formatted' : formatted;
  }

  /// Formats percentage difference cleanly to 2 decimal places.
  static String formatPercent(double percent, {bool showPlus = true}) {
    final rounded = (percent * 100).round() / 100.0;
    final absStr = rounded.abs().toStringAsFixed(2);
    if (rounded < 0) return '-$absStr%';
    if (showPlus && rounded > 0) return '+$absStr%';
    return '$absStr%';
  }

  /// Percentage change computed cleanly from integer paise numerator/denominator.
  static double percentChange({required int deltaPaise, required int basePaise}) {
    if (basePaise == 0) return 0.0;
    return (deltaPaise * 100.0) / basePaise;
  }
}
