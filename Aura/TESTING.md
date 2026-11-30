# Aura — Manual Test Scenarios

> **Update (client–server version):** the app now talks to the Aura backend.
> Start it with `cd ../backend && make seed && make run`, then tap **Use demo account**
> on Onboarding/Login (seeded user `00000000-0000-4000-8000-000000000001`), or log in
> with any email to create a new user. See `ARCHITECTURE.md`. Sections below that
> describe purely local mock behaviour are outdated where they conflict with this.

All 18 screens from the Figma file are implemented. This document tells you how to
launch the app and reach every screen, with expected results for each step.

---

## 0. Getting in

### Run it

Open `Aura.xcodeproj` in Xcode, pick the **iPhone 17 Pro** simulator, press **⌘R**.

Or from the terminal:

```sh
cd /Users/hmalyhin/Developer/Diploma/Aura
xcodebuild -project Aura.xcodeproj -scheme Aura \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
xcrun simctl install booted ~/Library/Developer/Xcode/DerivedData/Products/Debug-iphonesimulator/Aura.app
xcrun simctl launch booted com.diploma.aura
```

### There is no real authentication

Login is a local mock — **no backend, no account, no password check**. Any input that
passes the field validation signs you in. Use these:

| Field    | Value               | Why                                   |
| -------- | ------------------- | ------------------------------------- |
| Email    | `maya.lin@email.com`| Must contain `@`                      |
| Password | `password`          | Must be **6+ characters**             |

The **Log In** button stays greyed out until both rules pass — that's the validation
working, not a bug.

### Fastest path to the main app

**Onboarding → "First-Time Login" → type the email + password above → "Log In"**

That's it. You land on the Today tab with 60 days of seeded history already present.

### The seeded demo data

On first launch the store is populated so every chart, list and report has content:

- Profile: **Maya Lin**, born 15 Apr 1994, 168 cm, 64 kg, 3–4 migraines/month
- **60 daily check-ins** (sleep, stress, water, caffeine, food, activity, cycle)
- **9 migraine episodes** with pain 2–9, symptoms, locations and medications
- 2 custom triggers: *Bright Lights*, *Screen Time*

Low sleep and high stress are deliberately correlated with the episode days, so the
Insights correlations and the "Personal Pattern Finding" produce meaningful numbers
rather than placeholders.

### Resetting to a clean first launch

Seeding only runs when no profile exists. To test onboarding from scratch:

```sh
xcrun simctl terminate booted com.diploma.aura
xcrun simctl uninstall booted com.diploma.aura
xcrun simctl install booted ~/Library/Developer/Xcode/DerivedData/Products/Debug-iphonesimulator/Aura.app
xcrun simctl launch booted com.diploma.aura
```

Note: uninstalling wipes the SwiftData store, so seed data comes back fresh. If you
instead delete your data in-app (Account Settings → Clear History), it does **not**
come back — that's intended.

---

## Screen map

Where each of the 18 screens lives:

| #  | Screen                | How to reach it                                          |
| -- | --------------------- | -------------------------------------------------------- |
| 1  | Onboarding            | App launch (before sign-in)                              |
| 2  | Login                 | Onboarding → "First-Time Login"                          |
| 3  | Registration          | Onboarding → "Sign Up"                                   |
| 4  | Verify Email          | Registration → fill 4 fields → "Sign Up"                 |
| 5  | Basic Info Setup      | Verify Email → "Continue to Profile Setup"               |
| 6  | Today Dashboard       | Tab 1 (default after sign-in)                            |
| 7  | Migraine Entry        | Today → red "I'm having a migraine"                      |
| 8  | Weekly Forecast       | Today → "Weekly Forecast" card                           |
| 9  | Daily Tracking        | Tab 2 "Track"                                            |
| 10 | Add Trigger           | Track → scroll to Triggers → "Add Custom Trigger"        |
| 11 | Trigger Added         | Add Trigger → name it → "Save Trigger"                   |
| 12 | Migraine Diary        | Tab 3 "Diary"                                            |
| 13 | Episode Edit          | Diary → tap any log row                                  |
| 14 | Insights              | Tab 4 "Insights"                                         |
| 15 | Profile               | Tab 5 "Profile"                                          |
| 16 | Edit Personal Data    | Profile → "Age, Weight, Height"                          |
| 17 | Account Settings      | Profile → gear icon (top right)                          |
| 18 | Delete Account        | Account Settings → "Delete Account"                      |
| +  | PDF Export Preview    | Diary → share icon, **or** Profile → "Export as PDF"     |

---

## Scenario 1 — Sign-up flow (new user)

1. Launch to **Onboarding**.
   - Expect: Aura logo, "Understand your migraines" in purple, the meditation
     illustration, and description text wrapping across **two lines**.
