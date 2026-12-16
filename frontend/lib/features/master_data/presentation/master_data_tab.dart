import 'package:material_ui/material_ui.dart';

/// Modul di dalam halaman Data Master.
///
/// "Catat Stok" dan "Produksi & Pesanan" bukan lagi menu sidebar tersendiri:
/// keduanya menjadi tab di sini sehingga tetap dapat dibuka dari Beranda
/// (aksi cepat) maupun dari Data Master, dengan tampilan yang sama seperti
/// sebelumnya.
enum MasterDataTab {
  produk('Produk', Icons.shopping_bag_outlined),
  bahan('Bahan Baku', Icons.category_outlined),
  resep('Resep', Icons.menu_book_outlined),
  stockEntry('Catat Stok', Icons.add_box_outlined),
  production('Produksi & Pesanan', Icons.precision_manufacturing_outlined);

  const MasterDataTab(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Tab pengelolaan katalog (produk, bahan, resep).
  bool get isCatalog => this == produk || this == bahan || this == resep;
}