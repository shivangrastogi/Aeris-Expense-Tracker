# AERIS Expense: UX improvements and user journeys

Written 8 Nov 2026. Two parts:

1. **UI/UX improvements**: what to fix and upgrade, from reviewing the rendered screens.
2. **15 user journeys**: invented people with different ages and mindsets, walked through the app, to find what they can't find or understand.

> **Honest note on Part 2.** The 15 people are *reasoned hypotheses*, built from how the app really works (checked in code), not results from real users. Treat every "friction" as something to **verify**. The Play closed test (12+ testers, 14 days) is the chance to check these with real people: recruit testers who match the personas below.

Facts about the app used here (checked in code): the UI is **English only** (no Hindi/regional UI strings, though voice and receipt parsing understand Hinglish and Hindi); onboarding has **7 steps**; about **28** accessibility labels in the whole app; data is end-to-end encrypted with a **recovery key**; SMS reading is optional and needs a permission.

---

## Part 1: UI/UX improvements

Status: ✅ done · ⬜ not done yet

### 1.1 Bugs and rough edges seen on screen
| # | Where | Problem | Fix | Status |
|---|---|---|---|---|
| 1 | Insights | Title "Spending insig…" cut off (from a rename) | Back to "Insights" | ✅ |
| 2 | Home | Setup card kept finished steps, pushing content off screen | Show only steps still to do | ✅ |
| 3 | Home hero | "₹2K/day · 23 days" cryptic | "₹2K/day for 23 more days" | ✅ |
| 4 | Insights | Tab "Future" vague | "Forecast" | ✅ |
| 5 | Budgets | "TOTAL MONTHLY BUDG…" cut off by Remove/Edit; Remove sits beside Edit | Move to a "⋯" menu; full-width title | ✅ |
| 6 | Activity rows | Source cut off ("Google …", "Phon…") | Source on its own line or as an icon | ✅ |
| 7 | Activity top bar | Two similar icons (import, export) | One "⋯" menu with clear labels | ✅ |
| 8 | Settings rows | Titles and subtitles wrap to 3-4 lines beside switches | Short titles, one-line subtitles | ✅ |
| 9 | Log in | Empty fields, no hints; heading repeats the tab | Placeholders, email keyboard, autofill, drop duplicate heading | ✅ |
| 10 | Home header | Bell, eye, sparkle look identical, no labels | Long-press labels; distinct style for the assistant | ⬜ |

### 1.2 Flow improvements
1. **Quick add**: add a mic button, make examples tappable chips, show recent entries, rename "Understand" to "Add". ✅ (mic, tappable examples, Continue; recent entries not yet)
2. **First-run tour**: 3 short screens before any permission request. ⬜
3. **Empty states** on every list ("Tap + to add your first expense"). ⬜
4. **Smart defaults** when adding: last category per merchant, last account. ⬜
5. **Undo** everywhere (delete, recategorise). ⬜
6. **Budget warning in context** the moment an expense crosses a cap. ⬜
7. **Search**: keep the example hint, add recent searches. ⬜
8. **Review queue**: Approve all, swipe to accept/reject. ⬜

### 1.3 Element upgrades
- Stat tiles (Spent / Saved / Avg): tappable, with a pressed state.
- Category list: proportional bar behind each row.
- Switches: whole row tappable, consistent subtitles.
- Filter chips: fade at the edge to show scrolling; show active-filter count.
- Buttons: one primary action per screen; destructive actions separated and red.
- Bottom bar: long-press on "+" for Voice / Scan / Quick add.
- Charts: values on tap; a text summary for screen readers.

### 1.4 Look and feel
- Tabular numerals for money so amounts line up.
- Check grey secondary text for contrast against the pale background.
- Dark-mode hero card: a dark tinted card would suit better than light blue.
- Motion: one meaningful moment (goal completed), calm elsewhere.

### 1.5 Accessibility and trust
- Touch targets 48 px or more (the "Hide" button and chips are close).
- Labels for icon-only buttons and charts (only ~28 exist today).
- Test with large font scale (Settings wrapping suggests it breaks).
- Show "your data is encrypted" at the right moments (SMS permission, export).

---

### 1.6 Also done
- **Help and FAQ** screen (Settings → Help) with plain answers: SMS, recovery key, lost password, new phone, battery.
- **"Not now, I will add expenses myself"** button on the SMS step of setup.
- Activity tab renamed **Money lent**; rows can wrap to two lines so the source is never cut off.

---

## Part 2: 15 users and their journeys

