import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../application/master_data_controller.dart';
import '../../../dashboard/presentation/dashboard_format.dart';
import '../../../production_orders/presentation/pages/production_orders_page.dart';
import '../../../stock_entry/presentation/pages/stock_entry_page.dart';
import '../../domain/master_models.dart';
import '../master_data_tab.dart';

/// Halaman Data Master.
///
/// Menggabungkan katalog (produk, bahan baku, resep) dengan pencatatan stok
/// dan produksi/pesanan. Dengan begitu sidebar cukup memuat Beranda,
/// Monitoring, Laporan, dan Data Master, sementara Catat Stok serta
/// Produksi & Pesanan tetap dapat dibuka dari Beranda (aksi cepat) maupun
/// dari tab di halaman ini tanpa mengubah tampilannya.
class MasterDataPage extends StatefulWidget {
  const MasterDataPage({
    super.key,
    this.controller,
    this.refreshToken = 0,
    this.onDataChanged,
    this.initialTab = MasterDataTab.produk,
    this.tabRequest = 0,
  });

  /// Dapat diinjeksi pada pengujian; default memakai repository API.
  final MasterDataController? controller;
  final int refreshToken;
  final Future<void> Function()? onDataChanged;

  /// Tab yang dibuka pertama kali (mis. dari aksi cepat Beranda).
  final MasterDataTab initialTab;

  /// Dinaikkan setiap tab diminta ulang oleh shell, termasuk saat tab yang
  /// sama diminta lagi setelah pengguna berpindah tab secara manual.
  final int tabRequest;

  @override
  State<MasterDataPage> createState() => _MasterDataPageState();
}

class _MasterDataPageState extends State<MasterDataPage> {
  late final MasterDataController _controller =
      widget.controller ?? MasterDataController();
  late MasterDataTab _tab = widget.initialTab;
  int _lastTabRequest = 0;
  int _lastRefreshToken = 0;

