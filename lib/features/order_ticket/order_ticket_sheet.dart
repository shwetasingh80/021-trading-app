import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/stock_quote.dart';
import 'package:trading_app_021/core/models/trade_order.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';
import 'package:trading_app_021/features/order_ticket/order_confirmation_screen.dart';
import 'package:trading_app_021/state/portfolio_controller.dart';

/// Feature 3: Simulated market Buy/Sell order ticket.
///
/// Updates live LTP and projected order value in real time as price ticks arrive
/// and validates quantity, wallet balance (Buy), and held shares (Sell) inline.
class OrderTicketSheet extends StatefulWidget {
  const OrderTicketSheet({
    super.key,
    required this.initialSymbol,
    this.initialSide = OrderSide.buy,
    required this.feed,
    required this.portfolio,
  });

  final String initialSymbol;
  final OrderSide initialSide;
  final MarketFeedService feed;
  final PortfolioController portfolio;

  static Future<void> show(
    BuildContext context, {
    required String symbol,
    OrderSide initialSide = OrderSide.buy,
    required MarketFeedService feed,
    required PortfolioController portfolio,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OrderTicketSheet(
        initialSymbol: symbol,
        initialSide: initialSide,
        feed: feed,
        portfolio: portfolio,
      ),
    );
  }

  @override
  State<OrderTicketSheet> createState() => _OrderTicketSheetState();
}

class _OrderTicketSheetState extends State<OrderTicketSheet> {
  late String _symbol;
  late OrderSide _side;
  final TextEditingController _qtyController = TextEditingController(text: '1');
  bool _submitting = false;
  bool _interacted = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _symbol = widget.initialSymbol;
    _side = widget.initialSide;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  void _setQty(int qty) {
    setState(() {
      _interacted = true;
      _submitError = null;
      _qtyController.text = qty.toString();
      _qtyController.selection = TextSelection.collapsed(
        offset: _qtyController.text.length,
      );
    });
  }

