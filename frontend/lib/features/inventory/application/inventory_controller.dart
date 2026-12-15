import 'package:flutter/foundation.dart';

import '../../../core/utils/day_dates.dart';
import '../../dashboard/domain/dashboard_data.dart';
import '../data/inventory_repository.dart';
import '../domain/inventory_snapshot.dart';
import '../domain/inventory_stock.dart';

/// Status pemuatan data Monitoring.
enum InventoryStatus { loading, ready, error }

/// Arah urutan daftar produk/bahan.
enum StockSortOrder {
  nameAsc('Nama A–Z'),
  nameDesc('Nama Z–A'),
  stockAsc('Stok terkecil'),
  stockDesc('Stok terbesar');

  const StockSortOrder(this.label);

  final String label;
}

/// Pintasan rentang tanggal untuk Riwayat Stok.
enum HistoryRangePreset {
  all('Semua'),
  today('Hari ini'),
  last7Days('7 hari terakhir'),
  last30Days('30 hari terakhir');

  const HistoryRangePreset(this.label);

  final String label;
}

/// Rentang tanggal inklusif (tanpa jam).
@immutable
class DateRange {
  const DateRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  bool get isSingleDay => DayDates.dateOnly(start) == DayDates.dateOnly(end);

  int get dayCount => DayDates.daysBetween(start, end) + 1;

  static DateRange forPreset(HistoryRangePreset preset, DateTime today) {
    final DateTime end = DayDates.dateOnly(today);
    return switch (preset) {
      HistoryRangePreset.all => DateRange(
        start: DateTime(2000, 1, 1),
        end: end,
      ),
      HistoryRangePreset.today => DateRange(start: end, end: end),
      HistoryRangePreset.last7Days => DateRange(
        start: end.subtract(const Duration(days: 6)),
        end: end,
      ),
      HistoryRangePreset.last30Days => DateRange(
        start: end.subtract(const Duration(days: 29)),
        end: end,
      ),
    };
  }

  DateRange copyWith({DateTime? start, DateTime? end}) {
    return DateRange(start: start ?? this.start, end: end ?? this.end);
  }
}

/// State holder Monitoring produk & bahan.
///
/// Menyimpan data mentah, lalu menyediakan daftar hasil filter pencarian,
/// kategori, status, serta urutan. Filter berlaku terpisah untuk produk dan
/// bahan agar pengguna berpindah tab tanpa kehilangan pilihannya.
class InventoryController extends ChangeNotifier {
  InventoryController({required this.repository});

  final InventoryRepository repository;

  InventoryStatus _status = InventoryStatus.loading;
  InventorySnapshot? _snapshot;
  String? _errorMessage;

  // --- Filter produk ------------------------------------------------------
  String _productQuery = '';
  String? _productCategory;
  StockStatus? _productStatus;
  StockSortOrder _productSort = StockSortOrder.nameAsc;

  // --- Filter bahan -------------------------------------------------------
  String _materialQuery = '';
  StockStatus? _materialStatus;
  StockSortOrder _materialSort = StockSortOrder.nameAsc;

  // --- Riwayat stok -------------------------------------------------------
  HistoryRangePreset _historyPreset = HistoryRangePreset.last30Days;
  DateRange? _historyRange;
  Set<StockMovementType> _historyTypes = <StockMovementType>{
    ...StockMovementType.values,
  };

  InventoryStatus get status => _status;
  InventorySnapshot? get snapshot => _snapshot;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _status == InventoryStatus.loading;

  DateTime get today => _snapshot?.updateTime ?? DayDates.today();

  // ----------------------------------------------------------- Produk

  String get productQuery => _productQuery;
  String? get productCategory => _productCategory;
  StockStatus? get productStatus => _productStatus;
  StockSortOrder get productSort => _productSort;

  /// Produk setelah diproses pencarian, kategori, status, dan urutan.
  List<DashboardProduct> get visibleProducts {
    final List<DashboardProduct> all =
        _snapshot?.products ?? const <DashboardProduct>[];
    final String query = _productQuery.trim().toLowerCase();

    final List<DashboardProduct> filtered = all.where((p) {
      final bool matchQuery =
          query.isEmpty ||
          p.name.toLowerCase().contains(query) ||
          p.category.toLowerCase().contains(query) ||
          p.id.toLowerCase().contains(query);
      final bool matchCategory =
          _productCategory == null || p.category == _productCategory;
      final bool matchStatus =
          _productStatus == null || p.status == _productStatus;
      return matchQuery && matchCategory && matchStatus;
    }).toList();

    _sortProducts(filtered, _productSort);
    return List<DashboardProduct>.unmodifiable(filtered);
  }

  /// Jumlah produk per status pada seluruh data (untuk ringkasan chip).
  int productCount(StockStatus status) =>
      (_snapshot?.products ?? const <DashboardProduct>[])
          .where((p) => p.status == status)
          .length;

  bool get hasProductFilter =>
      _productQuery.trim().isNotEmpty ||
      _productCategory != null ||
      _productStatus != null;

  void setProductQuery(String value) {
    if (_productQuery == value) return;
    _productQuery = value;
    notifyListeners();
  }

  /// `null` berarti semua kategori.
  void setProductCategory(String? value) {
    if (_productCategory == value) return;
    _productCategory = value;
    notifyListeners();
  }

  void setProductStatus(StockStatus? value) {
    if (_productStatus == value) return;
    _productStatus = value;
    notifyListeners();
  }

  void setProductSort(StockSortOrder value) {
    if (_productSort == value) return;
    _productSort = value;
    notifyListeners();
  }

  void clearProductFilters() {
    _productQuery = '';
    _productCategory = null;
    _productStatus = null;
    notifyListeners();
  }

