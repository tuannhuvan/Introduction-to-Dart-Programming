import 'dart:io';

import 'package:dart_order_management_system/repositories/order_repository.dart';
import 'package:dart_order_management_system/server/order_http_server.dart';
import 'package:dart_order_management_system/services/order_service.dart';

Future<void> main(List<String> args) async {
  final portEnv = Platform.environment['PORT'];
  final port = int.tryParse(portEnv ?? '') ?? 8080;

  final repository = OrderRepository(filePath: 'order.json');
  final service = OrderService(repository: repository);

  await service.initialize();

  final server = OrderHttpServer(orderService: service, webRoot: 'web');
  await server.start(host: '127.0.0.1', port: port);

  stdout.writeln(
    'My Order server running at http://127.0.0.1:${server.port}/ '
    '(loaded ${service.currentOrders.length} orders from order.json)',
  );
}
