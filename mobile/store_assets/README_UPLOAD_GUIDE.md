# AERIS Expense: Google Play store assets

Everything for **Play Console → Grow users → Store presence → Main store listing**.

## Files
| File | Where it goes | Spec (met) |
|---|---|---|
| `app_icon_512.png` | App icon | 512×512 PNG, under 1 MB |
| `feature_graphic_1024x500.png` | Feature graphic | 1024×500 PNG |
| `phone_screenshots/01_home.png` … `07_dark_mode.png` | Phone screenshots (upload in this order) | 1080×1920 (9:16), PNG, 7 images |
| `raw/` | Plain screen renders without captions (not for upload) | |

Play requires 2–8 phone screenshots; 4 or more at 1080 px or larger also makes the app eligible for promotion. All 7 qualify.

All people, names and amounts in the images are made-up sample data ("Aarav Mehta"). No real user data appears.

## Text

**App name** (13/30): `AERIS Expense`

**Short description** (79/80):
```
Private expense tracker that reads bank SMS & UPI alerts. End-to-end encrypted.
```

**Full description** (paste into "Full description"):
```
AERIS Expense is a private expense tracker for India. It turns your bank and UPI alerts into a clean record of where your money goes, and only you can read it.

AUTOMATIC TRACKING (OPTIONAL)
• Reads bank, card and UPI transaction SMS on your phone and adds them for you
• Optionally reads payment notifications from your UPI apps
• Only transaction alerts are used. Personal messages are ignored
• SMS is processed on your device and is not uploaded

ADD EXPENSES YOUR WAY
• Type it in, speak it with voice entry, or scan a receipt
• Share a payment screenshot to AERIS to add it
• Import a bank statement (PDF, CSV or Excel)

KNOW WHERE YOUR MONEY GOES
• Spending by category, month-by-month charts and trends
• Budgets with alerts before you overspend
• Goals, subscriptions, bill calendar and loan tracking
• Split bills with friends and see who owes what
• Home-screen widgets for budget, today's spend and streaks

PRIVATE BY DESIGN
• Your transactions, budgets and receipts are end-to-end encrypted on your phone before they sync
• Only you hold the key. We cannot read your data
• Optional fingerprint or PIN app lock
• Export everything to Excel or an encrypted backup any time
• Delete your account and all data from Settings whenever you like

NO ADS. NO SELLING YOUR DATA.

PERMISSIONS EXPLAINED
• SMS: to find bank and UPI transaction alerts. Optional
• Notification access: to read UPI payment notifications. Optional
• Camera: to scan receipts and set a profile photo. Optional
• Microphone: for voice entry. Optional
You can use AERIS fully without any of these.

AERIS Expense is an independent expense tracker. It does not move money, make payments or provide loans.
```

## Contact and policy links
- Email: shivangrastogi73@gmail.com
- Privacy policy: https://aeris-expense-tracker.vercel.app/privacy.html
- Delete account: https://aeris-expense-tracker.vercel.app/delete-account.html

## Before you upload
1. Make sure the website is pushed so both links above work.
2. In the screenshots, "Aarav" and the amounts are demo data. That is fine and normal for store images.
3. Re-generate any time with: `AERIS_STORE=1 AERIS_SHOT_W=360 AERIS_SHOT_H=640 AERIS_SHOT_DPR=3 AERIS_SHOTS_DIR=<folder> flutter test tool/render_screens_test.dart --update-goldens`
