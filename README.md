<div align="center">

<img src="app/assets/branding/logo.png" alt="PunchIt logo" width="120">

# PunchIt

**Restaurant order punching app — from the table to the kitchen to the bill, live on every staff phone.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Cloud_Firestore-live_sync-FFCA28?logo=firebase&logoColor=black)
![Android](https://img.shields.io/badge/Android-phone_%26_tablet-3DDC84?logo=android&logoColor=white)
![Tests](https://img.shields.io/badge/tests-359_passing-047857)
![Version](https://img.shields.io/badge/version-2.0-047857)

[SaaS](#punchit-as-a-saas) · [Features](#main-features) · [Screenshots](#screenshots) · [Install](#install-the-app-android) · [Demo accounts](#demo-accounts) · [Run from source](#run-from-source) · [Tests](#tests) · [Team](#team-and-contributions)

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
| **Privacy** | [Privacy policy](https://zainkhan-bit.github.io/punchit/privacy.html) · [Delete your account](https://zainkhan-bit.github.io/punchit/delete-account.html) |

Floor staff punch dine-in and takeaway orders on their phones. The kitchen sees each order as a ticket the moment it is sent. Managers control the menu, tables, tax, staff and reports from inside the app — nothing is hard-coded.

## Highlights

| | |
| --- | --- |
| 🏢 **Many restaurants, one app** | Each restaurant signs up, gets approved and works on its own isolated data |
| ⚡ **Live on every phone** | Cloud Firestore sync — an order sent on one phone appears in the kitchen at once |
| 🍕 **Sizes with their own price** | Small / Medium / Large pizza, Regular / Large fries; the server must pick one |
| 🧾 **Kitchen tickets (KOT)** | Every send, add-on, void and cancel reaches the kitchen as its own ticket |
| 🔒 **No double work** | An order open on one phone is locked on the others; two phones cannot take the same table |
| 🪑 **Tables full? Still take the order** | Send it as *Table waiting* and assign a table when one frees up |
| 👀 **Who is signed in** | Managers and owners see every signed-in staff member and device, live |
| 📶 **Network alerts** | A banner on top of every screen when the internet drops or an order is stuck sending |
| 📊 **Reports** | Daily and monthly sales, top items, sales by server, voids and cancellations |

## What's new

**v2.2 — fits every screen:** the layout adjusts by itself for phone, phone on its side, tablet and desktop. On a phone turned sideways (short screen) headers, buttons, cards, text and the bottom bar become compact, the home screen splits into two columns and the admin dashboard into a grid, so nothing looks oversized.

**v2.1 — sizes:** products can be sold in sizes, each with its own price (Pizza Small / Medium / Large, Fries Regular / Large). The menu shows *from Rs …*, the server must pick a size, and the size shows on the cart, kitchen ticket, receipt and reports. Managers turn it on per product: **Sold in sizes**.

### v2.0 — PunchIt as a SaaS

- **Restaurant owners sign up with their e-mail** and register their restaurant; it waits for approval
- **Platform panel** for the app owner: approve or reject, suspend, reactivate, extend access, change plan, private notes, history
- **Plans and trial:** 14-day free trial, then Basic or Pro; access ends by itself on the end date
- **Staff devices** are linked to one restaurant with a one-time code; staff then sign in with their PIN
- **Every restaurant's data is isolated** by Firestore security rules, tested in the Firebase emulator
- PINs are stored hashed

Earlier in v1.1: English-only app, *Signed in now* list, network banner.

## PunchIt as a SaaS

PunchIt runs many restaurants from one app. There are three kinds of account:

| Account | Signs in with | Can do |
| --- | --- | --- |
| **Platform owner** (you) | E-mail + password, listed in `platform_admins` | See every restaurant; approve, reject, suspend, reactivate; extend access; change plan; private notes; history. Cannot read a restaurant's menu, orders or sales. |
| **Restaurant owner** | E-mail + password | Register one restaurant; once approved, run it as Owner (staff, menu, tables, tax, reports); link and remove staff devices; see plan and days left |
| **Staff device** | Linked once with a code from the owner | Staff sign in with employee ID + PIN; only that restaurant's data |

**How a restaurant joins**

1. Owner opens the app → **Register a new restaurant** → e-mail and password → restaurant name, phone, city and a 4-digit PIN (their employee ID is `O001`).
2. The restaurant is **pending**. The platform owner sees it in the platform panel and taps **Approve** → 14-day trial starts.
3. The owner's screen opens the app by itself. Owner → **Subscription & devices** → **Link a device** shows a restaurant code and a 6-digit code (valid 10 minutes, works once).
4. On a staff phone: **Link this device** → enter both codes → staff sign in with their PIN.
5. The owner can delete the restaurant and account any time: Subscription & devices → **Delete restaurant and account** (restaurant code + password).
6. Before the end date the owner sees a warning; the platform owner taps **Extend 30 days** or **Extend 1 year** after payment. If access ends or the restaurant is suspended, every phone of that restaurant shows why instead of the app. Its data is kept.

| Plan | Devices | Price (set in `app/lib/saas/saas_models.dart`) |
| --- | --- | --- |
| Trial | 3 | Free for 14 days |
| Basic | 5 | Rs 2,999 / month |
| Pro | 20 | Rs 5,999 / month |

Payments are collected outside the app (bank transfer, JazzCash, Easypaisa); the platform owner records them by extending access.

**Firestore layout**

```
platform_admins/{uid}              the platform owner (added by hand in the console)
owners/{uid}                       which restaurant an owner account owns
tenants/{code}                     restaurant: status, plan, access date, usage numbers
tenants/{code}/state/main          the restaurant's workspace: menu, staff, orders
tenants/{code}/devices/{uid}       linked staff devices
tenants/{code}/link_codes/{code}   one-time device link codes
tenants/{code}/events/{id}         history: sign-up, approval, plan changes, suspensions
device_links/{uid}                 which restaurant a staff device belongs to
platform_notes/{code}              the platform owner's private notes
```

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
- Menu by category or search; sizes with their own price (e.g. pizza Small / Medium / Large), required crust, optional toppings, kitchen note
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
- Products (one price or sizes with their own prices), categories, topping groups, kitchen stations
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
| <img src="docs/screenshots/04-menu.png" width="230" alt="Menu with live current order"> | <img src="docs/screenshots/05-item-options.png" width="230" alt="Size, crust, toppings, notes"> | <img src="docs/screenshots/06-review.png" width="230" alt="Review with Cash / Card totals"> |
| Menu with live current order | Size, crust, toppings, notes | Review with Cash / Card totals |
| <img src="docs/screenshots/07-kitchen.png" width="230" alt="Kitchen queue"> | <img src="docs/screenshots/08-order-detail.png" width="230" alt="Order detail: KOTs, void, add items"> | <img src="docs/screenshots/09-approval.png" width="230" alt="Manager approval for a void"> |
| Kitchen queue | Order detail: KOTs, void, add items | Manager approval for a void |
| <img src="docs/screenshots/10-payment.png" width="230" alt="Collect payment"> | <img src="docs/screenshots/11-receipt.png" width="230" alt="Receipt"> | <img src="docs/screenshots/12-admin.png" width="230" alt="Manager home with *Signed in now*"> |
| Collect payment | Receipt | Manager home with *Signed in now* |
| <img src="docs/screenshots/13-daily-report.png" width="230" alt="Daily report"> | <img src="docs/screenshots/14-monthly-report.png" width="230" alt="Monthly report"> | <img src="docs/screenshots/16-network-banner.png" width="230" alt="Network banner: order stuck sending"> |
| Daily report | Monthly report | Network banner: order stuck sending |

**SaaS screens**

| | | |
| :---: | :---: | :---: |
| <img src="docs/screenshots/17-saas-welcome.png" width="230" alt="Welcome"> | <img src="docs/screenshots/18-saas-register.png" width="230" alt="Register"> | <img src="docs/screenshots/19-saas-waiting.png" width="230" alt="Waiting for approval"> |
| Welcome: owner or staff device | Register a restaurant | Waiting for approval |
| <img src="docs/screenshots/20-platform-console.png" width="230" alt="Platform panel"> | <img src="docs/screenshots/21-platform-restaurant.png" width="230" alt="Restaurant detail"> | <img src="docs/screenshots/22-saas-subscription.png" width="230" alt="Subscription and devices"> |
| Platform panel | Restaurant: approve, extend, suspend | Owner: plan and device link code |

<img src="docs/screenshots/15-landscape.png" width="700" alt="Landscape">

*Landscape: menu with the current order beside it.*

| <img src="docs/screenshots/25-landscape-home.png" width="420" alt="Compact home on a phone on its side"> | <img src="docs/screenshots/28-landscape-admin.png" width="420" alt="Compact admin dashboard"> |
| :---: | :---: |
| Phone on its side: compact home, two columns | Compact admin dashboard grid |

</div>

Screenshots are generated from the app itself: `cd app && flutter test --update-goldens test/screenshots_test.dart`.

## Technologies

| Part | Technology |
| --- | --- |
| App | Flutter, Dart |
| State | Provider |
| Storage and sync | Cloud Firestore (transactions, live listeners, offline cache) |
| Sign-in | Firebase Authentication: e-mail for owners and the platform owner, anonymous linked devices for staff, staff PIN in the app |
| Security | Firestore security rules per restaurant, tested with the Firebase emulator (`firestore-tests/`) |
| Offline demo | `shared_preferences` |
| Tests | `flutter_test`, `fake_cloud_firestore`, `@firebase/rules-unit-testing` |
| Phase 2 (not connected) | Node.js + Express REST API, MySQL (`backend/`, `database/`) |

## Install the app (Android)

1. Open [Releases](https://github.com/zainkhan-bit/punchit/releases) and download `app-arm64-v8a-release.apk` (most phones). Older 32-bit phones: `app-armeabi-v7a-release.apk`.
2. Open the file and allow *Install unknown apps* when asked.
3. If Play Protect warns, tap **Install anyway** (the app is not from the Play Store).
4. Register your restaurant, or link the phone with a code from the owner (see [PunchIt as a SaaS](#punchit-as-a-saas)).

## Demo accounts

**Live app:** each restaurant has its own staff. A new restaurant starts with the owner only (`O001` and the PIN chosen at sign-up), a sample menu and tables; the owner adds managers, servers and kitchen staff in **Staff & access**.

**Offline demo** (`--dart-define=PUNCHIT_DEMO_MODE=true`, debug only) uses these seed accounts:

| ID | Role | PIN |
| --- | --- | --- |
| `S101`, `S102`, `S103` | Server | `1234` |
| `K101` | Kitchen | `1234` |
| `M201` | Manager | `1234` |
| `O301` | Owner | `1234` |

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

### Firebase setup (once)

The repository already points at the team's Firebase project (free Spark plan is enough).

1. [Firebase console](https://console.firebase.google.com) → Build → **Firestore Database** → Create database (if not done).
2. Build → **Authentication** → Sign-in method → turn on **Email/Password** and **Anonymous**.
3. Firestore → **Rules**: paste `firestore.rules` from this repository and **Publish** (or `firebase deploy --only firestore:rules` from the repo root).
4. **Make yourself the platform owner:** register once in the app with your e-mail (you can stop at the restaurant form). In Authentication → Users copy your **User UID**. In Firestore → Start collection `platform_admins` → Document ID = that UID → field `role` (string) = `owner` → Save. Restart the app: you now see the platform panel.
5. Using your own Firebase project instead: `dart pub global activate flutterfire_cli`, then `flutterfire configure` in `app/`, then steps 1–4.

Old single-restaurant data in `punchit/state` is not used any more; the new rules close it.

### Google Play

Everything for the listing (texts, data safety answers, icon, feature graphic, screenshots, reviewer login, testers message) is in [`docs/play-store/`](docs/play-store/README.md). Privacy policy and account deletion pages are in `docs/` and go live with GitHub Pages (Settings → Pages → `main` / `docs`).

Build the upload file once you have a Play developer account:

1. Create the upload key (keep the file and passwords safe and private; without them the app cannot be updated):
   ```bash
   keytool -genkey -v -keystore C:\Users\HP\punchit-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copy `app/android/key.properties.example` to `app/android/key.properties` and fill in the passwords and the `.jks` path. Both files are ignored by git.
3. Build:
   ```bash
   cd app
   flutter build appbundle --release
   # build/app/outputs/bundle/release/app-release.aab
   ```

Without `key.properties` release builds use the debug key, so APKs for friends keep working.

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

351 automated tests cover the server, kitchen and manager flows on both the local and the Firestore repository (validation messages, role checks, add-ons, voids, cancels, waiting orders, order locks, table order, monthly report, persistence, live sync between two devices, signed-in staff, the network banner), the SaaS flows (sign-up, approval, plans and access dates, suspension, device linking and limits, restaurants never sharing data) and every screen in portrait and landscape without overflow.

Security rules run in the Firebase emulator (needs Node.js and Java):

```bash
cd firestore-tests
npm install
npm test        # 14 checks: isolation between restaurants, approval, device links, suspension, expiry
```

## Project structure

```
punchit/
├── app/                         Flutter project (open this in Android Studio)
│   ├── lib/
│   │   ├── main.dart            startup: Firebase and the SaaS root, or the offline demo
│   │   ├── core/                theme, bill calculator, layout helpers, monthly report
│   │   ├── models/              data classes with JSON mapping
│   │   ├── data/                PosRepository interface; local, Firestore and HTTP repositories
│   │   ├── providers/           current order and logged-in staff (Provider)
│   │   ├── saas/                accounts, restaurants, plans, devices, platform panel
│   │   ├── screens/             server screens, kitchen/, admin/
│   │   └── widgets/             reusable UI: cards, cart line, approval dialog, admin guard
│   ├── test/                    unit and widget tests, screenshot generator
│   └── assets/                  Inter font, logo
├── docs/                        website, privacy policy, account deletion page (GitHub Pages)
│   ├── play-store/              Google Play listing kit
│   └── screenshots/             screenshots used here and in the report
├── firestore.rules              Firestore security rules (one restaurant cannot see another)
├── firestore-tests/             rules tests in the Firebase emulator
├── firebase.json                rules deploy and emulator settings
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
- A new restaurant is pending until the platform owner approves it; only the platform owner can change status, plan or access date
- A restaurant's workspace opens only for its owner and its linked devices, only while it is active and before its end date
- A device link code is 6 digits, works once and expires after 10 minutes; the plan limits how many devices can be linked
- One restaurant per owner account; the platform owner cannot read a restaurant's orders or sales
- Deleting a restaurant needs the owner's password and its code; only the owner can delete it

## Security limitations

- Each restaurant's workspace is one Firestore document, so rules decide who may open a restaurant, not which staff member may change what inside it; role checks inside a restaurant run in the app and its rules engine.
- Staff devices sign in **anonymously** and are trusted after linking; staff identity is the in-app PIN. PINs are hashed (SHA-256), but a 4-digit PIN is short, so the device link is the real gate.
- The device limit per plan is checked when the owner creates a link code, not by the rules.
- The Firebase API key in `firebase_options.dart` and `google-services.json` identifies the project and is not a secret; access is controlled by `firestore.rules`.
- Payments are recorded by extending access by hand; there is no payment gateway.
- Production plan: Cloud Functions for billing and server-side checks, one document per order, per-staff accounts with role claims.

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
