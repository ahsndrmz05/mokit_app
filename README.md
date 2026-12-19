# MOKİT — Sensory-Safe Classroom Acoustic Monitor

> **Silent, teacher-only haptic & push alerts for sudden classroom noise spikes — no extra light or sound in the classroom.**
>
> *Abdullah Gül University (AGU) — Multidisciplinary Project Fair 2026*

## 1. Project Overview & Motivation

Sudden acoustic spikes in classrooms ($>70\text{ dBA}$) can trigger acute sensory overload, anxiety, and distress in autistic and sound-sensitive students (WHO classroom guideline: $\le 35\text{ dBA}$). Traditional classroom interventions—such as flashing traffic-light noise meters, audible buzzers, or verbal shushing—add further sensory load and disrupt learning.

**MOKİT** solves this with a closed, **zero-classroom-stimulus feedback loop**:

1. A standalone, battery-powered sensor unit (`MOKIT_Sensor`) monitors classroom noise peaks locally.

2. When a sustained noise spike exceeds the teacher's configured threshold ($60\text{--}85\text{ dBA}$), it transmits a trigger packet over **Bluetooth Classic (SPP)** to the teacher's mobile phone.

3. The **MOKİT Flutter App** alerts **only the teacher** via a discreet **double-pulse hardware vibration** (`[0, 350, 150, 350] ms`) and a **soundless Android push notification**, enabling calm intervention without startling students.

4. If a situation cannot be handled by the teacher alone during an ongoing session, the teacher can tap **Alert Principal — Need Help** to send an urgent notification specifying their assigned **class section** so the school principal can immediately escort sensitive students out of the classroom.

## 2. System Architecture & Software Implementation

* **Hardware Node (`MOKIT_Sensor`):** `ESP32 DevKit` + `SY-M213` acoustic sensor powered by `3×AA` ($4.5\text{ V}$) inside a matte-white 3D-printed enclosure, using $220\text{ ms}$ gap bridging and a $1.5\text{ s}$ alert cooldown.

* **Two-Way Bluetooth Serial (SPP) Engine (`flutter_bluetooth_serial`):** Automatically discovers and binds to the paired `MOKIT_Sensor` device, maintains a buffered UTF-8 stream listener, parses incoming spike packets (`TRIGGER:<70-98>` / `SPIKE:` / numeric dBA), and pushes real-time slider updates (`TH:<60-85>\n`) back to the ESP32 firmware.

* **Sensory-Safe Haptic & Silent Notification Pipeline (`vibration` + `flutter_local_notifications`):**

  * Triggers a distinct double-pulse motor pattern (`0 ms` delay, `350 ms` vibrate, `150 ms` pause, `350 ms` vibrate) independent of system keyboard haptic settings.

  * Posts high-priority, **soundless** (`playSound: false`) lock-screen notifications so alerts work even when the phone is locked in the teacher's pocket.

* **Session-Scoped Monitoring & Principal Escalation:**

  * Alerts are strictly gated behind an active lesson countdown timer (`30`, `40`, `50` minutes, or custom interval) so teachers are never disturbed between classes.

  * During an active session, teachers can tap **Alert Principal — Need Help (Class X)** to dispatch an urgent escalation notification (`"There is a sound spike for sensitive children, immediately take the children out of the <class> class"`) with a triple-pulse vibration alert (`[0, 400, 120, 400, 120, 400] ms`).

* **Enhanced Admin Portal (Principal Role) & Teacher CRUD:**

  * **Account Management:** School administrators can register new lecturers, **edit** existing accounts (name, email, passkey, and **class section** such as `3-A` → `4-A`), **copy** login credentials in one tap, and **delete** accounts with confirmation dialogs.

  * **Editable Class Sections:** Both the Admin (in the edit dialog) and the Teacher (via the header edit button on their dashboard) can update the teacher's active class section dynamically.

  * **Teacher Spike Statistics Table:** Displays a live summary table tracking each teacher's assigned **Class Section**, total **Spikes Handled**, and **Principal Alerts** sent, alongside cumulative school totals.

  * **Urgent Assistance Requests Feed:** Lists active escalation requests from ongoing teacher sessions with timestamps and a **Mark Done / Resolved** toggle.

