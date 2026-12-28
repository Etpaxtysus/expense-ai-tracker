# Expense AI Tracker

A personal expense tracking mobile app built with Flutter. Quickly record expenses by scanning receipts, typing natural sentences with AI, or entering transactions manually — offline-first with automatic cloud sync.

![Expense AI Tracker Preview](assets/screenshots/preview.png)

## Features

- **AI Receipt Scanning** — Scan receipts with your camera or gallery and extract merchant, date, items, and totals automatically.
- **Quick AI Text Input** — Type expenses naturally (e.g., *"Coffee 35k at Starbucks"*) and let AI parse the details.
- **Manual Entry & Editing** — Add or edit transactions and individual items anytime with automatic total recalculation.
- **Offline-First & Cloud Sync** — Stored locally with Drift (SQLite) and synced two-way with Cloud Firestore and Firebase Storage.
- **Analytics & Monthly Budget** — View spending breakdowns by category, filter by period or custom date range, and track monthly budget progress.
- **Search, Filter & CSV Export** — Search transactions, filter by category, and export reports directly to your device's Downloads folder.
- **Themes & Languages** — Supports System, Light, and Dark themes, with English and Indonesian localization.

## Screenshots

| Login | Dashboard | AI Receipt Review | Expense Detail | Profile & Settings |
| :---: | :---: | :---: | :---: | :---: |
| <img src="assets/screenshots/login.jpg" width="160" alt="Login" /> | <img src="assets/screenshots/dashboard.jpg" width="160" alt="Dashboard" /> | <img src="assets/screenshots/ai_receipt_review.jpg" width="160" alt="AI Receipt Review" /> | <img src="assets/screenshots/expense_detail.jpg" width="160" alt="Expense Detail" /> | <img src="assets/screenshots/profile_settings.jpg" width="160" alt="Profile and Settings" /> |

## Tech Stack

- **Framework:** Flutter (Material 3, Dart)
- **State & Navigation:** Riverpod, GoRouter
- **Local Database:** Drift (SQLite)
- **Backend & AI:** Firebase Auth (Google Sign-In), Cloud Firestore, Firebase Storage, Firebase AI, Firebase App Check
- **Utilities:** Google ML Kit Document Scanner, `fl_chart`, `flutter_localizations`

## Getting Started

### Prerequisites

- Flutter SDK (Dart `^3.14.0`)
- A Firebase project with **Authentication (Google Sign-In)**, **Cloud Firestore**, **Firebase Storage**, **Firebase AI**, and **App Check** enabled

### Setup

1. **Clone the repository**
   ```bash
   git clone https://github.com/Etpaxtysus/expense-ai-tracker.git
   cd expense-ai-tracker
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure Firebase**

   Firebase configuration files (`lib/firebase_options.dart`, `android/app/google-services.json`, `firebase.json`) are intentionally excluded from version control. Generate your own using the FlutterFire CLI:
   ```bash
   flutterfire configure
   ```

4. **Generate Drift & localization files**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   flutter gen-l10n
   ```

5. **Run the app**
   ```bash
   flutter run --dart-define=APP_CHECK_DEBUG_TOKEN=<your-debug-token>
   ```

### Build Release APK (Android)

Build smaller split APKs per ABI:
```bash
flutter build apk --release --split-per-abi --dart-define=APP_CHECK_DEBUG_TOKEN=<your-debug-token>
```

## License

This project is currently for personal use.