2. Tap **Sign Up** → **Registration**.
3. Leave *Confirm Password* different from *Password*.
   - Expect: red "Passwords do not match." and **Sign Up** disabled.
4. Fill: name `Test User`, email `test@example.com`, password `secret1` in **both**
   password fields.
   - Expect: **Sign Up** becomes enabled.
5. Tap **Sign Up** → **Verify Email** (envelope in a purple circle).
6. Tap **Resend Verification Email**.
   - Expect: the label above flips to green "Verification email sent."
7. Tap **Continue to Profile Setup** → **Basic Info Setup** ("STEP 2 OF 2").
8. Set **Sex** and **How often do you experience migraines?** from the menus.
   - Expect: **Continue** is disabled until *both* menus are chosen. Date of Birth
     defaults to 30 years ago and does not need touching.
9. Optionally enter height `170`, weight `65`, triggers `stress, bright light`.
10. Tap **Continue**.
    - Expect: you land on the **Today** tab, and the name you typed in step 4 now
      appears on the Profile tab's identity card.

## Scenario 2 — Login flow (returning user)

1. From Onboarding tap **First-Time Login**.
2. Tap **Forgot Password?** with the email field empty.
   - Expect: alert reading "…a reset link is on its way" referring to *your email*.
   - Fill the email first and re-tap: the alert now names that address.
3. Enter `maya.lin@email.com` / `password`, tap **Log In**.
   - Expect: **Today** tab.
4. Check the **Don't have an account? Sign Up** link jumps to Registration.

## Scenario 3 — Today dashboard

1. Sign in → **Today**.
   - Expect: header shows today's weekday and date; a circular risk gauge with a
     percentage and a colour band (green/amber/red); four metric tiles (Sleep,
     Stress, Hydrated, Caffeine) filled from today's seeded check-in.
2. Confirm the metric tile colours react to the values — sleep under 6 h and water
   under 4 glasses render red, not green.
3. Tap the **Weekly Forecast** card → Scenario 5.
4. Tap the red **I'm having a migraine** → Scenario 4.

## Scenario 4 — Log a migraine episode

1. Today → **I'm having a migraine**.
2. Set **Onset Time**, drag **Pain Intensity Level** across its range.
   - Expect: the number and its colour track the slider.
3. Select several **Active Symptoms** chips.
   - Expect: chips toggle on/off and the row **wraps** to a new line instead of
     clipping (this is the custom `FlowLayout`).
4. Choose a **Pain Location**, add an **Acute Medication** with a dosage.
5. Tap **Save Log**.
   - Expect: the sheet dismisses; the episode appears at the top of the **Diary**
     tab; Today shows an "Active Episode / Ongoing" card if you left it unresolved.
6. Reopen it from Diary and mark relief **Resolved**.
   - Expect: the "Active Episode" card disappears from Today.

## Scenario 5 — Weekly forecast

1. Today → **Weekly Forecast** card.
   - Expect: "Overall Weekly Status" with a band pill, and a sentence naming how many
     of the next 7 days are elevated and which factors drive it.
2. Check the **7-Day Risk Outlook** strip: 7 tiles, each with weekday, day number, a
   coloured dot and a risk %. The peak day is highlighted with a purple border.
3. Check **Key Risk Factors This Week** — each row has an icon matching the factor
   (moon for Sleep, brain for Stress, droplet for Dehydration) and a severity chip.
4. In **Highest Risk Day**, tap the three recommended actions.
   - Expect: each toggles to a checkmark with strikethrough text, and toggles back.
5. Tap **Done** to dismiss.

## Scenario 6 — Daily check-in

1. Tab 2 **Track**.
   - Expect: the form is **pre-filled from today's existing check-in**, not blank.
2. Work through every card: sleep stepper, stress selector, water/caffeine counters,
   preventative meds toggle, food trigger chips, activity level, cycle phase.
3. Tap **Save Daily Check-in**.
   - Expect: green "Check-in saved" above the button.
4. Go to **Today** and back.
   - Expect: the metric tiles and the risk gauge reflect what you just saved — e.g.
     set sleep to 4 h and stress to Overwhelmed, and the risk score should rise.
5. Leave and re-enter the Track tab.
   - Expect: your saved values are still there (persistence, not just view state).

## Scenario 7 — Add a custom trigger

1. Track → scroll to the triggers card → **Add Custom Trigger**.
2. Leave the name empty.
   - Expect: **Save Trigger** disabled.
3. Type `Loud Noise`, pick a **Category**, tap through the **5 icons**.
   - Expect: the selected icon gets a purple fill and a 2 pt purple ring.
