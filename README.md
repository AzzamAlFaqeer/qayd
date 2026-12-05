# قيد · Qayd

Offline-first accounting and point-of-sale app for small shops. Arabic-first (RTL) with an English toggle, light and dark themes. Flutter: runs on web, Android and iOS.

> All data in the demo is synthetic. No real businesses, people or invoices.

**Live demo:** https://azzamalfaqeer.github.io/qayd/

## Features
- Cashier (POS), sales invoices, returns
- Inventory, units, low-stock alerts, stocktake
- Customers and suppliers with statements and aging
- Purchases with weighted-average cost
- Receipt/payment vouchers, expenses, treasury
- Double-entry journal, chart of accounts, trial balance, income statement
- HR: employees, attendance, payroll
- Business insights and next-week sales forecast
- Invoice import: paste or scan text, rule-based parser (Arabic and English) creates purchase lines
- SAR with a configurable secondary currency, configurable VAT
- Demo data: ~3 months of generated operations

## Run
```
flutter pub get
flutter test
flutter run -d chrome
```

## Tests
Ledger tests check that the trial balance sums to zero, the accounting equation holds, stock matches stock moves, and backups round trip.

## License
MIT. Font: Tajawal (SIL OFL 1.1).

## Demo

[Silent demo video (mp4)](docs/qayd-demo.mp4), 4.0 MB. Screen recording of the app with synthetic demo data, not recorded on a physical phone.

Not covered by the video: Google Drive backup (the web demo cannot sign in), Arabic photo OCR (not included), and iOS or Android on a device.

## Screenshots
<p><img src="docs/screens/home_ar.png" width="240"> <img src="docs/screens/cashier_ar.png" width="240"> <img src="docs/screens/insights_ar.png" width="240"></p>
<p><img src="docs/screens/accounting_ar.png" width="240"> <img src="docs/screens/reports_ar.png" width="240"> <img src="docs/screens/home_en.png" width="240"></p>

## Google Drive backup (optional, free)
1. console.cloud.google.com: create a project, enable "Google Drive API".
2. OAuth consent screen: External, add your Google account as a test user, add scope `drive.appdata`.
3. Create OAuth client IDs: Android (package `dev.azzam.qayd`, SHA-1 of your signing key), iOS (bundle id), and a Web client (used as server client ID).
4. Build with `--dart-define=GOOGLE_CLIENT_ID=<ios client id> --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>`.
Backups go to the app's hidden Drive folder only. Without these IDs the app hides the buttons and shows a note.

## Notes and limits
- Invoice import reads pasted text or a PDF text layer. On-device ML Kit OCR has no Arabic model, so Arabic photo OCR is not included; paste text from any OCR tool or use the sample button.
- The iOS CI build is unsigned (no Apple developer account needed). Installing on a device needs your own signing.
- Data is stored on-device (local JSON). Use backup to Google Drive or CSV/PDF export.
- The web demo cannot sign in to Google Drive; use the Android or iOS app for that.
