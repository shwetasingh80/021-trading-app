/// Persisted user watchlist containing an ordered list of stock symbols.
class Watchlist {
  const Watchlist({
    required this.id,
    required this.name,
    required this.symbols,
  });

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({
    String? id,
    String? name,
    List<String>? symbols,
  }) {
    return Watchlist(
      id: id ?? this.id,
      name: name ?? this.name,
      symbols: symbols ?? List<String>.from(this.symbols),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'symbols': symbols,
      };

  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final rawSymbols = json['symbols'];
    return Watchlist(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Watchlist',
      symbols: rawSymbols is List
          ? rawSymbols.whereType<String>().toList()
          : <String>[],
    );
  }
}