  Future<void> _submitOrder() async {
    if (_submitting) return;
    setState(() {
      _interacted = true;
      _submitError = null;
    });

    final validation = widget.portfolio.validateOrder(
      symbol: _symbol,
      side: _side,
      rawQuantity: _qtyController.text,
    );

    if (!validation.isValid) {
      setState(() => _submitError = validation.errorMessage);
      return;
    }

    setState(() => _submitting = true);
    OrderExecutionResult result;
    try {
      result = await widget.portfolio.placeOrder(
        symbol: _symbol,
        side: _side,
        rawQuantity: _qtyController.text,
      );
    } catch (error) {
      // placeOrder reports expected failures via its result; this is a last
      // line of defence so the button can never be stuck on a spinner.
      result = OrderExecutionResult.fail('Order failed. Please try again.');
    }
    if (!mounted) return;
    setState(() => _submitting = false);

    final order = result.order;
    if (!result.success || order == null) {
      setState(() => _submitError = result.errorMessage ?? 'Order failed.');
      return;
    }

    // Snapshot post-trade values now; the route builder below may run (and
    // re-run) after this sheet has been disposed.
    final walletAfter = widget.portfolio.walletBalancePaise;
    final heldAfter = widget.portfolio.heldQuantity(order.symbol);

    final navigator = Navigator.of(context);
    navigator.pop();
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => OrderConfirmationScreen(
          order: order,
          updatedWalletPaise: walletAfter,
          updatedHoldingQty: heldAfter,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meta = StockCatalog.bySymbol[_symbol];
    final ownedQty = widget.portfolio.heldQuantity(_symbol);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Header + Live LTP updates
              ValueListenableBuilder<StockQuote>(
                valueListenable: widget.feed.listenableFor(_symbol),
                builder: (context, quote, _) {
                  final dayColor =
                      quote.isDayPositive ? AppTheme.gain : AppTheme.loss;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _symbol,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceAlt,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: const Text(
                                    'MARKET',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.inkSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              meta?.companyName ?? '',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Money.format(quote.ltpPaise),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          Text(
                            '${Money.format(quote.changePaise, showPlus: true)} (${Money.formatPercent(quote.changePercent)})',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: dayColor,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              // Buy / Sell Segmented Toggle
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _SideTab(
                      label: 'BUY',
                      selected: _side == OrderSide.buy,
                      activeColor: AppTheme.gain,
                      onTap: () => setState(() {
                        _side = OrderSide.buy;
                        _submitError = null;
                      }),
                    ),
                    _SideTab(
                      label: 'SELL',
                      selected: _side == OrderSide.sell,
                      activeColor: AppTheme.loss,
                      onTap: () => setState(() {
                        _side = OrderSide.sell;
                        _submitError = null;
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Quantity Label & Quick Picks
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Quantity (Shares)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkSecondary,
                    ),
                  ),
                  Text(
                    'Held: $ownedQty',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkMuted,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _qtyController,
                // Decimal/sign keys stay available on purpose so fractional or
                // negative input surfaces the inline validation error instead
                // of being silently swallowed; length is capped to keep input
                // well short of integer overflow.
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                inputFormatters: [LengthLimitingTextInputFormatter(10)],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTheme.tabularFigures,
                ),
                decoration: const InputDecoration(
                  hintText: 'Enter whole shares (e.g. 5)',
                ),
                onChanged: (_) => setState(() {
                  _interacted = true;
                  _submitError = null;
                }),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final q in [1, 5, 10, 25, 50])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: OutlinedButton(
                          onPressed: () => _setQty(q),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            minimumSize: const Size(0, 32),
                            side: const BorderSide(color: AppTheme.border),
                          ),
                          child: Text('$q'),
                        ),
                      ),
                    if (_side == OrderSide.sell && ownedQty > 0)
                      OutlinedButton(
                        onPressed: () => _setQty(ownedQty),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          minimumSize: const Size(0, 32),
                          side: const BorderSide(color: AppTheme.loss),
                          foregroundColor: AppTheme.loss,
                        ),
                        child: Text('Max ($ownedQty)'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Live Projected Order Value + Validation Feedback
              ValueListenableBuilder<StockQuote>(
                valueListenable: widget.feed.listenableFor(_symbol),
                builder: (context, quote, _) {
                  final validation = widget.portfolio.validateOrder(
                    symbol: _symbol,
                    side: _side,
                    rawQuantity: _qtyController.text,
                    overrideLtpPaise: quote.ltpPaise,
                  );

                  final displayError =
                      _submitError ?? (_interacted ? validation.errorMessage : null);
                  final canSubmit = validation.isValid && !_submitting;
                  final accent =
                      _side == OrderSide.buy ? AppTheme.gain : AppTheme.loss;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Column(
                          children: [
                            _InfoRow(
                              label: 'Available Margin',
                              value: Money.format(
                                widget.portfolio.walletBalancePaise,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: 'Live Execution Price',
                              value: Money.format(quote.ltpPaise),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Divider(height: 1),
                            ),
                            _InfoRow(
                              label: 'Estimated Order Value',
                              value: validation.quantity != null
                                  ? Money.format(validation.projectedValuePaise)
                                  : '₹0.00',
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                      if (displayError != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.lossSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppTheme.loss.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: AppTheme.loss,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  displayError,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.loss,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          onPressed: canSubmit
                              ? _submitOrder
                              : () => setState(() {
                                    _interacted = true;
                                    _submitError = validation.errorMessage;
                                  }),
                          style: FilledButton.styleFrom(
                            backgroundColor: canSubmit
                                ? accent
                                : accent.withValues(alpha: 0.38),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _side == OrderSide.buy
                                      ? 'Place BUY Order'
                                      : 'Place SELL Order',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Executes at live LTP (${DateFormat('HH:mm:ss').format(DateTime.now())})',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideTab extends StatelessWidget {
  const _SideTab({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : AppTheme.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 13.5 : 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: bold ? AppTheme.ink : AppTheme.inkSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 15 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            color: AppTheme.ink,
            fontFeatures: AppTheme.tabularFigures,
          ),
        ),
      ],
    );
  }
}
