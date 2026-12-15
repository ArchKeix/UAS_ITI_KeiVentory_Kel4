import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../dashboard/presentation/dashboard_format.dart';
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
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _submitted = false;

  /// Riwayat dirender bertahap agar daftar panjang tidak memperlambat halaman.
  int _historyLimit = 25;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncSelectionAndPrice);
    _quantity.addListener(_onInputChanged);
    _salePrice.addListener(_onInputChanged);
  }

  /// Memperbarui pratinjau stok/harga saat isian berubah.
  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_syncSelectionAndPrice);
    _quantity.removeListener(_onInputChanged);
    _salePrice.removeListener(_onInputChanged);
    _controller.dispose();
    _quantity.dispose();
    _reason.dispose();
    _salePrice.dispose();
    super.dispose();
  }

  /// Menyelaraskan pilihan item dan harga jual di luar `build`, sehingga
  /// `build` tidak lagi mengubah isi field saat repaint.
  void _syncSelectionAndPrice() {
    final List<StockEntryItem> choices = _controller.items
        .where(_matchesAction)
        .toList();
    if (_itemId == null || !choices.any((item) => item.id == _itemId)) {
      _itemId = choices.firstOrNull?.id;
    }
    final StockEntryItem? selected = choices
        .where((item) => item.id == _itemId)
        .firstOrNull;
    if (selected?.id != _salePriceItemId ||
        selected?.price != _salePriceValue) {
      _salePriceItemId = selected?.id;
      _salePriceValue = selected?.price;
      _salePrice.text = selected?.price?.toString() ?? '';
    }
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

  double? _typedQuantity() =>
      double.tryParse(_quantity.text.replaceAll(',', '.'));

  /// Perkiraan stok setelah transaksi disimpan.
  double? _projectedStock(StockEntryItem? selected) {
    if (selected == null) return null;
    final double? amount = _typedQuantity();
    if (amount == null || !amount.isFinite || amount < 0) return null;
    return switch (_action) {
      StockEntryAction.bahanMasuk => selected.stock + amount,
      StockEntryAction.stockOpname => amount,
      _ => selected.stock - amount,
    };
  }

  int? _saleTotal(StockEntryItem? selected) {
    if (_action != StockEntryAction.penjualan) return null;
    final int? price = int.tryParse(_salePrice.text.trim()) ?? selected?.price;
    final double? amount = _typedQuantity();
    if (price == null || amount == null || amount <= 0) return null;
    return (price * amount).round();
  }

  Widget _formCard(
    List<StockEntryItem> choices,
    StockEntryItem? selected,
    StockEntryController controller,
  ) {
    final bool allowZero = _action == StockEntryAction.stockOpname;
    final double? projected = _projectedStock(selected);
    final int? saleTotal = _saleTotal(selected);

    final Widget jenisField = DropdownButtonFormField<StockEntryAction>(
      initialValue: _action,
      decoration: const InputDecoration(labelText: 'Jenis transaksi'),
      items: StockEntryAction.values
          .map(
            (action) =>
                DropdownMenuItem(value: action, child: Text(action.label)),
          )
          .toList(),
      onChanged: (value) => setState(() {
        _action = value ?? _action;
        _itemId = null;
        _syncSelectionAndPrice();
      }),
    );

    final Widget itemField = choices.isEmpty
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Tidak ada item untuk jenis transaksi ini. Tambahkan di Data Master.',
            ),
          )
        : DropdownButtonFormField<String>(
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
          );

    final Widget dateField = OutlinedButton.icon(
      onPressed: _pickDate,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        minimumSize: const Size(0, 56),
      ),
      icon: const Icon(Icons.calendar_today_outlined, size: 17),
      label: Text(
        'Tanggal ${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}',
      ),
    );

    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: _formKey,
        autovalidateMode: _submitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool wide = constraints.maxWidth >= 660;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KkSectionHeader(
                  title: 'Transaksi Baru',
                  subtitle: 'Satu catatan per perubahan stok',
                  dense: true,
                  trailing: selected == null
                      ? null
                      : _StockPill(
                          label: 'Stok saat ini',
                          value: '${selected.stock} ${selected.unit}',
                        ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (wide) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: jenisField),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(flex: 2, child: itemField),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: selected == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: _QuickQuantity(
                                  quantity: _quantity,
                                  unit: selected.unit,
                                  allowZero: allowZero,
                                ),
                              ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(child: dateField),
                    ],
                  ),
                ] else ...[
                  jenisField,
                  const SizedBox(height: AppSpacing.md),
                  itemField,
                  if (selected != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    _QuickQuantity(
                      quantity: _quantity,
                      unit: selected.unit,
                      allowZero: allowZero,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  dateField,
                ],
                if (_action == StockEntryAction.penjualan) ...[
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _salePrice,
                    readOnly: selected?.price != null,
                    keyboardType: TextInputType.number,
                    inputFormatters: selected?.price == null
                        ? <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                          ]
                        : const <TextInputFormatter>[],
                    decoration: InputDecoration(
                      labelText: 'Harga satuan (Rp)',
                      prefixText: 'Rp ',
                      helperText: selected?.price != null
                          ? 'Diambil dari Data Master'
                          : 'Harga produk belum diatur di Data Master',
                      suffixIcon: selected?.price == null
                          ? const Icon(Icons.warning_amber_rounded)
                          : const Icon(Icons.link_rounded),
                    ),
                    validator: (value) {
                      if (selected?.price != null) return null;
                      final int? parsed = int.tryParse((value ?? '').trim());
                      if (parsed == null || parsed <= 0) {
                        return 'Isi harga jual berupa angka.';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _reason,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alasan / keterangan *',
                    hintText: 'Contoh: Pembelian supplier, rusak, penjualan marketplace…',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Alasan perubahan stok wajib diisi.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.md),
                if (controller.error != null) ...[
                  Text(
                    controller.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                _FormFooter(
                  wide: wide,
                  projected: projected,
                  unit: selected?.unit,
                  saleTotal: saleTotal,
                  saving: controller.saving,
                  canRepeat: controller.lastRecord != null,
                  onSave: selected == null || controller.saving
                      ? null
                      : () => _save(controller, selected),
                  onRepeat: controller.saving
                      ? null
                      : () => _repeat(controller),
                ),
              ],
            );
          },
        ),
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
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final double amount = double.parse(_quantity.text.replaceAll(',', '.'));
    final bool saved = await controller.record(
      itemId: item.id,
      action: _action,
      quantity: amount,
      reason: _reason.text,
      date: _date,
      salePrice: _action == StockEntryAction.penjualan
          ? int.tryParse(_salePrice.text.trim())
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
    setState(() => _submitted = false);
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
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final reason = TextEditingController(text: record.reason);
    final quantity = TextEditingController(text: record.quantity.toString());
    final result = await showDialog<(String, double)?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ubah catatan stok'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${record.action.label} · ${record.item}'),
              const SizedBox(height: 12),
              TextFormField(
                controller: quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Jumlah (${record.unit}) *',
                  helperText: record.action == StockEntryAction.stockOpname
                      ? 'Stok akhir setelah opname'
                      : null,
                ),
                validator: (value) {
                  final double? amount = double.tryParse(
                    (value ?? '').replaceAll(',', '.'),
                  );
                  if (amount == null || amount < 0) {
                    return 'Masukkan jumlah berupa angka.';
                  }
                  if (amount == 0 &&
                      record.action != StockEntryAction.stockOpname) {
                    return 'Jumlah harus lebih dari nol.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reason,
                decoration: const InputDecoration(
                  labelText: 'Alasan / keterangan *',
                ),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Alasan wajib diisi.' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: controller.saving
                ? null
                : () {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    Navigator.pop(context, (
                      reason.text.trim(),
                      double.parse(quantity.text.replaceAll(',', '.')),
                    ));
                  },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    reason.dispose();
    quantity.dispose();
    if (result == null || !mounted) return;
    final bool ok = await controller.update(
      id: record.id,
      itemId: record.itemId,
      action: record.action,
      quantity: result.$2,
      reason: result.$1,
      date: record.date,
      salePrice: record.salePrice,
      saleChannel: record.saleChannel,
    );
    if (!mounted) return;
    if (!ok) {
      _message(controller.error ?? 'Catatan gagal diubah.');
      return;
    }
    _message('Catatan stok diperbarui.');
    await widget.onDataChanged?.call();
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

  Widget _historyCard(StockEntryController controller) {
    final List<StockEntryRecord> records = controller.history;
    final List<StockEntryRecord> visible = records.take(_historyLimit).toList();
    final int remaining = records.length - visible.length;
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KkSectionHeader(
            title: 'Riwayat Perubahan Stok',
            subtitle: '${records.length} transaksi tercatat',
            dense: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (records.isEmpty)
            const EmptyState(
              icon: Icons.history_rounded,
              title: 'Belum ada transaksi',
              message: 'Transaksi yang disimpan akan tampil di sini.',
              compact: true,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final bool compact = constraints.maxWidth < 420;
                final double amountWidth = compact ? 84 : 104;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.xs,
                        bottom: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _ColumnLabel('Catatan')),
                          if (!compact) ...[
                            SizedBox(
                              width: amountWidth,
                              child: const _ColumnLabel(
                                'Perubahan',
                                alignment: TextAlign.right,
                              ),
                            ),
                            const SizedBox(width: 36),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    for (int i = 0; i < visible.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _HistoryTile(
                        record: visible[i],
                        amountColumnWidth: amountWidth,
                        onEdit: () => _editHistory(controller, visible[i]),
                        onDelete: () => _deleteHistory(controller, visible[i]),
                      ),
                    ],
                    if (remaining > 0)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() => _historyLimit += 25),
                          icon: const Icon(Icons.expand_more_rounded, size: 18),
                          label: Text('Tampilkan $remaining catatan lagi'),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _StockPill extends StatelessWidget {
  const _StockPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: text.bodySmall?.copyWith(
              fontSize: 11,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: text.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pratinjau ringkas di bawah form: stok setelah transaksi dan nilai penjualan.
class _FormFooter extends StatelessWidget {
  const _FormFooter({
    required this.wide,
    required this.projected,
    required this.unit,
    required this.saleTotal,
    required this.saving,
    required this.canRepeat,
    required this.onSave,
    required this.onRepeat,
  });

  final bool wide;
  final double? projected;
  final String? unit;
  final int? saleTotal;
  final bool saving;
  final bool canRepeat;
  final VoidCallback? onSave;
  final VoidCallback? onRepeat;

  static String _number(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Widget preview = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.compare_arrows_rounded,
          size: 17,
          color: AppColors.teal,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Stok setelah transaksi',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          projected == null || unit == null
              ? '—'
              : '${_number(projected!)} $unit',
          style: text.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (saleTotal != null) ...[
          const SizedBox(width: 10),
          Text(
            '·',
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(width: 10),
          Text(
            DashboardFormat.rupiah(saleTotal!),
            style: text.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );

    final Widget saveButton = FilledButton.icon(
      onPressed: onSave,
      icon: const Icon(Icons.save_outlined),
      label: const Text('Simpan Transaksi'),
    );

    final Widget repeatButton = TextButton.icon(
      onPressed: canRepeat ? onRepeat : null,
      icon: const Icon(Icons.replay_rounded, size: 17),
      label: const Text('Ulangi catatan terakhir'),
    );

    if (wide) {
      return Row(
        children: [
          Expanded(child: preview),
          const SizedBox(width: AppSpacing.md),
          repeatButton,
          const SizedBox(width: AppSpacing.xs),
          saveButton,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        preview,
        const SizedBox(height: AppSpacing.sm),
        saveButton,
        if (canRepeat)
          Align(alignment: Alignment.centerRight, child: repeatButton),
      ],
    );
  }
}

class _QuickQuantity extends StatelessWidget {
  const _QuickQuantity({
    required this.quantity,
    required this.unit,
    this.allowZero = false,
  });

  final TextEditingController quantity;
  final String unit;

  /// Stock opname boleh menghasilkan stok 0, transaksi lain minimal 1.
  final bool allowZero;

  double get _minimum => allowZero ? 0 : 1;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton.filledTonal(
        tooltip: 'Kurangi jumlah',
        onPressed: () {
          final double current = double.tryParse(quantity.text) ?? 1;
          quantity.text = (current - 1)
              .clamp(_minimum, double.infinity)
              .toString();
        },
        icon: const Icon(Icons.remove),
      ),
      Expanded(
        child: TextFormField(
          controller: quantity,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(labelText: 'Jumlah ($unit) *'),
          validator: (value) {
            final double? amount = double.tryParse(
              (value ?? '').replaceAll(',', '.'),
            );
            if (amount == null) return 'Masukkan jumlah berupa angka.';
            if (amount < _minimum) {
              return allowZero ? 'Tidak boleh negatif.' : 'Minimal 1.';
            }
            return null;
          },
        ),
      ),
      IconButton.filledTonal(
        tooltip: 'Tambah jumlah',
        onPressed: () {
          final double current = double.tryParse(quantity.text) ?? 0;
          quantity.text = (current + 1).toString();
        },
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

/// Label kecil di atas kolom riwayat.
class _ColumnLabel extends StatelessWidget {
  const _ColumnLabel(this.text, {this.alignment = TextAlign.left});

  final String text;
  final TextAlign alignment;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    textAlign: alignment,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      fontSize: 10,
      letterSpacing: 1.2,
      color: AppColors.textMuted,
    ),
  );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.record,
    required this.amountColumnWidth,
    required this.onEdit,
    required this.onDelete,
  });

  final StockEntryRecord record;
  final double amountColumnWidth;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// Angka tanpa desimal bila bulat, supaya kolom jumlah mudah dipindai.
  static String _quantity(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool positive =
        record.action == StockEntryAction.bahanMasuk ||
        (record.action == StockEntryAction.stockOpname &&
            record.stockAfter >= record.stockBefore);
    final Color color = positive ? AppColors.success : AppColors.forest;
    final double change = record.action == StockEntryAction.stockOpname
        ? (record.stockAfter - record.stockBefore).abs()
        : record.quantity;
    const List<FontFeature> tabular = <FontFeature>[
      FontFeature.tabularFigures(),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: positive
                  ? AppColors.lime.withValues(alpha: 0.32)
                  : AppColors.sage,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              positive ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 17,
              color: color,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  record.item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 1),
                if (record.reason.trim().isNotEmpty)
                  Text(
                    record.reason,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                  ),
                Text(
                  '${record.action.label} · ${record.date.day}/${record.date.month}/${record.date.year}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: amountColumnWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: positive
                        ? AppColors.lime.withValues(alpha: 0.32)
                        : null,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${positive ? '+' : '−'}${_quantity(change)} ${record.unit}',
                    maxLines: 1,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontFeatures: tabular,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Stok ${_quantity(record.stockAfter)} ${record.unit}',
                  maxLines: 1,
                  style: text.bodySmall?.copyWith(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 36,
            child: PopupMenuButton<String>(
              tooltip: 'Aksi catatan',
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.more_vert, size: 18),
              onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Hapus')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
