# PunchIt — Google Play listing kit

Everything Play Console asks for, ready to paste. Files in this folder:

| File | Use in Play Console |
| --- | --- |
| `icon-512.png` | Store listing → App icon (512 × 512) |
| `feature-graphic.png` | Store listing → Feature graphic (1024 × 500) |
| `screenshots/*.png` | Store listing → Phone screenshots (upload 4 to 8) |

Web pages (after GitHub Pages is on, see below):

| Page | Link |
| --- | --- |
| Privacy policy | https://zainkhan-bit.github.io/punchit/privacy.html |
| Delete account | https://zainkhan-bit.github.io/punchit/delete-account.html |
| Website | https://zainkhan-bit.github.io/punchit/ |

Turn GitHub Pages on once: repository → **Settings → Pages** → Source **Deploy from a branch** → Branch `main`, folder `/docs` → **Save**. The links work a minute later.

---

## Store listing

**App name** (30 max)

```
PunchIt – Restaurant POS
```

**Short description** (80 max)

```
Take orders, send them to the kitchen and get paid — live on every staff phone.
```

**Full description** (4000 max)

```
PunchIt is a restaurant order-punching app for servers, kitchen staff, managers and owners. Every order goes from the table to the kitchen to the bill, live on every staff phone.

FOR SERVERS
• Dine-in with a table or takeaway with a customer name
• Menu by category or search; sizes with their own prices (Small / Medium / Large), crust, toppings and kitchen notes
• See the current order as you punch it
• Add items to an open order; they reach the kitchen as an ADD-ON ticket
• Cash with change, or card, then a receipt; the table is freed
• All tables full? Send the order anyway and assign a table later

FOR THE KITCHEN
• Each order arrives as a ticket (KOT) the moment it is sent
• New → Preparing → Ready → Served, with ADD-ON, VOID and CANCELLED badges

FOR MANAGERS AND OWNERS
• Voids and cancellations need a manager PIN and a reason
• Products, categories, toppings, kitchen stations, halls and tables
• Staff accounts with roles and PINs
• Tax per payment method, service charge and receipt footer
• Daily and monthly reports: sales, average bill, top items, sales by server, voids and cancellations
• See who is signed in on which device
• Link and remove staff phones and tablets

BUILT FOR A BUSY FLOOR
• Live sync between all phones; works through short network drops
• An order open on one phone is locked on the others
• A banner warns when the internet drops or an order is stuck sending
• Portrait and landscape, phones and tablets

HOW IT WORKS
1. The owner registers the restaurant with an e-mail address.
2. After approval, a free trial starts.
3. The owner links staff phones with a one-time code.
4. Staff sign in with their employee ID and PIN.

Every restaurant's data is private to that restaurant.
```

**Category:** Business · **Tags:** Point of sale, Restaurant, Productivity

**Contact e-mail:** muhammadzainkhan009@gmail.com · **Website:** https://zainkhan-bit.github.io/punchit/

---

## App content (Policy → App content)

| Section | Answer |
| --- | --- |
| Privacy policy | https://zainkhan-bit.github.io/punchit/privacy.html |
| Ads | No, the app does not contain ads |
| App access | All or some functionality is restricted → add the reviewer login below |
| Content rating | Questionnaire, category **Utility, productivity, communication or other**; answer **No** to every content question → rated Everyone / 3+ |
| Target audience | **18 and over** only (business app for restaurant staff) |
| News app | No |
| Data safety | See the table below |
| Government app | No |
| Financial features | None (the app records payments taken elsewhere; it does not process payments) |
| Health | No |
| Account deletion | Yes, users can create an account → in-app deletion **and** the web link https://zainkhan-bit.github.io/punchit/delete-account.html |

### Reviewer login (App access)

Google's reviewers need an account that opens the app. Before you submit:

1. Register a restaurant in the app with a spare e-mail, for example `punchit.review@gmail.com`, password of your choice, PIN `1234`.
2. Approve it in your platform panel and **Extend 1 year** so it does not expire during review.
3. In Play Console → App access → **Add instructions**:

```
Name: Owner login
Username: punchit.review@gmail.com
Password: <the password you chose>
Instructions: Tap "Owner sign in", enter the e-mail and password, then tap "Continue as owner".
To try the staff sign-in instead, enter Employee ID O001 and PIN 1234 on the login screen.
```

### Data safety

Does the app collect or share user data? **Yes, it collects; it does not share.** Is data encrypted in transit? **Yes.** Can users request deletion? **Yes.**

| Data type (Play's name) | Collected | Shared | Optional? | Purpose |
| --- | --- | --- | --- | --- |
| Personal info → Name | Yes | No | Required | App functionality, Account management |
| Personal info → Email address | Yes | No | Required | App functionality, Account management |
| Personal info → Phone number | Yes | No | Required (owner) | Account management |
| Personal info → Other info (city, staff employee IDs) | Yes | No | Required | App functionality |
| Financial info → Purchase history (orders and amounts the restaurant records) | Yes | No | Required | App functionality |
| App activity → Other actions (signed-in times, orders punched) | Yes | No | Required | App functionality, Analytics (usage counts for the subscription) |
| Device or other IDs | Yes | No | Required | App functionality (links a staff device to one restaurant) |

Not collected: location, contacts, photos, files, messages, health, payment card numbers, advertising ID.

---

## Release

**Release name:** `2.0.0 (3)` · **Release notes (en-US):**

```
PunchIt 2.0
• Restaurants sign up with e-mail and work on their own private data
• Link staff phones with a one-time code
• Plans with a free trial
• English everywhere, signed-in staff list and network alerts
```

Upload `app/build/app/outputs/bundle/release/app-release.aab` (see the main README → Google Play).

---

## Message for testers (closed testing)

Google needs at least 12 testers opted in for 14 days in a row. Invite 15–20 so a few dropping out does not restart the clock.

```
Assalam o Alaikum! Main ne apni restaurant app PunchIt Google Play par daalni hai, aur Google pehle 14 din ki testing maangta hai. Meri madad kar dein:

1. Apni Gmail mujhe bhej dein (jo aap ke phone ke Play Store mein hai).
2. Main aap ko aik link bhejunga — us par "Become a tester" dabayein.
3. Phir Play Store se PunchIt install karein aur 14 din tak uninstall na karein.
Har doosre teesre din app aik dafa khol lein. Shukriya!
```
