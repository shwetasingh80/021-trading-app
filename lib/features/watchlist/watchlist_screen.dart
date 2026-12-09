import 'package:flutter/material.dart';
import 'package:trading_app_021/core/models/watchlist.dart';
import 'package:trading_app_021/core/services/market_feed_service.dart';
import 'package:trading_app_021/core/theme/app_theme.dart';
import 'package:trading_app_021/features/watchlist/widgets/stock_picker_sheet.dart';
import 'package:trading_app_021/state/watchlist_controller.dart';
import 'package:trading_app_021/widgets/live_price_tile.dart';

/// Feature 1: Multi-watchlist manager supporting create, rename, delete,
/// stock picking, drag-and-drop reordering, removal, and persistence.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({
    super.key,
    required this.controller,
    required this.feed,
    required this.onSelectStock,
  });

  final WatchlistController controller;
  final MarketFeedService feed;
  final ValueChanged<String> onSelectStock;

  Future<void> _showNameDialog(
    BuildContext context, {
    required String title,
    required String actionLabel,
    String initialValue = '',
    required bool Function(String name) onSubmit,
  }) =>
      showDialog<void>(
        context: context,
        builder: (_) => _WatchlistNameDialog(
          title: title,
          actionLabel: actionLabel,
          initialValue: initialValue,
          onSubmit: onSubmit,
        ),
      );

  Future<void> _confirmDeleteWatchlist(
    BuildContext context,
    Watchlist wl,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Watchlist?'),
        content: Text(
          'Delete "${wl.name}" (${wl.symbols.length} stock${wl.symbols.length == 1 ? '' : 's'})? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.loss),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      controller.deleteWatchlist(wl.id);
    }
  }

  void _openStockPicker(BuildContext context, String watchlistId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StockPickerSheet(
        watchlistId: watchlistId,
        watchlistController: controller,
        feed: feed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final watchlists = controller.watchlists;
        final active = controller.activeWatchlist;

        return Scaffold(
          appBar: AppBar(
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Watchlists',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Drag handle to reorder · Tap row to trade',
                  style: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                ),
              ],
            ),
            actions: [
              if (active != null) ...[
                IconButton(
                  tooltip: 'Add stocks',
                  onPressed: () => _openStockPicker(context, active.id),
                  icon: const Icon(Icons.add_circle_outline, color: AppTheme.brand),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'rename') {
                      _showNameDialog(
                        context,
                        title: 'Rename Watchlist',
                        actionLabel: 'Save',
                        initialValue: active.name,
                        onSubmit: (name) =>
                            controller.renameWatchlist(active.id, name),
                      );
                    } else if (action == 'delete') {
                      _confirmDeleteWatchlist(context, active);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Watchlist',
                        style: TextStyle(color: AppTheme.loss),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          body: watchlists.isEmpty
              ? _EmptyAllWatchlists(
                  onCreate: () => _showNameDialog(
                    context,
                    title: 'New Watchlist',
                    actionLabel: 'Create',
                    onSubmit: (name) => controller.createWatchlist(name) != null,
                  ),
                )
              : Column(
                  children: [
                    _WatchlistTabStrip(
                      watchlists: watchlists,
                      activeId: active!.id,
                      onSelect: controller.selectWatchlist,
                      onCreate: () => _showNameDialog(
                        context,
                        title: 'New Watchlist',
                        actionLabel: 'Create',
                        onSubmit: (name) =>
                            controller.createWatchlist(name) != null,
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: active.symbols.isEmpty
                          ? _EmptyWatchlistBody(
                              name: active.name,
                              onAddStocks: () =>
                                  _openStockPicker(context, active.id),
                            )
                          : ReorderableListView.builder(
                              // Per-watchlist key: each list remembers its
                              // own scroll offset across tab switches.
                              key: PageStorageKey<String>(
                                'watchlist_${active.id}',
                              ),
                              buildDefaultDragHandles: false,
                              itemCount: active.symbols.length,
                              onReorderItem: (oldIndex, newIndex) =>
                                  controller.reorderSymbol(
                                active.id,
                                oldIndex,
                                newIndex,
                              ),
                              itemBuilder: (context, index) {
                                final symbol = active.symbols[index];
                                return Column(
                                  key: ValueKey('${active.id}_$symbol'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    LivePriceTile(
                                      symbol: symbol,
                                      feed: feed,
                                      onTap: () => onSelectStock(symbol),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Remove from watchlist',
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () =>
                                                controller.removeSymbol(
                                              active.id,
                                              symbol,
                                            ),
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: AppTheme.inkMuted,
                                            ),
                                          ),
                                          ReorderableDragStartListener(
                                            index: index,
                                            child: const Padding(
                                              padding: EdgeInsets.all(6),
                                              child: Icon(
                                                Icons.drag_indicator_rounded,
                                                size: 20,
                                                color: AppTheme.inkMuted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Divider(height: 1),
                                  ],
                                );
                              },
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _WatchlistTabStrip extends StatelessWidget {
  const _WatchlistTabStrip({
    required this.watchlists,
    required this.activeId,
    required this.onSelect,
    required this.onCreate,
  });

  final List<Watchlist> watchlists;
  final String activeId;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final wl in watchlists)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('${wl.name} (${wl.symbols.length})'),
                  selected: wl.id == activeId,
                  onSelected: (_) => onSelect(wl.id),
                  selectedColor: AppTheme.brand,
                  backgroundColor: AppTheme.surfaceAlt,
                  side: BorderSide(
                    color: wl.id == activeId ? AppTheme.brand : AppTheme.border,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: wl.id == activeId
                        ? Colors.white
                        : AppTheme.inkSecondary,
                  ),
                  showCheckmark: false,
                ),
              ),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16, color: AppTheme.brand),
              label: const Text('New'),
              onPressed: onCreate,
              backgroundColor: AppTheme.brandSoft,
              side: const BorderSide(color: AppTheme.brandSoft),
              labelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.brand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyWatchlistBody extends StatelessWidget {
  const _EmptyWatchlistBody({
    required this.name,
    required this.onAddStocks,
  });

  final String name;
  final VoidCallback onAddStocks;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.bookmark_border_rounded,
              size: 48,
              color: AppTheme.inkMuted,
            ),
            const SizedBox(height: 12),
            Text(
              '"$name" has no stocks yet',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pick from the 10 available NSE stocks to track live prices here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAddStocks,
              icon: const Icon(Icons.add),
              label: const Text('Add Stocks'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAllWatchlists extends StatelessWidget {
  const _EmptyAllWatchlists({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.playlist_add_rounded,
              size: 52,
              color: AppTheme.inkMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No watchlists created',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Create a watchlist to organize and monitor your favorite stocks.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Create Watchlist'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WatchlistNameDialog extends StatefulWidget {
  const _WatchlistNameDialog({
    required this.title,
    required this.actionLabel,
    required this.initialValue,
    required this.onSubmit,
  });

  final String title;
  final String actionLabel;
  final String initialValue;
  final bool Function(String name) onSubmit;

  @override
  State<_WatchlistNameDialog> createState() => _WatchlistNameDialogState();
}

class _WatchlistNameDialogState extends State<_WatchlistNameDialog> {
  late final TextEditingController _textCtrl = TextEditingController(
    text: widget.initialValue,
  );
  String? _error;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _textCtrl.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'Watchlist name cannot be empty.');
      return;
    }
    if (widget.onSubmit(trimmed)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _textCtrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: 'e.g. Tech Leaders',
          errorText: _error,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
