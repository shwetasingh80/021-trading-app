import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/stock_quote.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';

/// Displays a single stock row whose live price cell updates independently
/// via [MarketFeedService.listenableFor], flashing briefly on price ticks.
class LivePriceTile extends StatelessWidget {
  const LivePriceTile({
    super.key,
    required this.symbol,
    required this.feed,
    required this.onTap,
    this.trailing,
  });

  final String symbol;
  final MarketFeedService feed;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final meta = StockCatalog.bySymbol[symbol];
    return Material(
      color: AppTheme.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Static metadata side — never rebuilds when ticks arrive.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Flexible + ellipsis so long symbols (BHARTIARTL)
                        // truncate instead of overflowing on narrow screens or
                        // large text scales.
                        Flexible(
                          child: Text(
                          symbol,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                            letterSpacing: 0.1,
                          ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceAlt,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'NSE',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta?.companyName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Isolated reactive price cell — only this widget rebuilds on ticks.
              _FlashingQuoteCell(symbol: symbol, feed: feed),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FlashingQuoteCell extends StatefulWidget {
  const _FlashingQuoteCell({
    required this.symbol,
    required this.feed,
  });

  final String symbol;
  final MarketFeedService feed;

  @override
  State<_FlashingQuoteCell> createState() => _FlashingQuoteCellState();
}

class _FlashingQuoteCellState extends State<_FlashingQuoteCell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flashController;
  late ValueListenable<StockQuote> _listenable;
  late StockQuote _quote;
  Color _flashColor = Colors.transparent;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _bind(widget.symbol);
  }

  void _bind(String symbol) {
    _listenable = widget.feed.listenableFor(symbol);
    _quote = _listenable.value;
    _listenable.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant _FlashingQuoteCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol != widget.symbol || oldWidget.feed != widget.feed) {
      _listenable.removeListener(_onTick);
      _flashController.reset();
      _flashColor = Colors.transparent;
      _bind(widget.symbol);
    }
  }

  void _onTick() {
    final next = _listenable.value;
    if (next.tickSeq == _quote.tickSeq) return;
    final dir = next.lastDirection;
    setState(() {
      _quote = next;
      if (dir == TickDirection.up) {
        _flashColor = AppTheme.gainFlash;
      } else if (dir == TickDirection.down) {
        _flashColor = AppTheme.lossFlash;
      }
    });
    if (dir != TickDirection.flat) {
      _flashController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _listenable.removeListener(_onTick);
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dayColor = _quote.isDayPositive ? AppTheme.gain : AppTheme.loss;
    final signColor = _quote.lastDirection == TickDirection.up
        ? AppTheme.gain
        : _quote.lastDirection == TickDirection.down
            ? AppTheme.loss
            : AppTheme.ink;

    return AnimatedBuilder(
      animation: _flashController,
      builder: (context, child) {
        final alpha = 1.0 - _flashController.value;
        final bg = _flashController.isAnimating
            ? _flashColor.withValues(alpha: alpha * 0.65)
            : Colors.transparent;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            Money.format(_quote.ltpPaise),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: signColor,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${Money.format(_quote.changePaise, showPlus: true)} (${Money.formatPercent(_quote.changePercent)})',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: dayColor,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
