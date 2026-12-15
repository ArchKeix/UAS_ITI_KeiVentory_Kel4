import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../application/stock_entry_controller.dart';
import '../../data/stock_entry_repository.dart';
import '../../domain/stock_entry_record.dart';

class StockEntryPage extends StatefulWidget {
  const StockEntryPage({super.key, this.refreshToken = 0, this.onDataChanged});

  final int refreshToken;
  final Future<void> Function()? onDataChanged;

  @override
  State<StockEntryPage> createState() => _StockEntryPageState();
}

class _StockEntryPageState extends State<StockEntryPage> {
  late final StockEntryController _controller = StockEntryController(
    repository: StockEntryRepository(
      baseUrl: const String.fromEnvironment('API_BASE_URL'),
    ),
  )..load();
  StockEntryAction _action = StockEntryAction.bahanMasuk;
  int _lastRefreshToken = 0;

  @override
  void didUpdateWidget(covariant StockEntryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken &&
        widget.refreshToken != _lastRefreshToken) {
      _lastRefreshToken = widget.refreshToken;
      _controller.load();
    }
  }

  String? _itemId;
  final TextEditingController _quantity = TextEditingController(text: '1');
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _salePrice = TextEditingController();
  String? _salePriceItemId;
  int? _salePriceValue;
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _controller.dispose();
    _quantity.dispose();
    _reason.dispose();
    _salePrice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final StockEntryController controller = _controller;
        final List<StockEntryItem> choices = controller.items
            .where(_matchesAction)
            .toList();
        if (_itemId == null || !choices.any((item) => item.id == _itemId)) {
          _itemId = choices.firstOrNull?.id;
        }
        final StockEntryItem? selected = choices
            .where((item) => item.id == _itemId)
            .firstOrNull;
        return LayoutBuilder(
          builder: (context, constraints) {
            final bool wide = constraints.maxWidth >= 780;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 32 : 16,
                vertical: wide ? 28 : 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const KkSectionHeader(
                        title: 'Pencatatan Stok',
                        subtitle: 'Catat setiap perubahan agar riwayat inventaris tetap akurat.',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (controller.isLoading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (controller.error != null &&
                          controller.items.isEmpty)
                        KkCard(
                          child: Column(
                            children: [
                              Text(controller.error!),
                              TextButton(
                                onPressed: controller.load,
                                child: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        _formCard(choices, selected, controller),
                        const SizedBox(height: AppSpacing.lg),
                        _historyCard(controller),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  bool _matchesAction(StockEntryItem item) => switch (_action) {
    StockEntryAction.bahanMasuk ||
    StockEntryAction.bahanKeluar => item.type == 'Bahan Baku',
    StockEntryAction.penjualan => item.type == 'Produk',
    StockEntryAction.stockOpname => true,
  };

  Widget _formCard(
    List<StockEntryItem> choices,
    StockEntryItem? selected,
    StockEntryController controller,
  ) {
    if (selected?.id != _salePriceItemId ||
        selected?.price != _salePriceValue) {
      _salePriceItemId = selected?.id;
      _salePriceValue = selected?.price;
      _salePrice.text = selected?.price?.toString() ?? '';
    }
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KkSectionHeader(
            title: 'Transaksi Baru',
            subtitle:
                'Stok saat ini: ${selected == null ? '—' : '${selected.stock} ${selected.unit}'}',
            dense: true,
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<StockEntryAction>(
            initialValue: _action,
            decoration: const InputDecoration(labelText: 'Jenis transaksi'),
            items: StockEntryAction.values
                .map(
                  (action) => DropdownMenuItem(
                    value: action,
                    child: Text(action.label),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() {
              _action = value ?? _action;
              _itemId = null;
            }),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (choices.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Tidak ada item untuk jenis transaksi ini. Tambahkan di Data Master.',
              ),
            )
          else
            DropdownButtonFormField<String>(
              key: ValueKey<String>(
                'item-${_action.name}-${choices.map((item) => item.id).join()}-$_itemId',
              ),
              initialValue: selected?.id,
              decoration: const InputDecoration(labelText: 'Produk atau bahan'),
              items: choices
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(
                        '${item.name} · ${item.stock} ${item.unit}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                final StockEntryItem? next = choices
                    .where((item) => item.id == value)
                    .firstOrNull;
                setState(() {
                  _itemId = value;
                  _salePriceItemId = next?.id;
                  _salePriceValue = next?.price;
                  _salePrice.text = next?.price?.toString() ?? '';
                });
              },
            ),
          const SizedBox(height: AppSpacing.sm),
          if (selected != null)
            _QuickQuantity(quantity: _quantity, unit: selected.unit),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _reason,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Alasan / keterangan',
              hintText:
                  'Contoh: Pembelian supplier, rusak, penjualan marketplace…',
              alignLabelWithHint: true,
            ),
          ),
          if (_action == StockEntryAction.penjualan) ...[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _salePrice,
              readOnly: selected?.price != null,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Harga satuan (Rp)',
                helperText: selected?.price != null
                    ? 'Diambil dari Data Master'
                    : 'Harga produk belum diatur di Data Master',
                suffixIcon: selected?.price == null
                    ? const Icon(Icons.warning_amber_rounded)
                    : const Icon(Icons.link_rounded),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 17),
            label: Text(
              'Tanggal ${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: selected == null || controller.saving
                ? null
                : () => _save(controller, selected),
            icon: const Icon(Icons.save_outlined),
            label: const Text('Simpan Transaksi'),
          ),
          if (controller.lastRecord != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: controller.saving ? null : () => _repeat(controller),
                icon: const Icon(Icons.replay_rounded, size: 17),
                label: const Text('Ulangi catatan terakhir'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save(
    StockEntryController controller,
    StockEntryItem item,
  ) async {
    final double? amount = double.tryParse(_quantity.text.replaceAll(',', '.'));
    if (_reason.text.trim().isEmpty) {
      _message('Alasan perubahan stok wajib diisi.');
      return;
    }
    if (amount == null ||
        !amount.isFinite ||
        amount < 0 ||
        (amount == 0 && _action != StockEntryAction.stockOpname)) {
      _message(
        _action == StockEntryAction.stockOpname
            ? 'Stok hasil opname tidak boleh negatif.'
            : 'Masukkan jumlah yang lebih besar dari nol.',
      );
      return;
    }
    final bool saved = await controller.record(
      itemId: item.id,
      action: _action,
      quantity: amount,
      reason: _reason.text,
      date: _date,
      salePrice: _action == StockEntryAction.penjualan
          ? int.tryParse(_salePrice.text)
          : null,
      saleChannel: null,
    );
    if (!mounted) return;
    if (!saved) {
      _message(
        controller.error ??
            (_action == StockEntryAction.stockOpname
                ? 'Gagal menyimpan stock opname.'
                : 'Stok tidak cukup untuk transaksi ini.'),
      );
      return;
    }
    _quantity.text = '1';
    _reason.clear();
    _message('Transaksi berhasil dicatat.');
    await widget.onDataChanged?.call();
  }

  Future<void> _repeat(StockEntryController controller) async {
    final StockEntryRecord? previous = controller.lastRecord;
    if (previous == null) return;
    final String reason = _reason.text.trim().isEmpty
        ? previous.reason
        : _reason.text.trim();
    final bool saved = await controller.repeatLast(reason: reason, date: _date);
    if (!mounted) return;
    if (!saved) {
      _message(
        controller.error ??
            'Catatan terakhir tidak dapat diulang. Periksa stok dan alasan.',
      );
      return;
    }
    _quantity.text = '1';
    _reason.clear();
    _message('Catatan terakhir berhasil diulang.');
    await widget.onDataChanged?.call();
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _editHistory(
    StockEntryController controller,
    StockEntryRecord record,
  ) async {
    final reason = TextEditingController(text: record.reason);
    final quantity = TextEditingController(text: record.quantity.toString());
    final result = await showDialog<(String, double)?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit catatan stok'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: quantity,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Jumlah'),
            ),
            TextField(
              controller: reason,
              decoration: const InputDecoration(
                labelText: 'Alasan / keterangan',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, (
              reason.text,
              double.tryParse(quantity.text) ?? 0,
            )),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    reason.dispose();
    quantity.dispose();
    if (result == null || !mounted) return;
    final ok = await controller.delete(record.id);
    if (!ok || !mounted) return;
    final item = controller.items.firstWhere(
      (item) => item.id == record.itemId && item.type == record.itemType,
    );
    await controller.record(
      itemId: item.id,
      action: record.action,
      quantity: result.$2,
      reason: result.$1,
      date: record.date,
      salePrice: record.salePrice,
      saleChannel: record.saleChannel,
    );
  }

  Future<void> _deleteHistory(
    StockEntryController controller,
    StockEntryRecord record,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: const Text('Stok dan riwayat akan dihitung ulang.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm == true) await controller.delete(record.id);
  }

  Widget _historyCard(StockEntryController controller) => KkCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KkSectionHeader(
          title: 'Riwayat Perubahan Stok',
          subtitle: '${controller.history.length} transaksi tercatat',
          dense: true,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (controller.history.isEmpty)
          const EmptyState(
            icon: Icons.history_rounded,
            title: 'Belum ada transaksi',
            message: 'Transaksi yang disimpan akan tampil di sini.',
            compact: true,
          )
        else
          for (final StockEntryRecord record in controller.history)
            _HistoryTile(
              record: record,
              onEdit: () => _editHistory(controller, record),
              onDelete: () => _deleteHistory(controller, record),
            ),
      ],
    ),
  );
}

class _QuickQuantity extends StatelessWidget {
  const _QuickQuantity({required this.quantity, required this.unit});
  final TextEditingController quantity;
  final String unit;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton.filledTonal(
        onPressed: () {
          final double current = double.tryParse(quantity.text) ?? 1;
          quantity.text = (current - 1).clamp(1, double.infinity).toString();
        },
        icon: const Icon(Icons.remove),
      ),
      Expanded(
        child: TextField(
          controller: quantity,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Jumlah ($unit)'),
        ),
      ),
      IconButton.filledTonal(
        onPressed: () {
          final double current = double.tryParse(quantity.text) ?? 0;
          quantity.text = (current + 1).toString();
        },
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.record,
    required this.onEdit,
    required this.onDelete,
  });
  final StockEntryRecord record;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final bool positive =
        record.action == StockEntryAction.bahanMasuk ||
        (record.action == StockEntryAction.stockOpname &&
            record.stockAfter >= record.stockBefore);
    final Color color = positive ? AppColors.teal : AppColors.forest;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.sage,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(
          positive ? Icons.add_rounded : Icons.remove_rounded,
          color: color,
        ),
      ),
      title: Text(
        record.item,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${record.action.label} · ${record.reason}\n${record.date.day}/${record.date.month}/${record.date.year} · Stok akhir ${record.stockAfter} ${record.unit}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
        itemBuilder: (context) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'delete', child: Text('Hapus')),
        ],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${positive ? '+' : '-'}${record.action == StockEntryAction.stockOpname ? (record.stockAfter - record.stockBefore).abs() : record.quantity} ${record.unit}',
              style: TextStyle(fontWeight: FontWeight.w800, color: color),
            ),
            const Icon(Icons.more_vert, size: 18),
          ],
        ),
      ),
    );
  }
}
