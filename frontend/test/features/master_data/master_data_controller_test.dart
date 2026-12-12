import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keikaicraft_inventory/features/master_data/application/master_data_controller.dart';
import 'package:keikaicraft_inventory/features/master_data/data/master_data_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'keikaicraft.auth.access_token': 'token',
    }),
  );
  test('gagal simpan tidak menambahkan produk dan menampilkan error', () async {
    final controller = MasterDataController(
      repository: ApiMasterDataRepository(
        baseUrl: 'https://test',
        client: MockClient(
          (r) async => r.method == 'GET'
              ? http.Response('{"products":[],"materials":[]}', 200)
              : http.Response('{"error":"Gagal menyimpan"}', 500),
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    final result = await controller.saveProduct(
      name: 'Gelang',
      category: 'Gelang',
      price: 100,
      minimumStock: 1,
    );
    expect(result, isFalse);
    expect(controller.products, isEmpty);
    expect(controller.error, 'Gagal menyimpan');
    controller.dispose();
  });
  test(
    'ID baru tidak memakai jumlah item dan stok awal lama tidak diubah',
    () async {
      final posted = <Map<String, dynamic>>[];
      final controller = MasterDataController(
        repository: ApiMasterDataRepository(
          baseUrl: 'https://test',
          client: MockClient((r) async {
            if (r.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'products': [],
                  'materials': [
                    {
                      'id': 'BHN-02',
                      'name': 'Manik',
                      'unit': 'pcs',
                      'opening_stock': 8,
                      'minimum_stock': 1,
                      'last_purchase_price': 1,
                    },
                  ],
                }),
                200,
              );
            }
            posted.add(jsonDecode(r.body) as Map<String, dynamic>);
            return http.Response('', 204);
          }),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        await controller.saveMaterial(
          id: 'BHN-02',
          name: 'Manik',
          unit: 'pcs',
          openingStock: 100,
          minimumStock: 2,
          lastPurchasePrice: 1,
        ),
        isTrue,
      );
      expect(posted.last['opening_stock'], 8);
      expect(
        await controller.saveMaterial(
          name: 'Tali',
          unit: 'meter',
          openingStock: 1,
          minimumStock: 1,
          lastPurchasePrice: 1,
        ),
        isTrue,
      );
      expect(posted.last['id'], 'BHN-003');
      controller.dispose();
    },
  );
  test(
    'kode baru urut dan tidak memakai ulang nomor yang sudah tercatat',
    () async {
      final posted = <Map<String, dynamic>>[];
      final controller = MasterDataController(
        repository: ApiMasterDataRepository(
          baseUrl: 'https://test',
          client: MockClient((r) async {
            if (r.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'products': [
                    {
                      'id': 'PRD-001',
                      'name': 'A',
                      'category': 'Gelang',
                      'price': 1,
                      'minimum_stock': 1,
                      'recipe': {},
                    },
                    {
                      'id': 'PRD-003',
                      'name': 'B',
                      'category': 'Gelang',
                      'price': 1,
                      'minimum_stock': 1,
                      'recipe': {},
                    },
                  ],
                  'materials': [],
                }),
                200,
              );
            }
            posted.add(jsonDecode(r.body) as Map<String, dynamic>);
            return http.Response('', 204);
          }),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        await controller.saveProduct(
          name: 'C',
          category: 'Gelang',
          price: 1,
          minimumStock: 1,
        ),
        isTrue,
      );
      expect(posted.single['id'], 'PRD-004');
      controller.dispose();
    },
  );
  test('hapus yang gagal mempertahankan data dan menampilkan error', () async {
    final controller = MasterDataController(
      repository: ApiMasterDataRepository(
        baseUrl: 'https://test',
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return http.Response(
              jsonEncode({
                'products': [],
                'materials': [
                  {
                    'id': 'BHN-01',
                    'name': 'Manik',
                    'unit': 'pcs',
                    'opening_stock': 4,
                    'minimum_stock': 1,
                    'last_purchase_price': 500,
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('{"error":"Bahan masih dipakai"}', 409);
        }),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(await controller.deleteMaterial('BHN-01'), isFalse);
    expect(controller.materials.single.id, 'BHN-01');
    expect(controller.error, 'Bahan masih dipakai');
    controller.dispose();
  });
  test('hapus yang berhasil menghilangkan item dari daftar', () async {
    final deleted = <String>[];
    final controller = MasterDataController(
      repository: ApiMasterDataRepository(
        baseUrl: 'https://test',
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return http.Response(
              jsonEncode({
                'products': [
                  {
                    'id': 'PRD-01',
                    'name': 'Gelang',
                    'category': 'Gelang',
                    'price': 1000,
                    'minimum_stock': 1,
                    'recipe': <String, double>{},
                  },
                ],
                'materials': [],
              }),
              200,
            );
          }
          deleted.add(r.url.path);
          return http.Response('', 204);
        }),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(await controller.deleteProduct('PRD-01'), isTrue);
    expect(controller.products, isEmpty);
    expect(deleted, ['/api/master-data/products/PRD-01']);
    controller.dispose();
  });
}
