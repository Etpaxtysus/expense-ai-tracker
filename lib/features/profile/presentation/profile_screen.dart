import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/settings/app_settings_provider.dart';
import '../../../core/utils/csv_exporter.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/auth_repository.dart';
import '../../expense/data/expense_repository.dart';

Future<void> showMonthlyBudgetDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context)!;
  final currentBudget = ref.read(monthlyBudgetProvider);
  final ctrl = TextEditingController(
    text: currentBudget > 0 ? currentBudget.toString() : '',
  );

  final newBudget = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.budgetDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.budgetDialogDesc,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.budgetDialogFieldLabel,
              hintText: l10n.budgetDialogFieldHint,
              prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        if (currentBudget > 0)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 0),
            child: Text(
              l10n.reset,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final cleaned = ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');
            final val = int.tryParse(cleaned) ?? 0;
            Navigator.pop(ctx, val);
          },
          child: Text(l10n.save),
        ),
      ],
    ),
  );

  if (newBudget != null) {
    await ref.read(monthlyBudgetProvider.notifier).updateBudget(newBudget);
  }
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isSyncing = false;

  Future<void> _handleSync() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || _isSyncing) return;

    setState(() => _isSyncing = true);
    try {
      await ref.read(expenseRepositoryProvider).syncWithCloud(user.uid);
      await ref.read(monthlyBudgetProvider.notifier).refresh();
      if (mounted) {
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

  Future<void> _handleExportOptions(List<Expense> allExpenses) async {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final thisMonthExpenses = allExpenses
        .where(
          (e) =>
              e.transactionDate.year == now.year &&
              e.transactionDate.month == now.month,
        )
        .toList();

    final choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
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
                    color: Theme.of(ctx).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  l10n.exportCsvTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(Icons.calendar_month_outlined),
                title: Text(l10n.exportThisMonth),
                subtitle: Text(l10n.transactionCount(thisMonthExpenses.length)),
                onTap: () => Navigator.pop(ctx, 'this_month'),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(Icons.all_inclusive),
                title: Text(l10n.exportAllTransactions),
                subtitle: Text(l10n.transactionCount(allExpenses.length)),
                onTap: () => Navigator.pop(ctx, 'all'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || choice == null) return;
    if (choice == 'this_month') {
      await ExpenseCsvExporter.exportToCsv(
        context,
        thisMonthExpenses,
        label: l10n.periodThisMonth,
      );
    } else {
      await ExpenseCsvExporter.exportToCsv(
        context,
        allExpenses,
        label: l10n.exportAllTransactions,
      );
    }
  }

  Future<void> _confirmLogout() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmBody),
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
            child: Text(l10n.logoutTitle),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authRepositoryProvider).signOut();
    }
  }

  String _getInitials(String? name, String? email) {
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
    final user = ref.watch(authRepositoryProvider).currentUser;
    final settings = ref.watch(appSettingsProvider);
    final monthlyBudget = ref.watch(monthlyBudgetProvider);
    final expensesAsync = ref.watch(userExpensesStreamProvider);
    final allExpenses = expensesAsync.value ?? [];

    final colorScheme = Theme.of(context).colorScheme;
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final now = DateTime.now();
    final thisMonthSpent = allExpenses
        .where(
          (e) =>
              e.transactionDate.year == now.year &&
              e.transactionDate.month == now.month,
        )
        .fold<int>(0, (sum, e) => sum + e.amount);
    final unsyncedCount = allExpenses.where((e) => !e.isSynced).length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Kartu Profil Pengguna
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: colorScheme.primaryContainer,
                        foregroundImage:
                            user?.photoURL != null && user!.photoURL!.isNotEmpty
                            ? NetworkImage(user.photoURL!)
                            : null,
                        child: Text(
                          _getInitials(user?.displayName, user?.email),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName ?? l10n.defaultUserName,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (user?.email != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                user!.email!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.6,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.totalRecordsLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.recordCount(allExpenses.length),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: colorScheme.outlineVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.thisMonthShort,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                currencyFormat.format(thisMonthSpent),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              l10n.appearanceSection,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.palette_outlined, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        l10n.appThemeLabel,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                        ),
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: const Icon(Icons.brightness_auto, size: 16),
                          label: Text(
                            l10n.themeSystem,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                          ),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: const Icon(Icons.light_mode_outlined, size: 16),
                          label: Text(
                            l10n.themeLight,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                          ),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: const Icon(Icons.dark_mode_outlined, size: 16),
                          label: Text(
                            l10n.themeDark,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                          ),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (selection) {
                        ref
                            .read(appSettingsProvider.notifier)
                            .setThemeMode(selection.first);
                      },
                    ),
                  ),
                  const Divider(height: 28),
                  Row(
                    children: [
                      const Icon(Icons.translate_outlined, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        l10n.languageLabel,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 'id',
                          label: Text('Indonesia'),
                        ),
                        ButtonSegment(
                          value: 'en',
                          label: Text('English'),
                        ),
                      ],
                      selected: {settings.languageCode},
                      onSelectionChanged: (selection) {
                        ref
                            .read(appSettingsProvider.notifier)
                            .setLanguage(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              l10n.financeDataSection,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: Text(l10n.monthlyBudgetTitle),
                  subtitle: Text(
                    monthlyBudget > 0
                        ? currencyFormat.format(monthlyBudget)
                        : l10n.notSet,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showMonthlyBudgetDialog(context, ref),
                ),
                Divider(height: 1, color: colorScheme.outlineVariant),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: Text(l10n.exportCsvTitle),
                  subtitle: Text(l10n.exportCsvSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _handleExportOptions(allExpenses),
                ),
                Divider(height: 1, color: colorScheme.outlineVariant),
                ListTile(
                  leading: _isSyncing
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: Padding(
                            padding: EdgeInsets.all(2),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : Icon(
                          unsyncedCount == 0
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_upload_outlined,
                          color: unsyncedCount == 0
                              ? colorScheme.primary
                              : Colors.orange,
                        ),
                  title: Text(l10n.syncCloudTitle),
                  subtitle: Text(
                    _isSyncing
                        ? l10n.syncingData
                        : (unsyncedCount == 0
                              ? l10n.allTransactionsSynced
                              : l10n.pendingSyncCount(unsyncedCount)),
                  ),
                  trailing: const Icon(Icons.sync, size: 20),
                  enabled: !_isSyncing,
                  onTap: _handleSync,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              l10n.accountSection,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.logout, color: colorScheme.error),
              title: Text(
                l10n.logoutTitle,
                style: TextStyle(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
              subtitle: Text(l10n.logoutSubtitle),
              onTap: _confirmLogout,
            ),
          ),

          const SizedBox(height: 28),
          Center(
            child: Text(
              '${l10n.appTitle} • v1.1.0-beta.2',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
