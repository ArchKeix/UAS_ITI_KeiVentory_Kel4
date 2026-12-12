import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keikaicraft_inventory/core/theme/app_theme.dart';
import 'package:keikaicraft_inventory/features/master_data/application/master_data_controller.dart';
import 'package:keikaicraft_inventory/features/master_data/data/master_data_repository.dart';
import 'package:keikaicraft_inventory/features/master_data/presentation/pages/master_data_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'keikaicraft.auth.access_token': 'token',
    }),
  );

  Future<List<http.Request>> pumpPage(
    WidgetTester tester, {
    required List<Map<String, dynamic>> products,
    required List<Map<String, dynamic>> materials,
    int deleteStatus = 204,
  }) async {
    final requests = <http.Request>[];
    final controller = MasterDataController(
      repository: ApiMasterDataRepository(
        baseUrl: 'https://test',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode({'products': products, 'materials': materials}),
              200,
            );
          }
          if (request.method == 'DELETE') {
            return http.Response(
              deleteStatus == 204 ? '' : '{"error":"Bahan masih dipakai"}',
              deleteStatus,
            );
          }
          return http.Response('', 204);
        }),
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: MasterDataPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    return requests;
  }

  testWidgets(
    'menampilkan daftar produk dengan aksi edit dan hapus, tanpa arsip',
    (tester) async {
      await pumpPage(
        tester,
        products: [
          {
            'id': 'PRD-01',
            'name': 'Gelang',
            'category': 'Gelang',
            'price': 5000,
            'minimum_stock': 2,
            'recipe': <String, dynamic>{},
          },
        ],
        materials: const [],
      );
      expect(find.text('Gelang'), findsOneWidget);
      expect(find.text('Lihat arsip'), findsNothing);
      expect(find.byTooltip('Edit produk'), findsOneWidget);
      expect(find.byTooltip('Hapus produk'), findsOneWidget);
    },
  );

  testWidgets('hapus produk meminta konfirmasi lalu mengirim DELETE', (
    tester,
  ) async {
    final requests = await pumpPage(
      tester,
      products: [
        {
          'id': 'PRD-01',
          'name': 'Gelang',
          'category': 'Gelang',
          'price': 5000,
          'minimum_stock': 2,
          'recipe': <String, dynamic>{},
        },
      ],
      materials: const [],
    );
    await tester.tap(find.byTooltip('Hapus produk'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus produk?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Gelang'), findsNothing);
    expect(requests.where((r) => r.method == 'DELETE').map((r) => r.url.path), [
      '/api/master-data/products/PRD-01',
    ]);
  });

  testWidgets('batal konfirmasi tidak mengirim DELETE', (tester) async {
    final requests = await pumpPage(
      tester,
      products: [
        {
          'id': 'PRD-01',
          'name': 'Gelang',
          'category': 'Gelang',
          'price': 5000,
          'minimum_stock': 2,
          'recipe': <String, dynamic>{},
        },
      ],
      materials: const [],
    );
    await tester.tap(find.byTooltip('Hapus produk'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Gelang'), findsOneWidget);
    expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
  });

  testWidgets('tap bahan membuka detail sebelum form edit', (tester) async {
    await pumpPage(
      tester,
      products: const [],
      materials: const [
        {
          'id': 'BHN-01',
          'name': 'Batu alam',
          'unit': 'gram',
          'opening_stock': 100,
          'minimum_stock': 10,
          'last_purchase_price': 90000,
        },
      ],
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'Bahan Baku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batu alam'));
    await tester.pumpAndSettle();

    expect(find.text('Batu alam'), findsWidgets);
    expect(find.text('Satuan: gram'), findsOneWidget);
    expect(find.text('Edit Bahan Baku'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Bahan Baku'), findsOneWidget);
  });

  testWidgets('hapus bahan gagal menampilkan pesan server dan data tetap ada', (
    tester,
  ) async {
    await pumpPage(
      tester,
      products: const [],
      materials: const [
        {
          'id': 'BHN-01',
          'name': 'Manik',
          'unit': 'pcs',
          'opening_stock': 4,
          'minimum_stock': 1,
          'last_purchase_price': 500,
        },
      ],
      deleteStatus: 409,
    );
    await tester.tap(find.byType(ChoiceChip).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus bahan'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Manik'), findsOneWidget);
    expect(find.text('Bahan masih dipakai'), findsWidgets);
  });
}
