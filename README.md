# MOKİT — Sensory-Safe Classroom Acoustic Monitor

> **Silent, teacher-only haptic & push alerts for sudden classroom noise spikes — no extra light or sound in the classroom.**  
> *Abdullah Gül University (AGU) — Multidisciplinary Project Fair 2026*

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20(SDK%2034)-3DDC84?logo=android)](https://developer.android.com)
[![Protocol](https://img.shields.io/badge/Bluetooth-Classic%20SPP-0082FC?logo=bluetooth)](https://www.bluetooth.com)

---

## 1. Project Overview & Motivation

Sudden acoustic spikes in classrooms ($>70\text{ dBA}$) can trigger acute sensory overload, anxiety, and distress in autistic and sound-sensitive students (WHO classroom guideline: $\le 35\text{ dBA}$). Traditional classroom interventions—such as flashing traffic-light noise meters, audible buzzers, or verbal shushing—add further sensory load and disrupt learning.

**MOKİT** solves this with a closed, **zero-classroom-stimulus feedback loop**:
1. A standalone, battery-powered sensor unit (`MOKIT_Sensor`) monitors classroom noise peaks locally.
2. When a sustained noise spike exceeds the teacher's configured threshold ($60\text{--}85\text{ dBA}$), it transmits a trigger packet over **Bluetooth Classic (SPP)** to the teacher's mobile phone.
3. The **MOKİT Flutter App** alerts **only the teacher** via a discreet **double-pulse hardware vibration** (`[0, 350, 150, 350] ms`) and a **soundless Android push notification**, enabling calm intervention without startling students.

---

## 2. System Architecture & Communication Protocol

```text
┌───────────────────────────────────────┐         Bluetooth Classic (SPP)         ┌───────────────────────────────────────┐
│        MOKIT_Sensor (Hardware)        │ ──────────────────────────────────────► │      MOKİT Teacher App (Flutter)      │
│                                       │      "TRIGGER:<70-98>\n" / "SPIKE:"     │                                       │
│ • ESP32 DevKit (Classic BT SPP)       │                                         │ • Role-Based Auth (Admin / Teacher)   │
│ • SY-M213 Acoustic Sensor             │ ◄────────────────────────────────────── │ • Lesson Session Timer (30/40/50/Cust)│
│ • 220 ms Gap Bridging & 1.5 s Cooldown│              "TH:<60-85>\n"             │ • Double-Pulse Motor Vibration        │
│ • 3×AA (4.5V) in Matte-White 3D Box   │        (Live Threshold Syncing)         │ • Soundless Lock-Screen Notifications │
└───────────────────────────────────────┘                                         └───────────────────────────────────────┘
