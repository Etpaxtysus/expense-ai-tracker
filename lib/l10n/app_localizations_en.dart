// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Expense AI Tracker';

  @override
  String greetingUser(String name) {
    return 'Hi, $name';
  }

  @override
  String get defaultUserName => 'User';

  @override
  String get loginTagline =>
      'Track your expenses effortlessly from receipts, invoices & notes with AI';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get processing => 'Processing...';

  @override
  String get loginCanceled => 'Google sign-in was canceled.';

  @override
  String get loginNetworkError =>
      'Failed to sign in with Google. Please check your internet connection.';

  @override
  String get loginGenericError =>
      'Something went wrong while signing in. Please try again shortly.';

  @override
  String get categoryFood => 'Food & Drinks';

  @override
  String get categoryGroceries => 'Groceries';

  @override
  String get categoryTransport => 'Transportation';

  @override
  String get categoryBills => 'Bills & Utilities';

  @override
  String get categoryHealth => 'Health';

  @override
  String get categoryEntertainment => 'Entertainment';

  @override
  String get categoryOther => 'Others';

  @override
  String get periodThisMonth => 'This Month';

  @override
  String get periodLastMonth => 'Last Month';

  @override
  String get periodLast7Days => 'Last 7 Days';

  @override
  String get periodToday => 'Today';

  @override
  String get periodAll => 'All Time';

  @override
  String get periodPickRange => 'Select Date Range...';

  @override
  String periodTitleThisMonth(String month) {
    return 'This Month ($month)';
  }

  @override
  String periodTitleLastMonth(String month) {
    return 'Last Month ($month)';
  }

  @override
  String get periodTitleLast7Days => 'Last 7 Days';

  @override
  String get periodTitleToday => 'Today\'s Spending';

  @override
  String get periodTitleAll => 'All Spending';

  @override
  String periodTitleCustom(String start, String end) {
    return '$start - $end';
  }

  @override
  String get periodSelectTooltip => 'Select Period';

  @override
  String get searchTooltip => 'Search & Filter Category';

  @override
  String get searchHint => 'Search place, receipt item, or note...';

  @override
  String get allCategories => 'All Categories';

  @override
  String get profileTooltip => 'Profile & Settings';

  @override
  String get chartToggleOpen => 'Category Chart';

  @override
  String get chartToggleClose => 'Hide Chart';

  @override
  String get chartTitle => 'Spending by Category';

  @override
  String transactionCount(int count) {
    return '$count Transactions';
  }

  @override
  String get allSynced => 'All synced';

  @override
  String pendingSyncCount(int count) {
    return '$count pending sync';
  }

  @override
  String get syncedLabel => 'Synced';

  @override
  String get offlineLabel => 'Offline';

  @override
  String get syncedTooltip => 'Synced to Cloud';

  @override
  String get offlineTooltip => 'Not synced yet (Offline)';

  @override
  String get syncCompleted => 'Cloud sync completed';

  @override
  String budgetThisMonth(String percent) {
    return 'Monthly Budget: $percent%';
  }

  @override
  String budgetRemaining(String amount) {
    return '$amount left';
  }

  @override
  String budgetOver(String amount) {
    return 'Over by $amount!';
  }

  @override
  String get emptyTransactions =>
      'No expenses yet.\nTap + Add below to start tracking!';

  @override
  String get emptyPeriodTransactions => 'No expenses found for this filter.';

  @override
  String get addFabLabel => 'Add';

  @override
  String get addExpenseSheetTitle => 'New Expense';

  @override
  String get scanReceiptTitle => 'Scan Receipt / Note (AI)';

  @override
  String get scanReceiptSubtitle =>
      'Auto-read items & prices from camera or gallery';

  @override
  String get quickTextAiTitle => 'Quick Type (AI)';

  @override
  String get quickTextAiSubtitle =>
      'e.g. \"Lunch fried rice 28k and iced tea 5k\"';

  @override
  String get manualFormTitle => 'Manual Entry';

  @override
  String get manualFormSubtitle => 'Enter place, category, and amount yourself';

  @override
  String get quickTextDialogTitle => 'Quick Type with AI';

  @override
  String get quickTextDialogDesc =>
      'Type your expense naturally and AI will automatically split the items and pick the category.';

  @override
  String get quickTextDialogHint =>
      'e.g. Lunch nasi padang 28k and iced tea 5k at RM Sederhana';

  @override
  String get processWithAi => 'Process';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get close => 'Close';

  @override
  String get reset => 'Reset';

  @override
  String get delete => 'Delete';

  @override
  String get aiProcessingTitle => 'AI is reading your expense...';

  @override
  String get aiProcessingSubtitle => 'Extracting items, date & total amount';

  @override
  String scanFailed(String error) {
    return 'Failed to scan receipt: $error';
  }

  @override
  String quickTextFailed(String error) {
    return 'Failed to process text: $error';
  }

  @override
  String get receiptPhotoLabel => 'Receipt Photo';

  @override
  String get notesLabel => 'Notes';

  @override
  String itemsDetailLabel(int count) {
    return 'Items ($count)';
  }

  @override
  String get editExpense => 'Edit Expense';

  @override
  String get deleteConfirmTitle => 'Delete Expense?';

  @override
  String deleteConfirmBody(String merchant, String amount) {
    return 'Delete \"$merchant\" ($amount)?';
  }

  @override
  String expenseDeleted(String merchant) {
    return '\"$merchant\" deleted';
  }

  @override
  String get undoDelete => 'Undo';

  @override
  String get formTitleEdit => 'Edit Expense';

  @override
  String get formTitleReviewAi => 'Review AI Result';

  @override
  String get formTitleNew => 'Add Expense';

  @override
  String get aiExtractedBanner =>
      'Auto-filled by AI. Review and adjust any details below if needed.';

  @override
  String get zoomReceipt => 'Zoom Receipt';

  @override
  String get merchantFieldLabel => 'Place / Expense Name';

  @override
  String get fieldRequired => 'Required';

  @override
  String get amountFieldLabel => 'Total Amount (Rp)';

  @override
  String get amountRequired => 'Amount is required';

  @override
  String get amountInvalid => 'Enter a valid amount';

  @override
  String get categoryFieldLabel => 'Category';

  @override
  String get dateFieldLabel => 'Date';

  @override
  String get notesFieldLabel => 'Notes (optional)';

  @override
  String get itemsSectionTitle => 'Item Details';

  @override
  String get addItem => 'Add';

  @override
  String get emptyItemsHint =>
      'No item details yet. Tap \"+ Add\" to list individual items.';

  @override
  String get addItemDialogTitle => 'Add Item';

  @override
  String get editItemDialogTitle => 'Edit Item';

  @override
  String get itemNameLabel => 'Item Name';

  @override
  String get itemQtyLabel => 'Qty';

  @override
  String get itemPriceLabel => 'Unit Price (Rp)';

  @override
  String get deleteItemTooltip => 'Remove item';

  @override
  String get saving => 'Saving...';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get saveExpense => 'Save Expense';

  @override
  String saveFailed(String error) {
    return 'Failed to save: $error';
  }

  @override
  String get profileTitle => 'Profile & Settings';

  @override
  String get totalRecordsLabel => 'Total Records';

  @override
  String recordCount(int count) {
    return '$count records';
  }

  @override
  String get thisMonthShort => 'This Month';

  @override
  String get appearanceSection => 'Appearance & Language';

  @override
  String get appThemeLabel => 'App Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageLabel => 'Language';

  @override
  String get financeDataSection => 'Finance & Data';

  @override
  String get monthlyBudgetTitle => 'Monthly Budget';

  @override
  String get notSet => 'Not set';

  @override
  String get budgetDialogTitle => 'Monthly Budget';

  @override
  String get budgetDialogDesc =>
      'Set a monthly spending limit to track your budget progress.';

  @override
  String get budgetDialogFieldLabel => 'Monthly Limit (Rp)';

  @override
  String get budgetDialogFieldHint => 'e.g. 3000000';

  @override
  String get exportCsvTitle => 'Export Report (CSV)';

  @override
  String get exportCsvSubtitle => 'Save or copy data for Excel/Sheets';

  @override
  String get exportThisMonth => 'This Month\'s Transactions';

  @override
  String get exportAllTransactions => 'All Transactions';

  @override
  String exportEmpty(String scope) {
    return 'No transactions to export ($scope).';
  }

  @override
  String get exportReadyTitle => 'CSV Report Ready';

  @override
  String exportReadyBody(int count, String scope) {
    return 'Exported $count transactions ($scope) to CSV.';
  }

  @override
  String get copyCsvButton => 'Copy CSV';

  @override
  String get csvCopied =>
      'CSV copied to clipboard! Ready to paste into Excel/Sheets.';

  @override
  String get syncCloudTitle => 'Cloud Sync';

  @override
  String get syncingData => 'Syncing data...';

  @override
  String get allTransactionsSynced => 'All transactions synced';

  @override
  String get accountSection => 'Account';

  @override
  String get logoutTitle => 'Log Out';

  @override
  String get logoutSubtitle => 'Sign out of your Google account';

  @override
  String get logoutConfirmTitle => 'Log Out?';

  @override
  String get logoutConfirmBody =>
      'Your synced data stays safely stored in the cloud and will load again when you sign back in.';

  @override
  String get csvHeaderRow =>
      'Date,Place/Expense,Category,Amount (Rp),Items,Notes,Source';

  @override
  String get csvSourceAi => 'AI';

  @override
  String get csvSourceManual => 'Manual';
}
