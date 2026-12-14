<div align="center">
  <img src="assets/images/app_logo.png" alt="Assignment Tracker Logo" width="110" />

  <h1>Assignment Tracker</h1>

  <p>
    A clean, distraction-free, <strong>offline-first</strong> Flutter student planner for tracking assignments, exams, subtasks, and deadlines on <strong>Android &amp; PC Web</strong>.
  </p>

  <p>
    <a href="https://assignment-tracker-eog.pages.dev/">
      <img src="https://img.shields.io/badge/Try%20Web%20App-Live%20Demo-14897B?style=for-the-badge&logo=cloudflarepages&logoColor=white" alt="Try Web App" />
    </a>
    <a href="https://github.com/pix6el/AssigmentTracker/releases/latest">
      <img src="https://img.shields.io/github/v/release/pix6el/AssigmentTracker?label=Download%20APK&color=121D33&style=for-the-badge" alt="Download Latest Release" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-Android%20%2B%20Web-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter Android + Web" />
    <img src="https://img.shields.io/badge/Offline--First-Supabase%20Sync-2E7D32?style=for-the-badge" alt="Offline-First + Supabase Sync" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT License" />
    </a>
  </p>
</div>

---

All assignments, subtasks, subject tags, and settings are stored locally on your device — and you can **optionally sign in with Supabase** to sync everything in real time between your **Android phone and PC browser**.

## Try It Now (No Coding Required)