4. Add notes; leave **Add to Quick Triggers** on. Tap **Save Trigger**.
   - Expect: the **Trigger Added** screen — big checkmark, "Trigger Added!", a preview
     card with your name, category pill, icon, and a green "Added to Quick Triggers"
     row.
5. Tap **Add Another Trigger**.
   - Expect: back to an empty form.
6. Add one more, then tap **Back to Tracking**.
   - Expect: both new triggers now appear as selectable chips in the Track form's
     triggers card.

## Scenario 8 — Diary

1. Tab 3 **Diary**.
   - Expect: 9 seeded episodes, newest first; a week strip marking days with episodes.
2. Tap each severity filter: **All / Severe / Moderate / Mild**.
   - Expect: the list narrows correctly; an empty filter shows "No episodes logged at
     this severity yet." rather than a blank area.
3. Tap a log row.
   - Expect: the Migraine Entry sheet opens **populated with that episode's** pain,
     symptoms, location and medication — verify it's the row you actually tapped.
4. Change the pain level, save, and confirm the row updates in the list.

## Scenario 9 — Insights

1. Tab 4 **Insights**.
   - Expect: a filled 30-day risk line chart; "Primary Trigger Correlations" bars with
     percentages; a purple "Personal Pattern Finding" card; the disclaimer at the
     bottom.
2. Read the finding — with seeded data it should quote a concrete multiplier, e.g.
   "You are 3.2x more likely…", not the generic "Keep logging daily…" fallback.
3. Confirm the "Today (…)" label under the chart matches the band colour of the
   chart's final point.

## Scenario 10 — Profile

1. Tab 5 **Profile**.
   - Expect: avatar with a purple ring, "Maya Lin", "Aura user since March 2026", and
     health details reading roughly "32 yrs • 64 kg • 168 cm".
2. Tap **Age, Weight, Height** → **Edit Personal Data**.
3. Change the name, date of birth, sex, height and weight; edit the comma-separated
   triggers and aura types. Save.
   - Expect: the Profile card immediately reflects the new name and measurements.
4. Reopen the editor.
   - Expect: your edits are loaded, not the old seeded values.

## Scenario 11 — PDF export

Two entry points — test both: **Diary → share icon** and **Profile → Export as PDF**.

1. Expect the preview to render a white "paper" report containing: summary grid,
   episode log, pain analysis with a duration table and distribution bars, symptom
   counts, a medication table with effectiveness, trigger correlations, trends, and
   derived insight bullets.
2. Confirm the numbers agree with the Diary — e.g. total episodes = 9, and the peak
   pain matches the worst episode in the list.
3. Tap **Export PDF**.
   - Expect: the iOS share sheet opens with a real generated PDF (A4).
4. Save it to Files and open it.
   - Expect: **the PDF matches the preview** — same content, paginated across pages
     with nothing cut mid-section.

## Scenario 12 — Account settings

1. Profile → **gear icon** (top right).
   - Expect: Account, Data Management and Danger Zone sections.
2. Tap **Reset Preferences** → confirm in the alert.
   - Expect: the three preference toggles on Profile return to Enabled/active.
3. Tap **Clear History** → confirm.
   - Expect: **all episodes and check-ins are gone.** Diary is empty, Insights falls
     back to its "Keep logging daily…" message, Today shows "No check-in logged for
     today yet." with a "Start Daily Check-in" button. Your *profile* survives.
   - This is destructive and does not undo. Do it last, or reinstall afterwards to
     get the seed data back.
4. Verify both actions are gated behind a confirmation alert and that **Cancel**
   really does nothing.

## Scenario 13 — Delete account

1. Account Settings → **Delete Account**.
   - Expect: warning triangle, "Are you sure?", and 4 consequences on a red panel.
2. Type `delete` in lowercase.
   - Expect: the confirm button stays disabled — it requires exactly `DELETE`.
3. Type `DELETE` and confirm.
   - Expect: everything is erased — episodes, check-ins, triggers **and** the profile —
     and you are returned to **Onboarding**.
4. Sign in again.
   - Expect: a genuinely empty app (no seed data — seeding only runs on a fresh
     install). Reinstall to restore the demo dataset.

---

## What is mocked

Deliberately out of scope, per the agreed "UI + local persistence" depth:

- **Auth** — no server; any valid-format email plus a 6-character password works.
- **Risk scoring** — a rule-based heuristic in `RiskEngine`, not a trained model.
- **Forecast** — projected from your own logged history in `ForecastEngine`.
- **Weather** — a fixed seeded string; no live weather API.
- **Apple Health** — the row reflects a stored flag; no HealthKit read/write.
- **Notifications** — preference rows only; nothing is scheduled.
- **Change Password** — present in Account Settings but intentionally inert.

Everything else — all forms, navigation, SwiftData persistence, chart/report
aggregation and PDF generation — is real and functional.
