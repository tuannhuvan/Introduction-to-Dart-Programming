import 'dart:convert';
import 'dart:io';

import '../models/order.dart';
import '../services/order_service.dart';

/// Embedded HTTP server serving the "My Order" web UI and JSON REST API.
class OrderHttpServer {
  final OrderService _orderService;
  final String _webRoot;
  HttpServer? _server;

  /// Creates an [OrderHttpServer] backed by [orderService] and static files in [webRoot].
  OrderHttpServer({
    required OrderService orderService,
    String webRoot = 'web',
  })  : _orderService = orderService,
        _webRoot = webRoot;

  /// Bound port once [start] has completed.
  int? get port => _server?.port;

  /// Starts listening on [host]:[port] (use `0` for an ephemeral port in tests).
  Future<void> start({
    String host = '127.0.0.1',
    int port = 8080,
  }) async {
    _server = await HttpServer.bind(host, port);
    _server!.listen(_handleRequest);
  }

  /// Gracefully shuts down the HTTP server.
  Future<void> stop({bool force = false}) async {
    await _server?.close(force: force);
    _server = null;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final path = request.uri.path;
    final method = request.method.toUpperCase();

    try {
      if (path == '/api/orders' && method == 'GET') {
        await _handleGetOrders(request);
      } else if (path == '/api/orders' && method == 'POST') {
        await _handleCreateOrder(request);
      } else if (path.startsWith('/api/orders/') && method == 'DELETE') {
        final encodedCode = path.substring('/api/orders/'.length);
        await _handleDeleteOrder(request, Uri.decodeComponent(encodedCode));
      } else if (method == 'GET') {
        await _handleStaticFile(request, path);
      } else {
        await _sendJson(
          request.response,
          HttpStatus.methodNotAllowed,
          <String, dynamic>{'error': 'Method not allowed'},
        );
      }
    } on FormatException catch (e) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': e.message},
      );
    } on OrderValidationException catch (e) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': e.message},
      );
    } on FileSystemException catch (e) {
      await _sendJson(
        request.response,
        HttpStatus.internalServerError,
        <String, dynamic>{'error': 'File system error: ${e.message}'},
      );
    } catch (e) {
      await _sendJson(
        request.response,
        HttpStatus.internalServerError,
        <String, dynamic>{'error': 'Unexpected server error: $e'},
      );
    }
  }

  Future<void> _handleGetOrders(HttpRequest request) async {
    final query = request.uri.queryParameters['q'] ?? '';
    final filtered = _orderService.searchOrders(query);
    final payload = <String, dynamic>{
      'orders': <Map<String, dynamic>>[
        for (var i = 0; i < filtered.length; i++)
          <String, dynamic>{
            'Id': i + 1,
            ...filtered[i].toJson(),
          },
      ],
      'totalCount': _orderService.currentOrders.length,
      'filteredCount': filtered.length,
    };
    await _sendJson(request.response, HttpStatus.ok, payload);
  }

  Future<void> _handleCreateOrder(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final dynamic decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Request body must be a JSON object.');
    }

    final item = (decoded['Item'] ?? decoded['item'])?.toString().trim() ?? '';
    final itemName =
        (decoded['ItemName'] ?? decoded['itemName'])?.toString().trim() ?? '';
    final rawPrice = decoded['Price'] ?? decoded['price'];
    final rawQuantity = decoded['Quantity'] ?? decoded['quantity'];
    final rawCurrency =
        (decoded['Currency'] ?? decoded['currency'])?.toString().trim() ??
            'USD';

    final price = _parsePositiveDouble(rawPrice);
    if (price == null) {
      throw const OrderValidationException(
        'Price must be a valid positive number.',
      );
    }

    final quantity = _parsePositiveInt(rawQuantity);
    if (quantity == null) {
      throw const OrderValidationException(
        'Quantity must be an integer >= 1.',
      );
    }

    final created = await _orderService.insertOrder(
      Order(
        item: item,
        itemName: itemName,
        price: price,
        currency: rawCurrency.isEmpty ? 'USD' : rawCurrency,
        quantity: quantity,
      ),
    );

    await _sendJson(
      request.response,
      HttpStatus.created,
      <String, dynamic>{
        'order': <String, dynamic>{
          'Id': _orderService.currentOrders.length,
          ...created.toJson(),
        },
      },
    );
  }

  Future<void> _handleDeleteOrder(HttpRequest request, String itemCode) async {
    if (itemCode.trim().isEmpty) {
      throw const OrderValidationException('Item code is required.');
    }
    final deleted = await _orderService.deleteOrder(itemCode);
    if (!deleted) {
      await _sendJson(
        request.response,
        HttpStatus.notFound,
        <String, dynamic>{'error': 'Order "$itemCode" not found.'},
      );
      return;
    }

    await _sendJson(
      request.response,
      HttpStatus.ok,
      <String, dynamic>{'deleted': itemCode},
    );
  }

  Future<void> _handleStaticFile(HttpRequest request, String path) async {
    final relativePath = path == '/' ? 'index.html' : path.replaceFirst('/', '');
    if (relativePath.contains('..')) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }

    final file = File('$_webRoot/$relativePath');
    if (!await file.exists()) {
      request.response.statusCode = HttpStatus.notFound;
      request.response.write('Not Found');
      await request.response.close();
      return;
    }

    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = _contentTypeFor(relativePath);
    await request.response.addStream(file.openRead());
    await request.response.close();
  }

  ContentType _contentTypeFor(String path) {
    if (path.endsWith('.html')) {
      return ContentType('text', 'html', charset: 'utf-8');
    }
    if (path.endsWith('.css')) {
      return ContentType('text', 'css', charset: 'utf-8');
    }
    if (path.endsWith('.js')) {
      return ContentType('application', 'javascript', charset: 'utf-8');
    }
    if (path.endsWith('.json')) {
      return ContentType.json;
    }
    return ContentType.binary;
  }

  Future<void> _sendJson(
    HttpResponse response,
    int statusCode,
    Map<String, dynamic> data,
  ) async {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(data));
    await response.close();
  }

  double? _parsePositiveDouble(Object? raw) {
    if (raw is num) {
      return raw.isFinite && raw > 0 ? raw.toDouble() : null;
    }
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      return parsed != null && parsed.isFinite && parsed > 0 ? parsed : null;
    }
    return null;
  }

  int? _parsePositiveInt(Object? raw) {
    if (raw is int) {
      return raw >= 1 ? raw : null;
    }
    if (raw is num) {
      return raw == raw.truncate() && raw >= 1 ? raw.toInt() : null;
    }
    if (raw is String) {
      final parsed = int.tryParse(raw.trim());
      return parsed != null && parsed >= 1 ? parsed : null;
    }
    return null;
  }
}
