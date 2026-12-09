/// Static catalog of the 10 NSE stocks used throughout the trading app.
class StockMeta {
  const StockMeta({
    required this.symbol,
    required this.companyName,
    required this.sector,
    required this.initialPricePaise,
    required this.prevClosePaise,
  });

  final String symbol;
  final String companyName;
  final String sector;
  final int initialPricePaise;
  final int prevClosePaise;
}

class StockCatalog {
  const StockCatalog._();

  /// Starting simulated wallet balance: ₹10,00,000.00.
  static const int defaultWalletBalancePaise = 100000000;

  static const List<StockMeta> stocks = [
    StockMeta(
      symbol: 'RELIANCE',
      companyName: 'Reliance Industries Ltd.',
      sector: 'Energy & Retail',
      initialPricePaise: 129450,
      prevClosePaise: 128100,
    ),
    StockMeta(
      symbol: 'TCS',
      companyName: 'Tata Consultancy Services',
      sector: 'IT Services',
      initialPricePaise: 418275,
      prevClosePaise: 421000,
    ),
    StockMeta(
      symbol: 'INFY',
      companyName: 'Infosys Limited',
      sector: 'IT Services',
      initialPricePaise: 186420,
      prevClosePaise: 184250,
    ),
    StockMeta(
      symbol: 'HDFCBANK',
      companyName: 'HDFC Bank Limited',
      sector: 'Banking',
      initialPricePaise: 174280,
      prevClosePaise: 172900,
    ),
    StockMeta(
      symbol: 'ICICIBANK',
      companyName: 'ICICI Bank Limited',
      sector: 'Banking',
      initialPricePaise: 131840,
      prevClosePaise: 132650,
    ),
    StockMeta(
      symbol: 'SBIN',
      companyName: 'State Bank of India',
      sector: 'Public Banking',
      initialPricePaise: 82460,
      prevClosePaise: 81500,
    ),
    StockMeta(
      symbol: 'ITC',
      companyName: 'ITC Limited',
      sector: 'FMCG',
      initialPricePaise: 47835,
      prevClosePaise: 48210,
    ),
    StockMeta(
      symbol: 'LT',
      companyName: 'Larsen & Toubro Ltd.',
      sector: 'Infrastructure',
      initialPricePaise: 368950,
      prevClosePaise: 364200,
    ),
    StockMeta(
      symbol: 'BHARTIARTL',
      companyName: 'Bharti Airtel Limited',
      sector: 'Telecom',
      initialPricePaise: 161290,
      prevClosePaise: 159800,
    ),
    StockMeta(
      symbol: 'AXISBANK',
      companyName: 'Axis Bank Limited',
      sector: 'Banking',
      initialPricePaise: 117830,
      prevClosePaise: 118550,
    ),
  ];

  static final Map<String, StockMeta> bySymbol = {
    for (final s in stocks) s.symbol: s,
  };

  static final List<String> allSymbols =
      List.unmodifiable(stocks.map((s) => s.symbol));
}
