import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';

/// Displays persisted executed order history and available wallet margin, with
/// an optional demo reset action.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({
    super.key,
    required this.portfolio,
  });

  final PortfolioController portfolio;

  Future<void> _confirmReset(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset Demo Portfolio?'),
        content: const Text(
          'This will clear your holdings and order history and restore your wallet margin to ₹10,00,000.00.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.loss),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    final ok = await portfolio.resetPortfolio();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not reset the portfolio. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: portfolio,
      builder: (context, _) {
        final orders = portfolio.orders;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Orders & Margin',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Wallet: ${Money.format(portfolio.walletBalancePaise)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.brand,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Reset demo account',
                onPressed: () => _confirmReset(context),
                icon: const Icon(Icons.restart_alt_rounded),
              ),
            ],
          ),
          body: orders.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 48,
                          color: AppTheme.inkMuted,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No executed orders yet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Tap any stock from Market or Watchlist to place a simulated market order.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  // Restores scroll offset when returning to this tab.
                  key: const PageStorageKey<String>('orders_list'),
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final isBuy = order.side == OrderSide.buy;
                    final badgeColor = isBuy ? AppTheme.gain : AppTheme.loss;
                    final badgeBg =
                        isBuy ? AppTheme.gainSoft : AppTheme.lossSoft;

                    return Container(
                      color: AppTheme.surface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isBuy ? 'BUY' : 'SELL',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.symbol,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${order.quantity} qty @ ${Money.format(order.executionPricePaise)} · ${DateFormat('dd MMM, HH:mm:ss').format(order.executedAt)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.inkMuted,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            Money.format(order.totalValuePaise),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
