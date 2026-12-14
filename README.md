<div align="center">

<img src="app/assets/branding/logo.png" alt="PunchIt logo" width="120">

# PunchIt

**Restaurant order punching app — from the table to the kitchen to the bill, live on every staff phone.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Cloud_Firestore-live_sync-FFCA28?logo=firebase&logoColor=black)
![Android](https://img.shields.io/badge/Android-phone_%26_tablet-3DDC84?logo=android&logoColor=white)
![Tests](https://img.shields.io/badge/tests-307_passing-047857)
![Version](https://img.shields.io/badge/version-1.1-047857)

[Features](#main-features) · [Screenshots](#screenshots) · [Install](#install-the-app-android) · [Demo accounts](#demo-accounts) · [Run from source](#run-from-source) · [Tests](#tests) · [Team](#team-and-contributions)

</div>

---

| | |
| --- | --- |
| **Course** | Mobile Application Development (MAD) — Project 2 |
| **University** | Riphah International University, Islamabad |
| **Instructor** | Sir Usman |
| **Team** | M. Zain Khan (SAP 66157) · Sameer Abdullah (SAP 64860) |
| **Figma** | [PunchIt — Restaurant POS Prototype](https://www.figma.com/design/9FR4QHRafelroeX5xowQky/PunchIt-%E2%80%94-Restaurant-POS-Prototype?node-id=4-9&t=f21O1SKP7F0Lviyu-1) |
| **Download** | Android APK on [GitHub Releases](https://github.com/zainkhan-bit/punchit/releases) (v1.0.0 build coming soon) |

Floor staff punch dine-in and takeaway orders on their phones. The kitchen sees each order as a ticket the moment it is sent. Managers control the menu, tables, tax, staff and reports from inside the app — nothing is hard-coded.

## Highlights

| | |
| --- | --- |
| ⚡ **Live on every phone** | Cloud Firestore sync — an order sent on one phone appears in the kitchen at once |
| 🧾 **Kitchen tickets (KOT)** | Every send, add-on, void and cancel reaches the kitchen as its own ticket |
| 🔒 **No double work** | An order open on one phone is locked on the others; two phones cannot take the same table |
| 🪑 **Tables full? Still take the order** | Send it as *Table waiting* and assign a table when one frees up |
| 👀 **Who is signed in** | Managers and owners see every signed-in staff member and device, live |
| 📶 **Network alerts** | A banner on top of every screen when the internet drops or an order is stuck sending |
| 📊 **Reports** | Daily and monthly sales, top items, sales by server, voids and cancellations |

## What's new in v1.1

- The whole app is in **English** — every message, button and label
- **Signed in now** list on the manager home: who is signed in, on which device, role, code and last activity
- **Network banner**: *No internet connection* and *Order is stuck sending* at the top of every screen
- Full-width cards on the manager home; screenshots refreshed

## Problem and users

On a busy floor, orders written on paper or shouted to the kitchen get lost, add-ons confuse the cooks, and nobody can tell later who approved a void or a cancelled bill. PunchIt fixes that for four roles:

| Role | What they do in PunchIt |
| --- | --- |
| Server | Punch dine-in or takeaway orders, add items later, take payment |
| Kitchen | Work through tickets: New → Preparing → Ready → Served |
| Manager | Approve voids and cancels, manage menu, tables and staff, read reports |
| Owner | Everything a manager does, plus tax, payment methods and settings |

## Main features

**Server**
- Login with employee ID and 4-digit PIN; each role sees only its own screens
- Dine-in (pick a free table) or takeaway (customer name)
- **All tables full?** Send the order anyway as *Table waiting* and assign a table when one frees up
- Menu by category or search; required crust, optional toppings, kitchen note
- Live *Current order* panel shows every item with its options while you punch
- Review with Cash and Card totals (separate tax per method)
- Add items to an open order — they reach the kitchen as a separate **ADD-ON** ticket
- Search orders by number, table, customer or server
- Collect cash (with change) or card (with reference); receipt; table freed

**Kitchen**
- Each send is its own ticket (KOT): New → Preparing → Ready → Served / Handed over
- ADD-ON, VOID and CANCELLED badges; *Table: waiting* for orders without a table
- History of the tickets the signed-in cook completed

**Manager / Owner**
- Void an item (whole or part quantity) or cancel an order with a manager/owner ID, PIN and reason
- **Order lock:** an order open on one phone is read-only on the others; a manager can force unlock
- **Signed in now:** the manager home lists who is signed in on which device, with role, code and last activity
- Products, categories, topping groups, kitchen stations
- Halls and tables, with **drag-to-arrange** table order
- Staff with roles and PINs; tax and payment methods; restaurant settings
- **Daily report** and **monthly report** (sales, average bill, tax, sales by day, top items, sales by server, voids, cancellations)

**Everywhere**
- Live sync across devices (Cloud Firestore) with offline cache
- **Network banner** at the top of every screen: *No internet* when the server cannot be reached, *Order is stuck sending* when a send waits on the network too long
- All messages and labels in English
- Portrait and landscape, phone and tablet layouts

## Screenshots

<div align="center">

| | | |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01-login.png" width="230" alt="Login"> | <img src="docs/screenshots/02-order-type.png" width="230" alt="Server home"> | <img src="docs/screenshots/03-tables.png" width="230" alt="Choose table (or send as waiting)"> |
| Login | Server home | Choose table (or send as waiting) |
| <img src="docs/screenshots/04-menu.png" width="230" alt="Menu with live current order"> | <img src="docs/screenshots/05-item-options.png" width="230" alt="Crust, toppings, notes"> | <img src="docs/screenshots/06-review.png" width="230" alt="Review with Cash / Card totals"> |
| Menu with live current order | Crust, toppings, notes | Review with Cash / Card totals |
| <img src="docs/screenshots/07-kitchen.png" width="230" alt="Kitchen queue"> | <img src="docs/screenshots/08-order-detail.png" width="230" alt="Order detail: KOTs, void, add items"> | <img src="docs/screenshots/09-approval.png" width="230" alt="Manager approval for a void"> |
| Kitchen queue | Order detail: KOTs, void, add items | Manager approval for a void |
| <img src="docs/screenshots/10-payment.png" width="230" alt="Collect payment"> | <img src="docs/screenshots/11-receipt.png" width="230" alt="Receipt"> | <img src="docs/screenshots/12-admin.png" width="230" alt="Manager home with *Signed in now*"> |
| Collect payment | Receipt | Manager home with *Signed in now* |
| <img src="docs/screenshots/13-daily-report.png" width="230" alt="Daily report"> | <img src="docs/screenshots/14-monthly-report.png" width="230" alt="Monthly report"> | <img src="docs/screenshots/16-network-banner.png" width="230" alt="Network banner: order stuck sending"> |
| Daily report | Monthly report | Network banner: order stuck sending |

<img src="docs/screenshots/15-landscape.png" width="700" alt="Landscape">

*Landscape: menu with the current order beside it.*

</div>

Screenshots are generated from the app itself: `cd app && flutter test --update-goldens test/screenshots_test.dart`.

## Technologies

| Part | Technology |
| --- | --- |
| App | Flutter, Dart |
| State | Provider |
| Storage and sync | Cloud Firestore (transactions, live listeners, offline cache) |
| Sign-in | Firebase Authentication (anonymous device session) + staff PIN in the app |
| Offline demo | `shared_preferences` |
| Tests | `flutter_test`, `fake_cloud_firestore` |
| Phase 2 (not connected) | Node.js + Express REST API, MySQL (`backend/`, `database/`) |

## Install the app (Android)

1. Open [Releases](https://github.com/zainkhan-bit/punchit/releases) and download `app-arm64-v8a-release.apk` (most phones). Older 32-bit phones: `app-armeabi-v7a-release.apk`.
2. Open the file and allow *Install unknown apps* when asked.
3. If Play Protect warns, tap **Install anyway** (the app is not from the Play Store).
4. Sign in with a demo account below.

## Demo accounts

Demo seed accounts for testing and the viva — change the PINs before any real use.

| ID | Role | PIN |
| --- | --- | --- |
| `S101`, `S102`, `S103` | Server | `1234` |
| `K101` | Kitchen | `1234` |
| `M201` | Manager | `1234` |
| `O301` | Owner | `1234` |

A new workspace starts with the menu, tables and staff but **no orders**. Owner → Settings → **Reset demo data** clears all orders on every phone.

## Run from source

Requirements: Flutter SDK (stable), Android Studio or VS Code, an Android phone or emulator.

```bash
git clone https://github.com/zainkhan-bit/punchit.git
cd punchit/app          # open this folder in Android Studio
flutter pub get
flutter run
```

Offline demo without Firebase (debug only): `flutter run --dart-define=PUNCHIT_DEMO_MODE=true`.

Build the APKs:

```bash
cd app
flutter build apk --release --split-per-abi
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

### Firebase setup (once, for your own project)

The repository already points at the team's Firebase project. To use your own:

1. [Firebase console](https://console.firebase.google.com): create a project, then Build → Firestore Database → Create database.
2. Build → Authentication → Sign-in method → **Anonymous** → Enable.
3. Firestore → Rules: paste `firestore.rules` from this repository and **Publish**.
4. In `app/`: `dart pub global activate flutterfire_cli` then `flutterfire configure`.
5. `flutter run`. The first launch creates the workspace (menu, tables, staff).

### Icons and splash

Logo files are in `app/assets/branding/`. After changing them:

```bash
cd app
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Tests

```bash
cd app
flutter analyze
flutter test
```

307 automated tests cover the server, kitchen and manager flows on both the local and the Firestore repository: validation messages, role checks, add-ons, voids, cancels, waiting orders, order locks, table order, monthly report, persistence, live sync between two devices, signed-in staff, the network banner, and every screen in portrait and landscape without overflow.

## Project structure

```
punchit/
├── app/                         Flutter project (open this in Android Studio)
│   ├── lib/
│   │   ├── main.dart            startup: Firebase, anonymous sign-in, repository
│   │   ├── core/                theme, bill calculator, layout helpers, monthly report
│   │   ├── models/              data classes with JSON mapping
│   │   ├── data/                PosRepository interface; local, Firestore and HTTP repositories
│   │   ├── providers/           current order and logged-in staff (Provider)
│   │   ├── screens/             server screens, kitchen/, admin/
│   │   └── widgets/             reusable UI: cards, cart line, approval dialog, admin guard
│   ├── test/                    unit and widget tests, screenshot generator
│   └── assets/                  Inter font, logo
├── docs/screenshots/            screenshots used here and in the report
├── firestore.rules              Firestore security rules
├── backend/                     Node.js REST API (Phase 2, not connected)
└── database/schema.sql          MySQL schema (Phase 2)
```

Screens never touch storage directly: they call `PosRepository`. `MockPosRepository` holds every business rule; `FirestorePosRepository` runs the same rules inside a Firestore transaction, so two phones cannot take the same table or pay the same order twice.

## Rules the app enforces (viva points)

- An occupied table cannot take a new order; a waiting order needs a table before payment
- Cash received must cover the total; an order cannot be paid twice; a turned-off payment method is refused
- Items turned off or with removed options cannot be sent; prices come from the current menu
- Add-ons only on open orders, as a new KOT with only the new items
- Voids and cancels need an active manager/owner, a reason, and an unpaid order; the last item cannot be voided
- Voided items and cancelled orders stay out of bills and sales and appear in the reports
- Only kitchen staff and admins change kitchen status; only managers/owners arrange tables or force unlock
- An order open on another device is read-only; the lock expires after 90 s without a heartbeat
- A signed-in device reports every 60 s and drops off the *Signed in now* list after 3 minutes of silence
- Categories with products, halls with tables and occupied tables cannot be deleted
- At least one active manager/owner and one active payment method always remain
- Tax is stored on each paid bill, so later rate changes do not alter old bills

## Security limitations (demo)

- All data is one Firestore document (`punchit/state`), so Firestore rules cannot tell which staff member may change what; role checks run in the app and its rules engine.
- Each device signs in **anonymously**; staff identity is the in-app PIN, and PINs are stored in plain text in that document.
- The Firebase API key in `firebase_options.dart` and `google-services.json` identifies the project and is not a secret; access is controlled by `firestore.rules`.
- Production plan: one Firebase Auth account per staff member with role claims, hashed PINs, one document per order, and role-based rules.

## Team and contributions

Mobile Application Development, Project 2 — Riphah International University, Islamabad. Instructor: **Sir Usman**.

| | M. Zain Khan | Sameer Abdullah |
| --- | --- | --- |
| SAP ID | 66157 | 64860 |
| Main work | First Flutter app; Firebase integration; server flow fixes and tests; role-based access; KOT add-ons, voids and cancels; rotation, logo and speed; waiting orders, order lock, table order, monthly report; English-only app, signed-in staff list and network banner; README and screenshots | Node.js backend and MySQL schema; Emerald Fusion V3 UI redesign; inventory and super-admin screens; tablet layout with Recall Order; order search; kitchen history |

`git shortlog -sne` shows each member's commits (`.mailmap` joins each person's names and e-mails).

## Acknowledgements

| Resource | Used for | Licence |
| --- | --- | --- |
| [Flutter](https://flutter.dev) and Dart | Framework and language | BSD-3-Clause |
| [provider](https://pub.dev/packages/provider) | State management | MIT |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | Local storage in demo mode | BSD-3-Clause |
| [firebase_core](https://pub.dev/packages/firebase_core), [firebase_auth](https://pub.dev/packages/firebase_auth), [cloud_firestore](https://pub.dev/packages/cloud_firestore) | Sign-in, storage, live sync | BSD-3-Clause |
| [fake_cloud_firestore](https://pub.dev/packages/fake_cloud_firestore) | Firestore in tests | Apache-2.0 |
| [flutter_launcher_icons](https://pub.dev/packages/flutter_launcher_icons), [flutter_native_splash](https://pub.dev/packages/flutter_native_splash) | Icon and splash generation | MIT |
| [flutter_lints](https://pub.dev/packages/flutter_lints) | Lint rules | BSD-3-Clause |
| [Inter](https://rsms.me/inter/) typeface | App font | SIL Open Font License 1.1 (`app/assets/fonts/OFL.txt`) |
| Material Icons | Icons | Apache-2.0 |
| Firebase (Google) | Authentication and Cloud Firestore | — |

The PunchIt logo was made for this project. Menu items, tables and staff names in the demo data are invented.