  // ----------------------------------------------------------- Bahan

  String get materialQuery => _materialQuery;
  StockStatus? get materialStatus => _materialStatus;
  StockSortOrder get materialSort => _materialSort;

  List<DashboardMaterial> get visibleMaterials {
    final List<DashboardMaterial> all =
        _snapshot?.materials ?? const <DashboardMaterial>[];
    final String query = _materialQuery.trim().toLowerCase();

    final List<DashboardMaterial> filtered = all.where((m) {
      final bool matchQuery =
          query.isEmpty ||
          m.name.toLowerCase().contains(query) ||
          m.unit.label.toLowerCase().contains(query) ||
          m.id.toLowerCase().contains(query);
      final bool matchStatus = _materialStatus == null || m.status == _materialStatus;
      return matchQuery && matchStatus;
    }).toList();

    _sortMaterials(filtered, _materialSort);
    return List<DashboardMaterial>.unmodifiable(filtered);
  }

  int materialCount(StockStatus status) =>
      (_snapshot?.materials ?? const <DashboardMaterial>[])
          .where((m) => m.status == status)
          .length;

  bool get hasMaterialFilter =>
      _materialQuery.trim().isNotEmpty || _materialStatus != null;

  void setMaterialQuery(String value) {
    if (_materialQuery == value) return;
    _materialQuery = value;
    notifyListeners();
  }

  void setMaterialStatus(StockStatus? value) {
    if (_materialStatus == value) return;
    _materialStatus = value;
    notifyListeners();
  }

  void setMaterialSort(StockSortOrder value) {
    if (_materialSort == value) return;
    _materialSort = value;
    notifyListeners();
  }

  void clearMaterialFilters() {
    _materialQuery = '';
    _materialStatus = null;
    notifyListeners();
  }

  // ----------------------------------------------------------- Riwayat stok

  HistoryRangePreset get historyPreset => _historyPreset;

  /// Rentang aktif (preset, atau kustom bila pengguna memilih manual).
  DateRange get historyRange =>
      _historyRange ?? DateRange.forPreset(_historyPreset, today);

  bool get isHistoryRangeCustom => _historyRange != null;

  Set<StockMovementType> get historyTypes => _historyTypes;

  bool get hasHistoryFilter =>
      _historyTypes.length != StockMovementType.values.length;

  List<StockMovement> get visibleHistory {
    final List<StockMovement> all =
        _snapshot?.stockHistory ?? const <StockMovement>[];
    final DateRange range = historyRange;
    final List<StockMovement> filtered = all.where((m) {
      final bool matchDate = DayDates.isWithin(m.date, range.start, range.end);
      final bool matchType = _historyTypes.contains(m.type);
      return matchDate && matchType;
    }).toList();

    // Terbaru lebih dulu; urutan stabil memakai id sebagai pembeda.
    filtered.sort((a, b) {
      final int byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      return b.id.compareTo(a.id);
    });
    return List<StockMovement>.unmodifiable(filtered);
  }

  void setHistoryPreset(HistoryRangePreset preset) {
    if (_historyPreset == preset && _historyRange == null) return;
    _historyPreset = preset;
    _historyRange = null;
    notifyListeners();
  }

  void setHistoryRange(DateRange range) {
    final DateTime start = DayDates.dateOnly(range.start);
    final DateTime end = DayDates.dateOnly(range.end);
    _historyRange = start.isAfter(end)
        ? DateRange(start: end, end: start)
        : DateRange(start: start, end: end);
    notifyListeners();
  }

  void toggleHistoryType(StockMovementType type) {
    if (_historyTypes.contains(type)) {
      // Jangan biarkan kosong: pengguna selalu melihat minimal satu jenis.
      if (_historyTypes.length == 1) return;
      _historyTypes = <StockMovementType>{..._historyTypes}..remove(type);
    } else {
      _historyTypes = <StockMovementType>{..._historyTypes, type};
    }
    notifyListeners();
  }

  void selectAllHistoryTypes() {
    _historyTypes = <StockMovementType>{...StockMovementType.values};
    notifyListeners();
  }

  // ----------------------------------------------------------- Pemuatan

  Future<void> load() async {
    if (_status == InventoryStatus.loading && _snapshot != null) return;    _status = InventoryStatus.loading;    _errorMessage = null;
    notifyListeners();

    try {
      _snapshot = await repository.load();
      _status = InventoryStatus.ready;
    } on Object catch (error) {
      _status = InventoryStatus.error;
      _errorMessage = error is Exception && error.toString().trim().isNotEmpty
          ? error.toString()
          : 'Data monitoring gagal dimuat. Silakan coba lagi sebentar.';
    }
    notifyListeners();
  }

  // ----------------------------------------------------------- Helper

  static void _sortProducts(
    List<DashboardProduct> items,
    StockSortOrder order,
  ) {
    items.sort((a, b) {
      return switch (order) {
        StockSortOrder.nameAsc => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
        StockSortOrder.nameDesc => b.name.toLowerCase().compareTo(
          a.name.toLowerCase(),
        ),
        StockSortOrder.stockAsc => a.stock.compareTo(b.stock),
        StockSortOrder.stockDesc => b.stock.compareTo(a.stock),
      };
    });
  }

  static void _sortMaterials(
    List<DashboardMaterial> items,
    StockSortOrder order,
  ) {
    items.sort((a, b) {
      return switch (order) {
        StockSortOrder.nameAsc => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
        StockSortOrder.nameDesc => b.name.toLowerCase().compareTo(
          a.name.toLowerCase(),
        ),
        StockSortOrder.stockAsc => a.stock.compareTo(b.stock),
        StockSortOrder.stockDesc => b.stock.compareTo(a.stock),
      };
    });
  }
}
