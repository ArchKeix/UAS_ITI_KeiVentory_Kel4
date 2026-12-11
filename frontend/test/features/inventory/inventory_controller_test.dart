import 'package:flutter_test/flutter_test.dart';

import 'package:keikaicraft_inventory/core/utils/day_dates.dart';
import 'package:keikaicraft_inventory/features/dashboard/domain/dashboard_data.dart';
import 'package:keikaicraft_inventory/features/inventory/application/inventory_controller.dart';
import 'package:keikaicraft_inventory/features/inventory/data/inventory_repository.dart';

Future<InventoryController> _loaded() async {
  final InventoryController controller = InventoryController(
    repository: LocalInventoryRepository(delay: Duration.zero),
  );
  await controller.load();
  return controller;
}

void main() {
  group('InventoryController — pemuatan', () {
    test('memuat snapshot dan berstatus ready', () async {
      final InventoryController controller = await _loaded();
      expect(controller.status, InventoryStatus.ready);
      expect(controller.snapshot, isNotNull);
      expect(controller.snapshot!.products, isNotEmpty);
      expect(controller.snapshot!.materials, isNotEmpty);
      expect(controller.snapshot!.stockHistory, isNotEmpty);
    });
  });

  group('InventoryController — filter produk', () {
    test('pencarian mencocokkan nama, kategori, dan kode', () async {
      final InventoryController controller = await _loaded();
      final int total = controller.snapshot!.products.length;

      controller.setProductQuery('kalung');
      expect(controller.visibleProducts, isNotEmpty);
      expect(
        controller.visibleProducts.every(
          (p) =>
              p.name.toLowerCase().contains('kalung') ||
              p.category.toLowerCase().contains('kalung'),
        ),
        isTrue,
      );

      controller.setProductQuery('PRD-06');
      expect(controller.visibleProducts.single.id, 'PRD-06');

      controller.setProductQuery('tidak-ada-produk-ini');
      expect(controller.visibleProducts, isEmpty);
      expect(controller.hasProductFilter, isTrue);
      expect(total, greaterThan(0));
    });

    test('filter status dan kategori mengurangi hasil', () async {
      final InventoryController controller = await _loaded();

      controller.setProductStatus(StockStatus.habis);
      expect(
        controller.visibleProducts.every((p) => p.status == StockStatus.habis),
        isTrue,
      );

      controller.setProductStatus(null);
      final String category = controller.snapshot!.productCategories.first;
      controller.setProductCategory(category);
      expect(
        controller.visibleProducts.every((p) => p.category == category),
        isTrue,
      );

      controller.clearProductFilters();
      expect(controller.hasProductFilter, isFalse);
      expect(
        controller.visibleProducts.length,
        controller.snapshot!.products.length,
      );
    });

    test('urutan stok menaik dan menurun', () async {
      final InventoryController controller = await _loaded();

      controller.setProductSort(StockSortOrder.stockAsc);
      final List<int> asc = controller.visibleProducts
          .map((p) => p.stock)
          .toList();
      expect(asc, orderedEquals(<int>[...asc]..sort()));

      controller.setProductSort(StockSortOrder.stockDesc);
      final List<int> desc = controller.visibleProducts
          .map((p) => p.stock)
          .toList();
      expect(desc, orderedEquals(<int>[...desc]..sort((a, b) => b - a)));
    });
  });

  group('InventoryController — filter bahan', () {
    test('pencarian satuan dan status', () async {
      final InventoryController controller = await _loaded();

      controller.setMaterialQuery('meter');
      expect(
        controller.visibleMaterials.every(
          (m) =>
              m.unit.label.contains('meter') ||
              m.name.toLowerCase().contains('meter'),
        ),
        isTrue,
      );

      controller.setMaterialStatus(StockStatus.habis);
      controller.setMaterialQuery('');
      expect(
        controller.visibleMaterials.every(
          (m) => m.status == StockStatus.habis,
        ),
        isTrue,
      );
    });
  });

  group('Riwayat stok', () {
    test('filter jenis perubahan dan rentang tanggal', () async {
      final InventoryController controller = await _loaded();
      final DateTime today = controller.today;

      controller.setHistoryPreset(HistoryRangePreset.today);
      expect(
        controller.visibleHistory.every(
          (m) => DayDates.dateOnly(m.date) == DayDates.dateOnly(today),
        ),
        isTrue,
      );

      // Hanya jenis penjualan.
      for (final StockMovementType type in StockMovementType.values) {
        if (type != StockMovementType.penjualan) {
          controller.toggleHistoryType(type);
        }
      }
      expect(controller.historyTypes, <StockMovementType>{
        StockMovementType.penjualan,
      });
      expect(
        controller.visibleHistory.every(
          (m) => m.type == StockMovementType.penjualan,
        ),
        isTrue,
      );

      // Jenis terakhir tidak dapat dinonaktifkan (minimal satu tetap aktif).
      controller.toggleHistoryType(StockMovementType.penjualan);
      expect(controller.historyTypes.length, 1);
    });

    test('rentang kustom terurut terbaru lebih dulu', () async {
      final InventoryController controller = await _loaded();
      final DateTime today = controller.today;
      controller.setHistoryRange(
        DateRange(start: today, end: today),
      );

      expect(controller.isHistoryRangeCustom, isTrue);
      expect(controller.historyRange.isSingleDay, isTrue);

      controller.selectAllHistoryTypes();
      controller.setHistoryPreset(HistoryRangePreset.last30Days);
      final List<StockMovement> items = controller.visibleHistory;
      expect(controller.isHistoryRangeCustom, isFalse);
      expect(items, isNotEmpty);
      for (int i = 1; i < items.length; i++) {
        expect(
          items[i].date.isAfter(items[i - 1].date),
          isFalse,
          reason: 'Riwayat harus terurut dari terbaru ke terlama',
        );
      }
    });

    test('rentang kustom dibalik bila tanggal terbalik', () async {
      final InventoryController controller = await _loaded();
      final DateTime today = controller.today;
      controller.setHistoryRange(
        DateRange(
          start: today,
          end: today.subtract(const Duration(days: 3)),
        ),
      );
      expect(controller.historyRange.start.isBefore(controller.historyRange.end), isTrue);
    });
  });
}
