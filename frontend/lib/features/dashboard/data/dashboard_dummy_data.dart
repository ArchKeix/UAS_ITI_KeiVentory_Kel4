import '../../../core/utils/day_dates.dart';
import '../../inventory/domain/inventory_snapshot.dart';
import '../domain/dashboard_data.dart';

/// Sumber data dummy lokal untuk Beranda dan Monitoring (tanpa backend).
///
/// Tanggal dihitung relatif terhadap hari ini sehingga tren 7/30 hari,
/// penjualan hari ini, tenggat pesanan, dan riwayat stok selalu terlihat wajar
/// kapan pun aplikasi dibuka.
abstract final class DashboardDummyData {
  /// Mengumpulkan seluruh data inventaris untuk [now].
  static InventorySnapshot buildInventory({DateTime? now}) {
    final DateTime today = DayDates.dateOnly(now ?? DateTime.now());

    return InventorySnapshot(
      products: _products,
      materials: _materials,
      production: _production(today),
      orders: _customOrders(today),
      stockHistory: _stockHistory(today),
      todaySales: _todaySales(today),
      salesTrend: _salesTrend(today),
      updateTime: today,
    );
  }

  /// Merangkum snapshot inventaris menjadi data Beranda.
  static DashboardData build({DateTime? now}) {
    final InventorySnapshot inventory = buildInventory(now: now);
    return DashboardData(
      products: inventory.products,
      materials: inventory.materials,
      todaySales: inventory.todaySales,
      runningProduction: inventory.production,
      customOrders: inventory.orders,
      salesTrend: inventory.salesTrend,
      serverTime: inventory.updateTime,
    );
  }

  // ------------------------------------------------------------ Produk jadi

  static const List<DashboardProduct> _products = <DashboardProduct>[
    DashboardProduct(
      id: 'PRD-01',
      name: 'Gelang Manik Daun',
      category: 'Gelang',
      stock: 48,
      minStock: 15,
      price: 25000,
    ),
    DashboardProduct(
      id: 'PRD-02',
      name: 'Kalung Kayu Ukir',
      category: 'Kalung',
      stock: 12,
      minStock: 10,
      price: 45000,
    ),
    DashboardProduct(
      id: 'PRD-03',
      name: 'Anting Resin Bunga',
      category: 'Anting',
      stock: 6,
      minStock: 12,
      price: 18000,
    ),
    DashboardProduct(
      id: 'PRD-04',
      name: 'Pouch Rajut Kecil',
      category: 'Pouch',
      stock: 0,
      minStock: 8,
      price: 32000,
    ),
    DashboardProduct(
      id: 'PRD-05',
      name: 'Hiasan Meja Miniatur',
      category: 'Dekorasi',
      stock: 23,
      minStock: 10,
      price: 55000,
    ),
    DashboardProduct(
      id: 'PRD-06',
      name: 'Gantungan Kunci Aksara',
      category: 'Aksesori',
      stock: 72,
      minStock: 20,
      price: 12000,
    ),
  ];

  // ---------------------------------------------------------------- Bahan

  static const List<DashboardMaterial> _materials = <DashboardMaterial>[
    DashboardMaterial(
      id: 'BHN-01',
      name: 'Manik-manik Kaca',
      unit: MaterialUnit.pak,
      stock: 2,
      minStock: 5,
    ),
    DashboardMaterial(
      id: 'BHN-02',
      name: 'Benang Nilon',
      unit: MaterialUnit.meter,
      stock: 0,
      minStock: 4,
    ),
    DashboardMaterial(
      id: 'BHN-03',
      name: 'Resin Epoksi',
      unit: MaterialUnit.gram,
      stock: 180,
      minStock: 250,
    ),
    DashboardMaterial(
      id: 'BHN-04',
      name: 'Kayu Jati (keping)',
      unit: MaterialUnit.pcs,
      stock: 3,
      minStock: 6,
    ),
    DashboardMaterial(
      id: 'BHN-05',
      name: 'Kain Katun Polos',
      unit: MaterialUnit.meter,
      stock: 7.5,
      minStock: 3,
    ),
    DashboardMaterial(
      id: 'BHN-06',
      name: 'Cat Akrilik',
      unit: MaterialUnit.pak,
      stock: 9,
      minStock: 4,
    ),
  ];

  // ------------------------------------------------------- Penjualan hari ini

