<div align="center">
  <img src="assets/images/app_logo.png" alt="Assignment Tracker Logo" width="110" />

  <h1>Assignment Tracker</h1>

  <p>
    A clean, distraction-free, <strong>100% offline</strong> Flutter student planner for tracking assignments, exams, subtasks, and deadlines on Android.
  </p>

  <p>
    <a href="https://github.com/pix6el/AssigmentTracker/releases/latest">
      <img src="https://img.shields.io/github/v/release/pix6el/AssigmentTracker?label=Download%20APK&color=14897B&style=for-the-badge" alt="Download Latest Release" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-Android-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter Android" />
    <img src="https://img.shields.io/badge/100%25-Offline-2E7D32?style=for-the-badge" alt="100% Offline" />
  </p>
</div>

---

All assignments, subtasks, subject tags, and settings are stored privately on your device in a local SQLite database — **no account, no cloud, and no internet permission required**.

## Download (No Coding Required)

1. Open the **[Latest Release](https://github.com/pix6el/AssigmentTracker/releases/latest)** on your Android phone.
2. Download the `.apk` file under **Assets**.
3. Open the downloaded file and tap **Install** *(allow **Install unknown apps** if prompted)*.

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
- Import Google Classroom deadlines directly from your phone's synced Android Calendar in **Settings → Google Classroom Calendar Sync** — with **zero internet permission** and **no Google OAuth setup required**.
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
├── main.dart                  # App entry point & state coordination
├── data/
│   └── database_helper.dart   # Local SQLite database & migrations
├── models/                    # Assignment, SubjectTag, AppSettings, WidgetConfig, NotificationSettings
├── screens/                   # Assignments, Calendar, Classroom Sync, Subjects, Settings, Widget Customizer
├── services/                  # Backup (JSON), Calendar, Classroom Sync, Home Widget, Local Notifications
├── theme/
│   └── app_theme.dart         # Light/Dark themes & 7 accent palettes
└── widgets/                   # Assignment cards, form sheet, tag editor dialog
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

---

## Android Permissions

This app declares **no internet permission** and never sends data off your device.

| Permission | Purpose |
| :--- | :--- |
| `POST_NOTIFICATIONS` | Displays your scheduled offline deadline reminders. |
| `RECEIVE_BOOT_COMPLETED` | Runs briefly after a phone restart solely to re-register deadline reminders. |
| `READ_CALENDAR` / `WRITE_CALENDAR` | Reads synced Google Classroom calendars for offline import and supports optional external Android Calendar integration. |

---

## Development & Testing

```bash
flutter analyze
flutter test
```
