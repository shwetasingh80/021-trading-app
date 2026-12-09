import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';

/// Confirmation screen shown after an order executes successfully.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.order,
    required this.updatedWalletPaise,
    required this.updatedHoldingQty,
  });

  final TradeOrder order;
  final int updatedWalletPaise;
  final int updatedHoldingQty;

  @override
  Widget build(BuildContext context) {
    final isBuy = order.side == OrderSide.buy;
    final accent = isBuy ? AppTheme.gain : AppTheme.loss;
    final accentSoft = isBuy ? AppTheme.gainSoft : AppTheme.lossSoft;

    return Scaffold(
      appBar: AppBar(title: const Text('Order Confirmation')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: accentSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 40,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${isBuy ? 'BUY' : 'SELL'} Order Executed',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${order.quantity} share${order.quantity == 1 ? '' : 's'} of ${order.symbol} @ ${Money.format(order.executionPricePaise)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.inkSecondary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _ReceiptRow(label: 'Order ID', value: order.id),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Side',
                                value: isBuy ? 'BUY' : 'SELL',
                                valueColor: accent,
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Instrument',
                                value: order.symbol,
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Quantity',
                                value: '${order.quantity}',
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Executed Price',
                                value: Money.format(order.executionPricePaise),
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Order Value',
                                value: Money.format(order.totalValuePaise),
                                bold: true,
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Time',
                                value: DateFormat('dd MMM, hh:mm:ss a')
                                    .format(order.executedAt),
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Updated Holdings (${order.symbol})',
                                value: '$updatedHoldingQty shares',
                              ),
                              const Divider(height: 20),
                              _ReceiptRow(
                                label: 'Available Margin',
                                value: Money.format(updatedWalletPaise),
                                bold: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            color: valueColor ?? AppTheme.ink,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
      ],
    );
  }
}
