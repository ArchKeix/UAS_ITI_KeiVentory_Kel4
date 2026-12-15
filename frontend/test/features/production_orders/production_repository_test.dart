import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keikaicraft_inventory/features/production_orders/data/production_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'keikaicraft.auth.access_token': 'test',
    }),
  );
  test('mengirim batch dan meneruskan pesan kesalahan API', () async {
    final repo = ProductionRepository(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer test');
        expect(request.url.path, '/api/production/batches');
        expect(jsonDecode(request.body)['product_id'], 'PRD-1');
        return http.Response(jsonEncode({'error': 'Stok tidak cukup.'}), 409);
      }),
    );
    expect(
      () => repo.request(
        '/api/production/batches',
        body: {'product_id': 'PRD-1'},
      ),
      throwsA(predicate((e) => e.toString().contains('Stok tidak cukup.'))),
    );
  });
}
