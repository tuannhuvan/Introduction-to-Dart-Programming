import '../models/order.dart';
import '../repositories/order_repository.dart';

/// Exception thrown when an [Order] fails business validation rules.
class OrderValidationException implements Exception {
  /// Human-readable validation error message.
  final String message;

  /// Creates an [OrderValidationException] with [message].
  const OrderValidationException(this.message);

  @override
  String toString() => 'OrderValidationException: $message';
}

/// Application service managing order state, validation, search, and persistence.
class OrderService {
  final OrderRepository _repository;
  final List<Order> _currentOrders = <Order>[];

  /// Creates an [OrderService] backed by [repository].
  OrderService({required OrderRepository repository})
      : _repository = repository;

  /// Read-only view of all currently loaded orders.
  List<Order> get currentOrders => List<Order>.unmodifiable(_currentOrders);

  /// Initializes orders from `order.json` if present, or seeds from [initialJson].
  Future<void> initialize([
    String initialJson = OrderRepository.defaultOrdersJson,
  ]) async {
    final existing = await _repository.readOrdersFromFile(seedIfMissing: false);
    if (existing.isNotEmpty) {
      _currentOrders
        ..clear()
        ..addAll(existing);
      return;
    }

    final seeded = _repository.parseJsonString(initialJson);
    _currentOrders
      ..clear()
      ..addAll(seeded);
    await _repository.saveOrdersToFile(_currentOrders);
  }

  /// Validates and inserts [newOrder], then persists the updated list to `order.json`.
  Future<Order> insertOrder(Order newOrder) async {
    final normalized = Order(
      id: newOrder.id,
      item: newOrder.item.trim(),
      itemName: newOrder.itemName.trim(),
      price: newOrder.price,
      currency: newOrder.currency.trim().isEmpty
          ? 'USD'
          : newOrder.currency.trim().toUpperCase(),
      quantity: newOrder.quantity,
    );

    if (normalized.item.isEmpty) {
      throw const OrderValidationException('Item code is required.');
    }
    if (normalized.itemName.isEmpty) {
      throw const OrderValidationException('Item name is required.');
    }
    if (!normalized.price.isFinite || normalized.price <= 0) {
      throw const OrderValidationException('Price must be greater than 0.');
    }
    if (normalized.quantity < 1) {
      throw const OrderValidationException('Quantity must be at least 1.');
    }

    final duplicateExists = _currentOrders.any(
      (Order existing) =>
          existing.item.toLowerCase() == normalized.item.toLowerCase(),
    );
    if (duplicateExists) {
      throw OrderValidationException(
        'Item code "${normalized.item}" already exists.',
      );
    }

    _currentOrders.add(normalized);
    await _repository.saveOrdersToFile(_currentOrders);
    return normalized;
  }

  /// Searches orders by `itemName` using case-insensitive substring matching.
  List<Order> searchOrders(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) {
      return currentOrders;
    }
    return _currentOrders
        .where(
          (Order order) =>
              order.itemName.toLowerCase().contains(normalizedQuery),
        )
        .toList(growable: false);
  }

  /// Deletes the order matching [itemCode] (case-insensitive) and saves `order.json`.
  ///
  /// Returns `true` if a matching order was found and removed.
  Future<bool> deleteOrder(String itemCode) async {
    final normalizedCode = itemCode.trim().toLowerCase();
    final initialLength = _currentOrders.length;
    _currentOrders.removeWhere(
      (Order order) => order.item.toLowerCase() == normalizedCode,
    );
    if (_currentOrders.length == initialLength) {
      return false;
    }
    await _repository.saveOrdersToFile(_currentOrders);
    return true;
  }
}
