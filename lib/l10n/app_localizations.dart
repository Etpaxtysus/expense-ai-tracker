import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense AI Tracker'**
  String get appTitle;

  /// No description provided for @greetingUser.
  ///
  /// In en, this message translates to:
  /// **'Hi, {name}'**
  String greetingUser(String name);

  /// No description provided for @defaultUserName.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get defaultUserName;

  /// No description provided for @loginTagline.
  ///
  /// In en, this message translates to:
  /// **'Track your expenses effortlessly from receipts, invoices & notes with AI'**
  String get loginTagline;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Processing...'**
  String get processing;

  /// No description provided for @loginCanceled.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in was canceled.'**
  String get loginCanceled;

  /// No description provided for @loginNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Failed to sign in with Google. Please check your internet connection.'**
  String get loginNetworkError;

  /// No description provided for @loginGenericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while signing in. Please try again shortly.'**
  String get loginGenericError;

  /// No description provided for @categoryFood.
  ///
  /// In en, this message translates to:
  /// **'Food & Drinks'**
  String get categoryFood;

  /// No description provided for @categoryGroceries.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get categoryGroceries;

  /// No description provided for @categoryTransport.
  ///
  /// In en, this message translates to:
  /// **'Transportation'**
  String get categoryTransport;

  /// No description provided for @categoryBills.
  ///
  /// In en, this message translates to:
  /// **'Bills & Utilities'**
  String get categoryBills;

  /// No description provided for @categoryHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get categoryHealth;

  /// No description provided for @categoryEntertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get categoryEntertainment;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get categoryOther;

  /// No description provided for @periodThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get periodThisMonth;

  /// No description provided for @periodLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get periodLastMonth;

  /// No description provided for @periodLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get periodLast7Days;

  /// No description provided for @periodToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get periodToday;

  /// No description provided for @periodAll.
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get periodAll;

  /// No description provided for @periodPickRange.
  ///
  /// In en, this message translates to:
  /// **'Select Date Range...'**
  String get periodPickRange;

  /// No description provided for @periodTitleThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month ({month})'**
  String periodTitleThisMonth(String month);

  /// No description provided for @periodTitleLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month ({month})'**
  String periodTitleLastMonth(String month);

  /// No description provided for @periodTitleLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get periodTitleLast7Days;

  /// No description provided for @periodTitleToday.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Spending'**
  String get periodTitleToday;

  /// No description provided for @periodTitleAll.
  ///
  /// In en, this message translates to:
  /// **'All Spending'**
  String get periodTitleAll;

  /// No description provided for @periodTitleCustom.
  ///
  /// In en, this message translates to:
  /// **'{start} - {end}'**
  String periodTitleCustom(String start, String end);

  /// No description provided for @periodSelectTooltip.
  ///
  /// In en, this message translates to:
  /// **'Select Period'**
  String get periodSelectTooltip;

  /// No description provided for @searchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search & Filter Category'**
  String get searchTooltip;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search place, receipt item, or note...'**
  String get searchHint;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All Categories'**
  String get allCategories;

  /// No description provided for @profileTooltip.
  ///
  /// In en, this message translates to:
  /// **'Profile & Settings'**
  String get profileTooltip;

  /// No description provided for @chartToggleOpen.
  ///
  /// In en, this message translates to:
  /// **'Category Chart'**
  String get chartToggleOpen;

  /// No description provided for @chartToggleClose.
  ///
  /// In en, this message translates to:
  /// **'Hide Chart'**
  String get chartToggleClose;

  /// No description provided for @chartTitle.
  ///
  /// In en, this message translates to:
  /// **'Spending by Category'**
  String get chartTitle;

  /// No description provided for @transactionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} Transactions'**
  String transactionCount(int count);

  /// No description provided for @allSynced.
  ///
  /// In en, this message translates to:
  /// **'All synced'**
  String get allSynced;

  /// No description provided for @pendingSyncCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pending sync'**
  String pendingSyncCount(int count);

  /// No description provided for @syncedLabel.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get syncedLabel;

  /// No description provided for @offlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offlineLabel;

  /// No description provided for @syncedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Synced to Cloud'**
  String get syncedTooltip;

  /// No description provided for @offlineTooltip.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet (Offline)'**
  String get offlineTooltip;

  /// No description provided for @syncCompleted.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync completed'**
  String get syncCompleted;

  /// No description provided for @budgetThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget: {percent}%'**
  String budgetThisMonth(String percent);

  /// No description provided for @budgetRemaining.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String budgetRemaining(String amount);

  /// No description provided for @budgetOver.
  ///
  /// In en, this message translates to:
  /// **'Over by {amount}!'**
  String budgetOver(String amount);

  /// No description provided for @emptyTransactions.
  ///
  /// In en, this message translates to:
  /// **'No expenses yet.\nTap + Add below to start tracking!'**
  String get emptyTransactions;

  /// No description provided for @emptyPeriodTransactions.
  ///
  /// In en, this message translates to:
  /// **'No expenses found for this filter.'**
  String get emptyPeriodTransactions;

  /// No description provided for @addFabLabel.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addFabLabel;

  /// No description provided for @addExpenseSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'New Expense'**
  String get addExpenseSheetTitle;

  /// No description provided for @scanReceiptTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan Receipt / Note (AI)'**
  String get scanReceiptTitle;

  /// No description provided for @scanReceiptSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-read items & prices from camera or gallery'**
  String get scanReceiptSubtitle;

  /// No description provided for @quickTextAiTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Type (AI)'**
  String get quickTextAiTitle;

  /// No description provided for @quickTextAiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'e.g. \"Lunch fried rice 28k and iced tea 5k\"'**
  String get quickTextAiSubtitle;

  /// No description provided for @manualFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Manual Entry'**
  String get manualFormTitle;

  /// No description provided for @manualFormSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter place, category, and amount yourself'**
  String get manualFormSubtitle;

  /// No description provided for @quickTextDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Type with AI'**
  String get quickTextDialogTitle;

  /// No description provided for @quickTextDialogDesc.
  ///
  /// In en, this message translates to:
  /// **'Type your expense naturally and AI will automatically split the items and pick the category.'**
  String get quickTextDialogDesc;

  /// No description provided for @quickTextDialogHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Lunch nasi padang 28k and iced tea 5k at RM Sederhana'**
  String get quickTextDialogHint;

  /// No description provided for @processWithAi.
  ///
  /// In en, this message translates to:
  /// **'Process'**
  String get processWithAi;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @aiProcessingTitle.
  ///
  /// In en, this message translates to:
  /// **'AI is reading your expense...'**
  String get aiProcessingTitle;

  /// No description provided for @aiProcessingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Extracting items, date & total amount'**
  String get aiProcessingSubtitle;

  /// No description provided for @scanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to scan receipt: {error}'**
  String scanFailed(String error);

  /// No description provided for @quickTextFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to process text: {error}'**
  String quickTextFailed(String error);

  /// No description provided for @receiptPhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Receipt Photo'**
  String get receiptPhotoLabel;

  /// No description provided for @notesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesLabel;

  /// No description provided for @itemsDetailLabel.
  ///
  /// In en, this message translates to:
  /// **'Items ({count})'**
  String itemsDetailLabel(int count);

  /// No description provided for @editExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit Expense'**
  String get editExpense;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Expense?'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{merchant}\" ({amount})?'**
  String deleteConfirmBody(String merchant, String amount);

  /// No description provided for @expenseDeleted.
  ///
  /// In en, this message translates to:
  /// **'\"{merchant}\" deleted'**
  String expenseDeleted(String merchant);

  /// No description provided for @undoDelete.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undoDelete;

  /// No description provided for @formTitleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit Expense'**
  String get formTitleEdit;

  /// No description provided for @formTitleReviewAi.
  ///
  /// In en, this message translates to:
  /// **'Review AI Result'**
  String get formTitleReviewAi;

  /// No description provided for @formTitleNew.
  ///
  /// In en, this message translates to:
  /// **'Add Expense'**
  String get formTitleNew;

  /// No description provided for @aiExtractedBanner.
  ///
  /// In en, this message translates to:
  /// **'Auto-filled by AI. Review and adjust any details below if needed.'**
  String get aiExtractedBanner;

  /// No description provided for @zoomReceipt.
  ///
  /// In en, this message translates to:
  /// **'Zoom Receipt'**
  String get zoomReceipt;

  /// No description provided for @merchantFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Place / Expense Name'**
  String get merchantFieldLabel;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get fieldRequired;

  /// No description provided for @amountFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Amount (Rp)'**
  String get amountFieldLabel;

  /// No description provided for @amountRequired.
  ///
  /// In en, this message translates to:
  /// **'Amount is required'**
  String get amountRequired;

  /// No description provided for @amountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get amountInvalid;

  /// No description provided for @categoryFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryFieldLabel;

  /// No description provided for @dateFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateFieldLabel;

  /// No description provided for @notesFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesFieldLabel;

  /// No description provided for @itemsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Item Details'**
  String get itemsSectionTitle;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addItem;

  /// No description provided for @emptyItemsHint.
  ///
  /// In en, this message translates to:
  /// **'No item details yet. Tap \"+ Add\" to list individual items.'**
  String get emptyItemsHint;

  /// No description provided for @addItemDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get addItemDialogTitle;

  /// No description provided for @editItemDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Item'**
  String get editItemDialogTitle;

  /// No description provided for @itemNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get itemNameLabel;

  /// No description provided for @itemQtyLabel.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get itemQtyLabel;

  /// No description provided for @itemPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Unit Price (Rp)'**
  String get itemPriceLabel;

  /// No description provided for @deleteItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get deleteItemTooltip;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get saving;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @saveExpense.
  ///
  /// In en, this message translates to:
  /// **'Save Expense'**
  String get saveExpense;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save: {error}'**
  String saveFailed(String error);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile & Settings'**
  String get profileTitle;

  /// No description provided for @totalRecordsLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Records'**
  String get totalRecordsLabel;

  /// No description provided for @recordCount.
  ///
  /// In en, this message translates to:
  /// **'{count} records'**
  String recordCount(int count);

  /// No description provided for @thisMonthShort.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get thisMonthShort;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Language'**
  String get appearanceSection;

  /// No description provided for @appThemeLabel.
  ///
  /// In en, this message translates to:
  /// **'App Theme'**
  String get appThemeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @financeDataSection.
  ///
  /// In en, this message translates to:
  /// **'Finance & Data'**
  String get financeDataSection;

  /// No description provided for @monthlyBudgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget'**
  String get monthlyBudgetTitle;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @budgetDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget'**
  String get budgetDialogTitle;

  /// No description provided for @budgetDialogDesc.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly spending limit to track your budget progress.'**
  String get budgetDialogDesc;

  /// No description provided for @budgetDialogFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly Limit (Rp)'**
  String get budgetDialogFieldLabel;

  /// No description provided for @budgetDialogFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 3000000'**
  String get budgetDialogFieldHint;

  /// No description provided for @exportCsvTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Report (CSV)'**
  String get exportCsvTitle;

  /// No description provided for @exportCsvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save or copy data for Excel/Sheets'**
  String get exportCsvSubtitle;

  /// No description provided for @exportThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month\'s Transactions'**
  String get exportThisMonth;

  /// No description provided for @exportAllTransactions.
  ///
  /// In en, this message translates to:
  /// **'All Transactions'**
  String get exportAllTransactions;

  /// No description provided for @exportEmpty.
  ///
  /// In en, this message translates to:
  /// **'No transactions to export ({scope}).'**
  String exportEmpty(String scope);

  /// No description provided for @exportReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'CSV Report Ready'**
  String get exportReadyTitle;

  /// No description provided for @exportReadyBody.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} transactions ({scope}) to CSV.'**
  String exportReadyBody(int count, String scope);

  /// No description provided for @copyCsvButton.
  ///
  /// In en, this message translates to:
  /// **'Copy CSV'**
  String get copyCsvButton;

  /// No description provided for @csvCopied.
  ///
  /// In en, this message translates to:
  /// **'CSV copied to clipboard! Ready to paste into Excel/Sheets.'**
  String get csvCopied;

  /// No description provided for @syncCloudTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloud Sync'**
  String get syncCloudTitle;

  /// No description provided for @syncingData.
  ///
  /// In en, this message translates to:
  /// **'Syncing data...'**
  String get syncingData;

  /// No description provided for @allTransactionsSynced.
  ///
  /// In en, this message translates to:
  /// **'All transactions synced'**
  String get allTransactionsSynced;

  /// No description provided for @accountSection.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSection;

  /// No description provided for @logoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logoutTitle;

  /// No description provided for @logoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of your Google account'**
  String get logoutSubtitle;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Log Out?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your synced data stays safely stored in the cloud and will load again when you sign back in.'**
  String get logoutConfirmBody;

  /// No description provided for @csvHeaderRow.
  ///
  /// In en, this message translates to:
  /// **'Date,Place/Expense,Category,Amount (Rp),Items,Notes,Source'**
  String get csvHeaderRow;

  /// No description provided for @csvSourceAi.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get csvSourceAi;

  /// No description provided for @csvSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get csvSourceManual;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
