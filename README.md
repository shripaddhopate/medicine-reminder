# Medicine Reminder

A simple, offline Android app that reminds an elderly person to take prescribed
medicines and records whether each dose was taken.

> **Status: the code is written but NOT yet compiled or tested.** It was written
> in an environment with no Flutter SDK and no access to pub.dev. Run
> `./setup.sh` (or the GitHub Action) first, and follow the device checklist
> below before relying on it.

> The app only **reminds and records**. It never advises on missed doses,
> extra doses, or changes. Always follow the doctor's instructions.

---

## 1. Build it

Requirements: **Flutter 3.29 or newer** (stable), Android SDK, JDK 17.

```bash
cd medicine_reminder
./setup.sh          # macOS / Linux   (Windows: setup.bat)
./setup.sh --apk    # also builds the release APK
```

What `setup.sh` does:

1. `flutter create --org com.family --project-name medicine_reminder --platforms android .`
   This generates the standard Gradle files, launcher icons and styles. It only
   adds **missing** files. It never overwrites `lib/`, `test/`, `pubspec.yaml` or
   `MainActivity.kt`.
2. `dart tool/setup_android.dart` patches the generated `AndroidManifest.xml`
   (permissions + boot receiver) and `app/build.gradle.kts` (core library
   desugaring, which flutter_local_notifications needs). You can run it again
   safely.
3. `flutter pub get`, `flutter analyze`, `flutter test`.

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Copy it to
the phone and open it to install. You may need to allow "Install unknown apps".

**No Flutter on your computer?** Push this folder to a GitHub repo. The workflow
in `.github/workflows/build.yml` builds and tests it, then attaches the APK
under *Actions → latest run → Artifacts*.

*Signing:* the release build is signed with the debug key. That is fine for
installing on your father's phone, but not for the Play Store. Keep using the
same computer/CI to build updates, or Android will refuse to update over the
installed app.

## 2. Using the app

**Open app → see today's medicines → take medicine → press "I HAVE TAKEN IT ✓".**

| Status | Colour | Meaning |
|---|---|---|
| UPCOMING | Grey | Later today. The button appears 60 min before the time. |
| PENDING | Orange | Time has come, and it was due less than 2 hours ago. |
| MISSED | Red | More than 2 hours overdue. It stays on screen and can still be recorded. |
| TAKEN | Green | Confirmed, with the actual time shown. |

* **Undo:** a snackbar offers UNDO for 8 seconds. There is also an "Undo" link on
  each taken card, which asks for confirmation.
* **Duplicate protection:** the button disables while saving. The database only
  changes a dose that is not already taken.
* Taking a dose early (within the 60 min window) **cancels that dose's
  reminder for today**, so no prompt arrives later that might lead to a
  second dose.
* Reminder notifications **never** mark anything as taken.
* **History** (bottom button) shows any day: what was taken, what was missed,
  and the actual time taken (with "late by" when 30+ min late).
* **My medicines** (bottom of the dashboard) lets you edit, pause
  ("Not active") or delete a medicine. Deleting keeps past history.
* **⚙ Reminder settings** shows three green/red checks with "Fix" buttons,
  and offers a "test reminder in 1 minute".

## 3. Reliable reminders on Android: please read

Reminders are registered with Android's **AlarmManager** (via
flutter_local_notifications). They fire with the app closed, and nothing
polls in the background.

### Done automatically by the app
* **Notification permission** (Android 13+) is requested on first launch.
* **Exact alarms:** the app declares `USE_EXACT_ALARM`, which Android 13+
  grants automatically to reminder apps, and `SCHEDULE_EXACT_ALARM` for
  Android 12. It uses `exactAllowWhileIdle`, so reminders fire on time even in
  Doze. If exact alarms are ever denied, it falls back to inexact alarms, which
  can be several minutes late. The settings screen then shows a red check.
* **Reboot / app update:** the plugin's `ScheduledNotificationBootReceiver`
  re-registers reminders after `BOOT_COMPLETED` and `MY_PACKAGE_REPLACED`.
  The app also rebuilds all reminders every time it opens.
* **No duplicates:** every rebuild cancels all reminders and schedules a fresh
  list, with one reminder per medicine per time.

### Must be set by hand on many phones (do this once on your father's phone)
Many manufacturers kill background apps in ways that also block alarms. After
installing:

1. **Battery → Unrestricted / Don't optimise.** In the app, use
   *Reminder settings → Battery → Fix*.
2. **Xiaomi / Redmi / POCO (MIUI / HyperOS):** Settings → Apps → Medicine
   Reminder → **Autostart ON**, and Battery saver → **No restrictions**.
   Also lock the app in Recents (padlock).
3. **Samsung:** Settings → Battery → Background usage limits → make sure the
   app is **not** in "Sleeping" or "Deep sleeping" apps. Add it to "Never
   sleeping apps".
4. **Oppo / Realme / Vivo / OnePlus (ColorOS, FuntouchOS):** allow **Auto
   launch / Autostart** and "Allow background activity". Battery → **Don't
   optimise**.
5. **Huawei / Honor:** Battery → App launch → Medicine Reminder → **Manage
   manually**, with all three switches on.
6. Make sure **notifications for "Medicine reminders"** are on, with sound,
   and are not silenced by Do Not Disturb. Allow the app as a DND exception
   if needed.