Each person: who they are, what they want, how they'd go through the app, and what they would struggle to find or understand.

### 1. Riya, 19, college student
*Mindset:* low money, UPI for everything, impatient, uninstalls if setup is long.
- **Wants:** to see where pocket money goes by month-end.
- **Journey:** installs, sees 7 onboarding steps, taps through, gets asked for SMS and notification access.
- **Struggles:** doesn't understand why SMS access is needed; "Finish setting up" feels like homework; no obvious "just let me try it".
- **Fix:** skip option on every step that still works; show a sample dashboard first.

### 2. Arjun, 24, first-job software engineer
*Mindset:* tech-savvy, wants automation, compares apps.
- **Wants:** salary, EMI, subscriptions in one view; export to Excel.
- **Journey:** grants SMS, sees imports, explores Insights.
- **Struggles:** "Review" items unclear (why were they not auto-added?); "Backfill range", "Re-scan" are jargon; Export is a small icon on Activity.
- **Fix:** rename (Import history, Scan messages again); explain Review; put Export in Settings too.

### 3. Meera, 28, freelance designer
*Mindset:* irregular income, mixes personal and business, hates rigid budgets.
- **Wants:** separate client income and personal spend; tax-time totals.
- **Journey:** sets a "monthly income" during onboarding; real income varies wildly.
- **Struggles:** monthly-income assumption makes "saved %" misleading; no business/personal tag.
- **Fix:** income as a range or "irregular"; tags or workspaces (Personal / Business).

### 4. Sneha, 31, shares costs with her partner
*Mindset:* collaborative, hates awkward money talks.
- **Wants:** split shared bills and see who owes what.
- **Journey:** looks for "split" on Home; finds "Owed to you" only after an entry exists.
- **Struggles:** Split bills live under "People" in the Me tab, three taps deep; the feature is invisible until used.
- **Fix:** a "Split a bill" action in the Add menu; show People on Home when empty.

### 5. Sunita, 36, homemaker
*Mindset:* manages household cash, little SMS data, more comfortable in Hindi.
- **Wants:** record groceries, milk, vegetables quickly.
- **Journey:** opens app, sees English-only labels and finance terms.
- **Struggles:** no Hindi UI; the app assumes bank SMS, but her spending is cash; "Accounts" and "Net worth" mean little to her.
- **Fix:** Hindi translation; a cash-first Quick add ("500 sabzi"); hide bank-only setup for cash users.

### 6. Vikram, 42, small shop owner
*Mindset:* practical, udhaar (credit) is part of life, suspicious of cloud.
- **Wants:** who owes him money, daily sales vs expenses.
- **Journey:** finds "Lent" under Activity.
- **Struggles:** the word "Lent" is not how he thinks (udhaar/baaki); no customer ledger view; business/personal mixed.
- **Fix:** rename (Money lent / Udhaar); a simple "who owes me" list on Home; reminders to collect.

### 7. Anita, 45, working mother
*Mindset:* time-poor, bills and school fees, wants reminders not analysis.
- **Wants:** never miss a bill; know monthly commitments.
- **Journey:** looks for bills.
- **Struggles:** "Bills and subscriptions" is under Me, not Home; reminders need a separate setup step she may skip.
- **Fix:** "Upcoming bills" card on Home; enable reminders during first run.

### 8. Rajesh, 52, government employee
*Mindset:* privacy-sceptical, doesn't trust SMS access, basic phone use.
- **Wants:** a simple expense diary without his bank data being read.
- **Journey:** hits the SMS permission and the Settings explanation.
- **Struggles:** doesn't believe "processed on your phone"; may not find that SMS is optional; sees sign-up with email + recovery key as heavy.
- **Fix:** "Use without SMS" button on the SMS step; a plain-language privacy page; show "we cannot read your data" clearly.

### 9. Dr. Kapoor, 58, near retirement
*Mindset:* cautious, thinks in net worth, FDs, long-term.
- **Wants:** total savings, goals, long-term view.
- **Journey:** looks for "net worth".
- **Struggles:** it's now "Total savings & debts" under Me → Money; small text; no investments or FD tracking.
- **Fix:** surface it on Home; honour large fonts; add accounts for FD/investments (manual).

### 10. Savitri, 65, retired
*Mindset:* low tech confidence, scared of scams, son installed the app.
- **Wants:** to know "how much did I spend this month" and nothing else.
- **Journey:** sees the sign-up and a 24-character recovery key.
- **Struggles:** the recovery key is frightening and easy to lose; text too small; permission prompts look like scam warnings.
- **Fix:** "Help me set up" mode (big text, 3 screens); recovery key stored via share to family member/print; explain each permission.

