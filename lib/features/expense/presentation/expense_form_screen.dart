import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/category_helper.dart';
import '../../../l10n/app_localizations.dart';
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
      _selectedCategory = CategoryHelper.all.contains(existing.category)
          ? existing.category
          : CategoryHelper.all.first;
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
          (scanned != null && CategoryHelper.all.contains(scanned.category))
          ? scanned.category
          : CategoryHelper.all.first;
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
    final l10n = AppLocalizations.of(context)!;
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
        title: Text(
          existingItem == null
              ? l10n.addItemDialogTitle
              : l10n.editItemDialogTitle,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: l10n.itemNameLabel),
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
                    decoration: InputDecoration(labelText: l10n.itemQtyLabel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.itemPriceLabel,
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
            child: Text(l10n.cancel),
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
            child: Text(l10n.save),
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
      _recalculateTotalFromItems();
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
        final l10n = AppLocalizations.of(context)!;
        final colorScheme = Theme.of(context).colorScheme;
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor: colorScheme.errorContainer,
            content: Text(
              l10n.saveFailed(
                Localizations.localeOf(context).languageCode == 'en'
                    ? 'Please try again.'
                    : 'Silakan coba lagi.',
              ),
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeCode = Localizations.localeOf(context).languageCode;
    final colorScheme = Theme.of(context).colorScheme;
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
              ? l10n.formTitleEdit
              : (widget.args?.scannedReceipt != null
                    ? l10n.formTitleReviewAi
                    : l10n.formTitleNew),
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
                  color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, color: colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.aiExtractedBanner,
                        style: const TextStyle(fontSize: 13),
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.zoom_in,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.zoomReceipt,
                              style: const TextStyle(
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
              decoration: InputDecoration(
                labelText: l10n.merchantFieldLabel,
                prefixIcon: const Icon(Icons.storefront),
                border: const OutlineInputBorder(),
              ),
              validator: (val) =>
                  val == null || val.trim().isEmpty ? l10n.fieldRequired : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.amountFieldLabel,
                prefixIcon: const Icon(Icons.payments_outlined),
                border: const OutlineInputBorder(),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return l10n.amountRequired;
                }
                final numVal = int.tryParse(
                  val.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                if (numVal == null || numVal <= 0) {
                  return l10n.amountInvalid;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: InputDecoration(
                labelText: l10n.categoryFieldLabel,
                prefixIcon: const Icon(Icons.category_outlined),
                border: const OutlineInputBorder(),
              ),
              items: CategoryHelper.all
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(CategoryHelper.localizedName(l10n, c)),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.dateFieldLabel,
                  prefixIcon: const Icon(Icons.calendar_today),
                  border: const OutlineInputBorder(),
                ),
                child: Text(
                  DateFormat('dd MMMM yyyy', localeCode).format(_selectedDate),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: l10n.notesFieldLabel,
                prefixIcon: const Icon(Icons.notes),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.itemsSectionTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showItemDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.addItem),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  l10n.emptyItemsHint,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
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
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: colorScheme.error,
                          ),
                          tooltip: l10n.deleteItemTooltip,
                          onPressed: () {
                            setState(() => _items.removeAt(index));
                            _recalculateTotalFromItems();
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
                    ? l10n.saving
                    : (isEditing ? l10n.saveChanges : l10n.saveExpense),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
