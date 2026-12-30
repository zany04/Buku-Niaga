import '../utils/formatters.dart';

enum PriceUnit {
  pack('pack', 'pek'),
  kg('kg', 'kg'),
  g('g', 'g');

  final String dbValue;
  final String label;

  const PriceUnit(this.dbValue, this.label);

  static PriceUnit fromDb(String value) {
    return PriceUnit.values.firstWhere(
      (u) => u.dbValue == value,
      orElse: () => PriceUnit.pack,
    );
  }
}

class MenuItem {
  final int? id;
  final String name;
  final double price;
  final double baseQty;
  final PriceUnit unit;

  const MenuItem({
    this.id,
    required this.name,
    required this.price,
    required this.baseQty,
    required this.unit,
  });

  double calculateSubtotal(double orderedQty) {
    if (baseQty <= 0 || orderedQty <= 0) return 0;
    return (orderedQty / baseQty) * price;
  }

  String get priceSummary =>
      '${AppFormatters.rm(price)} / ${AppFormatters.qty(baseQty)} ${unit.label}';

  MenuItem copyWith({
    int? id,
    String? name,
    double? price,
    double? baseQty,
    PriceUnit? unit,
  }) {
    return MenuItem(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      baseQty: baseQty ?? this.baseQty,
      unit: unit ?? this.unit,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'price': price,
      'base_qty': baseQty,
      'unit': unit.dbValue,
    };
  }

  factory MenuItem.fromMap(Map<String, dynamic> map) {
    return MenuItem(
      id: map['id'] as int?,
      name: map['name'] as String,
      price: (map['price'] as num).toDouble(),
      baseQty: (map['base_qty'] as num).toDouble(),
      unit: PriceUnit.fromDb(map['unit'] as String),
    );
  }
}