### 11. Karan, 22, Gen-Z gamer
*Mindset:* loves streaks and rewards, explores everything.
- **Wants:** points, levels, challenges.
- **Journey:** finds Rewards (formerly Aeris World), builds a town.
- **Struggles:** unclear how points are earned and why they matter; risk of treating the app as a game and ignoring the money part.
- **Fix:** tie rewards to real habits visibly (logged 7 days, stayed under budget); explain on first open.

### 12. Pooja, 27, anxious spender
*Mindset:* feels guilty about spending, wants to cut down, motivation dips.
- **Wants:** gentle control, not judgment.
- **Journey:** sets budgets, checks daily, gets alerts.
- **Struggles:** red numbers and "over budget" messaging may feel harsh; budgets are per-category, creating setup work.
- **Fix:** "Suggest caps from my spending" front and centre (it exists, hidden mid-page); encouraging tone; weekly summary.

### 13. Imran, 34, gig delivery rider
*Mindset:* many payment apps, cash tips, cheap phone with aggressive battery saver.
- **Wants:** daily earnings vs fuel and food.
- **Journey:** SMS import stops after a day.
- **Struggles:** the phone kills background SMS capture; the battery instruction is buried in Settings; earnings come from several apps.
- **Fix:** guided battery-setting screen for common brands; "Daily earnings" view; income category per platform.

### 14. Neha, 30, finance nerd and power user
*Mindset:* wants control and accuracy, checks every number.
- **Wants:** rules for categories, exports, reports, correct parsing.
- **Journey:** scans past SMS, audits each result.
- **Struggles:** doesn't know why a transaction was categorised a certain way; "Categories and learning" unclear; no bulk edit.
- **Fix:** "Why this category?" on a transaction; bulk edit; rules screen with examples.

### 15. Aman, 39, travels often, uses two phones
*Mindset:* wants sync, worries about lost phone.
- **Wants:** same data on both phones; foreign currency spends.
- **Journey:** logs in on the second phone; gets unlock or recovery-key screens after a password reset.
- **Struggles:** the recovery key suddenly matters; multi-currency is a setting, not per transaction; no clear "restore on a new phone" guide.
- **Fix:** "Move to a new phone" guide; per-transaction currency; remind users to confirm the recovery key was saved.

---

## Part 3: What people can't find (ranked)

Counted by how many of the 15 people hit it.

| # | Finding | Hits | Proposed fix |
|---|---|---|---|
| 1 | **No Hindi/regional language** | 5 | Add Hindi first; translate key screens |
| 2 | **SMS permission fear and no "skip" path** | 5 | "Use without SMS" button; plain explanation |
| 3 | **Recovery key is confusing and easy to lose** | 5 | Plain explanation; confirm saved; reminder later |
| 4 | **Cash and manual entry is second-class** | 4 | Cash-first Quick add; hide bank-only setup |
| 5 | **Key features buried in Me tab** (Budgets, Bills, People, Net worth) | 6 | Home shortcuts; Add-menu actions |
| 6 | **Jargon**: Backfill, Re-scan, Categories and learning, Review | 4 | Rename and add one-line explanations |
| 7 | **Lent / udhaar and shared bills not discoverable** | 3 | Dedicated card on Home; rename |
| 8 | **Business vs personal and irregular income** | 3 | Tags or workspaces; income as range |
| 9 | **Reminders and battery settings are optional extras** | 3 | Include in first-run; brand-specific battery guide |
| 10 | **Small text, wrapping at large fonts, few screen-reader labels** | 3 | Font-scale testing; labels |
| 11 | **No Help/FAQ screen** | 6 | Help screen: SMS, recovery key, privacy, delete data |
| 12 | **Restore on a new phone** | 2 | Step-by-step guide |

---

## Suggested order of work
1. **Quick fixes** from 1.1 (Budgets header, Activity rows, Settings wrapping, Log in hints).
2. **Findability** (items 5, 6, 7, 11 above): Home shortcuts, renames, Help screen.
3. **Trust and setup** (items 2, 3, 9): "Use without SMS", recovery-key clarity, guided battery setup.
4. **Language** (item 1): Hindi UI.
5. **Power and edge cases** (items 4, 8, 12).

Validate with the closed-test testers: ask each to try three tasks (add a cash expense, find their bills, set a budget) and note where they hesitate.