  @override
  void didUpdateWidget(covariant MasterDataPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabRequest != _lastTabRequest) {
      _lastTabRequest = widget.tabRequest;
      _tab = widget.initialTab;
    } else if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
    }
    if (oldWidget.refreshToken != widget.refreshToken &&
        widget.refreshToken != _lastRefreshToken) {
      _lastRefreshToken = widget.refreshToken;
      _controller.load();
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final bool wide = constraints.maxWidth >= 760;
          final EdgeInsets padding = EdgeInsets.symmetric(
            horizontal: wide ? 32 : 16,
            vertical: wide ? 28 : 20,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_tab.isCatalog) ...[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    padding.left,
                    padding.top,
                    padding.right,
                    0,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: _Header(onRefresh: _controller.load),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else
                SizedBox(height: padding.top),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padding.left),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: _TabBar(
                      selected: _tab,
                      onChanged: (MasterDataTab tab) =>
                          setState(() => _tab = tab),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(child: _tabBody(padding)),
            ],
          );
        },
      ),
    );
  }

  Widget _tabBody(EdgeInsets padding) {
    return switch (_tab) {
      // Halaman pencatatan stok dan produksi sudah punya header serta scroll
      // sendiri; ditampilkan apa adanya agar tampilannya sama seperti dulu.
      MasterDataTab.stockEntry => StockEntryPage(
        key: const ValueKey<String>('master-stock-entry'),
        refreshToken: widget.refreshToken,
        onDataChanged: widget.onDataChanged,
      ),
      MasterDataTab.production => ProductionOrdersPage(
        key: const ValueKey<String>('master-production-orders'),
        refreshToken: widget.refreshToken,
        onDataChanged: widget.onDataChanged,
      ),
      _ => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          padding.left,
          0,
          padding.right,
          padding.bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: _catalogBody(),
          ),
        ),
      ),
    };
  }

  Widget _catalogBody() {
    final bool empty =
        _controller.products.isEmpty && _controller.materials.isEmpty;

    if (_controller.loading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_controller.error != null && empty) return _errorCard();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_controller.error != null) ...[
          _inlineError(_controller.error!),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_tab == MasterDataTab.produk)
          _productList()
        else if (_tab == MasterDataTab.bahan)
          _materialList()
        else
          _recipeList(),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  /// Satu-satunya tampilan galat saat data belum pernah termuat.
  Widget _errorCard() => KkCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _controller.error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text('Periksa koneksi ke server lalu muat ulang data.'),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _controller.load,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Muat ulang'),
          ),
        ),
      ],
    ),
  );

  Widget _inlineError(String message) => Text(
    message,
    style: TextStyle(color: Theme.of(context).colorScheme.error),
  );

  Widget _productList() {
    final List<MasterProduct> items = List<MasterProduct>.of(
      _controller.products,
    );
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          KkSectionHeader(
            title: 'Daftar Produk',
            subtitle: '${items.length} produk',
            dense: true,
            trailing: FilledButton.icon(
              onPressed: () => _editProduct(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (items.isEmpty)
            const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Belum ada produk',
              message: 'Tambahkan data produk untuk mengelola katalog.',
              compact: true,
            )
          else
            for (final MasterProduct item in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const _IconTile(icon: Icons.shopping_bag_outlined),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${item.id} · ${item.category} · ${DashboardFormat.rupiah(item.price)} · Min. ${item.minimumStock} pcs',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Wrap(
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Edit produk',
                      onPressed: () => _editProduct(item),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Hapus produk',
                      onPressed: _controller.saving
                          ? null
                          : () => _deleteProduct(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
                onTap: () => _showProductDetail(item),
              ),
        ],
      ),
    );
  }

  Widget _materialList() {
    final List<MasterMaterial> items = List<MasterMaterial>.of(
      _controller.materials,
    );
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          KkSectionHeader(
            title: 'Daftar Bahan Baku',
            subtitle: '${items.length} bahan',
            dense: true,
            trailing: FilledButton.icon(
              onPressed: () => _editMaterial(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (items.isEmpty)
            const EmptyState(
              icon: Icons.category_outlined,
              title: 'Belum ada bahan baku',
              message: 'Tambahkan data bahan baku untuk mengelola persediaan.',
              compact: true,
            )
          else
            for (final MasterMaterial item in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const _IconTile(icon: Icons.category_outlined),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${item.id} · ${item.openingStock} ${item.unit} · Min. ${item.minimumStock} · Beli ${DashboardFormat.rupiah(item.lastPurchasePrice)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Wrap(
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Edit bahan',
                      onPressed: () => _editMaterial(item),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Hapus bahan',
                      onPressed: _controller.saving
                          ? null
                          : () => _deleteMaterial(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
                onTap: () => _showMaterialDetail(item),
              ),
        ],
      ),
    );
  }

  Widget _recipeList() {
    if (_controller.products.isEmpty) {
      return const KkCard(
        child: EmptyState(
          icon: Icons.menu_book_outlined,
          title: 'Belum ada resep',
          message:
              'Tambahkan produk terlebih dahulu, lalu atur kebutuhan '
              'bahannya di sini.',
          compact: true,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final MasterProduct product in _controller.products)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: KkCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const _IconTile(icon: Icons.menu_book_outlined),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          product.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _editProduct(product),
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Atur resep'),
                      ),
                    ],
                  ),
                  const Divider(),
                  if (product.recipe.isEmpty)
                    const Text('Belum ada bahan untuk resep ini.')
                  else
                    for (final MapEntry<String, double> recipe
                        in product.recipe.entries)
                      Text(
                        '${_materialName(recipe.key)} · ${recipe.value} ${_unit(recipe.key)} per produk',
                      ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _materialName(String id) =>
      _controller.materials.where((item) => item.id == id).firstOrNull?.name ??
      'Bahan tidak ditemukan';
  String _unit(String id) =>
      _controller.materials.where((item) => item.id == id).firstOrNull?.unit ??
      '';

  void _showProductDetail(MasterProduct item) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(item.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Kategori: ${item.category}'),
          Text('Harga jual: ${DashboardFormat.rupiah(item.price)}'),
          Text('Batas minimum: ${item.minimumStock} pcs'),
          Text('Kode produk: ${item.id}'),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            _editProduct(item);
          },
          child: const Text('Edit'),
        ),
      ],
    ),
  );

  Future<void> _editProduct([MasterProduct? item]) async {
    final TextEditingController name = TextEditingController(text: item?.name);
    final TextEditingController price = TextEditingController(
      text: item?.price.toString(),
    );
    final TextEditingController minimum = TextEditingController(
      text: item?.minimumStock.toString(),
    );
    String category = item?.category ?? 'Gelang';
    final Map<String, double> recipe = Map<String, double>.of(
      item?.recipe ?? const <String, double>{},
    );
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    bool submitted = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Tambah Produk' : 'Edit Produk'),
          content: Form(
            key: formKey,
            autovalidateMode: submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextFormField(
                      controller: name,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama produk *',
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Nama produk wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items:
                          const <String>[
                                'Gelang',
                                'Kalung',
                                'Bros',
                                'Konektor Masker',
                                'Lainnya',
                              ]
                              .map(
                                (value) => DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                ),
                              )
                              .toList(),
                      onChanged: (value) =>
                          setDialogState(() => category = value ?? category),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Harga jual (Rp) *',
                        suffixText: 'Rp',
                      ),
                      validator: (value) {
                        final int? parsed = int.tryParse((value ?? '').trim());
                        if (parsed == null) {
                          return 'Masukkan harga berupa angka.';
                        }
                        if (parsed <= 0) return 'Harga harus lebih dari nol.';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: minimum,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Stok minimum (pcs) *',
                      ),
                      validator: (value) =>
                          int.tryParse((value ?? '').trim()) == null
                          ? 'Masukkan stok minimum berupa angka.'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    if (_controller.error != null) ...[
                      Text(
                        _controller.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Kebutuhan bahan per produk'),
                    ),
                    const SizedBox(height: 12),
                    for (final MasterMaterial material in _controller.materials)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                material.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 150,
                              child: TextFormField(
                                key: ValueKey<String>('recipe-${material.id}'),
                                initialValue:
                                    recipe[material.id]?.toString() ?? '',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9.,]'),
                                  ),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Jumlah',
                                  suffixText: material.unit,
                                ),
                                validator: (value) {
                                  final String text = (value ?? '').trim();
                                  if (text.isEmpty) return null;
                                  final double? amount = double.tryParse(
                                    text.replaceAll(',', '.'),
                                  );
                                  if (amount == null || amount < 0) {
                                    return 'Angka';
                                  }
                                  return null;
                                },
                                onChanged: (value) {
                                  final double? amount = double.tryParse(
                                    value.replaceAll(',', '.'),
                                  );
                                  if (amount == null || amount <= 0) {
                                    recipe.remove(material.id);
                                  } else {
                                    recipe[material.id] = amount;
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: _controller.saving
                  ? null
                  : () async {
                      setDialogState(() => submitted = true);
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      final bool success = await _controller.saveProduct(
                        id: item?.id,
                        name: name.text.trim(),
                        category: category,
                        price: int.parse(price.text.trim()),
                        minimumStock: int.parse(minimum.text.trim()),
                        recipe: recipe,
                      );
                      if (!context.mounted) return;
                      if (success) {
                        Navigator.pop(context);
                        await widget.onDataChanged?.call();
                      } else {
                        setDialogState(() {});
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    price.dispose();
    minimum.dispose();
  }

  void _showMaterialDetail(MasterMaterial item) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(item.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Satuan: ${item.unit}'),
          Text('Stok awal: ${item.openingStock} ${item.unit}'),
          Text('Batas minimum: ${item.minimumStock} ${item.unit}'),
          Text(
            'Harga beli terakhir: ${DashboardFormat.rupiah(item.lastPurchasePrice)}',
          ),
          Text('Kode: ${item.id}'),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            _editMaterial(item);
          },
          child: const Text('Edit'),
        ),
      ],
    ),
  );

  Future<void> _editMaterial([MasterMaterial? item]) async {
    final TextEditingController name = TextEditingController(text: item?.name);
    final TextEditingController opening = TextEditingController(
      text: item?.openingStock.toString(),
    );
    final TextEditingController minimum = TextEditingController(
      text: item?.minimumStock.toString(),
    );
    final TextEditingController price = TextEditingController(
      text: item?.lastPurchasePrice.toString(),
    );
    String unit = item?.unit ?? 'pcs';
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    bool submitted = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Tambah Bahan Baku' : 'Edit Bahan Baku'),
          content: Form(
            key: formKey,
            autovalidateMode: submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextFormField(
                      controller: name,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama bahan *',
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Nama bahan wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: unit,
                      decoration: const InputDecoration(labelText: 'Satuan'),
                      items: const <String>['pcs', 'gram', 'meter', 'pak']
                          .map(
                            (value) => DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setDialogState(() => unit = value ?? unit),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: opening,
                      enabled: item == null,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: InputDecoration(
                        labelText: item == null ? 'Stok awal *' : 'Stok awal',
                        suffixText: unit,
                        helperText: item == null
                            ? null
                            : 'Stok diubah melalui pencatatan stok.',
                      ),
                      validator: (value) {
                        if (item != null) return null;
                        final double? parsed = double.tryParse(
                          (value ?? '').replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed < 0) {
                          return 'Masukkan stok awal berupa angka.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: minimum,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Stok minimum *',
                        suffixText: unit,
                      ),
                      validator: (value) {
                        final double? parsed = double.tryParse(
                          (value ?? '').replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed < 0) {
                          return 'Masukkan stok minimum berupa angka.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Harga beli terakhir (Rp) *',
                        suffixText: 'Rp',
                      ),
                      validator: (value) =>
                          int.tryParse((value ?? '').trim()) == null
                          ? 'Masukkan harga berupa angka.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    if (_controller.error != null)
                      Text(
                        _controller.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: _controller.saving
                  ? null
                  : () async {
                      setDialogState(() => submitted = true);
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      final bool success = await _controller.saveMaterial(
                        id: item?.id,
                        name: name.text.trim(),
                        unit: unit,
                        openingStock:
                            double.tryParse(
                              opening.text.replaceAll(',', '.'),
                            ) ??
                            0,
                        minimumStock: double.parse(
                          minimum.text.replaceAll(',', '.'),
                        ),
                        lastPurchasePrice: int.parse(price.text.trim()),
                      );
                      if (!context.mounted) return;
                      if (success) {
                        Navigator.pop(context);
                        await widget.onDataChanged?.call();
                      } else {
                        setDialogState(() {});
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    opening.dispose();
    minimum.dispose();
    price.dispose();
  }

  Future<void> _deleteProduct(MasterProduct item) async {
    final bool confirmed = await _confirmDelete(
      'Hapus produk?',
      'Produk "${item.name}" beserta resepnya akan dihapus permanen.',
    );
    if (!confirmed) return;
    final bool success = await _controller.deleteProduct(item.id);
    if (!context.mounted) return;
    if (!success) {
      _showError();
    } else {
      await widget.onDataChanged?.call();
    }
  }

  Future<void> _deleteMaterial(MasterMaterial item) async {
    final bool confirmed = await _confirmDelete(
      'Hapus bahan?',
      'Bahan "${item.name}" akan dihapus permanen. Bahan yang masih dipakai pada resep produk tidak dapat dihapus.',
    );
    if (!confirmed) return;
    final bool success = await _controller.deleteMaterial(item.id);
    if (!context.mounted) return;
    if (!success) {
      _showError();
    } else {
      await widget.onDataChanged?.call();
    }
  }

  Future<bool> _confirmDelete(String title, String message) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showError() => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(_controller.error ?? 'Data master gagal dihapus.'),
      backgroundColor: Theme.of(context).colorScheme.error,
    ),
  );
}

/* ------------------------------------------------------------------------- */
/* Kepala halaman & tab                                                      */
/* ------------------------------------------------------------------------- */

class _Header extends StatelessWidget {
  const _Header({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    final Widget labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Data Master',
          style: text.bodySmall?.copyWith(
            color: AppColors.teal,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Katalog & Pencatatan',
          style: text.headlineMedium?.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Kelola produk, bahan baku, resep, pencatatan stok, serta '
          'produksi dan pesanan.',
          style: text.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );

    final Widget refresh = Tooltip(
      message: 'Muat ulang data',
      child: OutlinedButton.icon(
        onPressed: () => onRefresh(),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.forest,
          side: BorderSide(color: AppColors.border),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
        ),
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: Text(
          'Muat ulang',
          style: text.labelMedium?.copyWith(
            color: AppColors.forest,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              labels,
              const SizedBox(height: AppSpacing.sm),
              refresh,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(child: labels),
            const SizedBox(width: AppSpacing.md),
            refresh,
          ],
        );
      },
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.selected, required this.onChanged});

  final MasterDataTab selected;
  final ValueChanged<MasterDataTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            children: [
              _MobileMasterTabRow(
                tabs: const [
                  MasterDataTab.produk,
                  MasterDataTab.bahan,
                  MasterDataTab.resep,
                ],
                selected: selected,
                onChanged: onChanged,
              ),
              const SizedBox(height: AppSpacing.sm),
              _MobileMasterTabRow(
                tabs: const [
                  MasterDataTab.stockEntry,
                  MasterDataTab.production,
                ],
                selected: selected,
                onChanged: onChanged,
              ),
            ],
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            children: <Widget>[
              for (final MasterDataTab tab in MasterDataTab.values)
                _MasterTabButton(
                  tab: tab,
                  selected: tab == selected,
                  onTap: () => onChanged(tab),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MobileMasterTabRow extends StatelessWidget {
  const _MobileMasterTabRow({
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });

  final List<MasterDataTab> tabs;
  final MasterDataTab selected;
  final ValueChanged<MasterDataTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int index = 0; index < tabs.length; index++) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 76,
              child: _MasterTabButton(
                tab: tabs[index],
                selected: tabs[index] == selected,
                onTap: () => onChanged(tabs[index]),
                compact: true,
                mobileCard: true,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MasterTabButton extends StatelessWidget {
  const _MasterTabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.mobileCard = false,
  });

  final MasterDataTab tab;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;
  final bool mobileCard;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(
            horizontal: mobileCard ? 6 : 8,
            vertical: mobileCard ? 12 : 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.lime
                : (mobileCard ? AppColors.white : Colors.transparent),
            borderRadius: BorderRadius.circular(mobileCard ? 16 : 11),
            border: mobileCard
                ? Border.all(
                    color: selected ? AppColors.lime : AppColors.hairline,
                  )
                : null,
            boxShadow: mobileCard ? AppColors.softShadow : null,
          ),
          child: mobileCard
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tab.icon,
                      size: 19,
                      color: selected ? AppColors.forest : AppColors.teal,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tab.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: text.labelLarge?.copyWith(
                        color: AppColors.forest,
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tab.icon,
                      size: compact ? 17 : 16,
                      color: selected ? AppColors.forest : AppColors.teal,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: text.labelLarge?.copyWith(
                          color: AppColors.forest,
                          fontSize: compact ? 12.5 : 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: AppColors.sage,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: AppColors.teal, size: 19),
  );
}
