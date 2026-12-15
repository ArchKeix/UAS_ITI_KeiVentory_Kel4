import 'package:material_ui/material_ui.dart';

import '../data/dashboard_repository.dart';
import '../domain/dashboard_data.dart';

/// Status pemuatan data Dashboard.
enum DashboardStatus { idle, loading, ready, error }

/// State holder Dashboard.
///
/// Menyimpan data dummy, rentang grafik yang dipilih, dan status pemuatan.
class DashboardController extends ChangeNotifier {
  DashboardController({required this.repository});

  final DashboardRepository repository;

  DashboardStatus _status = DashboardStatus.idle;
  DashboardData? _data;
  String? _errorMessage;
  DashboardRange _range = DashboardRange.sevenDays;

  DashboardStatus get status => _status;
  DashboardData? get data => _data;
  String? get errorMessage => _errorMessage;
  DashboardRange get range => _range;

  bool get isLoading =>
      _status == DashboardStatus.loading || _status == DashboardStatus.idle;

  /// Titik data tren sesuai rentang yang dipilih.
  List<SalesPoint> get activeTrend {
    final DashboardData? data = _data;
    if (data == null) return const <SalesPoint>[];
    return _range == DashboardRange.sevenDays ? data.trend7 : data.trend30;
  }

  void selectRange(DashboardRange range) {
    if (_range == range) return;
    _range = range;
    notifyListeners();
  }

  Future<void> load() async {
    if (_status == DashboardStatus.loading) return;
    _status = DashboardStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _data = await repository.loadDashboard();
      _status = DashboardStatus.ready;
    } on Object catch (error) {
      _status = DashboardStatus.error;
      _errorMessage = error is Exception && error.toString().trim().isNotEmpty
          ? error.toString()
          : 'Data dashboard gagal dimuat. Silakan coba lagi sebentar.';
    }
    notifyListeners();
  }
}

/// Rentang grafik tren penjualan.
enum DashboardRange {
  sevenDays('7 hari'),
  thirtyDays('30 hari');

  const DashboardRange(this.label);

  final String label;
}
