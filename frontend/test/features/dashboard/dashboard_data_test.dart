import 'package:flutter_test/flutter_test.dart';

import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_dummy_data.dart';
import 'package:keikaicraft_inventory/features/dashboard/domain/dashboard_data.dart';
import 'package:keikaicraft_inventory/features/dashboard/presentation/dashboard_format.dart';
void main() {
  group('DashboardFormat', () {
    test('memformat rupiah dengan pemisah ribuan', () {
      expect(DashboardFormat.rupiah(25000), 'Rp25.000');
      expect(DashboardFormat.rupiah(1234567), 'Rp1.234.567');
      expect(DashboardFormat.rupiahCompact(25000), 'Rp25 rb');
      expect(DashboardFormat.rupiahCompact(1250000), 'Rp1,3 jt');
    });

    test('memformat jumlah dan stok desimal', () {
      expect(DashboardFormat.number(1250), '1.250');
      expect(DashboardFormat.quantity(7), '7');
      expect(DashboardFormat.quantity(7.5), '7,5');
    });

    test('memformat tenggat dengan bahasa Indonesia', () {
      expect(DashboardFormat.deadline(-1), 'Lewat 1 hari');
      expect(DashboardFormat.deadline(0), 'Hari ini');
      expect(DashboardFormat.deadline(1), 'Besok');
      expect(DashboardFormat.deadline(3), '3 hari lagi');
    });
  });

  group('DashboardData', () {
    final DashboardData data = DashboardDummyData.build();

    test('menghitung total stok, penjualan, dan produksi', () {
      expect(data.totalProductStock, greaterThan(0));
      expect(data.totalUnitsSoldToday, 14);
      expect(data.totalRevenueToday, 4 * 25000 + 2 * 45000 + 3 * 18000 + 5 * 12000);
      expect(data.runningProductionCount, 2);
      expect(data.plannedProductionCount, 1);
    });

    test('mengelompokkan bahan yang perlu perhatian', () {
      expect(data.lowStockCount, 3);
      expect(data.outOfStockCount, 1);
      // Bahan habis selalu lebih dulu.
      expect(data.attentionMaterials.first.status, StockStatus.habis);
      expect(data.attentionMaterials.every((m) => m.needsAttention), isTrue);
    });

    test('menyediakan tren 7 dan 30 hari', () {
      expect(data.trend7.length, 7);
      expect(data.trend30.length, 30);
      // Urutan kronologis naik.
      expect(
        data.trend7.first.date.isBefore(data.trend7.last.date),
        isTrue,
      );
    });

    test('menyaring pesanan mendekati tenggat (<= 3 hari)', () {
      expect(data.upcomingOrders, isNotEmpty);
      for (final CustomOrder order in data.upcomingOrders) {
        expect(order.daysUntil(data.serverTime) <= 3, isTrue);
      }
      // Terdekat (termasuk yang sudah lewat) berada di urutan pertama.
      expect(
        data.upcomingOrders.first.deadline.isAfter(
          data.upcomingOrders.last.deadline,
        ),
        isFalse,
      );
    });
  });
}
