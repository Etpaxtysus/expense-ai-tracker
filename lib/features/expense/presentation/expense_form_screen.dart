import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../auth/data/auth_repository.dart';
import '../../receipt_scanner/data/scanned_receipt_model.dart';
import '../data/expense_repository.dart';

class ExpenseFormArgs {
  final ScannedReceipt? scannedReceipt;
  final File? receiptImage;

  ExpenseFormArgs({this.scannedReceipt, this.receiptImage});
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
    final scanned = widget.args?.scannedReceipt;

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

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);
    try {
      final cleanAmount = int.parse(
        _amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      );

      await ref
          .read(expenseRepositoryProvider)
          .addExpense(
            userId: user.uid,
            merchantName: _merchantController.text.trim(),
            amount: cleanAmount,
            category: _selectedCategory,
            transactionDate: _selectedDate,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            imagePath: widget.args?.receiptImage?.path,
            items: _items,
            isFromAi: widget.args?.scannedReceipt != null,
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
    final isFromAi = widget.args?.scannedReceipt != null;
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(isFromAi ? 'Review Hasil Scan AI' : 'Catat Pengeluaran'),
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
                        'Diekstrak otomatis oleh Gemini AI. Silakan periksa kembali sebelum disimpan.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.args?.receiptImage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    widget.args!.receiptImage!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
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
                if (val == null || val.trim().isEmpty)
                  return 'Nominal wajib diisi';
                final numVal = int.tryParse(
                  val.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                if (numVal == null || numVal <= 0)
                  return 'Masukkan nominal yang valid';
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedCategory,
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
            if (_items.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'Rincian Item Terbaca AI:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              ..._items.map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    dense: true,
                    title: Text(item.name),
                    subtitle: Text('${item.quantity}x'),
                    trailing: Text(
                      currencyFormat.format(item.price),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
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
              label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Pengeluaran'),
            ),
          ],
        ),
      ),
    );
  }
}
