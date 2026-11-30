import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/receipt_ai_service.dart';
import '../../auth/data/auth_repository.dart';
import '../../expense/data/expense_repository.dart';
import '../../expense/presentation/expense_form_screen.dart';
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
  int _monthlyBudget = 0;
  ExpensePeriodFilter _selectedPeriod = ExpensePeriodFilter.thisMonth;
  DateTimeRange? _customDateRange;

  static const Map<String, Color> _categoryColors = {
    'Makanan & Minuman': Colors.teal,
    'Belanja Harian': Colors.orange,
    'Transportasi': Colors.blue,
    'Tagihan & Utilitas': Colors.purple,
    'Kesehatan': Colors.redAccent,
    'Hiburan': Colors.amber,
    'Lainnya': Colors.blueGrey,
  };

  @override
  void initState() {
    super.initState();
    // Jalankan sinkronisasi 2 arah & muat budget otomatis saat Dashboard dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadBudget();
      _syncCloudData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBudget() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    final budget = await ref
        .read(expenseRepositoryProvider)
        .getMonthlyBudget(user.uid);
    if (mounted) {
      setState(() => _monthlyBudget = budget);
    }
  }

  Future<void> _showBudgetDialog(NumberFormat currencyFormat) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;

    final ctrl = TextEditingController(
      text: _monthlyBudget > 0 ? _monthlyBudget.toString() : '',
    );

    final newBudget = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Target Anggaran Bulanan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tetapkan batas pengeluaran bulanan Anda untuk memantau pemakaian anggaran.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Batas Anggaran per Bulan (Rp)',
                hintText: 'Contoh: 3000000',
                prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          if (_monthlyBudget > 0)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 0),
              child: const Text(
                'Reset',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final cleaned = ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');
              final val = int.tryParse(cleaned) ?? 0;
              Navigator.pop(ctx, val);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (newBudget != null) {
      setState(() => _monthlyBudget = newBudget);
      await ref
          .read(expenseRepositoryProvider)
          .setMonthlyBudget(user.uid, newBudget);
    }
  }

  Future<void> _syncCloudData({bool showFeedback = false}) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || _isSyncing) return;

    setState(() => _isSyncing = true);
    try {
      await ref.read(expenseRepositoryProvider).syncWithCloud(user.uid);
      if (showFeedback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sinkronisasi Cloud selesai'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _startAiReceiptScan() async {
    try {
      // 1. Buka Document Scanner ML Kit (Kamera / Galeri)
      final imageFile = await ref
          .read(documentScannerServiceProvider)
          .scanReceipt();
      if (imageFile == null) return; // User batal memotret

      setState(() => _isScanning = true);

      // 2. Kirim gambar ke Gemini Flash via Firebase AI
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memindai struk: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _showQuickTextAiDialog() async {
    final textCtrl = TextEditingController();
    final input = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Colors.teal, size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Catat Cepat dengan AI',
                style: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ketik pengeluaran Anda dengan kalimat bebas, Gemini AI akan memecah item & kategorinya otomatis.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText:
                    'Contoh: Makan siang nasi padang 28rb dan es teh 5rb di RM Sederhana',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            onPressed: () {
              final val = textCtrl.text.trim();
              if (val.isEmpty) return;
              Navigator.pop(ctx, val);
            },
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Proses AI'),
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses kalimat: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _showExpenseDetailSheet(Expense item, NumberFormat currencyFormat) {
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
                      color: Colors.grey.shade300,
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
                          ? Colors.teal.shade100
                          : Colors.grey.shade200,
                      child: Icon(
                        item.isFromAi ? Icons.auto_awesome : Icons.receipt_long,
                        color: Colors.teal.shade800,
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
                            '${item.category} • ${DateFormat('dd MMMM yyyy').format(item.transactionDate)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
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
                            color: Colors.teal.shade800,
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
                              item.isSynced ? 'Tersinkron' : 'Offline',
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
                  const Text(
                    'Foto Struk:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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
                  const Text(
                    'Catatan:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(item.notes!),
                  ),
                  const SizedBox(height: 16),
                ],
                if (items.isNotEmpty) ...[
                  Text(
                    'Rincian Item (${items.length} barang):',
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
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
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
                        label: const Text(
                          'Hapus',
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
                        label: const Text(
                          'Edit Transaksi',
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
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus transaksi "${item.merchantName}" sebesar ${currencyFormat.format(item.amount)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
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
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Transaksi "${item.merchantName}" dihapus'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () {
            repo.restoreExpense(item);
          },
        ),
      ),
    );
  }

  List<Expense> _filterExpensesByPeriod(List<Expense> allExpenses) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final query = _searchQuery.trim().toLowerCase();

    return allExpenses.where((item) {
      // 1. Filter Kategori
      if (_selectedCategoryFilter != null &&
          item.category != _selectedCategoryFilter) {
        return false;
      }

      // 2. Filter Pencarian (Nama Toko, Kategori, Catatan, atau Rincian Item Struk)
      if (query.isNotEmpty) {
        final matchMerchant = item.merchantName.toLowerCase().contains(query);
        final matchCategory = item.category.toLowerCase().contains(query);
        final matchNotes = (item.notes ?? '').toLowerCase().contains(query);
        final matchItems = (item.itemsJson ?? '').toLowerCase().contains(query);
        if (!matchMerchant && !matchCategory && !matchNotes && !matchItems) {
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

  Widget _buildSearchAndCategoryBar() {
    if (!_isSearchOpen &&
        _searchQuery.isEmpty &&
        _selectedCategoryFilter == null) {
      return const SizedBox.shrink();
    }

    final categories = _categoryColors.keys.toList();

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
                hintText: 'Cari nama toko, barang di struk, atau catatan...',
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
                    label: const Text(
                      'Semua Kategori',
                      style: TextStyle(fontSize: 12),
                    ),
                    selected: _selectedCategoryFilter == null,
                    onSelected: (_) {
                      setState(() => _selectedCategoryFilter = null);
                    },
                  ),
                ),
                ...categories.map((cat) {
                  final isSelected = _selectedCategoryFilter == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(cat, style: const TextStyle(fontSize: 12)),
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

  String _escapeCsv(String value) {
    final cleaned = value.replaceAll('"', '""');
    if (cleaned.contains(',') ||
        cleaned.contains('\n') ||
        cleaned.contains('"')) {
      return '"$cleaned"';
    }
    return cleaned;
  }

  Future<void> _exportToCsv(List<Expense> expenses) async {
    if (expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada transaksi untuk diekspor pada periode ini.'),
        ),
      );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln(
      'Tanggal,Nama Toko/Keperluan,Kategori,Nominal (Rp),Rincian Barang,Catatan,Sumber',
    );

    final dateFmt = DateFormat('yyyy-MM-dd');
    for (final item in expenses) {
      final parsedItems = ExpenseRepository.parseItemsJson(item.itemsJson);
      final itemsSummary = parsedItems
          .map((e) => '${e.quantity}x ${e.name} (@${e.price})')
          .join('; ');

      buffer.writeln(
        [
          dateFmt.format(item.transactionDate),
          _escapeCsv(item.merchantName),
          _escapeCsv(item.category),
          item.amount.toString(),
          _escapeCsv(itemsSummary),
          _escapeCsv(item.notes ?? ''),
          item.isFromAi ? 'Scan AI' : 'Manual',
        ].join(','),
      );
    }

    final csvContent = buffer.toString();
    final appDir = await getApplicationDocumentsDirectory();
    final fileName =
        'laporan_pengeluaran_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv';
    final file = File(p.join(appDir.path, fileName));
    await file.writeAsString(csvContent, flush: true);

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.table_view_outlined, color: Colors.teal),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Laporan CSV Siap',
                style: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Berhasil mengekspor ${expenses.length} transaksi ke format CSV (Excel/Spreadsheet).',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                file.path,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csvContent));
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Data CSV berhasil disalin ke Clipboard! Bisa langsung di-paste ke Excel/Sheets.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Salin Isi CSV'),
          ),
        ],
      ),
    );
  }

  String _getPeriodTitle() {
    switch (_selectedPeriod) {
      case ExpensePeriodFilter.thisMonth:
        return 'Pengeluaran Bulan Ini (${DateFormat('MMM yyyy').format(DateTime.now())})';
      case ExpensePeriodFilter.lastMonth:
        final now = DateTime.now();
        final lastMonth = DateTime(now.year, now.month - 1, 1);
        return 'Pengeluaran Bulan Lalu (${DateFormat('MMM yyyy').format(lastMonth)})';
      case ExpensePeriodFilter.last7Days:
        return 'Pengeluaran 7 Hari Terakhir';
      case ExpensePeriodFilter.today:
        return 'Pengeluaran Hari Ini';
      case ExpensePeriodFilter.all:
        return 'Total Seluruh Pengeluaran';
      case ExpensePeriodFilter.custom:
        if (_customDateRange == null) return 'Total Pengeluaran';
        final fmt = DateFormat('dd MMM');
        return 'Pengeluaran ${fmt.format(_customDateRange!.start)} - ${fmt.format(_customDateRange!.end)}';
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

  Widget _buildPeriodDropdownPill() {
    return PopupMenuButton<ExpensePeriodFilter>(
      tooltip: 'Pilih Periode Waktu',
      onSelected: (period) {
        if (period == ExpensePeriodFilter.custom) {
          _pickCustomDateRange();
        } else {
          setState(() => _selectedPeriod = period);
        }
      },
      itemBuilder: (ctx) => const [
        PopupMenuItem(
          value: ExpensePeriodFilter.thisMonth,
          child: Text('Bulan Ini'),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.lastMonth,
          child: Text('Bulan Lalu'),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.last7Days,
          child: Text('7 Hari Terakhir'),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.today,
          child: Text('Hari Ini'),
        ),
        PopupMenuItem(
          value: ExpensePeriodFilter.all,
          child: Text('Semua Waktu'),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: ExpensePeriodFilter.custom,
          child: Row(
            children: [
              Icon(Icons.date_range, size: 18, color: Colors.teal),
              SizedBox(width: 8),
              Text('Pilih Rentang Tanggal...'),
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
                _getPeriodTitle(),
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
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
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
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Catat Pengeluaran Baru',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: Colors.teal.shade100,
                    child: Icon(
                      Icons.document_scanner,
                      color: Colors.teal.shade800,
                    ),
                  ),
                  title: const Text(
                    'Scan Foto Struk / Nota (AI)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Otomatis baca item & harga dari kamera atau galeri',
                    style: TextStyle(fontSize: 12),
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
                    backgroundColor: Colors.teal.shade50,
                    child: Icon(
                      Icons.auto_fix_high_outlined,
                      color: Colors.teal.shade700,
                    ),
                  ),
                  title: const Text(
                    'Ketik Kalimat Cepat (AI)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Contoh: "Makan nasi padang 28rb dan es teh 5rb"',
                    style: TextStyle(fontSize: 12),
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
                    backgroundColor: Colors.grey.shade200,
                    child: Icon(
                      Icons.edit_note,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  title: const Text(
                    'Input Form Manual',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Isi nama toko, kategori, dan nominal secara manual',
                    style: TextStyle(fontSize: 12),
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
  ) {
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
            const Text(
              'Distribusi Pengeluaran per Kategori',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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
                        final color =
                            _categoryColors[entry.key] ?? Colors.blueGrey;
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
                      final color =
                          _categoryColors[entry.key] ?? Colors.blueGrey;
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
                                    entry.key,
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
                                      color: Colors.grey.shade600,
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authRepositoryProvider).currentUser;
    final expensesAsync = ref.watch(userExpensesStreamProvider);
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final allExpensesList = expensesAsync.value ?? [];
    final filteredForMenu = _filterExpensesByPeriod(allExpensesList);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Expense AI Tracker', style: TextStyle(fontSize: 18)),
            if (user?.displayName != null)
              Text(
                'Halo, ${user!.displayName}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cari & Filter Kategori',
            icon: Icon(
              _isSearchOpen ||
                      _searchQuery.isNotEmpty ||
                      _selectedCategoryFilter != null
                  ? Icons.manage_search
                  : Icons.search,
              color:
                  _searchQuery.isNotEmpty || _selectedCategoryFilter != null
                  ? Colors.teal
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
          PopupMenuButton<String>(
            tooltip: 'Menu Lainnya',
            onSelected: (action) async {
              switch (action) {
                case 'budget':
                  await _showBudgetDialog(currencyFormat);
                  break;
                case 'export':
                  await _exportToCsv(filteredForMenu);
                  break;
                case 'sync':
                  await _syncCloudData(showFeedback: true);
                  break;
                case 'logout':
                  await ref.read(authRepositoryProvider).signOut();
                  break;
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'budget',
                child: Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Atur Budget Bulanan'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.download_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Ekspor Laporan (CSV)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'sync',
                enabled: !_isSyncing,
                child: Row(
                  children: [
                    const Icon(Icons.sync, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      _isSyncing ? 'Menyinkronkan...' : 'Sinkronkan Cloud',
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20, color: Colors.redAccent),
                    SizedBox(width: 12),
                    Text(
                      'Logout',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          expensesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (allExpenses) {
              final expenses = _filterExpensesByPeriod(allExpenses);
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
              final budgetRatio = _monthlyBudget > 0
                  ? (thisMonthSpent / _monthlyBudget)
                  : 0.0;
              final unsyncedCount = allExpenses
                  .where((item) => !item.isSynced)
                  .length;

              return Column(
                children: [
                  _buildSearchAndCategoryBar(),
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
                            Flexible(child: _buildPeriodDropdownPill()),
                            if (expenses.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Tooltip(
                                message: _showChart
                                    ? 'Tutup Grafik Kategori'
                                    : 'Grafik Kategori',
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
                              '${expenses.length} Transaksi',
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
                                      ? 'Semua tersinkron'
                                      : '$unsyncedCount menunggu sync',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (_monthlyBudget > 0) ...[
                          const SizedBox(height: 14),
                          InkWell(
                            onTap: () => _showBudgetDialog(currencyFormat),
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
                                      'Budget Bulan Ini: ${(budgetRatio * 100).toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      thisMonthSpent <= _monthlyBudget
                                          ? 'Sisa ${currencyFormat.format(_monthlyBudget - thisMonthSpent)}'
                                          : 'Over ${currencyFormat.format(thisMonthSpent - _monthlyBudget)}!',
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
                                        ? 'Belum ada transaksi.\nTekan Scan Struk AI atau Catat Manual di bawah!'
                                        : 'Tidak ada transaksi pada periode ini.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.grey),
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
                                          ? Colors.teal.shade100
                                          : Colors.grey.shade200,
                                      child: Icon(
                                        item.isFromAi
                                            ? Icons.auto_awesome
                                            : Icons.receipt_long,
                                        color: Colors.teal.shade800,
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
                                            '${item.category} • ${DateFormat('dd MMM yyyy').format(item.transactionDate)}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Tooltip(
                                          message: item.isSynced
                                              ? 'Tersinkron ke Cloud'
                                              : 'Belum tersinkron (Offline)',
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
          // Overlay Loading saat AI sedang menganalisis gambar struk
          if (_isScanning)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Card(
                  margin: EdgeInsets.all(32),
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text(
                          'Gemini AI sedang membaca struk...',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Mengekstrak item, tanggal & total harga',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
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
        label: const Text('Catat'),
      ),
    );
  }
}
