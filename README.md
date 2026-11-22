# Assignment Tracker

A clean, distraction-free, **100% offline** Flutter student planner for tracking assignments, exams, tests, and deadlines on Android. All assignments, subject tags, and settings are stored privately on your device in a local SQLite database.

## Download (No Coding Required)

- **[Download Latest Android APK](https://github.com/pix6el/AssigmentTracker/releases/latest)**
  1. Open the link on your Android phone and tap `AssignmentTracker-v1.0.0.apk` under **Assets**.
  2. Open the downloaded file and tap **Install** (allow **Install unknown apps** if prompted).

---

## Features

- **Assignment & Deadline Tracking**
  - Add assignments with title, optional notes, subject tag, and due date/time.
  - Quick deadline shortcuts (*Today 11:59 PM*, *Tomorrow 11:59 PM*, *In 7 Days*).
  - Summary counters for **Pending**, **Due Soon**, **Overdue**, and **Done** tasks.
  - Filter by subject tag and toggle completed tasks on or off.
- **Color-Coded Subject Tags**
  - Comes with ready-to-use presets: **Mathematics**, **Science**, **English**, **Computer Science**, **Exam**, and **Test**.
  - Create, edit, recolor, or delete tags freely in the **Subjects** tab.
- **Calendar Options (In-App & External)**
  - Built-in monthly **Calendar** tab with colored deadline dots per day.
  - Choose your preferred calendar mode in **Settings → Calendar**:
    - **In-App Calendar** — keep everything inside Assignment Tracker's Calendar tab.
    - **Default Android Calendar** — open your phone's default Android Calendar app pre-filled with the deadline.
    - **Ask Every Time** — open Android's app chooser to pick Google Calendar, Samsung Calendar, Outlook, or any other calendar app.
- **Customizable Android Home Screen Widget**
  - Add a resizable live task widget directly to your Android home screen (**Settings → Customize Home Widget → Add Widget to Home Screen**, or long-press Home Screen → **Widgets** → **Assignment Tracker**).
  - Live preview with customizable:
    - **Widget Title**
    - **Filter:** *Upcoming Tasks*, *Due Today & Overdue*, *By Subject*, or *Custom Pick* (hand-pick exact tasks)
    - **Style:** *Match App*, *Light*, *Dark*, *Indigo*, or modern frosted **Transparent**
    - **Max Tasks:** 3, 5, or 7 tasks
    - **Toggles:** Show/hide subject name, deadline, and completed tasks
- **Offline Deadline Notifications**
  - Default reminder: **1 day before deadline** at **9:00 AM** (1×/day).
  - Customize in **Settings → Notifications**:
    - **When to Start Notifying:** Same Day, 1, 2, 3, 5, or 7 days before deadline (notifies each day until due).
    - **Daily Frequency:** 1×, 2×, or 3× per day.
    - **Reminder Time** picker + **Test** button.
  - Reminders automatically skip completed assignments and are restored after a phone reboot.
- **Appearance & Help**
  - Switch instantly between **System**, **Light**, and **Dark** themes.
  - Built-in **How to Use** guide and **About App** dialog in **Settings**.

---

## How to Install on Android

### Option 1: Build an APK and Install on Your Phone (No USB Debugging Needed)
1. Open a terminal in the project folder and build the release APK:
   ```powershell
   flutter build apk --release
   ```
2. Locate the APK at:
   ```text
   build\app\outputs\flutter-apk\app-release.apk
   ```
3. Copy `app-release.apk` to your Android phone (via USB, Google Drive, Telegram/WhatsApp, etc.).
4. Tap the APK on your phone and select **Install** (enable **Install unknown apps** if prompted).

### Option 2: Install Over USB
1. On your Android phone, enable **Developer Options** (*Settings → About phone → tap Build number 7 times*) and turn on **USB debugging**.
2. Connect your phone via USB and tap **Allow** on the USB debugging prompt.
3. Verify your device is detected:
   ```powershell
   flutter devices
   ```
4. Build and install:
   ```powershell
   flutter run --release
   ```

### Updating the App Without Losing Your Data
> **Important:** Avoid running `flutter install` when updating, because it uninstalls the existing app first and clears the local SQLite database.

To update in-place while **keeping all saved assignments, tags, and settings**:
```powershell
flutter build apk --release
adb install -r build\app\outputs\flutter-apk\app-release.apk
```
*(You can also copy `app-release.apk` to your phone and tap it—Android will offer **Update** and preserve your data.)*

---

## Android Permissions Explained

This app has **no internet permission** and never sends data off your device.

- **Notifications (`POST_NOTIFICATIONS`)** — Used to display your scheduled deadline reminders.
- **Run at startup (`RECEIVE_BOOT_COMPLETED`)** — Runs briefly after a phone restart solely to re-register your scheduled deadline alarms so reminders aren't lost on reboot.
- **Calendar (`READ_CALENDAR` / `WRITE_CALENDAR`)** — Declared for optional Android Calendar provider integration.

---

## Development & Testing

Run static analysis and unit/widget tests:
```powershell
flutter analyze
flutter test
```
