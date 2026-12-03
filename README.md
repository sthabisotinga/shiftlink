# ShiftLink Officer

The mobile app for security officers. It is the officer-facing half of the ShiftLink platform; the management dashboard lives in `../pixel-perfect-replica`.

The visual identity comes straight from the dashboard: the navy / emerald palette (converted from the dashboard's oklch tokens in `src/styles.css`), Sora for headings, Manrope for body text, the same status-pill tones, card shadow and the ShiftLink clock-and-pin mark.

## Run it

```bash
flutter pub get
flutter run
```

```bash
flutter test
```

Sign in with the sample officer **SEC002**, PIN **2468** (or tap *Fill in sample officer*). The app runs on sample data until a live backend is connected (see below).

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
6. **Face scan.** *Scan face to clock in / out* opens the front camera with an oval guide. On-device face detection (Google ML Kit) waits for exactly one centred face looking at the camera, then a blink, so a printed photo or a picture on another screen doesn't pass. It then takes a photo, which is saved with the clock event.

The phone only checks that a live face is present. It does **not** decide who the person is: the photo shows as *Face scanned · awaiting match* until the backend matches it against the officer's enrolled photo. On a device with no front camera (such as the iOS Simulator), sample mode offers a *Sample face scan* that is clearly labelled and never counts as verified. In live mode there is no sample option.

In sample mode the location comes from a simulated fix (Profile › Location source: *at the site* or *away from site*) and every screen that shows it says so. Choose **Device GPS** to use the phone's real location.

## Structure

```
lib/
  main.dart                 wires SharedPreferences + SampleOfficerRepository into AppController
  app.dart                  theme + auth gate (splash → sign in → shell)
  theme/                    brand tokens (from the dashboard) and ThemeData
  core/format.dart          en-ZA, 24-hour date/time and duration formatting
  data/
    models.dart             Company, Officer, Site, Shift, AttendanceRecord, ClockEvent,
                            Occurrence, DutyTask, Announcement …
    officer_repository.dart the backend interface every screen goes through
    sample_repository.dart  realistic sample company, roster generated relative to "now"
  services/                 GPS + geofence maths, evidence photos, phone/mail/maps links
  state/app_controller.dart session, derived shift state (phase, focus shift, hours) and all actions
  widgets/                  cards, pills, tiles, shift hero, geofence radar, photo widgets
  screens/                  one folder per area
test/                       logic tests and full-app widget tests at 05:30, 09:30 and 17:30
```

Screens never talk to storage directly: they read `AppController`, which only calls `OfficerRepository`. Replacing the sample repository with a live one changes no screen.

## Connecting the live backend

The dashboard keeps company data in the Firebase project `shiftlink-f0380` (Authentication, Realtime Database under `companies/{companyId}/…`, Storage under `workforce-private/{companyId}/…`). A `FirebaseOfficerRepository` implementing `OfficerRepository` maps as follows:

| App model | Dashboard table |
| --- | --- |
| `Site` | `worksites` (+ `branches`), geofence from `latitude`, `longitude`, `radius_m` |
| `Shift` | `officer_allocations` joined to `sap_line_items` / `sap_contracts` for post, booking and contract |
| `AttendanceRecord` / `ClockEvent` | `shifts` + `attendance_events` |
| `Officer` | `employees` |
| `Occurrence`, `DutyTask`, `Announcement` | new company-scoped tables (`occurrences`, `duty_tasks`, `announcements`) |

Before going live:

- **Officer accounts.** Database rules only grant reads/writes to `owner|admin|hr|supervisor`. Officers need their own role scoped to their own `employee_id` (their allocations, events, OB entries, tasks), without access to pay or other officers' records. Company isolation must stay as it is.
- **Clock events.** Attendance is processed atomically by the service-only attendance function after verifying a revocable device credential. Phone clock-ins must go through the same function, with each phone enrolled as a revocable device; the app must not write `attendance_events` directly. Keep the geofence result and exception reason on the event so supervisors can review it on the dashboard.
- **Face matching.** Upload the face-scan photo to private Storage with the clock event and match it against the officer's enrolled reference photo inside the service-only attendance function, before the event is accepted. Face images are biometric (special personal information under POPIA): collect each officer's written consent first (see the client onboarding pack, Schedule C), keep them in private storage, and set a retention period.
- **Evidence photos.** Upload to Storage under `workforce-private/{companyId}/…` (JPEG/PNG, under 10 MB, as the existing storage rules require) and store the object path instead of the local file path.
- **Push notifications.** Shift reminders and announcement alerts are saved as preferences today; delivering them needs Firebase Cloud Messaging.
- **Sign-in.** Replace employee number + PIN with the company's Firebase Auth flow for officers.
- No secret values belong in this repository.