## 3. Mobile Application Walkthrough & Screenshots

### Authentication & Role-Based Access
| Admin Login | Teacher Login |
| :---: | :---: |
| <img src="screenshots/Admin_login.jpg" width="240"/> | <img src="screenshots/Teacher_login.jpg" width="240"/> |

### Admin Portal (Lecturer Management)
| Register New Teacher | Teacher Assigned & Credentials Copied |
| :---: | :---: |
| <img src="screenshots/Create_new_teacher_account.jpg" width="240"/> | <img src="screenshots/New_teacher_assigned.jpg" width="240"/> |

### Teacher Monitor & Session Timer Workflow
| Permission Prompt | Teacher Dashboard |
| :---: | :---: |
| <img src="screenshots/Allow_to_send_notification.jpg" width="200"/> | <img src="screenshots/Teacher_dashboard.jpg" width="200"/> |

### Active Monitoring & Silent Spike Alerts
| Active Countdown Session | Silent Push Notification (> dBA) | Spike Counter & Timestamp Log |
| :---: | :---: | :---: |
| <img src="screenshots/Session_screen.jpg" width="220"/> | <img src="screenshots/Notification_overlimit_dBA.jpg" width="220"/> | <img src="screenshots/Session_last_spike_timestamp.jpg" width="220"/> |

### Class Section & Updated Session

| Update Class Section | Updated Session Page |
| :---: | :---: |
| <img src="screenshots/Teacher_update_section.jpg" width="260" alt="Update Current Class Section Dialog" /> | <img src="screenshots/Updated_Session_page.jpg" width="260" alt="Updated Active Session Screen" /> |

### Principal Escalation (SOS)

| Confirm Urgent Alert | Principal Notified |
| :---: | :---: |
| <img src="screenshots/Notify_principle.jpg" width="260" alt="Alert School Principal Confirmation Dialog" /> | <img src="screenshots/Principle_notified.jpg" width="260" alt="Principal Notified Confirmation Banner" /> |

### Admin Assistance Requests

| Urgent Assistance Request | Resolved Request |
| :---: | :---: |
| <img src="screenshots/Immediate_request.jpg" width="260" alt="Admin Portal Urgent Assistance Requests" /> | <img src="screenshots/Resolved_immediate_request.jpg" width="260" alt="Admin Portal Resolved Assistance Request" /> |

### Notifications & Spike Statistics

| Notification Shade (Dual-Tier Alerts) | Teacher Spike Statistics |
| :---: | :---: |
| <img src="screenshots/Notifications.jpg" width="260" alt="OS Notification Shade Alerts" /> | <img src="screenshots/Spike_statistics.jpg" width="260" alt="Teacher Spike Statistics Table" /> |
```[cite: 59, 60, 61, 62, 63, 64, 65, 66, 68]
---

## 4. Demo Credentials (For Live Testing)

Use the **Admin Login** or **Teacher Login** quick-fill chips on the sign-in screen, or enter these credentials manually:

| Role | Email | Password | Capabilities | 
| ----- | ----- | ----- | ----- | 
| **Teacher** | `teacher@gmail.com` | `123456` | Pair ESP32, update class section (e.g. `4-A`), adjust sensitivity ($60\text{--}85\text{ dBA}$), run timed sessions, receive silent alerts, send urgent **Alert Principal** escalation | 
| **Admin (Principal)** | `admin@gmail.com` | `admin123` | Register, **edit**, **delete** teacher accounts, update class sections, copy credentials, monitor **Teacher Spike Statistics** table, and resolve urgent assistance alerts | 

## 5. Installation & Build Instructions

### Prerequisites

* **Flutter SDK:** `>= 3.0.0 < 4.0.0`

* **Android Target:** Android 12+ (API 31–34) with Bluetooth Classic & Notification permissions enabled

* **Gradle Requirements:** Core library desugaring enabled (`com.android.tools:desugar_jdk_libs:2.0.4`) for `flutter_local_notifications`

### Run Locally

1. Clone the repository: `git clone https://github.com/ahsndrmz05/mokit_app.git`