  static List<SalesPoint> _todaySales(DateTime today) {
    return <SalesPoint>[
      SalesPoint(date: today, units: 4, revenue: 4 * 25000),
      SalesPoint(date: today, units: 2, revenue: 2 * 45000),
      SalesPoint(date: today, units: 3, revenue: 3 * 18000),
      SalesPoint(date: today, units: 5, revenue: 5 * 12000),
    ];
  }

  // -------------------------------------------------------------- Produksi

  static List<ProductionBatch> _production(DateTime today) {
    return <ProductionBatch>[
      ProductionBatch(
        id: 'PROD-011',
        productName: 'Anting Resin Bunga',
        target: 20,
        completed: 8,
        status: ProductionStatus.dikerjakan,
        startedAt: today.subtract(const Duration(days: 1)),
      ),
      ProductionBatch(
        id: 'PROD-012',
        productName: 'Gelang Manik Daun',
        target: 30,
        completed: 17,
        status: ProductionStatus.dikerjakan,
        startedAt: today.subtract(const Duration(days: 2)),
      ),
      ProductionBatch(
        id: 'PROD-013',
        productName: 'Pouch Rajut Kecil',
        target: 10,
        completed: 0,
        status: ProductionStatus.direncanakan,
        startedAt: today,
      ),
      ProductionBatch(
        id: 'PROD-014',
        productName: 'Kalung Kayu Ukir',
        target: 12,
        completed: 12,
        status: ProductionStatus.selesai,
        startedAt: today.subtract(const Duration(days: 4)),
      ),
      ProductionBatch(
        id: 'PROD-010',
        productName: 'Gantungan Kunci Aksara',
        target: 40,
        completed: 40,
        status: ProductionStatus.selesai,
        startedAt: today.subtract(const Duration(days: 9)),
      ),
      ProductionBatch(
        id: 'PROD-009',
        productName: 'Hiasan Meja Miniatur',
        target: 8,
        completed: 0,
        status: ProductionStatus.dibatalkan,
        startedAt: today.subtract(const Duration(days: 12)),
      ),
    ];
  }

  // -------------------------------------------------------- Pesanan custom

  static List<CustomOrder> _customOrders(DateTime today) {
    return <CustomOrder>[
      CustomOrder(
        id: 'ORD-104',
        customerName: 'Sinta Instagram',
        description: 'Pouch rajut nama kustom 5 buah',
        quantity: 5,
        deadline: today,
        status: OrderStatus.diproses,
      ),
      CustomOrder(
        id: 'ORD-101',
        customerName: 'Dewi Lestari',
        description: 'Gelang bridesmaid 10 buah, warna sage',
        quantity: 10,
        deadline: today.add(const Duration(days: 1)),
        status: OrderStatus.diproses,
      ),
      CustomOrder(
        id: 'ORD-102',
        customerName: 'Rani Shopee',
        description: 'Kalung ukir logo kustom 3 buah',
        quantity: 3,
        deadline: today.add(const Duration(days: 3)),
        status: OrderStatus.baru,
      ),
      CustomOrder(
        id: 'ORD-103',
        customerName: 'Pak Budi',
        description: 'Hiasan meja miniatur kantor 2 buah',
        quantity: 2,
        deadline: today.add(const Duration(days: 9)),
        status: OrderStatus.siap,
      ),
      CustomOrder(
        id: 'ORD-098',
        customerName: 'Maya WhatsApp',
        description: 'Anting resin motif bunga sakura 6 pasang',
        quantity: 6,
        deadline: today.subtract(const Duration(days: 2)),
        status: OrderStatus.selesai,
      ),
    ];
  }

  // ---------------------------------------------------- Tren penjualan 30 h

  /// Pola tren harian 30 hari terakhir. Kombinasi gelombang mingguan dan
  /// deterministik agar grafik terlihat seperti data nyata tanpa acak.
  static List<SalesPoint> _salesTrend(DateTime today) {
    const List<int> unitsBase = <int>[
      18, 22, 15, 27, 31, 24, 19, 26, 30, 12, 16, 21, 28, 33, 25,
      20, 23, 27, 35, 29, 18, 14, 25, 32, 38, 30, 22, 26, 34, 41,
    ];
    const int averagePrice = 26000;

    final List<SalesPoint> points = <SalesPoint>[];
    for (int i = 0; i < unitsBase.length; i++) {
      final int units = unitsBase[i];
      final DateTime day = today.subtract(
        Duration(days: unitsBase.length - 1 - i),
      );
      points.add(
        SalesPoint(
          date: day,
          units: units,
          revenue: units * averagePrice,
        ),
      );
    }
    return points;
  }

  // ------------------------------------------------------------ Riwayat stok

