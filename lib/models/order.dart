/// Domain entity representing a single line item in an order.
class Order {
  /// Optional display/record identifier.
  final int? id;

  /// Unique product item code (e.g., `A1000`).
  final String item;

  /// Product display name (e.g., `Iphone 15`).
  final String itemName;

  /// Unit price (must be strictly positive).
  final double price;

  /// Payment currency code (defaults to `USD`).
  final String currency;

  /// Ordered quantity (must be `>= 1`).
  final int quantity;

  /// Creates an immutable [Order] instance.
  const Order({
    this.id,
    required this.item,
    required this.itemName,
    required this.price,
    this.currency = 'USD',
    required this.quantity,
  });

  /// Total monetary amount for this order line.
  double get lineTotal => price * quantity;

  /// Parses an [Order] from a JSON map using PascalCase exam keys
  /// (with camelCase fallbacks).
  factory Order.fromJson(Map<String, dynamic> json) {
    final rawId = json['Id'] ?? json['id'];
    final rawItem = json['Item'] ?? json['item'];
    final rawItemName = json['ItemName'] ?? json['itemName'];
    final rawPrice = json['Price'] ?? json['price'];
    final rawCurrency = json['Currency'] ?? json['currency'];
    final rawQuantity = json['Quantity'] ?? json['quantity'];

    if (rawItem is! String || rawItem.trim().isEmpty) {
      throw const FormatException('Missing or invalid "Item" field.');
    }
    if (rawItemName is! String || rawItemName.trim().isEmpty) {
      throw const FormatException('Missing or invalid "ItemName" field.');
    }
    if (rawPrice is! num || !rawPrice.isFinite || rawPrice <= 0) {
      throw const FormatException('Missing or invalid "Price" field.');
    }
    if (rawQuantity is! num ||
        !rawQuantity.isFinite ||
        rawQuantity < 1 ||
        rawQuantity != rawQuantity.truncate()) {
      throw const FormatException('Missing or invalid "Quantity" field.');
    }
    if (rawCurrency != null && rawCurrency is! String) {
      throw const FormatException('Invalid "Currency" field.');
    }

    final int? parsedId;
    if (rawId == null) {
      parsedId = null;
    } else if (rawId is num && rawId == rawId.truncate()) {
      parsedId = rawId.toInt();
    } else {
      throw const FormatException('Invalid "Id" field.');
    }

    final currencyValue = (rawCurrency as String?)?.trim();
    return Order(
      id: parsedId,
      item: rawItem.trim(),
      itemName: rawItemName.trim(),
      price: rawPrice.toDouble(),
      currency:
          (currencyValue == null || currencyValue.isEmpty) ? 'USD' : currencyValue,
      quantity: rawQuantity.toInt(),
    );
  }

  /// Serializes this [Order] to a JSON map matching the exam schema.
  Map<String, dynamic> toJson() {
    final num serializedPrice =
        price == price.truncateToDouble() ? price.toInt() : price;
    return <String, dynamic>{
      'Item': item,
      'ItemName': itemName,
      'Price': serializedPrice,
      'Currency': currency,
      'Quantity': quantity,
    };
  }

  /// Returns a copy of this [Order] with specified fields replaced.
  Order copyWith({
    int? id,
    String? item,
    String? itemName,
    double? price,
    String? currency,
    int? quantity,
  }) {
    return Order(
      id: id ?? this.id,
      item: item ?? this.item,
      itemName: itemName ?? this.itemName,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      quantity: quantity ?? this.quantity,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Order &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          item == other.item &&
          itemName == other.itemName &&
          price == other.price &&
          currency == other.currency &&
          quantity == other.quantity;

  @override
  int get hashCode =>
      Object.hash(id, item, itemName, price, currency, quantity);

  @override
  String toString() =>
      'Order(id: $id, item: $item, itemName: $itemName, price: $price, currency: $currency, quantity: $quantity)';
}
