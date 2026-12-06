// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'Expense AI Tracker';

  @override
  String greetingUser(String name) {
    return 'Halo, $name';
  }

  @override
  String get defaultUserName => 'Pengguna';

  @override
  String get loginTagline =>
      'Catat pengeluaran lebih praktis dari foto struk, nota, atau teks dengan bantuan AI';

  @override
  String get continueWithGoogle => 'Lanjutkan dengan Google';

  @override
  String get processing => 'Memproses...';

  @override
  String get loginCanceled => 'Login dengan Google dibatalkan.';

  @override
  String get loginNetworkError =>
      'Gagal masuk dengan Google. Periksa koneksi internet kamu.';

  @override
  String get loginGenericError =>
      'Terjadi kendala saat login. Coba lagi beberapa saat lagi.';

  @override
  String get categoryFood => 'Makanan & Minuman';

  @override
  String get categoryGroceries => 'Belanja Harian';

  @override
  String get categoryTransport => 'Transportasi';

  @override
  String get categoryBills => 'Tagihan & Utilitas';

  @override
  String get categoryHealth => 'Kesehatan';

  @override
  String get categoryEntertainment => 'Hiburan';

  @override
  String get categoryOther => 'Lainnya';

  @override
  String get periodThisMonth => 'Bulan Ini';

  @override
  String get periodLastMonth => 'Bulan Lalu';

  @override
  String get periodLast7Days => '7 Hari Terakhir';

  @override
  String get periodToday => 'Hari Ini';

  @override
  String get periodAll => 'Semua Waktu';

  @override
  String get periodPickRange => 'Pilih Rentang Tanggal...';

  @override
  String periodTitleThisMonth(String month) {
    return 'Bulan Ini ($month)';
  }

  @override
  String periodTitleLastMonth(String month) {
    return 'Bulan Lalu ($month)';
  }

  @override
  String get periodTitleLast7Days => '7 Hari Terakhir';

  @override
  String get periodTitleToday => 'Pengeluaran Hari Ini';

  @override
  String get periodTitleAll => 'Semua Pengeluaran';

  @override
  String periodTitleCustom(String start, String end) {
    return '$start - $end';
  }

  @override
  String get periodSelectTooltip => 'Pilih Periode';

  @override
  String get searchTooltip => 'Cari & Filter Kategori';

  @override
  String get searchHint => 'Cari tempat, barang di struk, atau catatan...';

  @override
  String get allCategories => 'Semua Kategori';

  @override
  String get profileTooltip => 'Profil & Pengaturan';

  @override
  String get chartToggleOpen => 'Grafik Kategori';

  @override
  String get chartToggleClose => 'Tutup Grafik';

  @override
  String get chartTitle => 'Pengeluaran per Kategori';

  @override
  String transactionCount(int count) {
    return '$count Transaksi';
  }

  @override
  String get allSynced => 'Semua tersinkron';

  @override
  String pendingSyncCount(int count) {
    return '$count menunggu sync';
  }

  @override
  String get syncedLabel => 'Tersinkron';

  @override
  String get offlineLabel => 'Offline';

  @override
  String get syncedTooltip => 'Tersinkron ke Cloud';

  @override
  String get offlineTooltip => 'Belum tersinkron (Offline)';

  @override
  String get syncCompleted => 'Sinkronisasi Cloud selesai';

  @override
  String budgetThisMonth(String percent) {
    return 'Budget Bulan Ini: $percent%';
  }

  @override
  String budgetRemaining(String amount) {
    return 'Sisa $amount';
  }

  @override
  String budgetOver(String amount) {
    return 'Lewat $amount!';
  }

  @override
  String get emptyTransactions =>
      'Belum ada pengeluaran.\nTap + Catat di bawah untuk mulai!';

  @override
  String get emptyPeriodTransactions => 'Tidak ada transaksi pada filter ini.';

  @override
  String get addFabLabel => 'Catat';

  @override
  String get addExpenseSheetTitle => 'Catat Pengeluaran';

  @override
  String get scanReceiptTitle => 'Scan Foto Struk / Nota (AI)';

  @override
  String get scanReceiptSubtitle =>
      'Baca item & harga otomatis dari kamera atau galeri';

  @override
  String get quickTextAiTitle => 'Ketik Cepat (AI)';

  @override
  String get quickTextAiSubtitle =>
      'Contoh: \"Makan nasi padang 28rb dan es teh 5rb\"';

  @override
  String get manualFormTitle => 'Catat Manual';

  @override
  String get manualFormSubtitle => 'Isi tempat, kategori, dan nominal sendiri';

  @override
  String get quickTextDialogTitle => 'Ketik Cepat dengan AI';

  @override
  String get quickTextDialogDesc =>
      'Tulis pengeluaranmu dengan kalimat biasa, AI akan memecah item & kategorinya otomatis.';

  @override
  String get quickTextDialogHint =>
      'Contoh: Makan siang nasi padang 28rb dan es teh 5rb di RM Sederhana';

  @override
  String get processWithAi => 'Proses';

  @override
  String get cancel => 'Batal';

  @override
  String get save => 'Simpan';

  @override
  String get close => 'Tutup';

  @override
  String get reset => 'Reset';

  @override
  String get delete => 'Hapus';

  @override
  String get aiProcessingTitle => 'AI sedang memproses...';

  @override
  String get aiProcessingSubtitle => 'Membaca item, tanggal & total harga';

  @override
  String scanFailed(String error) {
    return 'Gagal memindai struk: $error';
  }

  @override
  String quickTextFailed(String error) {
    return 'Gagal memproses teks: $error';
  }

  @override
  String get receiptPhotoLabel => 'Foto Struk';

  @override
  String get notesLabel => 'Catatan';

  @override
  String itemsDetailLabel(int count) {
    return 'Rincian Item ($count)';
  }

  @override
  String get editExpense => 'Edit Transaksi';

  @override
  String get deleteConfirmTitle => 'Hapus Transaksi?';

  @override
  String deleteConfirmBody(String merchant, String amount) {
    return 'Yakin mau hapus \"$merchant\" ($amount)?';
  }

  @override
  String expenseDeleted(String merchant) {
    return '\"$merchant\" dihapus';
  }

  @override
  String get undoDelete => 'Batal Hapus';

  @override
  String get formTitleEdit => 'Edit Pengeluaran';

  @override
  String get formTitleReviewAi => 'Cek Hasil AI';

  @override
  String get formTitleNew => 'Catat Pengeluaran';

  @override
  String get aiExtractedBanner =>
      'Diisi otomatis oleh AI. Periksa dan ubah detail di bawah jika perlu.';

  @override
  String get zoomReceipt => 'Perbesar Struk';

  @override
  String get merchantFieldLabel => 'Tempat / Keperluan';

  @override
  String get fieldRequired => 'Wajib diisi';

  @override
  String get amountFieldLabel => 'Total Pengeluaran (Rp)';

  @override
  String get amountRequired => 'Nominal wajib diisi';

  @override
  String get amountInvalid => 'Masukkan nominal yang valid';

  @override
  String get categoryFieldLabel => 'Kategori';

  @override
  String get dateFieldLabel => 'Tanggal';

  @override
  String get notesFieldLabel => 'Catatan (opsional)';

  @override
  String get itemsSectionTitle => 'Rincian Item';

  @override
  String get addItem => 'Tambah';

  @override
  String get emptyItemsHint =>
      'Belum ada rincian item. Tap \"+ Tambah\" untuk menambah daftar barang.';

  @override
  String get addItemDialogTitle => 'Tambah Item';

  @override
  String get editItemDialogTitle => 'Edit Item';

  @override
  String get itemNameLabel => 'Nama Barang';

  @override
  String get itemQtyLabel => 'Jumlah';

  @override
  String get itemPriceLabel => 'Harga Satuan (Rp)';

  @override
  String get deleteItemTooltip => 'Hapus item';

  @override
  String get saving => 'Menyimpan...';

  @override
  String get saveChanges => 'Simpan Perubahan';

  @override
  String get saveExpense => 'Simpan Pengeluaran';

  @override
  String saveFailed(String error) {
    return 'Gagal menyimpan: $error';
  }

  @override
  String get profileTitle => 'Profil & Pengaturan';

  @override
  String get totalRecordsLabel => 'Total Catatan';

  @override
  String recordCount(int count) {
    return '$count catatan';
  }

  @override
  String get thisMonthShort => 'Bulan Ini';

  @override
  String get appearanceSection => 'Tampilan & Bahasa';

  @override
  String get appThemeLabel => 'Tema Aplikasi';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Terang';

  @override
  String get themeDark => 'Gelap';

  @override
  String get languageLabel => 'Bahasa';

  @override
  String get financeDataSection => 'Keuangan & Data';

  @override
  String get monthlyBudgetTitle => 'Budget Bulanan';

  @override
  String get notSet => 'Belum diatur';

  @override
  String get budgetDialogTitle => 'Target Budget Bulanan';

  @override
  String get budgetDialogDesc =>
      'Atur batas pengeluaran bulanan untuk memantau pemakaian anggaranmu.';

  @override
  String get budgetDialogFieldLabel => 'Batas per Bulan (Rp)';

  @override
  String get budgetDialogFieldHint => 'Contoh: 3000000';

  @override
  String get exportCsvTitle => 'Ekspor Laporan (CSV)';

  @override
  String get exportCsvSubtitle => 'Simpan atau salin data ke Excel/Sheets';

  @override
  String get exportThisMonth => 'Transaksi Bulan Ini';

  @override
  String get exportAllTransactions => 'Semua Transaksi';

  @override
  String exportEmpty(String scope) {
    return 'Tidak ada transaksi untuk diekspor ($scope).';
  }

  @override
  String get exportReadyTitle => 'Laporan CSV Siap';

  @override
  String exportReadyBody(int count, String scope) {
    return 'Berhasil ekspor $count transaksi ($scope) ke CSV.';
  }

  @override
  String get copyCsvButton => 'Salin CSV';

  @override
  String get csvCopied => 'Data CSV disalin! Langsung paste ke Excel/Sheets.';

  @override
  String get syncCloudTitle => 'Sinkronisasi Cloud';

  @override
  String get syncingData => 'Menyinkronkan data...';

  @override
  String get allTransactionsSynced => 'Semua transaksi tersinkron';

  @override
  String get accountSection => 'Akun';

  @override
  String get logoutTitle => 'Keluar';

  @override
  String get logoutSubtitle => 'Keluar dari akun Google kamu';

  @override
  String get logoutConfirmTitle => 'Keluar dari Akun?';

  @override
  String get logoutConfirmBody =>
      'Data yang sudah tersinkron tetap aman di Cloud dan akan muncul lagi saat kamu login kembali.';

  @override
  String get csvHeaderRow =>
      'Tanggal,Tempat/Keperluan,Kategori,Nominal (Rp),Rincian Barang,Catatan,Sumber';

  @override
  String get csvSourceAi => 'AI';

  @override
  String get csvSourceManual => 'Manual';
}
