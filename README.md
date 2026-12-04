# قيد · Qayd

Offline-first accounting and point-of-sale app for small shops. Arabic-first (RTL) with an English toggle, light and dark themes. Flutter: runs on web, Android and iOS.

> All data in the demo is synthetic. No real businesses, people or invoices.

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
MIT. Font: IBM Plex Sans Arabic (SIL OFL 1.1).
