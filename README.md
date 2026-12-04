# PunchIt: Restaurant Order Punching App

MAD (Mobile Application Development) group project.
Employee ID + PIN se login, Dine-in / Takeaway, table select, menu se items punch, toppings + comment, kitchen queue, payment (Cash / Card) aur receipt.
**Manager / Owner Panel** se restaurant khud apna menu, prices, toppings, tax (Cash / Card alag), stations, tables aur staff set karta hai, aur daily report dekhta hai. Kuch bhi code mein hard-coded nahi.

- **🎨 Figma Prototype:** [PunchIt — Restaurant POS Prototype](https://www.figma.com/design/9FR4QHRafelroeX5xowQky/PunchIt-%E2%80%94-Restaurant-POS-Prototype?node-id=4-9&t=f21O1SKP7F0Lviyu-1)
- **Frontend:** Flutter (Dart), Android Studio
- **Backend:** Node.js + Express (Phase 2)
- **Database:** MySQL (`database/schema.sql`)

---

## Project structure

```
punchit/
├── README.md               <- yeh guide
├── app/                    <- Flutter project (Android Studio mein yahi folder kholna hai)
│   ├── lib/
│   │   ├── main.dart       <- Providers + theme
│   │   ├── core/           <- theme (Figma colors), bill calculator
│   │   ├── models/         <- saare models
│   │   ├── data/           <- repository interface + mock data
│   │   ├── providers/      <- current order ki state
│   │   ├── widgets/        <- Figma ke common widgets (ui_kit), order card
│   │   └── screens/        <- server, kitchen/ aur admin/ screens
│   └── test/               <- widget tests
├── firestore.rules         <- Firestore security rules (console mein paste karni hain)
├── database/
│   └── schema.sql          <- poora MySQL schema + sample data
└── backend/
    └── README.md           <- Phase 2 (API endpoints)
```

## App chalana

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```

### Phone ke liye APK

```bash
cd app
flutter build apk --release --split-per-abi
```

Har processor ke liye alag, chhoti APK banti hai. Aaj kal ke phones ke liye `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` install karein.

### Logo, app icon aur launch screen

Logo files `app/assets/branding/` mein hain. Icon ya logo badlein to yeh dobara chalayein (settings `pubspec.yaml` mein hain):

```bash
cd app
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

### Speed

- Startup: Firebase pehle wala anonymous session wapas use karti hai, aur workspace pehle phone ke cache se khulta hai; server ka data baad mein aa jata hai.
- `flutter test test/perf_benchmark_test.dart` workspace JSON (50, 300, 1000 orders) aur menu rebuild ke numbers print karta hai.

### Data aur sync (Firebase Firestore)

- **Firebase laga ho to:** saare phones ek hi Firestore database use karte hain. Server ke phone se order lagao, kitchen ke phone par foran aa jata hai. Login screen par **"Live sync · Firebase"** likha aata hai.
- **Firebase na ho ya internet na mile to:** app phone ka apna data (`shared_preferences`) use karti hai aur **"Demo mode · Offline"** dikhati hai. Is mode mein har phone ka data alag hai.
- Har change Firestore **transaction** mein hota hai: taaza data parho, rule check karo, phir likho. Is liye do phone ek saath ek hi table par order nahi laga sakte, aur order number nahi takrate.
- Poora data ek document (`punchit/state`) mein hai. Ek document ki limit 1 MB hai, yani taqreeban 1000 orders. Demo ke baad Settings mein "Reset demo data" dabao, ye sab phones par lagta hai.

**Firebase setup (ek dafa):**

1. [console.firebase.google.com](https://console.firebase.google.com) par project banao, phir Build -> Firestore Database -> Create database (location `asia-south1`).
2. Build -> **Authentication** -> Get started -> **Sign-in method** -> **Anonymous** ON karo. App start hote hi khud anonymous sign-in karti hai; ye band ho to app Firestore se connect nahi hogi.
3. Firestore -> **Rules** tab mein repo ki `firestore.rules` file ka text paste kar ke Publish karo.
4. `app` folder mein:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Ye `lib/firebase_options.dart` ko asli settings se badal deti hai. Phir `flutter run`.
5. Pehli dafa app chalne pe demo data khud ban jata hai.

> Rules sirf signed-in users ko data dete hain (`request.auth != null`). App har phone par Firebase **anonymous** sign-in karti hai, staff ka login PIN se hi hota hai. Yani bahar se bina app ke koi data nahi parh sakta, lekin jis ke paas app ho wo poora `punchit/state` parh/likh sakta hai, aur staff PIN bhi isi document mein hain. Asli restaurant ke liye har staff ka apna Firebase account aur PIN hash lagana zaroori hai.

**Security limitations (demo)**

- Saara data ek hi document (`punchit/state`) mein hai, is liye Firestore rules ye farq nahi kar sakte ke kaunsa staff kya badle. Role checks (kitchen status, admin screens) sirf app ke andar hain.
- Har phone **anonymous** sign-in karta hai; Firebase ko pata nahi ke phone pe kaunsa staff login hai.
- Staff PINs plain text mein isi document mein save hain.
- Production plan: har staff ka apna Firebase Auth account (role custom claim ke saath), PIN hash, har order ka alag document, aur role-based Firestore rules.

---

## Screens (Figma ke mutabiq)

**Server**

| File | Kaam |
|---|---|
| `screens/login_screen.dart` | Employee ID + 4-digit PIN. Role ke hisaab se Server / Kitchen / Manager screen |
| `screens/order_type_screen.dart` | Server Home: active orders, free tables, Dine-in / Takeaway, "On your floor" |
| `screens/choose_table_screen.dart` | Hall -> Table (free / occupied / bill) -> Server |
| `screens/menu_screen.dart` | Take an order: category pills, search, items, quick add (+) |
| `screens/item_options_screen.dart` | Make it their way: Crust (required), Extra Toppings (max 5), quick notes, comment, qty |
| `screens/order_summary_screen.dart` | Review order: edit, qty +/-, swipe to delete, Cash vs Card estimate, takeaway customer, Send to kitchen |
| `screens/order_sent_screen.dart` | "The kitchen has it." + what happens next |
| `screens/your_orders_screen.dart` | Active (payment baqi) aur History (paid) orders |
| `screens/order_detail_screen.dart` | Order ke KOTs aur items: Add items (add-on), Void, Cancel order, Collect payment |
| `screens/collect_payment_screen.dart` | Payment method, cash received + change, ya card reference |
| `screens/payment_complete_screen.dart` | Receipt (restaurant naam, tax, footer). Table free ho jati hai |
| `screens/server_nav.dart` | Server bottom bar: Home, Orders, Tables, Sign out |

**Kitchen**

| File | Kaam |
|---|---|
| `screens/kitchen/kitchen_queue_screen.dart` | Har KOT alag ticket: Start preparing -> Mark ready -> Served. ADD-ON, VOID aur CANCELLED (Dismiss) badges |

**Manager / Owner**

| File | Kaam |
|---|---|
| `screens/admin/admin_home_screen.dart` | Restaurant overview: aaj ki sales, orders in progress, staff on shift, Take order |
| `screens/admin/products_screen.dart` | Manage menu: All / Unavailable, search, category filter, **available ON/OFF switch** |
| `screens/admin/product_form_screen.dart` | Naam, price, category, station override, toppings groups |
| `screens/admin/staff_screen.dart` | Staff & access: team members, role permissions, add / edit, PIN reset, active / inactive |
| `screens/admin/daily_report_screen.dart` | Total sales, sales through the day (chart), payment breakdown, tables occupied |
| `screens/admin/order_history_screen.dart` | Completed (paid) orders |
| `screens/admin/restaurant_settings_screen.dart` | Settings hub: halls & tables, stations, tax, categories, toppings |
| `screens/admin/categories_screen.dart` | Category add/edit/delete, station (printer) link, menu order |
| `screens/admin/modifier_groups_screen.dart` | Topping groups, ek/multiple select, required, options + extra price, drag to reorder |
| `screens/admin/tax_settings_screen.dart` | Payment methods ka tax %, service charge, restaurant naam, bill footer |
| `screens/admin/stations_screen.dart` | Kitchen stations, Item vs Cut Table, printer IP/port |
| `screens/admin/floor_screen.dart` | Halls aur tables (number, seats) |
| `screens/admin/manager_nav.dart` | Manager bottom bar: Home, Menu, Reports, Settings |

**Baqi files**

| File | Kaam |
|---|---|
| `core/app_theme.dart` | Figma colors, theme, `rs()` aur date/time format |
| `core/bill_calculator.dart` | Tax / service charge ka formula (ek hi jagah) |
| `widgets/ui_kit.dart` | Figma widgets: header, buttons, cards, pills, banners, bottom nav |
| `widgets/order_card.dart` | Order card (server, kitchen, history) |
| `widgets/cart_line.dart` | Cart ki line (Review aur menu ka "Current order" panel) |
| `widgets/approval_dialog.dart` | Void/cancel ke liye manager ya owner ka ID + PIN aur wajah |
| `widgets/admin_widgets.dart` | Panel ke common dialogs, validators |
| `data/pos_repository.dart` | Interface: screens sirf isse data lete hain |
| `data/mock_pos_repository.dart` | Dummy data (wohi jo `schema.sql` mein hai) + demo orders, saare rules yahin hain |
| `data/firestore_pos_repository.dart` | Firestore sync: har change transaction mein, listener se baqi phones update |
| `data/local_store.dart` | Phone mein data save (`shared_preferences`) |
| `firebase_options.dart` | `flutterfire configure` se banti hai (abhi placeholder) |
| `providers/order_provider.dart` | Current order ki state (cart, table, server) |
| `models/models.dart` | Saare models (`PlacedOrder` bhi) + `fromJson` |

---

## Demo login (PIN sab ka `1234`)

| ID | Kaun | Kahan jata hai |
|---|---|---|
| `S101`, `S102`, `S103` | Servers | Server Home |
| `K101` | Kitchen | Kitchen queue |
| `M201` | Manager (Zain) | Restaurant overview |
| `O301` | Owner | Restaurant overview |

## Demo flows

**Server:** Login -> Dine-in -> table + server -> items (toppings + comment) -> Review order (Cash / Card total) -> Send to kitchen -> Your orders -> Collect payment -> receipt. Table occupied ho kar payment ke baad free ho jati hai.

**Kitchen:** `K101` -> order pe "Mark ready" -> Ready tab -> "Mark served". Server ki orders list mein status update ho jata hai.

**Owner (demo mein yeh zaroor dikhana):**
1. `O301` se login -> **Menu** -> "Fries" ka switch OFF -> logout
2. `S101` se login -> menu mein Fries "Not available" dikhega
3. Owner -> **Settings** -> Tax & payments -> Card tax badlo -> Review order aur Collect payment mein naya total
4. Owner -> **Menu** -> Add a product (price + toppings group) -> server ke menu mein foran aa jata hai
5. Payment ke baad Owner -> **Reports** mein sales aur payment breakdown

## Rules jo app khud enforce karti hai (viva points)

- Category mein products hain to delete nahi hogi
- Hall mein tables hain to delete nahi hoga; occupied table delete nahi hogi
- Occupied table pe naya order nahi lagta
- Staff delete nahi hota, sirf **inactive** (purane orders mein naam chahiye). Inactive login nahi kar sakta
- Kam az kam 1 active Manager/Owner aur 1 active payment method hamesha rehna chahiye
- Station delete ho to us ki categories "sirf Cut Table" pe chali jati hain (DB mein `ON DELETE SET NULL`)
- Cash payment total se kam ho to record nahi hoti; ek order ki payment do baar nahi hoti
- Add-on sirf active order pe: naya KOT (#2, #3...) sirf naye items ka; paid ya cancelled order pe nahi
- Void aur cancel sirf active manager/owner ki approval se, wajah zaroori; paid order pe nahi. Aakhri item void nahi hota (poora order cancel karo)
- Voided items aur cancelled orders bill aur sales se bahar, daily report mein alag dikhte hain
- Tax rate bill pe **snapshot** hota hai (`orders.tax_percent`), baad mein rate badle to purane bills same rahein

---

## Responsive Desktop & Mobile Support

- **Android / iOS:** app hamesha poori screen use karti hai, portrait aur landscape dono mein. Landscape mein login aur payment do columns mein, menu mein zyada columns aur cart side panel, kitchen tickets 2–3 columns mein.
- **Web / desktop:** window 500–900 px ho to app 480 px phone frame mein, 900 px se zyada ho to 1400 px card mein dikhti hai. Andar ki screens frame ka size dekhti hain, window ka nahi.
- Layout faisle `core/layout.dart` (`isWide`, `isLandscape`, `columnsFor`) se hote hain, jo screen ko milne wali jagah (LayoutBuilder) dekhte hain.
