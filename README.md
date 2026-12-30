<div align="center">

# BukuNiaga

**Offline-first Android app for small businesses to manage orders, flexible product pricing, reminders, and monthly profit & loss.**

![Flutter](https://img.shields.io/badge/Flutter-Android-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-Offline--First-003B57?logo=sqlite&logoColor=white)
![Android](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

[Download Latest APK](https://github.com/zany04/Buku-Niaga/releases/latest) · [Features](#key-features) · [Screenshots](#screenshots) · [Tech Stack](#tech-stack) · [Run Locally](#run-locally)

</div>

---

## Overview

**BukuNiaga** is a lightweight, offline-first mobile application built with Flutter and SQLite for small business owners, home-based sellers, and caterers. Everything—customer bookings, product catalogs, custom business branding, expenses, and scheduled reminders—is stored directly on the device with no internet connection, account login, or cloud backend required.

The app interface is currently written in **Bahasa Melayu** with a warm maroon-and-cream Material theme, designed for fast daily record keeping on a phone.

---

## Screenshots

<div align="center">
  <table>
    <tr>
      <th align="center">Orders (Pesanan)</th>
      <th align="center">Menu Catalog</th>
      <th align="center">Finance &amp; P&amp;L</th>
      <th align="center">Settings &amp; Branding</th>
    </tr>
    <tr>
      <td align="center">
        <img src="screenshots/orders.jpg" alt="Orders screen" width="200" />
      </td>
      <td align="center">
        <img src="screenshots/menu.jpg" alt="Menu screen" width="200" />
      </td>
      <td align="center">
        <img src="screenshots/finance.jpg" alt="Finance screen" width="200" />
      </td>
      <td align="center">
        <img src="screenshots/settings.jpg" alt="Settings screen" width="200" />
      </td>
    </tr>
  </table>
</div>

<!-- Optional second row: remove these comment tags if you want to showcase extra screens
<div align="center">
  <table>
    <tr>
      <th align="center">Booking Form</th>
      <th align="center">Cancel Confirmation</th>
    </tr>
    <tr>
      <td align="center">
        <img src="screenshots/booking-form.png" alt="Booking form screen" width="200" />
      </td>
      <td align="center">
        <img src="screenshots/cancel-dialog.png" alt="Cancel booking dialog" width="200" />
      </td>
    </tr>
  </table>
</div>
-->

---

## Key Features

* **Custom Business Branding** — Change the business name (up to 40 characters) and pick or remove a custom logo from the phone's gallery directly inside **Tetapan**. Updates headers and logos across the app immediately via `ValueNotifier` and persists offline using `shared_preferences` and app document storage.
* **Flexible Product / Menu Catalog** — Create, edit, delete, and pull-to-refresh items priced per **pack**, **kg**, or **g** with customizable base quantities (e.g., RM25 per 500g), quick-pick quantity chips, and live price previews. Deleting an item leaves existing bookings unchanged.
* **Order & Booking Management** — Track customer bookings with weight/quantity-based pricing, delivery fees, deposits, and due dates across **Processing**, **Completed**, and **Cancelled (Batal)** statuses, with confirmation dialogs before cancelling.
* **Offline 24-Hour Reminders** — Schedules local Android notifications ahead of upcoming bookings using `flutter_local_notifications` and `timezone`, with a safe UTC+8 fallback (`Asia/Kuala_Lumpur` / `Asia/Singapore`) and exact alarm / boot-completion handling.
* **Finance & Profit/Loss Tracking** — Set an initial budget, log monthly expenses, calculate **Hasil Jualan** (automatically excluding cancelled orders), and view monthly profit/loss summaries and charts.

---

## Tech Stack

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| Framework | Flutter (Dart) | Android UI and reactive state (`ValueNotifier`) |
| Local Database | SQLite (`sqflite`) | Offline storage for menus, bookings, and expenses |
| Preferences & Files | `shared_preferences`, `path_provider`, `path` | Persisting custom business name and saved logo files |
| Media Picker | `image_picker` | Native Android gallery picker for business logos |
| Notifications | `flutter_local_notifications`, `timezone` | Scheduled 24-hour local reminders (UTC+8) |
| Platform Target | Android (`compileSdk 37`, NDK `28.2.13676358`) | Core library desugaring enabled for notification APIs |

---

## Project Structure

```text
lib/
├── main.dart                         # App entry point and guarded service initialization
├── models/
│   ├── booking.dart                  # Booking model & status definitions
│   └── menu_item.dart                # MenuItem model & PriceUnit enum (pack, kg, g)
├── screens/
│   ├── orders_screen.dart            # Pesanan tab (order list, status tabs, cancel dialog)
│   ├── booking_form_screen.dart      # Create / edit booking form
│   ├── menu_screen.dart              # Senarai Menu tab (CRUD bottom sheet & delete dialog)
│   ├── finance_screen.dart           # Kewangan tab (budget, expenses, revenue & P&L)
│   └── settings_screen.dart          # Tetapan screen (hosts BusinessProfileCard & prefs)
├── services/
│   ├── database_service.dart         # Singleton SQLite CRUD helper
│   ├── business_profile_service.dart # Reactive business name & logo persistence
│   ├── notification_service.dart     # Local 24-hour reminders with UTC+8 fallback
│   └── prefs_service.dart            # App preferences helper
├── theme/
│   └── app_theme.dart                # Maroon & cream palette and Material theme
├── utils/
│   └── formatters.dart               # RM currency and quantity formatters
└── widgets/
    ├── app_logo.dart                 # Reactive custom logo with storefront icon fallback
    ├── business_profile_card.dart    # Logo picker & business name editor card
    └── finance_chart.dart            # Financial summary chart widget
```

---

## Install the APK (Android)

1. Download the latest APK (`52.3 MB`) from the [**Releases**](https://github.com/zany04/Buku-Niaga/releases/latest) page on your Android phone.
2. Open the downloaded `.apk` file and allow installation from unknown sources if prompted.
3. Launch **Buku Niaga** and tap **Allow** when asked for notification permission so booking reminders can trigger.

---

## Run Locally

### Prerequisites
* Flutter SDK and Dart installed on your machine
* Android SDK **Platform 37** and **NDK `28.2.13676358`** (or let Gradle download them on first build)
* An Android emulator (e.g., Pixel 9) or a physical Android device with **USB debugging** enabled

> **Note:** This project targets **Android only** because `sqflite` and `flutter_local_notifications` are configured for mobile storage and alarms.

### Steps

```bash
# 1. Clone the repository
git clone [https://github.com/zany04/Buku-Niaga.git](https://github.com/zany04/Buku-Niaga.git)
cd bizmanage

# 2. Install Flutter dependencies
flutter pub get

# 3. Confirm an Android device or emulator is connected
flutter devices

# 4. Run in debug mode
flutter run

# 5. (Optional) Build a standalone release APK
flutter build apk --release
```

The compiled APK will be output to `build/app/outputs/flutter-apk/app-release.apk`.

---

## Author

**Syafiq Izzani** · [![LinkedIn](https://img.shields.io/badge/LinkedIn-0A66C2?style=flat-square&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/syafiqizzani)

izzanisyafiq22@gmail.com
