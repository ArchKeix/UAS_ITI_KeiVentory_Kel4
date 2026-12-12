import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../application/master_data_controller.dart';
import '../../domain/master_models.dart';

class MasterDataPage extends StatefulWidget {
  const MasterDataPage({super.key, this.controller});

  /// Dapat diinjeksi pada pengujian; default memakai repository API.
  final MasterDataController? controller;

  @override
  State<MasterDataPage> createState() => _MasterDataPageState();
}

class _MasterDataPageState extends State<MasterDataPage> {
  late final MasterDataController _controller =
      widget.controller ?? MasterDataController();
  int _tab = 0;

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
                  else if (_controller.error != null) ...[
                    Text(
                      _controller.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    if (_controller.products.isEmpty &&
                        _controller.materials.isEmpty)
                      TextButton(
                        onPressed: _controller.load,
                        child: const Text('Coba lagi'),
                      ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_controller.loading)
                    const SizedBox.shrink()
                  else if (_controller.error != null &&
                      _controller.products.isEmpty &&
                      _controller.materials.isEmpty)
                    const Text(
                      'Data belum dapat dimuat. Periksa koneksi lalu coba lagi.',
                    )
                  else ...[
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
                  '${item.id} · ${item.category} · ${_money(item.price)} · Min. ${item.minimumStock} pcs',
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
                  '${item.id} · ${item.openingStock} ${item.unit} · Min. ${item.minimumStock} · Beli ${_money(item.lastPurchasePrice)}',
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
      _recipeNeedSummary(),
    ],
  );

  Widget _recipeNeedSummary() {
    final Map<String, double> totals = {};
    for (final MasterProduct product in _controller.products) {
      for (final MapEntry<String, double> component in product.recipe.entries) {
        totals[component.key] =
            (totals[component.key] ?? 0) +
            component.value * product.minimumStock;
      }
    }
    return KkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KkSectionHeader(
            title: 'Estimasi kebutuhan bahan',
            subtitle: 'Untuk memenuhi stok minimum produk',
            dense: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (totals.isEmpty)
            const Text(
              'Atur resep produk untuk melihat estimasi kebutuhan bahan.',
            )
          else
            for (final MapEntry<String, double> entry in totals.entries)
              Text(
                '${_materialName(entry.key)} · ${entry.value} ${_unit(entry.key)}',
              ),
        ],
      ),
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
        children: [
          Text('Kategori: ${item.category}'),
          Text('Harga jual: ${_money(item.price)}'),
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
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Tambah Produk' : 'Edit Produk'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nama produk'),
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
                  TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga jual (Rp)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: minimum,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Stok minimum (pcs)',
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_controller.error != null)
                    Text(
                      _controller.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 12),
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
                            width: 110,
                            child: TextFormField(
                              key: ValueKey<String>(
                                '${item?.id}-${material.id}-${recipe[material.id]}',
                              ),
                              initialValue:
                                  recipe[material.id]?.toString() ?? '',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                hintText: material.unit,
                              ),
                              onChanged: (value) {
                                final double? amount = double.tryParse(value);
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: _controller.saving
                  ? null
                  : () async {
                      final int? parsedPrice = int.tryParse(price.text);
                      final int? parsedMinimum = int.tryParse(minimum.text);
                      if (name.text.trim().isEmpty ||
                          parsedPrice == null ||
                          parsedPrice < 0 ||
                          parsedMinimum == null ||
                          parsedMinimum < 0) {
                        return;
                      }
                      final success = await _controller.saveProduct(
                        id: item?.id,
                        name: name.text.trim(),
                        category: category,
                        price: parsedPrice,
                        minimumStock: parsedMinimum,
                        recipe: recipe,
                      );
                      if (!context.mounted) return;
                      if (success) {
                        Navigator.pop(context);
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
          Text('Harga beli terakhir: ${_money(item.lastPurchasePrice)}'),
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
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Tambah Bahan Baku' : 'Edit Bahan Baku'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nama bahan'),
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
                  TextField(
                    controller: opening,
                    enabled: item == null,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Stok awal',
                      helperText: item == null
                          ? null
                          : 'Stok diubah melalui pencatatan stok.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: minimum,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Stok minimum',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga beli terakhir (Rp)',
                    ),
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: _controller.saving
                  ? null
                  : () async {
                      final double? startStock = double.tryParse(opening.text);
                      final double? minimumStock = double.tryParse(
                        minimum.text,
                      );
                      final int? purchasePrice = int.tryParse(price.text);
                      if (name.text.trim().isEmpty ||
                          startStock == null ||
                          startStock < 0 ||
                          minimumStock == null ||
                          minimumStock < 0 ||
                          purchasePrice == null ||
                          purchasePrice < 0) {
                        return;
                      }
                      final success = await _controller.saveMaterial(
                        id: item?.id,
                        name: name.text.trim(),
                        unit: unit,
                        openingStock: startStock,
                        minimumStock: minimumStock,
                        lastPurchasePrice: purchasePrice,
                      );
                      if (!context.mounted) return;
                      if (success) {
                        Navigator.pop(context);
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
    if (!success) _showError();
  }

  Future<void> _deleteMaterial(MasterMaterial item) async {
    final bool confirmed = await _confirmDelete(
      'Hapus bahan?',
      'Bahan "${item.name}" akan dihapus permanen. Bahan yang masih dipakai pada resep produk tidak dapat dihapus.',
    );
    if (!confirmed) return;
    final bool success = await _controller.deleteMaterial(item.id);
    if (!context.mounted) return;
    if (!success) _showError();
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

  String _money(int value) =>
      'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.')}';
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
