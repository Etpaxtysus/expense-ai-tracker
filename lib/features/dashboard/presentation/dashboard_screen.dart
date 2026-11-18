import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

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
                        const Text(
                          'Total Pengeluaran Tercatat',
                          style: TextStyle(color: Colors.white70, fontSize: 14),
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
                        Text(
                          '${expenses.length} Transaksi',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Daftar Transaksi
                  Expanded(
                    child: expenses.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada transaksi.\nTekan Scan Struk AI atau Catat Manual di bawah!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.builder(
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
                                onDismissed: (_) {
                                  if (user != null) {
                                    ref
                                        .read(expenseRepositoryProvider)
                                        .deleteExpense(user.uid, item.id);
                                  }
                                },
                                child: ListTile(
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
                                  subtitle: Text(
                                    '${item.category} • ${DateFormat('dd MMM yyyy').format(item.transactionDate)}',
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
