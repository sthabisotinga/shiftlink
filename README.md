# ShiftLink

The officers' app for **CADRE**. Officers sign in on their own phones, clock in and out at their site (GPS against the site's geofence), see their roster, write occurrence book reports, tick off tasks and keep their emergency contacts up to date. Everything goes to CADRE's Firebase project and shows on the CADRE dashboard (Attendance, Timesheets, Field operations).

The look follows the CADRE dashboard (`src/shiftlink/shiftlink.css` in the CADRE repo): blue for actions, the dark "night" sidebar colours for hero cards, green for on duty, Poppins headings and Figtree text.

## Run it

```bash
flutter pub get
flutter run                                   # against CADRE (live)
flutter run --dart-define=SAMPLE=true         # sample company, no backend
flutter run --dart-define=USE_EMULATORS=true  # local Firebase emulators (Android emulator: 10.0.2.2)
flutter run --dart-define=USE_EMULATORS=true --dart-define=EMULATOR_HOST=127.0.0.1   # iOS Simulator
```

```bash
flutter test
```

**Signing in.** In CADRE: Officers → the officer → ShiftLink app → *Create ShiftLink login*. CADRE shows a sign-in name and a password once; the officer signs in with those. In sample mode, sign in as **SEC002**, PIN **2468**.

**How it talks to CADRE** (full field list in CADRE's `docs/attendance-app.md`):

- Clock in / out: a record in `companies/<companyId>/attendance_inbox/<id>`. It works offline and syncs later. CADRE's server checks it, opens or closes the shift and writes the result back, which the app waits for.
- Roster, sites, worked shifts, reports, tasks, profile: `POST /api/officer/feed`.
- Reports: `POST /api/officer/report`. They go into the sealed occurrence book, and incidents, hazards and alarms also reach the control room.
- Tasks and emergency contacts: `POST /api/officer/task` and `/api/officer/contacts`.

## What officers can do

| Area | Where | What it does |
| --- | --- | --- |
| Home | tab 1 | Greeting, the current/next shift with the clock button (tap the card for details), Report incident and Call control room, one important notice, and rows for duty tasks, notices and the next shift |
| Attendance | tab 2 | GPS-verified clock in / out against the site geofence, your site with "Am I on site?", directions and supervisor call, and attendance history |
| My Shifts | tab 3 | Shift-change alerts, week or month calendar, the selected day, and the next few shifts |
| Occurrences | tab 4 | Digital Occurrence Book: search, new entry (type, severity, title, time, where, what happened, action, photos; site, people and SAPS case no. under *Add more details*), entry detail |
| Profile | tab 5 | My details (PSIRA expiry warning), call control room / HR, editable emergency contacts, settings, sign out |
| Duty tasks | from Home | Tasks for the current shift grouped by status; start, complete with a written report and photos, reopen |
| Announcements | from Home (bell) | Filter by category / unread, mark all read; shift-change notices link to the changed shift |

### Clocking in

1. The officer taps **Clock in** (open from 2 hours before the shift until it ends).
2. The app gets a GPS fix and draws it against the site geofence.
3. Inside the boundary (allowing for GPS accuracy, capped at 50 m) → **Confirm clock-in**, saved as *pending supervisor approval*.
4. Outside → the officer must give a reason; the record is saved as *flagged for review*.
5. Late arrivals and early departures are shown before confirming; clocking out warns about unfinished duty tasks.
6. **Confirm** sends the clock to CADRE with the GPS position. CADRE answers within a second (accepted, or why not). With no signal the clock is saved on the phone and sent when it can; CADRE marks it provisional.
7. Not on the roster right now? The app still offers a clock-in at the officer's home site; CADRE flags it for the supervisor.

In sample mode the location comes from a simulated fix (Profile › Location source: *at the site* or *away from site*) and every screen that shows it says so. Choose **Device GPS** to use the phone's real location.

## Structure

```
lib/
  main.dart                 picks the repository (CADRE, or sample with SAMPLE=true) and starts AppController
  firebase_setup.dart       CADRE's Firebase project, emulators, and the API address
  app.dart                  theme + auth gate (splash → sign in → shell)
  theme/                    brand tokens (from the dashboard) and ThemeData
  core/format.dart          en-ZA, 24-hour date/time and duration formatting
  data/
    models.dart             Company, Officer, Site, Shift, AttendanceRecord, ClockEvent,
                            Occurrence, DutyTask, Announcement …
    officer_repository.dart the backend interface every screen goes through
    firebase_repository.dart CADRE: sign-in, feed, clock inbox, reports, tasks, contacts
    sample_repository.dart  realistic sample company, roster generated relative to "now"
  services/                 GPS + geofence maths, evidence photos, phone/mail/maps links
  state/app_controller.dart session, derived shift state (phase, focus shift, hours) and all actions
  widgets/                  cards, pills, tiles, shift hero, geofence radar, photo widgets
  screens/                  one folder per area
test/                       logic tests and full-app widget tests at 05:30, 09:30 and 17:30
```

Screens never talk to storage directly: they read `AppController`, which only calls `OfficerRepository`. Replacing the sample repository with a live one changes no screen.

## Still to do

- Photos on reports and tasks (sample mode only for now: CADRE doesn't take uploads yet).
- Push notifications for shift reminders and announcements (Firebase Cloud Messaging).
- `flutterfire configure` to register the Android and iOS apps; `lib/firebase_setup.dart` uses the web app's public settings until then.
