import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../application/production_orders_controller.dart';
import '../../../inventory/domain/inventory_stock.dart';

class ProductionOrdersPage extends StatefulWidget {
  const ProductionOrdersPage({
    super.key,
    this.refreshToken = 0,
    this.onDataChanged,
  });

  final int refreshToken;
  final Future<void> Function()? onDataChanged;

  @override
  State<ProductionOrdersPage> createState() => _ProductionOrdersPageState();
}

class _ProductionOrdersPageState extends State<ProductionOrdersPage> {
  late final ProductionOrdersController _controller =
      ProductionOrdersController();
  int _tab = 0;
  int _lastRefreshToken = 0;

  @override
  void didUpdateWidget(covariant ProductionOrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken &&
        widget.refreshToken != _lastRefreshToken) {
      _lastRefreshToken = widget.refreshToken;
      _controller.load();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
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
                  KkSectionHeader(
                    title: 'Produksi & Pesanan Custom',
                    subtitle:
                        'Kelola batch produksi dan tenggat pesanan pelanggan',
                    trailing: FilledButton.icon(
                      onPressed: _controller.loading || _controller.saving
                          ? null
                          : (_tab == 0 ? _createBatch : _createOrder),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(_tab == 0 ? 'Batch Baru' : 'Pesanan Baru'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Produksi'),
                        selected: _tab == 0,
                        selectedColor: AppColors.lime,
                        onSelected: (_) => setState(() => _tab = 0),
                      ),
                      ChoiceChip(
                        label: const Text('Pesanan Custom'),
                        selected: _tab == 1,
                        selectedColor: AppColors.lime,
                        onSelected: (_) => setState(() => _tab = 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_controller.loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_controller.error != null)
                    Column(
                      children: [
                        Text(_controller.error!),
                        TextButton(
                          onPressed: _controller.load,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    )
                  else if (_tab == 0)
                    _productionList()
                  else
                    _orderList(),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _productionList() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final ManagedBatch batch in _controller.batches)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: KkCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            batch.productName,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${batch.id} · Mulai ${_date(batch.startedAt)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    _StatusPill(label: batch.status.label),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  children: [
                    Text('Target ${batch.target} pcs'),
                    Text('Selesai ${batch.completed} pcs'),
                    Text(
                      'Stok tersedia ${_controller.productStock(batch.productName)} pcs',
                    ),
                  ],
                ),
                if (batch.orderId != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Pesanan terkait ${batch.orderId}',
                      style: const TextStyle(color: AppColors.tealText),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (batch.status == ProductionStatus.direncanakan)
                      OutlinedButton(
                        onPressed: () =>
                            _changeStatus(batch, ProductionStatus.dikerjakan),
                        child: const Text('Mulai dikerjakan'),
                      ),
                    if (batch.status == ProductionStatus.dikerjakan)
                      FilledButton(
                        onPressed: () => _completeBatch(batch),
                        child: const Text('Selesaikan'),
                      ),
                    if (batch.status == ProductionStatus.direncanakan ||
                        batch.status == ProductionStatus.dikerjakan)
                      TextButton(
                        onPressed: () =>
                            _changeStatus(batch, ProductionStatus.dibatalkan),
                        child: const Text('Batalkan'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      if (_controller.batches.isEmpty)
        const KkCard(
          child: EmptyState(
            icon: Icons.precision_manufacturing_outlined,
            title: 'Belum ada batch produksi',
          ),
        ),
    ],
  );

  Widget _orderList() => KkCard(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KkSectionHeader(
          title: 'Daftar Pesanan Custom',
          subtitle: '${_controller.orders.length} pesanan',
          dense: true,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_controller.orders.isEmpty)
          const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Belum ada pesanan custom',
            compact: true,
          )
        else
          for (final ManagedOrder order in _controller.orders)
            _OrderTile(
              order: order,
              onStatus: (status) async {
                final ok = await _controller.updateOrderStatus(
                  order.id,
                  status,
                );
                if (mounted && !ok) {
                  _message(_controller.error ?? 'Gagal mengubah status.');
                } else if (ok) {
                  await widget.onDataChanged?.call();
                }
              },
              onCreateBatch: order.batchId == null
                  ? () => _createBatch(forOrder: order)
                  : null,
              dateText: _date(order.deadline),
            ),
      ],
    ),
  );

  Future<void> _changeStatus(
    ManagedBatch batch,
    ProductionStatus status,
  ) async {
    final ok = await _controller.updateBatchStatus(batch.id, status);
    if (mounted && !ok) {
      _message(_controller.error ?? 'Gagal mengubah status.');
    } else if (ok) {
      await widget.onDataChanged?.call();
    }
  }

  Future<void> _completeBatch(ManagedBatch batch) async {
    final Map<String, double> usage = {};
    final Map<String, double> recipe = _controller.recipeFor(batch.productName);
    if (recipe.isNotEmpty) {
      final bool? accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Konfirmasi penggunaan bahan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kebutuhan resep untuk batch ini:'),
              const SizedBox(height: 8),
              for (final entry in recipe.entries)
                Text(
                  '${entry.key}: ${entry.value * batch.target} (stok ${_controller.materialStock(entry.key)})',
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Selesaikan'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      usage.addAll({
        for (final entry in recipe.entries)
          entry.key: entry.value * batch.target,
      });
    } else {
      final bool? accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Selesaikan produksi'),
          content: const Text(
            'Tidak ada resep untuk produk ini. Selesaikan batch tanpa pemakaian bahan tercatat?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Selesaikan'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    final bool success = await _controller.updateBatchStatus(
      batch.id,
      ProductionStatus.selesai,
      manualUsage: usage,
    );
    if (!mounted) return;
    if (!success) {
      _message(
        _controller.error ?? 'Stok bahan tidak mencukupi. Sesuaikan resep atau stok bahan terlebih dahulu.',
      );
    } else {
      _message(
        'Batch selesai. Stok produk ditambahkan dan bahan resep dikurangi.',
      );
    }
  }

  Future<void> _createBatch({ManagedOrder? forOrder}) async {
    if (_controller.products.isEmpty) {
      _message('Tambahkan produk di Data Master terlebih dahulu.');
      return;
    }
    String product = forOrder == null
        ? _controller.products.first.name
        : _productFromDescription(forOrder.description);
    final TextEditingController target = TextEditingController(
      text: (forOrder?.quantity ?? 10).toString(),
    );
    DateTime start = DateTime.now();
    String? orderId = forOrder?.id;
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Buat Batch Produksi'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: product,
                    decoration: const InputDecoration(labelText: 'Produk'),
                    items: _controller.products
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.name,
                            child: Text(
                              item.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => product = value ?? product),
                  ),
                  TextField(
                    controller: target,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Target jumlah (pcs)',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tanggal mulai'),
                    subtitle: Text(_date(start)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: start,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) setDialogState(() => start = picked);
                    },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: orderId,
                    decoration: const InputDecoration(
                      labelText: 'Hubungkan pesanan (opsional)',
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Tidak ada'),
                      ),
                      ..._controller.orders.map(
                        (order) => DropdownMenuItem(
                          value: order.id,
                          child: Text(
                            '${order.id} · ${order.customerName}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) => setDialogState(() => orderId = value),
                  ),
                  const SizedBox(height: 8),
                  if (!_controller.hasEnoughMaterials(
                    product,
                    int.tryParse(target.text) ?? 0,
                  ))
                    const Text(
                      'Peringatan: stok bahan berdasarkan resep tidak mencukupi.',
                      style: TextStyle(color: AppColors.danger),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final int? quantity = int.tryParse(target.text);
                if (quantity == null || quantity <= 0) return;
                final saved = await _controller.createBatch(
                  product: product,
                  target: quantity,
                  start: start,
                  orderId: orderId ?? '',
                );
                if (!context.mounted) return;
                if (saved) {
                  Navigator.pop(context, true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _controller.error ?? 'Gagal menyimpan batch.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Simpan Batch'),
            ),
          ],
        ),
      ),
    );
    target.dispose();
    if (saved == true && mounted) {
      _message('Batch produksi berhasil dibuat.');
      await widget.onDataChanged?.call();
    }
  }

  String _productFromDescription(String description) {
    return _controller.products
            .where(
              (product) => description.toLowerCase().contains(
                product.name.toLowerCase(),
              ),
            )
            .firstOrNull
            ?.name ??
        _controller.products.first.name;
  }

  Future<void> _createOrder() async {
    final TextEditingController customer = TextEditingController();
    final TextEditingController description = TextEditingController();
    final TextEditingController quantity = TextEditingController(text: '1');
    final TextEditingController price = TextEditingController(text: '0');
    DateTime deadline = DateTime.now().add(const Duration(days: 7));
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Pesanan Custom Baru'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: customer,
                    decoration: const InputDecoration(
                      labelText: 'Nama pemesan',
                    ),
                  ),
                  TextField(
                    controller: description,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi pesanan',
                    ),
                  ),
                  TextField(
                    controller: quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah pesanan',
                    ),
                  ),
                  TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Harga (Rp)'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tenggat'),
                    subtitle: Text(_date(deadline)),
                    trailing: const Icon(Icons.event_outlined),
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: deadline,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                      );
                      if (picked != null) {
                        setDialogState(() => deadline = picked);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final int? count = int.tryParse(quantity.text);
                final int? amount = int.tryParse(price.text);
                if (count == null || amount == null) return;
                final saved = await _controller.createOrder(
                  customer: customer.text,
                  description: description.text,
                  quantity: count,
                  price: amount,
                  deadline: deadline,
                );
                if (!context.mounted) return;
                if (saved) {
                  Navigator.pop(context, true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _controller.error ?? 'Gagal menyimpan pesanan.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Simpan Pesanan'),
            ),
          ],
        ),
      ),
    );
    customer.dispose();
    description.dispose();
    quantity.dispose();
    price.dispose();
    if (saved == true && mounted) {
      _message('Pesanan custom berhasil dicatat.');
      await widget.onDataChanged?.call();
    }
  }

  String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.sage,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: AppColors.forest,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.onStatus,
    required this.onCreateBatch,
    required this.dateText,
  });
  final ManagedOrder order;
  final ValueChanged<OrderStatus> onStatus;
  final VoidCallback? onCreateBatch;
  final String dateText;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.receipt_long_outlined, color: AppColors.teal),
    title: Text(
      order.customerName,
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: Text(
      '${order.description}\n${order.quantity} pcs · Rp ${order.price} · Tenggat $dateText${order.batchId == null ? '' : ' · ${order.batchId}'}',
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: PopupMenuButton<OrderStatus>(
      tooltip: 'Ubah status pesanan',
      onSelected: onStatus,
      itemBuilder: (context) => OrderStatus.values
          .map(
            (status) => PopupMenuItem(value: status, child: Text(status.label)),
          )
          .toList(),
      child: const Icon(Icons.more_vert),
    ),
    isThreeLine: true,
    onTap: onCreateBatch,
  );
}
