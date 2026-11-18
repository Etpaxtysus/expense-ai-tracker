import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../auth/data/auth_repository.dart';
import '../../receipt_scanner/data/scanned_receipt_model.dart';
import '../data/expense_repository.dart';

class ExpenseFormArgs {
  final ScannedReceipt? scannedReceipt;
  final File? receiptImage;
  final Expense? existingExpense;

  ExpenseFormArgs({
    this.scannedReceipt,
    this.receiptImage,
    this.existingExpense,
  });
}

class ExpenseFormScreen extends ConsumerStatefulWidget {
  final ExpenseFormArgs? args;
  const ExpenseFormScreen({super.key, this.args});

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _merchantController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  late DateTime _selectedDate;
  late String _selectedCategory;
  late List<ScannedReceiptItem> _items;
  String? _imagePath;
  bool _isSaving = false;

  final List<String> _categories = const [
    'Makanan & Minuman',
    'Belanja Harian',
    'Transportasi',
    'Tagihan & Utilitas',
    'Kesehatan',
    'Hiburan',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.args?.existingExpense;
    final scanned = widget.args?.scannedReceipt;

    if (existing != null) {
      _merchantController = TextEditingController(text: existing.merchantName);
      _amountController = TextEditingController(
        text: existing.amount.toString(),
      );
      _notesController = TextEditingController(text: existing.notes ?? '');
      _selectedDate = existing.transactionDate;
      _selectedCategory = _categories.contains(existing.category)
          ? existing.category
          : _categories.first;
      _items = ExpenseRepository.parseItemsJson(existing.itemsJson);
      _imagePath = widget.args?.receiptImage?.path ?? existing.imagePath;
    } else {
      _merchantController = TextEditingController(
        text: scanned?.merchantName ?? '',
      );
      _amountController = TextEditingController(
        text: scanned != null && scanned.totalAmount > 0
            ? scanned.totalAmount.toString()
            : '',
      );
      _notesController = TextEditingController(text: scanned?.notes ?? '');
      _selectedDate = scanned?.transactionDate ?? DateTime.now();
      _selectedCategory =
          (scanned != null && _categories.contains(scanned.category))
          ? scanned.category
          : _categories.first;
      _items = scanned?.items != null ? List.from(scanned!.items) : [];
      _imagePath = widget.args?.receiptImage?.path;
    }
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _recalculateTotalFromItems() {
    if (_items.isEmpty) return;
    final sum = _items.fold<int>(
      0,
      (total, item) => total + (item.price * item.quantity),
    );
    setState(() {
      _amountController.text = sum.toString();
    });
  }

  Future<void> _showItemDialog({
    ScannedReceiptItem? existingItem,
    int? index,
  }) async {
    final nameCtrl = TextEditingController(text: existingItem?.name ?? '');
    final qtyCtrl = TextEditingController(
      text: (existingItem?.quantity ?? 1).toString(),
    );
    final priceCtrl = TextEditingController(
      text: existingItem != null ? existingItem.price.toString() : '',
    );

    final result = await showDialog<ScannedReceiptItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existingItem == null ? 'Tambah Item' : 'Edit Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Barang'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 1,
                  child: TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Jumlah'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga Satuan (Rp)',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final qty =
                  int.tryParse(qtyCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
                  1;
              final price =
                  int.tryParse(
                    priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                  ) ??
                  0;
              if (name.isEmpty || price <= 0) return;
              Navigator.pop(
                ctx,
                ScannedReceiptItem(
                  name: name,
                  quantity: qty > 0 ? qty : 1,
                  price: price,
                ),
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() {
        if (index != null) {
          _items[index] = result;
        } else {
          _items.add(result);
        }
      });
    }
  }

  void _showFullImageDialog(File imageFile) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Image.file(imageFile, fit: BoxFit.contain),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      final cleanAmount = int.parse(
        _amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      );
      final existing = widget.args?.existingExpense;

      await ref
          .read(expenseRepositoryProvider)
          .addExpense(
            existingId: existing?.id,
            userId: user.uid,
            merchantName: _merchantController.text.trim(),
            amount: cleanAmount,
            category: _selectedCategory,
            transactionDate: _selectedDate,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            imagePath: _imagePath,
            items: _items,
            isFromAi:
                existing?.isFromAi ?? (widget.args?.scannedReceipt != null),
          );

      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.args?.existingExpense != null;
    final isFromAi =
        widget.args?.scannedReceipt != null ||
        (widget.args?.existingExpense?.isFromAi ?? false);
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final localImageFile =
        _imagePath != null && File(_imagePath!).existsSync()
        ? File(_imagePath!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing
              ? 'Edit Pengeluaran'
              : (widget.args?.scannedReceipt != null
                    ? 'Review Hasil Scan AI'
                    : 'Catat Pengeluaran'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (isFromAi)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.auto_awesome, color: Colors.teal),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Diekstrak oleh Gemini AI. Anda dapat mengedit detail atau rincian item di bawah.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            if (localImageFile != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: GestureDetector(
                  onTap: () => _showFullImageDialog(localImageFile),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          localImageFile,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.zoom_in, color: Colors.white, size: 16),
                            SizedBox(width: 4),
                            Text(
                              'Perbesar Struk',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            TextFormField(
              controller: _merchantController,
              decoration: const InputDecoration(
                labelText: 'Nama Toko / Warung / Keperluan',
                prefixIcon: Icon(Icons.storefront),
                border: OutlineInputBorder(),
              ),
              validator: (val) =>
                  val == null || val.trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total Pengeluaran (Rp)',
                prefixIcon: Icon(Icons.payments_outlined),
                border: OutlineInputBorder(),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Nominal wajib diisi';
                }
                final numVal = int.tryParse(
                  val.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                if (numVal == null || numVal <= 0) {
                  return 'Masukkan nominal yang valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
                border: OutlineInputBorder(),
              ),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal Transaksi',
                  prefixIcon: Icon(Icons.calendar_today),
                  border: OutlineInputBorder(),
                ),
                child: Text(DateFormat('dd MMMM yyyy').format(_selectedDate)),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan Tambahan (Opsional)',
                prefixIcon: Icon(Icons.notes),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Rincian Item Barang:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Row(
                  children: [
                    if (_items.isNotEmpty)
                      TextButton.icon(
                        onPressed: _recalculateTotalFromItems,
                        icon: const Icon(Icons.calculate_outlined, size: 18),
                        label: const Text('Hitung Total'),
                      ),
                    TextButton.icon(
                      onPressed: () => _showItemDialog(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (_items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada rincian item. Tekan "+ Tambah" jika ingin mencatat rincian barang.',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              )
            else
              ...List.generate(_items.length, (index) {
                final item = _items[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    onTap: () =>
                        _showItemDialog(existingItem: item, index: index),
                    title: Text(item.name),
                    subtitle: Text(
                      '${item.quantity}x @ ${currencyFormat.format(item.price)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currencyFormat.format(item.price * item.quantity),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.redAccent,
                          ),
                          tooltip: 'Hapus item',
                          onPressed: () {
                            setState(() => _items.removeAt(index));
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveExpense,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save),
              label: Text(
                _isSaving
                    ? 'Menyimpan...'
                    : (isEditing ? 'Simpan Perubahan' : 'Simpan Pengeluaran'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