See <https://dontkillmyapp.com> for step-by-step guides for each model.

### Known Android limitations
* **Force stop** (Settings → Apps → Force stop), or some "cleaner" apps, cancels
  all alarms until the app is opened again. That is Android's design.
* **After a reboot** on some phones (Xiaomi, Oppo, Huawei), the boot receiver
  only runs if Autostart is allowed.
* **Time-zone change / travel:** alarms are stored as absolute moments. After
  a time-zone change, reminders keep the *old* local time until the app is
  opened, which rebuilds them for the new zone. Daylight-saving changes are
  handled, because daily reminders are calculated in the device's named time
  zone.
* **Long absence:** daily reminders repeat indefinitely without opening the
  app. For medicines with an end date 14+ days away, the daily reminder is
  only trimmed to the end date the next time the app is opened. Medicines
  ending within 14 days get one-off reminders that stop exactly on the end
  date.
* Android allows about 500 pending alarms per app. The app caps itself at 400,
  which covers far more medicines than a typical prescription.
* A dose scheduled late at night (e.g. 11 PM) and taken after midnight can only
  be recorded on the same day's dashboard. The next day it shows in History as
  missed.

## 4. Data model

```
medicines                         doses  (one row per medicine per time per day)
---------                         -----
id                                id
name, type, dosage                medicine_id  → medicines.id
reminder_times  "08:00,21:00"     scheduled_date "2026-11-27"
food_instructions, notes          scheduled_time "21:00"
start_date, end_date              status  pending | taken
is_active, is_deleted             taken_at  (actual time, ISO-8601)
created_at, updated_at            medicine_name, medicine_type, dosage,
                                  food_instructions   (copied when created)
                                  UNIQUE(medicine_id, scheduled_date, scheduled_time)
```

* Dose rows are generated with `INSERT OR IGNORE`, so repeated generation never
  duplicates. The 9 AM and 9 PM doses are separate rows.
* On opening, rows are created for today and for any days missed since the last
  opening (up to 31 days), so missed doses appear in History.
* Name and dosage are **copied** into each dose, so editing a medicine never
  rewrites history. Edits update only today's *untaken* doses.
* Delete is a soft delete: the medicine is hidden and its history kept.
* On the day a medicine is added, doses more than 1 hour before it was added
  are skipped, so a new medicine does not appear as "missed" right away.

## 5. Code layout

```
lib/
  main.dart, app.dart, app_services.dart   start-up and wiring
  models/       Medicine, DoseRecord, ReminderTime
  logic/        pure Dart, unit tested: statuses, schedule rules,
                reminder plan, notification text
  data/         SQLite schema + repositories
  services/     MedicineService (the only place data changes),
                NotificationService, SettingsStore, SystemSettingsService
  ui/           theme, widgets (DoseCard, ProgressCard, StatusChip), screens
  dev/          sample [TEST] medicines, debug builds only
android/app/src/main/kotlin/.../MainActivity.kt   battery-settings channel
tool/setup_android.dart                           manifest/Gradle patcher
test/           logic, database/service (SQLite FFI) and widget tests
```

## 6. Testing

### Automated (`flutter test`)
* `logic_test.dart`: statuses (upcoming / pending / missed / taken and their
  boundaries), the early-confirm window, schedule rules, notification text, and
  the reminder plan. The plan tests cover today vs. repeating, taken-early
  suppression, 9 AM vs. 9 PM, end dates, future start, and the alarm cap.
* `medicine_service_test.dart`: real SQLite (desktop). Covers no duplicate
  doses, mark-taken and duplicate press, undo, late confirmation keeping the
  scheduled and actual times separate, next-day generation, back-fill, editing
  times, pausing, delete keeping history, and end dates. On Linux, install
  `libsqlite3-dev` first.
* `widget_test.dart`: the dose card in every status, the disabled button while
  busy, undo, and the progress card.

### Manual checklist on a real phone (needed for reminders, which cannot be unit tested)
1. Install the APK, open it, and allow notifications. All three checks in
   Reminder settings should be green.
2. "Show a test reminder now": a notification appears.
3. "Test in 1 minute", then swipe the app away from Recents. The reminder
   arrives within about a minute.
4. Add a medicine with a time 3 minutes ahead, then close the app. The reminder
   shows the name, dosage and instruction, and the dose is **not** marked taken.
5. Add a time 30 min ahead and press "I HAVE TAKEN IT" now. No reminder should
   arrive for that time.
6. Reboot the phone **without opening the app**, then wait for a scheduled
   time. The reminder should still arrive.
7. Edit a medicine's time. Only the new time should remind. Delete it, and no
   more reminders should arrive.
8. Leave a dose unmarked for 2+ hours. It turns red (MISSED) and can still be
   recorded. History shows the scheduled and actual times.
9. Change the phone's date to tomorrow (or wait a day). The new day's schedule
   appears, and yesterday is in History.
10. Repeat 3 and 6 after setting the battery/autostart options above. This
    matters most on Xiaomi, Oppo, Vivo, Realme and Samsung.

Sample data: in a **debug** build only, *Reminder settings → Add sample [TEST]
medicines* adds clearly labelled fake entries for checking the layout. Delete
them before real use. They are not prescriptions.
