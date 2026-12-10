import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_pos/core/constants/api_constants.dart';
import 'package:flutter_pos/core/error/exceptions.dart';
import 'package:flutter_pos/core/network/api_client.dart';
import 'package:flutter_pos/core/utils/token_manager.dart';
import 'package:flutter_pos/data/datasources/remote/sale_remote.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// The sale detail screen used to read whatever the sales list had left in
/// memory, so a sale the server knows perfectly well could report itself
/// missing. These cover the call it should have been making.
void main() {
  group('SaleRemoteDataSource.getSaleById', () {
    late HttpServer server;
    late List<String> paths;
    late int status;
    late Object reply;
    late SaleRemoteDataSource remote;

    setUp(() async {
      paths = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        paths.add(request.uri.path);
        request.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(reply));
        await request.response.close();
      });
      dotenv.testLoad(fileInput: 'API_BASE_URL=http://127.0.0.1:${server.port}');
      FlutterSecureStorage.setMockInitialValues({});
      remote = SaleRemoteDataSource(ApiClient(TokenManager(const FlutterSecureStorage())));
    });

    tearDown(() => server.close(force: true));

    test('asks the server for the one sale, with its lines', () async {
      status = 200;
      reply = {
        'success': true,
        'data': {
          'id': '7f1c0b2e-0000-4000-8000-000000000001',
          'saleNumber': 'BR-MAIN-000042',
          'totalAmount': 136158,
          'paymentStatus': 'PAID',
          'items': [
            {'productName': 'Azam ice cream 1L', 'quantity': 2, 'unitPrice': 6500},
            {'productName': 'Mo extra sugar 1kg', 'quantity': 1, 'unitPrice': 3200},
          ],
        },
      };

      final sale = await remote.getSaleById('7f1c0b2e-0000-4000-8000-000000000001');

      expect(sale.saleNumber, 'BR-MAIN-000042');
      // The lines are the point: a sale without them is what the screen used to
      // mistake for a sale that does not exist.
      expect(sale.items, hasLength(2));
      expect(sale.items.first.productName, 'Azam ice cream 1L');
      expect(paths.single, endsWith('/pos/sales/7f1c0b2e-0000-4000-8000-000000000001'));
      expect(ApiConstants.sales, endsWith('/pos/sales'));
    });

    test('a sale the server does not have says so, and nothing else', () async {
      status = 404;
      reply = {'success': false, 'message': 'Sale not found'};

      await expectLater(
        remote.getSaleById('nope'),
        throwsA(
          isA<ServerException>()
              .having((e) => e.message, 'message', 'Sale not found')
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });
  });
}
