import 'menu_item.dart';

enum FulfillmentType {
  pickup('pickup', 'Ambil Sendiri'),
  delivery('delivery', 'Penghantaran');

  final String dbValue;
  final String label;

  const FulfillmentType(this.dbValue, this.label);

  static FulfillmentType fromDb(String value) {
    return FulfillmentType.values.firstWhere(
      (t) => t.dbValue == value,
      orElse: () => FulfillmentType.pickup,
    );
  }
}

enum BookingStatus {
  processing('processing', 'Sedang Diproses'),
  completed('completed', 'Selesai'),
  cancelled('cancelled', 'Dibatalkan');

  final String dbValue;
  final String label;

  const BookingStatus(this.dbValue, this.label);

  static BookingStatus fromDb(String value) {
    return BookingStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => BookingStatus.processing,
    );
  }
}

enum DepositAction {
  none('none', '-'),
  refunded('refunded', 'Dipulangkan'),
  forfeited('forfeited', 'Hangus');

  final String dbValue;
  final String label;

  const DepositAction(this.dbValue, this.label);

  static DepositAction fromDb(String value) {
    return DepositAction.values.firstWhere(
      (a) => a.dbValue == value,
      orElse: () => DepositAction.none,
    );
  }
}

class BookingItem {
  final int? id;
  final int? bookingId;
  final int? menuItemId;
  final String itemName;
  final PriceUnit unit;
  final double baseQty;
  final double unitPrice;
  final double orderedQty;
  final double subtotal;

  const BookingItem({
    this.id,
    this.bookingId,
    this.menuItemId,
    required this.itemName,
    required this.unit,
    required this.baseQty,
    required this.unitPrice,
    required this.orderedQty,
    required this.subtotal,
  });

  BookingItem copyWith({
    int? id,
    int? bookingId,
    int? menuItemId,
    String? itemName,
    PriceUnit? unit,
    double? baseQty,
    double? unitPrice,
    double? orderedQty,
    double? subtotal,
  }) {
    return BookingItem(
      id: id ?? this.id,
      bookingId: bookingId ?? this.bookingId,
      menuItemId: menuItemId ?? this.menuItemId,
      itemName: itemName ?? this.itemName,
      unit: unit ?? this.unit,
      baseQty: baseQty ?? this.baseQty,
      unitPrice: unitPrice ?? this.unitPrice,
      orderedQty: orderedQty ?? this.orderedQty,
      subtotal: subtotal ?? this.subtotal,
    );
  }

  Map<String, dynamic> toMap({int? overrideBookingId}) {
    return {
      if (id != null) 'id': id,
      'booking_id': overrideBookingId ?? bookingId,
      'menu_item_id': menuItemId,
      'item_name': itemName,
      'unit': unit.dbValue,
      'base_qty': baseQty,
      'unit_price': unitPrice,
      'ordered_qty': orderedQty,
      'subtotal': subtotal,
    };
  }

  factory BookingItem.fromMap(Map<String, dynamic> map) {
    return BookingItem(
      id: map['id'] as int?,
      bookingId: map['booking_id'] as int?,
      menuItemId: map['menu_item_id'] as int?,
      itemName: map['item_name'] as String,
      unit: PriceUnit.fromDb(map['unit'] as String),
      baseQty: (map['base_qty'] as num).toDouble(),
      unitPrice: (map['unit_price'] as num).toDouble(),
      orderedQty: (map['ordered_qty'] as num).toDouble(),
      subtotal: (map['subtotal'] as num).toDouble(),
    );
  }
}

class Booking {
  final int? id;
  final String customerName;
  final String phone;
  final String address;
  final String notes;
  final FulfillmentType fulfillmentType;
  final double deliveryFee;
  final DateTime dueDateTime;
  final double deposit;
  final BookingStatus status;
  final DepositAction depositAction;
  final DateTime createdAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final List<BookingItem> items;

  const Booking({
    this.id,
    required this.customerName,
    required this.phone,
    this.address = '',
    this.notes = '',
    required this.fulfillmentType,
    this.deliveryFee = 0,
    required this.dueDateTime,
    this.deposit = 0,
    this.status = BookingStatus.processing,
    this.depositAction = DepositAction.none,
    required this.createdAt,
    this.completedAt,
    this.cancelledAt,
    this.items = const [],
  });

  double get itemsTotal =>
      items.fold(0.0, (sum, item) => sum + item.subtotal);

  double get effectiveDeliveryFee =>
      fulfillmentType == FulfillmentType.delivery ? deliveryFee : 0.0;

  double get grandTotal => itemsTotal + effectiveDeliveryFee;

  double get balanceDue {
    final balance = grandTotal - deposit;
    return balance < 0 ? 0.0 : balance;
  }

  bool get isForfeitedDeposit =>
      status == BookingStatus.cancelled &&
      deposit > 0 &&
      depositAction == DepositAction.forfeited;

  Booking copyWith({
    int? id,
    String? customerName,
    String? phone,
    String? address,
    String? notes,
    FulfillmentType? fulfillmentType,
    double? deliveryFee,
    DateTime? dueDateTime,
    double? deposit,
    BookingStatus? status,
    DepositAction? depositAction,
    DateTime? createdAt,
    DateTime? completedAt,
    DateTime? cancelledAt,
    bool clearCompletedAt = false,
    bool clearCancelledAt = false,
    List<BookingItem>? items,
  }) {
    return Booking(
      id: id ?? this.id,
      customerName: customerName ?? this.customerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      fulfillmentType: fulfillmentType ?? this.fulfillmentType,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      dueDateTime: dueDateTime ?? this.dueDateTime,
      deposit: deposit ?? this.deposit,
      status: status ?? this.status,
      depositAction: depositAction ?? this.depositAction,
      createdAt: createdAt ?? this.createdAt,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
      cancelledAt:
          clearCancelledAt ? null : (cancelledAt ?? this.cancelledAt),
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'customer_name': customerName,
      'phone': phone,
      'address': address,
      'notes': notes,
      'fulfillment_type': fulfillmentType.dbValue,
      'delivery_fee': effectiveDeliveryFee,
      'due_date_time': dueDateTime.toIso8601String(),
      'deposit': deposit,
      'status': status.dbValue,
      'deposit_action': depositAction.dbValue,
      'created_at': createdAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'cancelled_at': cancelledAt?.toIso8601String(),
    };
  }

  factory Booking.fromMap(
    Map<String, dynamic> map, {
    List<BookingItem> items = const [],
  }) {
    return Booking(
      id: map['id'] as int?,
      customerName: map['customer_name'] as String,
      phone: (map['phone'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      notes: (map['notes'] as String?) ?? '',
      fulfillmentType: FulfillmentType.fromDb(map['fulfillment_type'] as String),
      deliveryFee: ((map['delivery_fee'] as num?) ?? 0).toDouble(),
      dueDateTime: DateTime.parse(map['due_date_time'] as String),
      deposit: ((map['deposit'] as num?) ?? 0).toDouble(),
      status: BookingStatus.fromDb(map['status'] as String),
      depositAction: DepositAction.fromDb(
        (map['deposit_action'] as String?) ?? 'none',
      ),
      createdAt: DateTime.parse(map['created_at'] as String),
      completedAt: map['completed_at'] != null
          ? DateTime.parse(map['completed_at'] as String)
          : null,
      cancelledAt: map['cancelled_at'] != null
          ? DateTime.parse(map['cancelled_at'] as String)
          : null,
      items: items,
    );
  }
}