### PC / Browser (Web App)
- Open **[https://assignment-tracker-eog.pages.dev/](https://assignment-tracker-eog.pages.dev/)** directly in any browser — no installation required.
- Sign in under **Settings → Cloud Sync (Phone & PC)** to sync your assignments in real time with your Android phone.

### Android App (APK)
1. Open the **[Latest Release](https://github.com/pix6el/AssigmentTracker/releases/latest)** on your Android phone.
2. Download the `.apk` file under **Assets**.
3. Open the downloaded file and tap **Install** *(allow **Install unknown apps** if prompted)*.

---

## Screenshots

### Core Screens

<div align="center">
  <table>
    <tr>
      <td align="center">
        <img src="screenshots/01-assignments.png" alt="Assignments Dashboard" width="200" /><br />
        <sub><strong>Assignments</strong></sub>
      </td>
      <td align="center">
        <img src="screenshots/02-calendar.png" alt="Monthly Calendar" width="200" /><br />
        <sub><strong>Calendar</strong></sub>
      </td>
      <td align="center">
        <img src="screenshots/03-subjects.png" alt="Color-Coded Subjects" width="200" /><br />
        <sub><strong>Subjects</strong></sub>
      </td>
      <td align="center">
        <img src="screenshots/04-themes-sync.png" alt="Cloud Sync and Themes" width="200" /><br />
        <sub><strong>Cloud Sync &amp; Themes</strong></sub>
      </td>
    </tr>
  </table>
</div>

### Sync, Reminders & Data

<div align="center">
  <table>
    <tr>
      <td align="center">
        <img src="screenshots/05-calendar-classroom.png" alt="Calendar and Classroom Sync" width="200" /><br />
        <sub><strong>Classroom Sync</strong></sub>
      </td>
      <td align="center">
        <img src="screenshots/06-notifications.png" alt="Deadline Notifications" width="200" /><br />
        <sub><strong>Notifications</strong></sub>
      </td>
      <td align="center">
        <img src="screenshots/07-widget-backup.png" alt="Home Widget and Backup" width="200" /><br />
        <sub><strong>Widget &amp; Backup</strong></sub>
      </td>
    </tr>
  </table>
</div>

---

## Features

### Assignment & Deadline Tracking
- Add assignments with title, optional notes, subject tag, priority level, subtasks, and due date/time.
- Quick deadline shortcuts: **Today 11:59 PM**, **Tomorrow 11:59 PM**, and **In 7 Days**.
- Live summary counters for **Pending**, **Due Soon**, **Overdue**, and **Done** tasks.
- Toggle completed tasks on or off to stay focused on upcoming work.

### Priority Levels & Subtasks
- Mark assignments as **Low**, **Medium**, or **High** priority with color-coded badges.
- Break larger projects into **checkable subtasks** with inline progress tracking right on the card.

### Search, Sort & Swipe Actions
- **Real-time search** across assignment titles, notes, subject tags, priority levels, and subtask items.
- **Sort** assignments by **Due Date**, **Priority**, or **Subject** (incomplete tasks always stay above completed ones).
- **Swipe gestures** for quick actions with an **Undo** snackbar.

### Color-Coded Subject Tags
- Comes with ready-to-use presets: **Mathematics**, **Science**, **English**, **Computer Science**, **Exam**, and **Test**.
- Create, edit, recolor, or delete tags freely in the **Subjects** tab, and filter your list by tapping any subject chip.

### Calendar Integration (In-App & External)
- Built-in monthly **Calendar** tab showing colored deadline dots per day, with quick **+ Add for Day** creation.
- Choose your preferred mode in **Settings → Calendar**:
  - **In-App Calendar** — keep everything inside Assignment Tracker.
  - **Default Android Calendar** — open your phone's default calendar app pre-filled with the deadline.
  - **Ask Every Time** — open Android's app chooser (Google Calendar, Samsung Calendar, Outlook, etc.).

### Google Classroom Calendar Sync (Offline)
- Import Google Classroom deadlines directly from your phone's synced Android Calendar in **Settings → Google Classroom Calendar Sync** without needing Google OAuth or internet access.
- Automatically detects synced Classroom calendars, creates color-coded **Subject Tags** per class, prevents duplicate imports, and provides a 1-tap **Sync** refresh button in the Assignments/Calendar app bar.

### Customizable Android Home Screen Widget
- Add a resizable live task widget directly from **Settings → Customize Home Widget → Add Widget to Home Screen** (or long-press your Home Screen → **Widgets** → **Assignment Tracker**).
- Live preview with customizable:
  - **Widget Title**
  - **Filter:** *Upcoming Tasks*, *Due Today & Overdue*, *By Subject*, or *Custom Pick*
  - **Style:** *Match App*, *Light*, *Dark*, *Indigo*, or frosted **Transparent**
  - **Max Tasks:** 3, 5, or 7 tasks
  - **Toggles:** Show/hide subject name, deadline, and completed tasks

### Offline Deadline Notifications
- Default reminder: **1 day before deadline** at **9:00 AM** (1×/day).
- Customize in **Settings → Notifications**:
  - **When to Start Notifying:** Same Day, 1, 2, 3, 5, or 7 days before deadline (notifies each day until due).
  - **Daily Frequency:** 1×, 2×, or 3× per day.
  - **Reminder Time** picker + **Test** button.
- Automatically skips completed tasks and restores scheduled reminders after a phone reboot.

### Cloud Sync & PC Web Access (Optional)
- Sign in under **Settings → Cloud Sync (Phone & PC)** with an email and password to sync assignments, subtasks, subject tags, and theme preferences between your Android phone and PC browser via **Supabase**.
- Works **offline-first** — changes save locally immediately and sync automatically when online (with live Supabase Realtime updates).
- Responsive **PC Web layout** switches automatically to a sidebar `NavigationRail` on wider screens.
- All Supabase tables are protected by Row Level Security (users can only access their own data), and you connect your own Supabase instance via `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` (or `--dart-define-from-file=supabase.local.json`).

### JSON Backup & Restore
- Export all assignments, subtasks, subject tags, and app settings to a portable `.json` file via **Settings → Backup & Restore**.
- Restore on a new phone or after reinstalling with your choice of **Merge** (keep existing data, skip duplicates) or **Replace** mode.

### Appearance & Themes
- Switch between **System**, **Light**, and **AMOLED Dark** modes.
- Personalize the app with **7 accent color themes**: *AT Teal*, *Indigo*, *Ocean Blue*, *Purple*, *Rose*, *Amber*, and *Emerald*.
- Built-in **How to Use** guide and **About App** dialog in **Settings**.

---

## Project Structure

```text
lib/
├── main.dart                  # App entry point, responsive layout & state coordination
├── config/
│   └── supabase_config.dart   # Supabase URL & publishable key configuration
├── data/
│   └── database_helper.dart   # Local SQLite (Android) / SharedPreferences (Web) storage
├── models/                    # Assignment, SubjectTag, AppSettings, WidgetConfig, NotificationSettings
├── screens/                   # Assignments, Calendar, Classroom Sync, Cloud Sync, Subjects, Settings, Widget Customizer
├── services/                  # Backup (JSON), Calendar, Classroom Sync, Cloud Sync, Home Widget, Local Notifications
├── theme/
│   └── app_theme.dart         # Light/Dark themes & 7 accent palettes
├── utils/
│   └── sync_uuid.dart         # Cross-device UUID v4 generator
└── widgets/                   # Assignment cards, form sheet, tag editor dialog
web/                           # Flutter Web entry point & PWA manifest
screenshots/                   # Edited app showcase screenshots for README
android/
└── app/src/main/kotlin/...    # Native Android widget, boot/notification receivers & SAF backup channel
test/
└── widget_test.dart           # Unit & widget tests
```

---

## Build & Install from Source

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.13.5`)
- Android SDK / Android Studio (JDK 17+)

### Option 1: Build a Release APK (No USB Debugging Needed)
```bash
git clone https://github.com/pix6el/AssigmentTracker.git
cd AssigmentTracker
flutter pub get
flutter build apk --release
```
1. Find the APK at `build/app/outputs/flutter-apk/app-release.apk`.
2. Copy it to your Android phone and tap to **Install**.

### Option 2: Install Directly Over USB
1. Enable **Developer Options** and **USB Debugging** on your Android device.
2. Connect via USB and run:
   ```bash
   flutter devices
   flutter run --release
   ```

### Updating Without Losing Data
> **Important:** Avoid `flutter install` when updating, as it uninstalls the existing app first and clears the local SQLite database.

To update in-place while **keeping all saved assignments, tags, and settings**:
```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
*(You can also copy `app-release.apk` to your phone and tap it — Android will offer **Update** and preserve your data.)*

### Run / Host the PC Web App
Run locally in Chrome on your PC:
```bash
flutter run -d chrome
```
Or build a static web bundle (`build/web/`) to host for free on **Vercel**, **GitHub Pages**, or **Cloudflare Pages**:
```bash
flutter build web --release
```

#### Automatic Cloudflare Pages Deployment
[`.github/workflows/deploy-web.yml`](.github/workflows/deploy-web.yml) automatically runs `flutter test`, builds `build/web/`, and deploys to **Cloudflare Pages** on every push to `main`:
- **Required GitHub Secrets** (*Settings → Secrets and variables → Actions*):
  - `CLOUDFLARE_API_TOKEN` — Cloudflare API token with **Cloudflare Pages: Edit** permission.
  - `CLOUDFLARE_ACCOUNT_ID` — Your Cloudflare Account ID.
  - `SUPABASE_URL` — Your Supabase Project URL.
  - `SUPABASE_PUBLISHABLE_KEY` — Your Supabase publishable (`sb_publishable_...`) key.
- **Optional Repository Variable:** `CLOUDFLARE_PROJECT_NAME` (defaults to `assignment-tracker`).

---

## Android Permissions

The app works completely offline by default; network access is only used if you opt into **Cloud Sync**.

| Permission | Purpose |
| :--- | :--- |
| `INTERNET` | Used only when you sign into optional Supabase Cloud Sync. |
| `POST_NOTIFICATIONS` | Displays your scheduled offline deadline reminders. |
| `RECEIVE_BOOT_COMPLETED` | Runs briefly after a phone restart solely to re-register deadline reminders. |
| `READ_CALENDAR` / `WRITE_CALENDAR` | Reads synced Google Classroom calendars for offline import and supports optional external Android Calendar integration. |

---

## Development & Testing

```bash
flutter analyze
flutter test
```

---

## License

This project is open source under the **MIT License** — see [LICENSE](LICENSE) for details.