2. Enter the project folder: `cd mokit_app`

3. Install dependencies: `flutter pub get`

4. Run on a connected Android device: `flutter run`

### Build Release APK

* Run `flutter build apk --release` (outputs to `build/app/outputs/flutter-apk/app-release.apk`).

### First-Time Android Setup

1. Pair **`MOKIT_Sensor`** once in Android system Bluetooth settings.

2. Open **MOKİT Classroom** and allow **Nearby Devices** and **Notifications** permissions when prompted.

3. Tap the status pill until it turns green (**`Connected: MOKIT_Sensor`**), select a lesson duration, and tap **Start Session**.

## 6. Validation & Field Test Summary (11 Dec 2026)

* **40-Minute Continuous Session Stability:** Verified zero Bluetooth drops during full-length classroom simulations with the ESP32 sealed inside the matte-white 3D-printed enclosure.

* **Acoustic Spike Filtering (**$60\text{--}85\text{ dBA}$**):** Multi-room tuning confirmed that `220 ms` gap bridging and `1.5 s` cooldown prevent false positives from normal speech while capturing sudden spikes ($70\text{--}86\text{ dBA}$ estimated).

* **Background & Lock-Screen Delivery:** Confirmed 5/5 silent haptic + status-bar alert deliveries with the app running in the background (`< 1 s` latency).

## 7. Multidisciplinary Team & UN SDGs

- **Computer Engineering — Ahsen Durmaz:** End-to-end Android/Flutter software development (mokit_app), featuring:

  - **Role-Based UI & Session Control:** Admin portal for lecturer registration and credential distribution, plus a Teacher Dashboard with preset (30/40/50 min) and custom countdown timers that gate alerts strictly to active class hours.

  - **Two-Way Bluetooth Serial (SPP):** Automated pairing and buffered UTF-8 stream handling via flutter_bluetooth_serial to parse incoming spike packets (TRIGGER: / SPIKE:) and push real-time sensitivity updates (TH:<60-85>\n) to the ESP32.

  - **Silent Alert Pipeline & Android Compatibility:** Combined direct motor control (vibration double-pulse pattern [0, 350, 150, 350] ms) with high-priority, soundless notifications (flutter_local_notifications), configuring Android 12+ Bluetooth/notification runtime permissions and Gradle core library desugaring for production APK release.

  - **Localization & Field Validation:** Standardized all UI strings and alert banners into English and verified alert reliability, background delivery, and threshold tuning (60–85 dBA) across live room tests.
- **Electrical & Electronics Engineering — Muhammet Özdemir:** Built the breadboard-free `ESP32 + SY-M213` acoustic sensor circuit with 4.5V (`3×AA`) power integration, and embedded firmware (MOKIT_Sensor SPP, `220 ms` gap bridging, `1.5 s` cooldown, `70–98` spike scale). Completed end-to-end sound sensor calibration compatible with both battery and PC power, along with all hardware, Bluetooth, and mobile app trigger test runs.
- **Architecture — Yaren Öztürk & Serkan Keçeli:** Custom 3D-printed protective enclosure (`147 × 71 × 35 mm`), acoustic aperture (`Ø14` mic grille), snap-fit battery hatch, and classroom spatial placement.
- **Psychology — Tuana Şahin:** Sensory-overload literature review, 4-item Sensory Safety Checklist, calm matte-white color selection, and vibration/cooldown evaluation.

**Instructors:** Ramazan Ünlü, Mehmet Eren Nalici  
**UN SDG Alignment:** SDG 3 (Target 3.4) • SDG 4 (Targets 4.5, 4.a) • SDG 10 (Target 10.2)

---

## 8. Responsible AI Attribution

AI tools were used responsibly during development as a supportive debugging assistant (resolving Android 12+ Bluetooth runtime permissions and Gradle core library desugaring) and for technical English refinement. All system architecture, software implementation, hardware assembly, 3D modeling, and live acoustic calibration tests were executed and verified by the student team.
