import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../application/master_data_controller.dart';
import '../../../dashboard/presentation/dashboard_format.dart';
import '../../domain/master_models.dart';

class MasterDataPage extends StatefulWidget {
  const MasterDataPage({
    super.key,
    this.controller,
    this.refreshToken = 0,
    this.onDataChanged,
  });

  /// Dapat diinjeksi pada pengujian; default memakai repository API.
  final MasterDataController? controller;
  final int refreshToken;
  final Future<void> Function()? onDataChanged;

  @override
  State<MasterDataPage> createState() => _MasterDataPageState();
}

class _MasterDataPageState extends State<MasterDataPage> {
  late final MasterDataController _controller =
      widget.controller ?? MasterDataController();
  int _tab = 0;
  int _lastRefreshToken = 0;

  @override
  void didUpdateWidget(covariant MasterDataPage oldWidget) {
    super.didUpdateWidget(oldWidget);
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
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final bool wide = constraints.maxWidth >= 760;
        final bool empty =
            _controller.products.isEmpty && _controller.materials.isEmpty;
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: wide ? 32 : 16,
            vertical: wide ? 28 : 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const KkSectionHeader(
                    title: 'Data Master',
                    subtitle: 'Kelola katalog produk, bahan baku, dan resep',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_controller.loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_controller.error != null && empty)
                    _errorCard()
                  else ...[
                    if (_controller.error != null) ...[
                      _inlineError(_controller.error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    Wrap(
                      spacing: 8,
                      children: [
                        for (int i = 0; i < 3; i++)
                          ChoiceChip(
                            label: Text(['Produk', 'Bahan Baku', 'Resep'][i]),
                            selected: _tab == i,
                            selectedColor: AppColors.lime,
                            onSelected: (_) => setState(() => _tab = i),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (_tab == 0)
                      _productList()
                    else if (_tab == 1)
                      _materialList()
                    else
                      _recipeList(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  /// Satu-satunya tampilan galat saat data belum pernah termuat.
  Widget _errorCard() => KkCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        children: [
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
                  children: [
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
        children: [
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
                  children: [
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

  Widget _recipeList() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final MasterProduct product in _controller.products)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: KkCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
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
        children: [
          Text('Kategori: ${item.category}'),
          Text('Harga jual: ${DashboardFormat.rupiah(item.price)}'),
          Text('Batas minimum: ${item.minimumStock} pcs'),
          Text('Kode produk: ${item.id}'),
        ],
      ),
      actions: [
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
      item?.recipe ?? const {},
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
                  children: [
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
                          const [
                                'Gelang',
                                'Kalung',
                                'Bros',
                                'Konektor Masker',
                                'Lainnya',
                              ]
                              .map(
                                (value) => DropdownMenuItem(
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
                          children: [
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
          actions: [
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
                      final success = await _controller.saveProduct(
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
        children: [
          Text('Satuan: ${item.unit}'),
          Text('Stok awal: ${item.openingStock} ${item.unit}'),
          Text('Batas minimum: ${item.minimumStock} ${item.unit}'),
          Text(
            'Harga beli terakhir: ${DashboardFormat.rupiah(item.lastPurchasePrice)}',
          ),
          Text('Kode: ${item.id}'),
        ],
      ),
      actions: [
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
                  children: [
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
                      items: const ['pcs', 'gram', 'meter', 'pak']
                          .map(
                            (value) => DropdownMenuItem(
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
          actions: [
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
                      final success = await _controller.saveMaterial(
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
        actions: [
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
