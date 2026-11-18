import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/receipt_ai_service.dart';
import '../../auth/data/auth_repository.dart';
import '../../expense/data/expense_repository.dart';
import '../../expense/presentation/expense_form_screen.dart';
import '../../receipt_scanner/data/document_scanner_service.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _isScanning = false;
  bool _isSyncing = false;
  bool _showChart = false;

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
    // Jalankan sinkronisasi 2 arah otomatis saat Dashboard dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncCloudData();
    });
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
                        padding: const EdgeInsets.symmetric(vertical: 3),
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
                              child: Text(
                                entry.key,
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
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
            tooltip: 'Sinkronkan Cloud',
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            onPressed: _isSyncing
                ? null
                : () => _syncCloudData(showFeedback: true),
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: Stack(
        children: [
          expensesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (expenses) {
              final totalSpent = expenses.fold<int>(
                0,
                (sum, item) => sum + item.amount,
              );
              final unsyncedCount = expenses
                  .where((item) => !item.isSynced)
                  .length;

              return Column(
                children: [
                  // Kartu Ringkasan Total Pengeluaran
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.all(16),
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
                            const Text(
                              'Total Pengeluaran Tercatat',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                            if (expenses.isNotEmpty)
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    setState(() => _showChart = !_showChart),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white24,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _showChart
                                            ? Icons.pie_chart
                                            : Icons.pie_chart_outline,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _showChart
                                            ? 'Tutup Grafik'
                                            : 'Grafik Kategori',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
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
                              children: const [
                                SizedBox(height: 120),
                                Center(
                                  child: Text(
                                    'Belum ada transaksi.\nTekan Scan Struk AI atau Catat Manual di bawah!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.grey),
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
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'scan_ai',
            onPressed: _isScanning ? null : _startAiReceiptScan,
            icon: const Icon(Icons.document_scanner),
            label: const Text('Scan Struk AI'),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'manual_input',
            onPressed: _isScanning ? null : () => context.push('/expense-form'),
            backgroundColor: Colors.teal.shade100,
            foregroundColor: Colors.teal.shade900,
            icon: const Icon(Icons.edit_note),
            label: const Text('Catat Manual'),
          ),
        ],
      ),
    );
  }
}
