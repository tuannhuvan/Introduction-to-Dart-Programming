import 'dart:convert';
import 'dart:io';

import '../models/order.dart';

/// Persists and loads [Order] collections from a JSON file on disk.
class OrderRepository {
  /// Default seed JSON string specified by the exam paper.
  static const String defaultOrdersJson =
      '[{"Item": "A1000","ItemName": "Iphone 15","Price": 1200,"Currency": "USD","Quantity":1},{"Item": "A1001","ItemName": "Iphone 16","Price": 1500,"Currency": "USD","Quantity":1}]';

  /// Path to the JSON persistence file (defaults to `order.json`).
  final String filePath;

  /// Creates an [OrderRepository] targeting [filePath].
  OrderRepository({this.filePath = 'order.json'});

  /// Parses a raw JSON array string into a list of [Order] objects.
  ///
  /// Throws [FormatException] if [rawJson] is malformed or does not represent
  /// a JSON array of valid order objects.
  List<Order> parseJsonString(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Expected a JSON array of orders.');
    }

    return decoded.map<Order>((dynamic entry) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Each order entry must be a JSON object.');
      }
      return Order.fromJson(entry);
    }).toList();
  }

  /// Reads all orders from [filePath].
  ///
  /// If the file does not exist or is blank, returns an empty list unless
  /// [seedIfMissing] is true, in which case it seeds from [defaultOrdersJson].
  Future<List<Order>> readOrdersFromFile({bool seedIfMissing = true}) async {
    final file = File(filePath);
    if (!await file.exists()) {
      if (!seedIfMissing) {
        return <Order>[];
      }
      final seeded = parseJsonString(defaultOrdersJson);
      await saveOrdersToFile(seeded);
      return seeded;
    }

    final rawContent = await file.readAsString(encoding: utf8);
    if (rawContent.trim().isEmpty) {
      if (!seedIfMissing) {
        return <Order>[];
      }
      final seeded = parseJsonString(defaultOrdersJson);
      await saveOrdersToFile(seeded);
      return seeded;
    }

    return parseJsonString(rawContent);
  }

  /// Writes [orders] as formatted UTF-8 JSON to [filePath].
  Future<void> saveOrdersToFile(List<Order> orders) async {
    final file = File(filePath);
    final parent = file.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }

    const encoder = JsonEncoder.withIndent('  ');
    final payload = encoder.convert(
      orders.map((Order o) => o.toJson()).toList(),
    );
    await file.writeAsString('$payload\n', encoding: utf8, flush: true);
  }
}
