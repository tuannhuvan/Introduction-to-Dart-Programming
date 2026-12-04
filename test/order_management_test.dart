import 'dart:convert';
import 'dart:io';

import 'package:dart_order_management_system/models/order.dart';
import 'package:dart_order_management_system/repositories/order_repository.dart';
import 'package:dart_order_management_system/server/order_http_server.dart';
import 'package:dart_order_management_system/services/order_service.dart';
import 'package:test/test.dart';

void main() {
  group('Order model', () {
    test('parses exam JSON with int Price and serializes PascalCase keys', () {
      const jsonMap = <String, dynamic>{
        'Item': 'A1000',
        'ItemName': 'Iphone 15',
        'Price': 1200,
        'Currency': 'USD',
        'Quantity': 1,
      };

      final order = Order.fromJson(jsonMap);
      expect(order.item, equals('A1000'));
      expect(order.itemName, equals('Iphone 15'));
      expect(order.price, equals(1200.0));
      expect(order.currency, equals('USD'));
      expect(order.quantity, equals(1));
      expect(order.lineTotal, equals(1200.0));
      expect(order.toJson(), equals(jsonMap));
    });

    test('parses decimal Price and supports copyWith', () {
      final order = Order.fromJson(const <String, dynamic>{
        'Item': 'A1002',
        'ItemName': 'AirPods Pro',
        'Price': 249.99,
        'Currency': 'USD',
        'Quantity': 2,
      });

      expect(order.price, equals(249.99));
      expect(order.lineTotal, closeTo(499.98, 0.001));

      final updated = order.copyWith(quantity: 3);
      expect(updated.quantity, equals(3));
      expect(updated.item, equals('A1002'));
    });

    test('throws FormatException on invalid JSON fields', () {
      expect(
        () => Order.fromJson(const <String, dynamic>{
          'Item': '',
          'ItemName': 'Iphone 15',
          'Price': 1200,
          'Quantity': 1,
        }),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson(const <String, dynamic>{
          'Item': 'A1000',
          'ItemName': 'Iphone 15',
          'Price': -10,
          'Quantity': 1,
        }),
        throwsFormatException,
      );
    });
  });

  group('OrderRepository & OrderService', () {
    late Directory tempDir;
    late String jsonPath;
    late OrderRepository repository;
    late OrderService service;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('dart_oms_test_');
      jsonPath = '${tempDir.path}${Platform.pathSeparator}order.json';
      repository = OrderRepository(filePath: jsonPath);
      service = OrderService(repository: repository);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('initializes from exam JSON string and creates order.json', () async {
      await service.initialize();

      expect(service.currentOrders.length, equals(2));
      expect(service.currentOrders[0].item, equals('A1000'));
      expect(service.currentOrders[1].itemName, equals('Iphone 16'));
      expect(await File(jsonPath).exists(), isTrue);
    });

    test('inserts new order, persists to order.json, and rejects invalid/duplicate',
        () async {
      await service.initialize();

      await service.insertOrder(
        const Order(
          item: 'A1002',
          itemName: 'Iphone 16 Pro Max',
          price: 1799,
          currency: 'USD',
          quantity: 2,
        ),
      );

      final reloaded = await repository.readOrdersFromFile();
      expect(reloaded.length, equals(3));
      expect(reloaded.last.item, equals('A1002'));

      expect(
        () => service.insertOrder(
          const Order(
            item: 'a1002',
            itemName: 'Duplicate',
            price: 100,
            quantity: 1,
          ),
        ),
        throwsA(isA<OrderValidationException>()),
      );

      expect(
        () => service.insertOrder(
          const Order(
            item: 'A1003',
            itemName: 'Bad Price',
            price: 0,
            quantity: 1,
          ),
        ),
        throwsA(isA<OrderValidationException>()),
      );
    });

    test('searches orders by ItemName case-insensitively and deletes orders',
        () async {
      await service.initialize();

      expect(service.searchOrders('iphone').length, equals(2));
      expect(service.searchOrders('16').single.item, equals('A1001'));
      expect(service.searchOrders('IPHONE 15').single.item, equals('A1000'));
      expect(service.searchOrders('   ').length, equals(2));
      expect(service.searchOrders('Samsung'), isEmpty);

      final deleted = await service.deleteOrder('A1000');
      expect(deleted, isTrue);
      expect(service.currentOrders.length, equals(1));
      expect((await repository.readOrdersFromFile()).length, equals(1));
    });

    test('throws FormatException when order.json contains malformed JSON', () async {
      await File(jsonPath).writeAsString('{bad json');
      expect(
        () => repository.readOrdersFromFile(),
        throwsFormatException,
      );
    });
  });

  group('OrderHttpServer API & Web UI', () {
    late Directory tempDir;
    late OrderService service;
    late OrderHttpServer server;
    late HttpClient client;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('dart_oms_http_');
      final repository = OrderRepository(
        filePath: '${tempDir.path}${Platform.pathSeparator}order.json',
      );
      service = OrderService(repository: repository);
      await service.initialize();
      server = OrderHttpServer(orderService: service, webRoot: 'web');
      await server.start(port: 0);
      client = HttpClient();
    });

    tearDown(() async {
      client.close(force: true);
      await server.stop(force: true);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('serves GET /, GET /api/orders, POST /api/orders, search, and DELETE',
        () async {
      final base = 'http://127.0.0.1:${server.port}';

      // 1. HTML page
      final htmlReq = await client.getUrl(Uri.parse('$base/'));
      final htmlRes = await htmlReq.close();
      expect(htmlRes.statusCode, equals(HttpStatus.ok));
      final htmlBody = await utf8.decoder.bind(htmlRes).join();
      expect(htmlBody, contains('My Order'));

      // 2. GET initial orders
      final listReq = await client.getUrl(Uri.parse('$base/api/orders'));
      final listRes = await listReq.close();
      expect(listRes.statusCode, equals(HttpStatus.ok));
      final listJson =
          jsonDecode(await utf8.decoder.bind(listRes).join())
              as Map<String, dynamic>;
      expect((listJson['orders'] as List<dynamic>).length, equals(2));

      // 3. POST new order
      final postReq = await client.postUrl(Uri.parse('$base/api/orders'));
      postReq.headers.contentType = ContentType.json;
      postReq.write(
        jsonEncode(<String, dynamic>{
          'Item': 'A1002',
          'ItemName': 'MacBook Pro',
          'Price': 2200,
          'Quantity': 1,
          'Currency': 'USD',
        }),
      );
      final postRes = await postReq.close();
      expect(postRes.statusCode, equals(HttpStatus.created));

      // 4. Search by ItemName
      final searchReq = await client.getUrl(Uri.parse('$base/api/orders?q=mac'));
      final searchRes = await searchReq.close();
      final searchJson =
          jsonDecode(await utf8.decoder.bind(searchRes).join())
              as Map<String, dynamic>;
      final filtered = searchJson['orders'] as List<dynamic>;
      expect(filtered.length, equals(1));
      expect((filtered.first as Map<String, dynamic>)['Item'], equals('A1002'));

      // 5. DELETE order
      final delReq =
          await client.deleteUrl(Uri.parse('$base/api/orders/A1002'));
      final delRes = await delReq.close();
      expect(delRes.statusCode, equals(HttpStatus.ok));
      expect(service.currentOrders.length, equals(2));
    });
  });
}