  /// Riwayat perubahan stok ±60 hari terakhir, terbaru lebih dulu.
  ///
  /// Penjualan hari ini (lihat [_todaySales]) juga dicatat agar riwayat dan
  /// ringkasan penjualan saling cocok.
  static List<StockMovement> _stockHistory(DateTime today) {
    DateTime d(int daysAgo) => today.subtract(Duration(days: daysAgo));

    final List<StockMovement> items = <StockMovement>[
      // Hari ini.
      StockMovement(
        id: 'RJ-2401',
        date: d(0),
        type: StockMovementType.penjualan,
        item: 'Gantungan Kunci Aksara',
        itemType: StockItemType.produk,
        change: -5,
        resultingStock: 72,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      StockMovement(
        id: 'RJ-2400',
        date: d(0),
        type: StockMovementType.penjualan,
        item: 'Anting Resin Bunga',
        itemType: StockItemType.produk,
        change: -3,
        resultingStock: 6,
        unit: 'pcs',
        note: 'Penjualan langsung',
      ),
      StockMovement(
        id: 'RJ-2399',
        date: d(0),
        type: StockMovementType.penjualan,
        item: 'Kalung Kayu Ukir',
        itemType: StockItemType.produk,
        change: -2,
        resultingStock: 12,
        unit: 'pcs',
        note: 'Penjualan WhatsApp',
      ),
      StockMovement(
        id: 'RJ-2398',
        date: d(0),
        type: StockMovementType.penjualan,
        item: 'Gelang Manik Daun',
        itemType: StockItemType.produk,
        change: -4,
        resultingStock: 48,
        unit: 'pcs',
        note: 'Penjualan Instagram',
      ),
      StockMovement(
        id: 'RJ-2397',
        date: d(0),
        type: StockMovementType.masuk,
        item: 'Benang Nilon',
        itemType: StockItemType.bahan,
        change: 4,
        resultingStock: 0,
        unit: 'meter',
        note: 'Pembelian bahan habis dipakai',
      ),
      // Kemarin.
      StockMovement(
        id: 'RJ-2396',
        date: d(1),
        type: StockMovementType.keluar,
        item: 'Resin Epoksi',
        itemType: StockItemType.bahan,
        change: -120,
        resultingStock: 180,
        unit: 'gram',
        note: 'Dipakai produksi Anting Resin Bunga',
      ),
      StockMovement(
        id: 'RJ-2395',
        date: d(1),
        type: StockMovementType.penyesuaian,
        item: 'Pouch Rajut Kecil',
        itemType: StockItemType.produk,
        change: -2,
        resultingStock: 0,
        unit: 'pcs',
        note: 'Stok rusak / cacat produksi',
      ),
      StockMovement(
        id: 'RJ-2394',
        date: d(1),
        type: StockMovementType.penjualan,
        item: 'Hiasan Meja Miniatur',
        itemType: StockItemType.produk,
        change: -1,
        resultingStock: 23,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      // 2–3 hari lalu.
      StockMovement(
        id: 'RJ-2393',
        date: d(2),
        type: StockMovementType.masuk,
        item: 'Manik-manik Kaca',
        itemType: StockItemType.bahan,
        change: 5,
        resultingStock: 2,
        unit: 'pak',
        note: 'Pembelian dari supplier',
      ),
      StockMovement(
        id: 'RJ-2392',
        date: d(2),
        type: StockMovementType.keluar,
        item: 'Manik-manik Kaca',
        itemType: StockItemType.bahan,
        change: -3,
        resultingStock: 2,
        unit: 'pak',
        note: 'Dipakai produksi Gelang Manik Daun',
      ),
      StockMovement(
        id: 'RJ-2391',
        date: d(3),
        type: StockMovementType.penjualan,
        item: 'Gelang Manik Daun',
        itemType: StockItemType.produk,
        change: -6,
        resultingStock: 52,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      StockMovement(
        id: 'RJ-2390',
        date: d(3),
        type: StockMovementType.masuk,
        item: 'Gelang Manik Daun',
        itemType: StockItemType.produk,
        change: 17,
        resultingStock: 48,
        unit: 'pcs',
        note: 'Hasil produksi batch PROD-012',
      ),
      // 4–6 hari lalu.
      StockMovement(
        id: 'RJ-2389',
        date: d(4),
        type: StockMovementType.masuk,
        item: 'Kalung Kayu Ukir',
        itemType: StockItemType.produk,
        change: 12,
        resultingStock: 14,
        unit: 'pcs',
        note: 'Hasil produksi batch PROD-014',
      ),
      StockMovement(
        id: 'RJ-2388',
        date: d(4),
        type: StockMovementType.keluar,
        item: 'Kayu Jati (keping)',
        itemType: StockItemType.bahan,
        change: -4,
        resultingStock: 3,
        unit: 'pcs',
        note: 'Dipakai produksi Kalung Kayu Ukir',
      ),
      StockMovement(
        id: 'RJ-2387',
        date: d(5),
        type: StockMovementType.penyesuaian,
        item: 'Cat Akrilik',
        itemType: StockItemType.bahan,
        change: 1,
        resultingStock: 9,
        unit: 'pak',
        note: 'Koreksi hasil stok opname',
      ),
      StockMovement(
        id: 'RJ-2386',
        date: d(5),
        type: StockMovementType.penjualan,
        item: 'Anting Resin Bunga',
        itemType: StockItemType.produk,
        change: -2,
        resultingStock: 9,
        unit: 'pcs',
        note: 'Penjualan Instagram',
      ),
      StockMovement(
        id: 'RJ-2385',
        date: d(6),
        type: StockMovementType.masuk,
        item: 'Kain Katun Polos',
        itemType: StockItemType.bahan,
        change: 5,
        resultingStock: 7.5,
        unit: 'meter',
        note: 'Pembelian kain',
      ),
      StockMovement(
        id: 'RJ-2384',
        date: d(6),
        type: StockMovementType.keluar,
        item: 'Kain Katun Polos',
        itemType: StockItemType.bahan,
        change: -1.5,
        resultingStock: 7.5,
        unit: 'meter',
        note: 'Dipakai produksi Pouch Rajut Kecil',
      ),
      // 7–13 hari lalu.
      StockMovement(
        id: 'RJ-2383',
        date: d(7),
        type: StockMovementType.penjualan,
        item: 'Gantungan Kunci Aksara',
        itemType: StockItemType.produk,
        change: -8,
        resultingStock: 77,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      StockMovement(
        id: 'RJ-2382',
        date: d(8),
        type: StockMovementType.penyesuaian,
        item: 'Resin Epoksi',
        itemType: StockItemType.bahan,
        change: -5,
        resultingStock: 300,
        unit: 'gram',
        note: 'Koreksi timbangan stok',
      ),
      StockMovement(
        id: 'RJ-2381',
        date: d(9),
        type: StockMovementType.masuk,
        item: 'Gantungan Kunci Aksara',
        itemType: StockItemType.produk,
        change: 40,
        resultingStock: 85,
        unit: 'pcs',
        note: 'Hasil produksi batch PROD-010',
      ),
      StockMovement(
        id: 'RJ-2380',
        date: d(10),
        type: StockMovementType.penjualan,
        item: 'Hiasan Meja Miniatur',
        itemType: StockItemType.produk,
        change: -3,
        resultingStock: 24,
        unit: 'pcs',
        note: 'Penjualan langsung',
      ),
      StockMovement(
        id: 'RJ-2379',
        date: d(11),
        type: StockMovementType.keluar,
        item: 'Benang Nilon',
        itemType: StockItemType.bahan,
        change: -2,
        resultingStock: 0,
        unit: 'meter',
        note: 'Dipakai produksi Gelang Manik Daun',
      ),
      StockMovement(
        id: 'RJ-2378',
        date: d(12),
        type: StockMovementType.penyesuaian,
        item: 'Hiasan Meja Miniatur',
        itemType: StockItemType.produk,
        change: 5,
        resultingStock: 27,
        unit: 'pcs',
        note: 'Penerimaan barang tertunda',
      ),
      StockMovement(
        id: 'RJ-2377',
        date: d(13),
        type: StockMovementType.masuk,
        item: 'Cat Akrilik',
        itemType: StockItemType.bahan,
        change: 6,
        resultingStock: 8,
        unit: 'pak',
        note: 'Pembelian dari supplier',
      ),
      // 14–29 hari lalu.
      StockMovement(
        id: 'RJ-2376',
        date: d(15),
        type: StockMovementType.penjualan,
        item: 'Kalung Kayu Ukir',
        itemType: StockItemType.produk,
        change: -4,
        resultingStock: 2,
        unit: 'pcs',
        note: 'Penjualan WhatsApp',
      ),
      StockMovement(
        id: 'RJ-2375',
        date: d(17),
        type: StockMovementType.masuk,
        item: 'Resin Epoksi',
        itemType: StockItemType.bahan,
        change: 250,
        resultingStock: 305,
        unit: 'gram',
        note: 'Pembelian resin',
      ),
      StockMovement(
        id: 'RJ-2374',
        date: d(19),
        type: StockMovementType.penjualan,
        item: 'Gelang Manik Daun',
        itemType: StockItemType.produk,
        change: -5,
        resultingStock: 31,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      StockMovement(
        id: 'RJ-2373',
        date: d(21),
        type: StockMovementType.keluar,
        item: 'Kayu Jati (keping)',
        itemType: StockItemType.bahan,
        change: -6,
        resultingStock: 7,
        unit: 'pcs',
        note: 'Dipakai produksi Kalung Kayu Ukir',
      ),
      StockMovement(
        id: 'RJ-2372',
        date: d(23),
        type: StockMovementType.penyesuaian,
        item: 'Manik-manik Kaca',
        itemType: StockItemType.bahan,
        change: -1,
        resultingStock: 4,
        unit: 'pak',
        note: 'Kemasan rusak saat penyimpanan',
      ),
      StockMovement(
        id: 'RJ-2371',
        date: d(25),
        type: StockMovementType.penjualan,
        item: 'Anting Resin Bunga',
        itemType: StockItemType.produk,
        change: -7,
        resultingStock: 11,
        unit: 'pcs',
        note: 'Penjualan bazaar',
      ),
      StockMovement(
        id: 'RJ-2370',
        date: d(27),
        type: StockMovementType.masuk,
        item: 'Kayu Jati (keping)',
        itemType: StockItemType.bahan,
        change: 10,
        resultingStock: 13,
        unit: 'pcs',
        note: 'Pembelian dari pengrajin kayu',
      ),
      StockMovement(
        id: 'RJ-2369',
        date: d(29),
        type: StockMovementType.masuk,
        item: 'Pouch Rajut Kecil',
        itemType: StockItemType.produk,
        change: 15,
        resultingStock: 7,
        unit: 'pcs',
        note: 'Hasil produksi batch sebelumnya',
      ),
      // 30–59 hari lalu.
      StockMovement(
        id: 'RJ-2368',
        date: d(31),
        type: StockMovementType.penjualan,
        item: 'Gantungan Kunci Aksara',
        itemType: StockItemType.produk,
        change: -12,
        resultingStock: 45,
        unit: 'pcs',
        note: 'Pesanan kampus',
      ),
      StockMovement(
        id: 'RJ-2367',
        date: d(34),
        type: StockMovementType.masuk,
        item: 'Kain Katun Polos',
        itemType: StockItemType.bahan,
        change: 8,
        resultingStock: 4,
        unit: 'meter',
        note: 'Pembelian kain',
      ),
      StockMovement(
        id: 'RJ-2366',
        date: d(38),
        type: StockMovementType.penyesuaian,
        item: 'Kalung Kayu Ukir',
        itemType: StockItemType.produk,
        change: 2,
        resultingStock: 6,
        unit: 'pcs',
        note: 'Retur pelanggan',
      ),
      StockMovement(
        id: 'RJ-2365',
        date: d(41),
        type: StockMovementType.penjualan,
        item: 'Hiasan Meja Miniatur',
        itemType: StockItemType.produk,
        change: -4,
        resultingStock: 22,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      StockMovement(
        id: 'RJ-2364',
        date: d(45),
        type: StockMovementType.keluar,
        item: 'Cat Akrilik',
        itemType: StockItemType.bahan,
        change: -3,
        resultingStock: 2,
        unit: 'pak',
        note: 'Dipakai produksi dekorasi',
      ),
      StockMovement(
        id: 'RJ-2363',
        date: d(49),
        type: StockMovementType.masuk,
        item: 'Benang Nilon',
        itemType: StockItemType.bahan,
        change: 6,
        resultingStock: 2,
        unit: 'meter',
        note: 'Pembelian benang',
      ),
      StockMovement(
        id: 'RJ-2362',
        date: d(53),
        type: StockMovementType.penjualan,
        item: 'Gelang Manik Daun',
        itemType: StockItemType.produk,
        change: -9,
        resultingStock: 36,
        unit: 'pcs',
        note: 'Penjualan Shopee',
      ),
      StockMovement(
        id: 'RJ-2361',
        date: d(57),
        type: StockMovementType.penyesuaian,
        item: 'Resin Epoksi',
        itemType: StockItemType.bahan,
        change: 10,
        resultingStock: 55,
        unit: 'gram',
        note: 'Koreksi stok awal',
      ),
    ];

    items.sort((a, b) => b.date.compareTo(a.date));
    return List<StockMovement>.unmodifiable(items);
  }
}
