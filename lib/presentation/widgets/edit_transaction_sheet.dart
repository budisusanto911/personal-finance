import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/finance_models.dart';
import '../providers/app_providers.dart';

class EditTransactionSheet extends ConsumerStatefulWidget {
  const EditTransactionSheet({super.key, required this.transaction});

  final TransactionModel transaction;

  static Future<void> show(BuildContext context, TransactionModel tx) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => EditTransactionSheet(transaction: tx),
    );
  }

  @override
  ConsumerState<EditTransactionSheet> createState() =>
      _EditTransactionSheetState();
}

class _EditTransactionSheetState extends ConsumerState<EditTransactionSheet> {
  late TextEditingController _amountCtrl;
  late TextEditingController _merchantCtrl;
  late TextEditingController _noteCtrl;
  late TransactionType _type;
  late String _categoryId;
  late String _walletId;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.transaction.amount.round().toString(),
    );
    _merchantCtrl = TextEditingController(text: widget.transaction.merchant);
    _noteCtrl = TextEditingController(text: widget.transaction.note);
    _type = widget.transaction.type;
    _categoryId = widget.transaction.categoryId;
    _walletId = widget.transaction.walletId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final filteredCategories =
        appState.categories.where((c) => c.type == _type).toList();
    final wallets = appState.wallets;

    if (filteredCategories.isNotEmpty &&
        !filteredCategories.any((c) => c.id == _categoryId)) {
      _categoryId = filteredCategories.first.id;
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Edit Transaksi',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                IconButton(
                  tooltip: 'Hapus transaksi',
                  onPressed: () async {
                    await ref
                        .read(appStateProvider.notifier)
                        .deleteTransaction(widget.transaction.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                  icon: Icon(Icons.arrow_upward_rounded, size: 18),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Pemasukan'),
                  icon: Icon(Icons.arrow_downward_rounded, size: 18),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (val) => setState(() => _type = val.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal (Rp)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _merchantCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama / Merchant',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Kategori',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: filteredCategories.map((cat) {
                final selected = cat.id == _categoryId;
                return ChoiceChip(
                  label: Text('${cat.icon} ${cat.name}'),
                  selected: selected,
                  onSelected: (_) => setState(() => _categoryId = cat.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              'Dompet',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: wallets.map((w) {
                return ChoiceChip(
                  label: Text(w.name),
                  selected: w.id == _walletId,
                  onSelected: (_) => setState(() => _walletId = w.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  final parsed = double.tryParse(
                    _amountCtrl.text.replaceAll('.', '').replaceAll(',', ''),
                  );
                  if (parsed == null || parsed <= 0) return;

                  final chosenCat = filteredCategories.firstWhere(
                    (c) => c.id == _categoryId,
                    orElse: () => filteredCategories.first,
                  );
                  final chosenWallet = wallets.firstWhere(
                    (w) => w.id == _walletId,
                    orElse: () => wallets.first,
                  );

                  final updated = widget.transaction.copyWith(
                    type: _type,
                    amount: parsed,
                    merchant: _merchantCtrl.text.trim().isEmpty
                        ? chosenCat.name
                        : _merchantCtrl.text.trim(),
                    note: _noteCtrl.text.trim(),
                    categoryId: chosenCat.id,
                    categoryName: chosenCat.name,
                    categoryIcon: chosenCat.icon,
                    categoryColorHex: chosenCat.colorHex,
                    walletId: chosenWallet.id,
                    walletName: chosenWallet.name,
                  );

                  await ref
                      .read(appStateProvider.notifier)
                      .updateTransaction(updated);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Simpan Perubahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
