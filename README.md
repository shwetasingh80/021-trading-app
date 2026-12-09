#The demo screen rec. link- https://drive.google.com/file/d/19gvaPKxcI3_i7Dx248XuSRww-O6oAwbH/view?usp=drivesdk

# 021 Trading App — Flutter Assignment

A simulated NSE equity trading application built in Flutter featuring live streaming prices (including 50+ ticks/sec stress handling), persistent multi-watchlists with drag reordering, a real-time Buy/Sell order ticket with exact integer-paise math, and a live P&L holdings portfolio.

---

## Requirements

- **Flutter stable 3.44.8 or newer** (Dart **3.12.2+**, as declared in `pubspec.yaml`). Check with `flutter --version`; run `flutter upgrade` if you are on an older stable.
- The code uses recent framework/language features (`ReorderableListView.onReorderItem`, private named constructor parameters), so older Flutter releases will fail at `flutter pub get`.

## Running the App

```bash
flutter pub get
flutter run
```

No backend, environment variables, or code generation steps are required.

To run all unit and widget tests:

```bash
flutter test
```

---

## Features Implemented

1. **Live Prices Mimic (`Market` tab)**
   - Streams simulated market ticks for the 10 NSE equities (`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`).
   - Configurable tick rates (**Normal 10/s**, **Fast 30/s**, **Stress 60/s**, **Extreme 100/s**) plus Pause/Resume control. The feed also pauses automatically while the app is in the background and resumes on return (a manual pause is respected).
   - Brief green/red flash animation on price moves; **only the affected price cell rebuilds** via per-symbol `ValueNotifier<StockQuote>`.

2. **Watchlist (`Watchlist` tab)**
   - Create, rename, and delete multiple watchlists.
   - Add/remove stocks via a stock picker listing all 10 equities.
   - Drag-and-drop reordering (`ReorderableListView` keyed with `ValueKey`) keeping live tick bindings accurate.
   - Persisted across app restarts via `SharedPreferences`. Tapping any row opens the pre-filled Buy/Sell ticket.

3. **Buy / Sell Ticket & Orders (`Orders` tab)**
   - Real-time LTP and projected order value (`qty × live LTP`) updated live while the ticket is open.
   - Inline validation blocking fractional, zero, negative, or empty quantities, insufficient wallet margin (Buy), and insufficient held shares (Sell).
   - Executes at exact live LTP at submit time, updates holdings/weighted average cost, persists wallet + orders + holdings, and navigates to an Order Confirmation screen.
   - Initial demo margin: **₹10,00,000.00** (can be reset from the Orders tab).

4. **Holdings Portfolio (`Holdings` tab)**
   - Top aggregate summary displaying **Invested**, **Current Value**, and **Total P&L (₹ and %)** synchronized identically with the sum of all individual rows on every tick.
   - Dynamic live sorting by **P&L (descending, default)**, **Symbol (A–Z)**, or **Current Value**. The list only reorders when ranks actually swap, avoiding unnecessary rebuilds at high tick rates.
   - Automatically removes holdings when sold down to `0` shares.

---

## Architecture & Key Engineering Choices

```text
lib/
├── core/
│   ├── constants/stock_catalog.dart       # 10 NSE equities & initial quotes
│   ├── models/                            # StockQuote, Watchlist, Holding, TradeOrder
│   ├── services/
│   │   ├── market_feed_service.dart       # Single source of truth (per-stock ValueNotifier)
│   │   └── storage_service.dart           # SharedPreferences JSON persistence
│   ├── theme/app_theme.dart               # Financial UI theme + tabular figures
│   └── utils/money.dart                   # Exact integer-paise arithmetic (zero float drift)
├── state/
│   ├── watchlist_controller.dart
│   └── portfolio_controller.dart
├── features/
│   ├── market/
│   ├── watchlist/
│   ├── order_ticket/
│   └── holdings/
├── widgets/live_price_tile.dart           # Isolated flashing quote widget
└── main.dart
```

- **Exact Money Math (`Money`):** All currency amounts are stored and computed in integer paise (`₹1 = 100 paise`) with `BigInt`-safe proportional cost adjustments on partial sells, preventing floating-point precision drift.
- **60 FPS Under Stress Load:** `MarketFeedService` maintains an independent `ValueNotifier<StockQuote>` per stock symbol. Under 60–100 ticks/sec stress presets, updates batch onto a ~16ms frame cadence and rebuild only the targeted price cells. A shuffled round-robin guarantees every stock receives exactly the configured per-stock rate.
