import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/receipt_ai_service.dart';
import '../../../core/settings/app_settings_provider.dart';
import '../../../core/utils/category_helper.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/auth_repository.dart';
import '../../expense/data/expense_repository.dart';
import '../../expense/presentation/expense_form_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../receipt_scanner/data/document_scanner_service.dart';

enum ExpensePeriodFilter {
  thisMonth,
  lastMonth,
  last7Days,
  today,
  all,
  custom,
}

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _isScanning = false;
  bool _isSyncing = false;
  bool _showChart = false;
  bool _isSearchOpen = false;
  String _searchQuery = '';
  String? _selectedCategoryFilter;
  final TextEditingController _searchController = TextEditingController();
  ExpensePeriodFilter _selectedPeriod = ExpensePeriodFilter.thisMonth;
  DateTimeRange? _customDateRange;

  @override
  void initState() {
    super.initState();
    // Jalankan sinkronisasi 2 arah otomatis saat Dashboard dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncCloudData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _syncCloudData({bool showFeedback = false}) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || _isSyncing) return;

    setState(() => _isSyncing = true);
    try {
      await ref.read(expenseRepositoryProvider).syncWithCloud(user.uid);
      await ref.read(monthlyBudgetProvider.notifier).refresh();
      if (showFeedback && mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.syncCompleted),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  bool _isCancellationError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('cancel') || text.contains('abort');
  }

  String _friendlyErrorDetail(Object error, String localeCode) {
    final text = error.toString().toLowerCase();
    final isEn = localeCode == 'en';
    if (text.contains('socketexception') ||
        text.contains('network') ||
        text.contains('failed host lookup') ||
        text.contains('connection')) {
      return isEn
          ? 'Please check your internet connection.'
          : 'Periksa koneksi internet kamu.';
    }
    if (text.contains('503') || text.contains('deadline')) {
      return isEn
          ? 'AI server is busy. Please try again shortly.'
          : 'Server AI sedang sibuk. Coba lagi sebentar lagi.';
    }
    if (text.contains('formatexception') || text.contains('json')) {
      return isEn
          ? 'Could not read the receipt clearly. Try a clearer photo.'
          : 'Struk kurang terbaca. Coba foto ulang yang lebih jelas.';
    }
    return isEn ? 'Please try again.' : 'Silakan coba lagi.';
  }

  void _showFriendlyErrorSnackBar(String message) {
    if (!mounted) return;
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: colorScheme.errorContainer,
        content: Row(
          children: [
            Icon(
              Icons.error_outline,
              color: colorScheme.onErrorContainer,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: colorScheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startAiReceiptScan() async {
    try {
      // 1. Buka Document Scanner ML Kit (Kamera / Galeri)
      final imageFile = await ref
          .read(documentScannerServiceProvider)
          .scanReceipt();
      if (imageFile == null) return; // User batal memotret

      setState(() => _isScanning = true);

      // 2. Kirim gambar ke layanan AI
      final scannedData = await ref
          .read(receiptAiServiceProvider)
          .analyzeReceiptImage(imageFile);

      if (!mounted) return;

      // 3. Buka halaman Form dengan data yang sudah terisi otomatis
      context.push(
        '/expense-form',
        extra: ExpenseFormArgs(
          scannedReceipt: scannedData,
          receiptImage: imageFile,
        ),
      );
    } catch (e) {
      if (_isCancellationError(e)) return;
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        final localeCode = Localizations.localeOf(context).languageCode;
        _showFriendlyErrorSnackBar(
          l10n.scanFailed(_friendlyErrorDetail(e, localeCode)),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _showQuickTextAiDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final textCtrl = TextEditingController();
    final input = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.auto_awesome,
              color: Theme.of(ctx).colorScheme.primary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.quickTextDialogTitle,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.quickTextDialogDesc,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              autofocus: true,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: l10n.quickTextDialogHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton.icon(
            onPressed: () {
              final val = textCtrl.text.trim();
              if (val.isEmpty) return;
              Navigator.pop(ctx, val);
            },
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: Text(l10n.processWithAi),
          ),
        ],
      ),
    );

    if (input == null || input.isEmpty) return;

    setState(() => _isScanning = true);
    try {
      final parsed = await ref
          .read(receiptAiServiceProvider)
          .parseNaturalLanguageExpense(input);
      if (!mounted) return;
      context.push(
        '/expense-form',
        extra: ExpenseFormArgs(scannedReceipt: parsed),
      );
    } catch (e) {
      if (_isCancellationError(e)) return;
      if (mounted) {
        final l10nNow = AppLocalizations.of(context)!;
        final localeCode = Localizations.localeOf(context).languageCode;
        _showFriendlyErrorSnackBar(
          l10nNow.quickTextFailed(_friendlyErrorDetail(e, localeCode)),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _showExpenseDetailSheet(Expense item, NumberFormat currencyFormat) {
    final l10n = AppLocalizations.of(context)!;
    final localeCode = Localizations.localeOf(context).languageCode;
    final items = ExpenseRepository.parseItemsJson(item.itemsJson);
    final localImage =
        item.imagePath != null && File(item.imagePath!).existsSync()
        ? File(item.imagePath!)
        : null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (_, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: item.isFromAi
                          ? colorScheme.primaryContainer
                          : colorScheme.surfaceContainerHighest,
                      child: Icon(
                        item.isFromAi ? Icons.auto_awesome : Icons.receipt_long,
                        color: item.isFromAi
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.merchantName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${CategoryHelper.localizedName(l10n, item.category)} • ${DateFormat('dd MMMM yyyy', localeCode).format(item.transactionDate)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          currencyFormat.format(item.amount),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              item.isSynced
                                  ? Icons.cloud_done_outlined
                                  : Icons.cloud_upload_outlined,
                              size: 14,
                              color: item.isSynced
                                  ? Colors.teal
                                  : Colors.orange,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item.isSynced
                                  ? l10n.syncedLabel
                                  : l10n.offlineLabel,
                              style: TextStyle(
                                fontSize: 11,
                                color: item.isSynced
                                    ? Colors.teal
                                    : Colors.orange,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 28),
                if (localImage != null) ...[
                  Text(
                    l10n.receiptPhotoLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (dCtx) => Dialog(
                          backgroundColor: Colors.black,
                          insetPadding: const EdgeInsets.all(12),
                          child: Stack(
                            alignment: Alignment.topRight,
                            children: [
                              InteractiveViewer(
                                minScale: 0.8,
                                maxScale: 4.0,
                                child: Image.file(
                                  localImage,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(dCtx),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        localImage,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (item.notes != null && item.notes!.isNotEmpty) ...[
                  Text(
                    l10n.notesLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(item.notes!),
                  ),
                  const SizedBox(height: 16),
                ],
                if (items.isNotEmpty) ...[
                  Text(
                    l10n.itemsDetailLabel(items.length),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...items.map(
                    (sub) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text('${sub.quantity}x ${sub.name}'),
                          ),
                          Text(
                            currencyFormat.format(sub.price * sub.quantity),
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.error,
                          side: BorderSide(color: colorScheme.error),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () async {
                          final confirmed = await _confirmDeleteDialog(
                            item,
                            currencyFormat,
                          );
                          if (confirmed && ctx.mounted) {
                            Navigator.pop(ctx);
                            await _deleteExpenseWithUndo(item);
                          }
                        },
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: Text(
                          l10n.delete,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          context.push(
                            '/expense-form',
                            extra: ExpenseFormArgs(existingExpense: item),
                          );
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: Text(
                          l10n.editExpense,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool> _confirmDeleteDialog(
    Expense item,
    NumberFormat currencyFormat,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteConfirmTitle),
        content: Text(
          l10n.deleteConfirmBody(
            item.merchantName,
            currencyFormat.format(item.amount),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteExpenseWithUndo(Expense item) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    final repo = ref.read(expenseRepositoryProvider);
    await repo.deleteExpense(user.uid, item.id);

    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.expenseDeleted(item.merchantName)),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: l10n.undoDelete,
          onPressed: () {
            repo.restoreExpense(item);
          },
        ),
      ),
    );
  }

  List<Expense> _filterExpensesByPeriod(
    List<Expense> allExpenses,
    AppLocalizations l10n,
  ) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final query = _searchQuery.trim().toLowerCase();

    return allExpenses.where((item) {
      // 1. Filter Kategori
      if (_selectedCategoryFilter != null &&
          item.category != _selectedCategoryFilter) {
        return false;
      }

      // 2. Filter Pencarian (Nama Toko, Kategori, Kategori Terjemahan, Catatan, atau Item Struk)
      if (query.isNotEmpty) {
        final matchMerchant = item.merchantName.toLowerCase().contains(query);
        final matchCategory = item.category.toLowerCase().contains(query);
        final matchLocalizedCategory = CategoryHelper.localizedName(
          l10n,
          item.category,
        ).toLowerCase().contains(query);
        final matchNotes = (item.notes ?? '').toLowerCase().contains(query);
        final matchItems = (item.itemsJson ?? '').toLowerCase().contains(query);
        if (!matchMerchant &&
            !matchCategory &&
            !matchLocalizedCategory &&
            !matchNotes &&
            !matchItems) {
          return false;
        }
      }

      // 3. Filter Periode Tanggal
      final d = item.transactionDate;
      final txDay = DateTime(d.year, d.month, d.day);

      switch (_selectedPeriod) {
        case ExpensePeriodFilter.all:
          return true;
        case ExpensePeriodFilter.today:
          return txDay.isAtSameMomentAs(todayStart);
        case ExpensePeriodFilter.last7Days:
          final sevenDaysAgo = todayStart.subtract(const Duration(days: 6));
          return !txDay.isBefore(sevenDaysAgo) && !txDay.isAfter(todayStart);
        case ExpensePeriodFilter.thisMonth:
          return d.year == now.year && d.month == now.month;
        case ExpensePeriodFilter.lastMonth:
          final lastMonthDate = DateTime(now.year, now.month - 1, 1);
          return d.year == lastMonthDate.year && d.month == lastMonthDate.month;
        case ExpensePeriodFilter.custom:
          if (_customDateRange == null) return true;
          final start = DateTime(
            _customDateRange!.start.year,
            _customDateRange!.start.month,
            _customDateRange!.start.day,
          );
          final end = DateTime(
            _customDateRange!.end.year,
            _customDateRange!.end.month,
            _customDateRange!.end.day,
          );
          return !txDay.isBefore(start) && !txDay.isAfter(end);
      }
    }).toList();
  }

  Widget _buildSearchAndCategoryBar(AppLocalizations l10n) {
    if (!_isSearchOpen &&
        _searchQuery.isEmpty &&
        _selectedCategoryFilter == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isSearchOpen || _searchQuery.isNotEmpty)
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: l10n.searchHint,
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(
                      l10n.allCategories,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _selectedCategoryFilter == null,
                    onSelected: (_) {
                      setState(() => _selectedCategoryFilter = null);
                    },
                  ),
                ),
                ...CategoryHelper.all.map((cat) {
                  final isSelected = _selectedCategoryFilter == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(
                        CategoryHelper.localizedName(l10n, cat),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(
                          () => _selectedCategoryFilter = selected ? cat : null,
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getPeriodTitle(AppLocalizations l10n, String localeCode) {
    switch (_selectedPeriod) {
      case ExpensePeriodFilter.thisMonth:
        return l10n.periodTitleThisMonth(
          DateFormat('MMM yyyy', localeCode).format(DateTime.now()),
        );
      case ExpensePeriodFilter.lastMonth:
        final now = DateTime.now();
        final lastMonth = DateTime(now.year, now.month - 1, 1);
        return l10n.periodTitleLastMonth(
          DateFormat('MMM yyyy', localeCode).format(lastMonth),
        );
      case ExpensePeriodFilter.last7Days:
        return l10n.periodTitleLast7Days;
      case ExpensePeriodFilter.today:
        return l10n.periodTitleToday;
      case ExpensePeriodFilter.all:
        return l10n.periodTitleAll;
      case ExpensePeriodFilter.custom:
        if (_customDateRange == null) return l10n.periodTitleAll;
        final fmt = DateFormat('dd MMM', localeCode);
        return l10n.periodTitleCustom(
          fmt.format(_customDateRange!.start),
          fmt.format(_customDateRange!.end),
        );
    }
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange:
          _customDateRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() {
        _customDateRange = picked;
        _selectedPeriod = ExpensePeriodFilter.custom;
      });
    }
  }

  Widget _buildPeriodDropdownPill(AppLocalizations l10n, String localeCode) {
    return PopupMenuButton<ExpensePeriodFilter>(
      tooltip: l10n.periodSelectTooltip,
      onSelected: (period) {
        if (period == ExpensePeriodFilter.custom) {
          _pickCustomDateRange();
        } else {
          setState(() => _selectedPeriod = period);
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem(
          value: ExpensePeriodFilter.thisMonth,
          child: Text(l10n.periodThisMonth),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.lastMonth,
          child: Text(l10n.periodLastMonth),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.last7Days,
          child: Text(l10n.periodLast7Days),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.today,
          child: Text(l10n.periodToday),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.all,
          child: Text(l10n.periodAll),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: ExpensePeriodFilter.custom,
          child: Row(
            children: [
              Icon(
                Icons.date_range,
                size: 18,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(l10n.periodPickRange),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white12,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 13,
              color: Colors.white,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _getPeriodTitle(l10n, localeCode),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 16,
              color: Colors.white70,
            ),
          ],
        ),
      ),
    );
  }

  void _showAddExpenseOptionsSheet() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    l10n.addExpenseSheetTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(
                      Icons.document_scanner,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    l10n.scanReceiptTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l10n.scanReceiptSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _startAiReceiptScan();
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.secondaryContainer,
                    child: Icon(
                      Icons.auto_fix_high_outlined,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                  title: Text(
                    l10n.quickTextAiTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l10n.quickTextAiSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showQuickTextAiDialog();
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.edit_note,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  title: Text(
                    l10n.manualFormTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l10n.manualFormSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/expense-form');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCategoryChartCard(
    List<Expense> expenses,
    int totalSpent,
    NumberFormat currencyFormat,
    AppLocalizations l10n,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final Map<String, int> categoryTotals = {};
    for (final item in expenses) {
      categoryTotals[item.category] =
          (categoryTotals[item.category] ?? 0) + item.amount;
    }

    final sortedEntries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.chartTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                SizedBox(
                  height: 130,
                  width: 130,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 30,
                      sections: sortedEntries.map((entry) {
                        final pct = totalSpent > 0
                            ? (entry.value / totalSpent) * 100
                            : 0.0;
                        final color = CategoryHelper.colorFor(entry.key);
                        return PieChartSectionData(
                          color: color,
                          value: entry.value.toDouble(),
                          title: pct >= 8 ? '${pct.toStringAsFixed(0)}%' : '',
                          radius: 34,
                          titleStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sortedEntries.map((entry) {
                      final pct = totalSpent > 0
                          ? (entry.value / totalSpent) * 100
                          : 0.0;
                      final color = CategoryHelper.colorFor(entry.key);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    CategoryHelper.localizedName(
                                      l10n,
                                      entry.key,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    currencyFormat.format(entry.value),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getUserInitials(String? name, String? email) {
    final source = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (email ?? 'U');
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return source[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeCode = Localizations.localeOf(context).languageCode;
    final user = ref.watch(authRepositoryProvider).currentUser;
    final expensesAsync = ref.watch(userExpensesStreamProvider);
    final monthlyBudget = ref.watch(monthlyBudgetProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.appTitle, style: const TextStyle(fontSize: 18)),
            if (user?.displayName != null)
              Text(
                l10n.greetingUser(user!.displayName!),
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.searchTooltip,
            icon: Icon(
              _isSearchOpen ||
                      _searchQuery.isNotEmpty ||
                      _selectedCategoryFilter != null
                  ? Icons.manage_search
                  : Icons.search,
              color:
                  _searchQuery.isNotEmpty || _selectedCategoryFilter != null
                  ? colorScheme.primary
                  : null,
            ),
            onPressed: () {
              setState(() {
                _isSearchOpen = !_isSearchOpen;
                if (!_isSearchOpen) {
                  _searchController.clear();
                  _searchQuery = '';
                  _selectedCategoryFilter = null;
                }
              });
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: Tooltip(
              message: l10n.profileTooltip,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.push('/profile'),
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundImage:
                      user?.photoURL != null && user!.photoURL!.isNotEmpty
                      ? NetworkImage(user.photoURL!)
                      : null,
                  child: Text(
                    _getUserInitials(user?.displayName, user?.email),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          expensesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (allExpenses) {
              final expenses = _filterExpensesByPeriod(allExpenses, l10n);
              final totalSpent = expenses.fold<int>(
                0,
                (sum, item) => sum + item.amount,
              );
              final now = DateTime.now();
              final thisMonthSpent = allExpenses
                  .where(
                    (item) =>
                        item.transactionDate.year == now.year &&
                        item.transactionDate.month == now.month,
                  )
                  .fold<int>(0, (sum, item) => sum + item.amount);
              final budgetRatio = monthlyBudget > 0
                  ? (thisMonthSpent / monthlyBudget)
                  : 0.0;
              final unsyncedCount = allExpenses
                  .where((item) => !item.isSynced)
                  .length;

              return Column(
                children: [
                  _buildSearchAndCategoryBar(l10n),
                  // Kartu Ringkasan Total Pengeluaran
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.teal.shade700, Colors.teal.shade500],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: _buildPeriodDropdownPill(l10n, localeCode),
                            ),
                            if (expenses.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Tooltip(
                                message: _showChart
                                    ? l10n.chartToggleClose
                                    : l10n.chartToggleOpen,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () =>
                                      setState(() => _showChart = !_showChart),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: _showChart
                                          ? Colors.white
                                          : Colors.white24,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      _showChart
                                          ? Icons.pie_chart
                                          : Icons.pie_chart_outline,
                                      size: 16,
                                      color: _showChart
                                          ? Colors.teal.shade700
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          currencyFormat.format(totalSpent),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.transactionCount(expenses.length),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            Row(
                              children: [
                                Icon(
                                  unsyncedCount == 0
                                      ? Icons.cloud_done_outlined
                                      : Icons.cloud_upload_outlined,
                                  size: 14,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  unsyncedCount == 0
                                      ? l10n.allSynced
                                      : l10n.pendingSyncCount(unsyncedCount),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (monthlyBudget > 0) ...[
                          const SizedBox(height: 14),
                          InkWell(
                            onTap: () => showMonthlyBudgetDialog(context, ref),
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: budgetRatio.clamp(0.0, 1.0),
                                    minHeight: 7,
                                    backgroundColor: Colors.black26,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      budgetRatio >= 1.0
                                          ? Colors.redAccent.shade100
                                          : (budgetRatio >= 0.75
                                                ? Colors.amberAccent
                                                : Colors.greenAccent),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      l10n.budgetThisMonth(
                                        (budgetRatio * 100).toStringAsFixed(0),
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      thisMonthSpent <= monthlyBudget
                                          ? l10n.budgetRemaining(
                                              currencyFormat.format(
                                                monthlyBudget - thisMonthSpent,
                                              ),
                                            )
                                          : l10n.budgetOver(
                                              currencyFormat.format(
                                                thisMonthSpent - monthlyBudget,
                                              ),
                                            ),
                                      style: TextStyle(
                                        color: budgetRatio >= 1.0
                                            ? Colors.red.shade100
                                            : Colors.white70,
                                        fontSize: 11,
                                        fontWeight: budgetRatio >= 1.0
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_showChart && expenses.isNotEmpty)
                    _buildCategoryChartCard(
                      expenses,
                      totalSpent,
                      currencyFormat,
                      l10n,
                    ),
                  // Daftar Transaksi (dengan Pull-to-Refresh untuk sync)
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _syncCloudData(showFeedback: true),
                      child: expenses.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 100),
                                Center(
                                  child: Text(
                                    allExpenses.isEmpty
                                        ? l10n.emptyTransactions
                                        : l10n.emptyPeriodTransactions,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 140),
                              itemCount: expenses.length,
                              itemBuilder: (context, index) {
                                final item = expenses[index];
                                return Dismissible(
                                  key: ValueKey(item.id),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    color: Colors.redAccent,
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                    ),
                                    child: const Icon(
                                      Icons.delete,
                                      color: Colors.white,
                                    ),
                                  ),
                                  confirmDismiss: (_) => _confirmDeleteDialog(
                                    item,
                                    currencyFormat,
                                  ),
                                  onDismissed: (_) {
                                    _deleteExpenseWithUndo(item);
                                  },
                                  child: ListTile(
                                    onTap: () => _showExpenseDetailSheet(
                                      item,
                                      currencyFormat,
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor: item.isFromAi
                                          ? colorScheme.primaryContainer
                                          : colorScheme.surfaceContainerHighest,
                                      child: Icon(
                                        item.isFromAi
                                            ? Icons.auto_awesome
                                            : Icons.receipt_long,
                                        color: item.isFromAi
                                            ? colorScheme.onPrimaryContainer
                                            : colorScheme.onSurfaceVariant,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      item.merchantName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${CategoryHelper.localizedName(l10n, item.category)} • ${DateFormat('dd MMM yyyy', localeCode).format(item.transactionDate)}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Tooltip(
                                          message: item.isSynced
                                              ? l10n.syncedTooltip
                                              : l10n.offlineTooltip,
                                          child: Icon(
                                            item.isSynced
                                                ? Icons.cloud_done_outlined
                                                : Icons.cloud_upload_outlined,
                                            size: 14,
                                            color: item.isSynced
                                                ? Colors.teal
                                                : Colors.orange,
                                          ),
                                        ),
                                      ],
                                    ),
                                    trailing: Text(
                                      currencyFormat.format(item.amount),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
          // Overlay Loading saat AI sedang memproses
          if (_isScanning)
            Container(
              color: Colors.black54,
              child: Center(
                child: Card(
                  margin: const EdgeInsets.all(32),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          l10n.aiProcessingTitle,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.aiProcessingSubtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isScanning ? null : _showAddExpenseOptionsSheet,
        icon: const Icon(Icons.add),
        label: Text(l10n.addFabLabel),
      ),
    );
  }
}
