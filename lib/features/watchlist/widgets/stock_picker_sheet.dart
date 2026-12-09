import 'package:flutter/material.dart';
import 'package:trading_app_021/core/constants/stock_catalog.dart';
import 'package:trading_app_021/core/models/stock_quote.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/core/utils/money.dart';
import 'package:trading_app_021/state/watchlist_controller.dart';

/// Modal picker displaying all 10 available stocks so users can add or remove
/// instruments in the active watchlist.
class StockPickerSheet extends StatelessWidget {
  const StockPickerSheet({
    super.key,
    required this.watchlistId,
    required this.watchlistController,
    required this.feed,
  });

  final String watchlistId;
  final WatchlistController watchlistController;
  final MarketFeedService feed;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return ListenableBuilder(
          listenable: watchlistController,
          builder: (context, _) {
            final wl = watchlistController.watchlists
                .where((w) => w.id == watchlistId)
                .firstOrNull;
            final currentSymbols = wl?.symbols.toSet() ?? const <String>{};

            return Container(
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Add to ${wl?.name ?? 'Watchlist'}',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.ink,
                                ),
                              ),
                              Text(
                                '${currentSymbols.length} of ${StockCatalog.stocks.length} selected',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: StockCatalog.stocks.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final stock = StockCatalog.stocks[index];
                        final added = currentSymbols.contains(stock.symbol);
                        return ListTile(
                          onTap: () {
                            if (added) {
                              watchlistController.removeSymbol(
                                watchlistId,
                                stock.symbol,
                              );
                            } else {
                              watchlistController.addSymbol(
                                watchlistId,
                                stock.symbol,
                              );
                            }
                          },
                          title: Text(
                            stock.symbol,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          subtitle: Text(
                            '${stock.companyName} · ${stock.sector}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ValueListenableBuilder<StockQuote>(
                                valueListenable:
                                    feed.listenableFor(stock.symbol),
                                builder: (_, quote, _) {
                                  return Text(
                                    Money.format(quote.ltpPaise),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 12),
                              Icon(
                                added
                                    ? Icons.check_circle
                                    : Icons.add_circle_outline,
                                color: added ? AppTheme.gain : AppTheme.brand,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
