import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keikaicraft_inventory/features/master_data/data/master_data_repository.dart';
import 'package:keikaicraft_inventory/features/master_data/domain/master_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = 'keikaicraft.auth.access_token';
  setUp(() => FlutterSecureStorage.setMockInitialValues({key: 'token-uji'}));

  test('memuat produk, resep, dan bahan menggunakan token', () async {
    final repo = ApiMasterDataRepository(
      baseUrl: 'https://example.test/',
      client: MockClient((request) async {
        expect(request.url.path, '/api/master-data');
        expect(request.headers['Authorization'], 'Bearer token-uji');
        return http.Response(
          jsonEncode({
            'products': [
              {
                'id': 'PRD-01',
                'name': 'Gelang',
                'category': 'Gelang',
                'price': 20000,
                'minimum_stock': 3,
                'recipe': {'BHN-01': 1.5},
              },
            ],
            'materials': [
              {
                'id': 'BHN-01',
                'name': 'Manik',
                'unit': 'pcs',
                'opening_stock': 12,
                'minimum_stock': 2,
                'last_purchase_price': 3000,
              },
            ],
          }),
          200,
        );
      }),
    );
    final snapshot = await repo.load();
    expect(snapshot.products.single.recipe, {'BHN-01': 1.5});
    expect(snapshot.materials.single.openingStock, 12.0);
  });

  test('mengirim data bahan dan produk beserta resep', () async {
    final requests = <http.Request>[];
    final repo = ApiMasterDataRepository(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('', 204);
      }),
    );
    await repo.saveMaterial(
      const MasterMaterial(
        id: 'BHN-01',
        name: 'Manik',
        unit: 'pcs',
        openingStock: 5,
        minimumStock: 1,
        lastPurchasePrice: 1000,
      ),
    );
    await repo.saveProduct(
      const MasterProduct(
        id: 'PRD-01',
        name: 'Gelang',
        category: 'Gelang',
        price: 5000,
        minimumStock: 2,
        recipe: {'BHN-01': 2},
      ),
    );
    expect(requests.map((r) => r.url.path), [
      '/api/master-data/materials',
      '/api/master-data/products',
    ]);
    expect(jsonDecode(requests.first.body)['opening_stock'], 5);
    expect(jsonDecode(requests.last.body)['recipe'], {'BHN-01': 2.0});
  });

  test('mengirim permintaan hapus produk dan bahan', () async {
    final requests = <http.Request>[];
    final repo = ApiMasterDataRepository(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('', 204);
      }),
    );
    await repo.deleteProduct('PRD-01');
    await repo.deleteMaterial('BHN-01');
    expect(requests.map((r) => r.method), ['DELETE', 'DELETE']);
    expect(requests.map((r) => r.url.path), [
      '/api/master-data/products/PRD-01',
      '/api/master-data/materials/BHN-01',
    ]);
  });

  test('menolak permintaan tanpa sesi', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final repo = ApiMasterDataRepository(
      baseUrl: 'https://example.test',
      client: MockClient((_) async => fail('Tidak boleh mengirim HTTP')),
    );
    await expectLater(
      repo.load(),
      throwsA(
        isA<MasterDataException>().having(
          (e) => e.message,
          'pesan',
          contains('Sesi'),
        ),
      ),
    );
  });

  test('meneruskan pesan kesalahan dari server', () async {
    final repo = ApiMasterDataRepository(
      baseUrl: 'https://example.test',
      client: MockClient(
        (_) async => http.Response('{"error":"Resep tidak valid"}', 400),
      ),
    );
    await expectLater(
      repo.load(),
      throwsA(
        isA<MasterDataException>().having(
          (e) => e.message,
          'pesan',
          'Resep tidak valid',
        ),
      ),
    );
  });
}
