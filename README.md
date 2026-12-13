<div align="center">
  <img src="docs/readme/banner.png" alt="TapTrack: class attendance with one tap of a school ID" width="100%" />
  <br /><br />
  <a href="https://github.com/manalogadiel/taptrack/releases/latest"><img src="https://img.shields.io/badge/Download_APK-v1.0.2-FF5A1F?style=for-the-badge&logo=android&logoColor=white" alt="Download the APK, version 1.0.2" /></a>
  <img src="https://img.shields.io/badge/Flutter-231C19?style=for-the-badge&logo=flutter&logoColor=white" alt="Built with Flutter" />
  <img src="https://img.shields.io/badge/NFC-231C19?style=for-the-badge&logo=nfc&logoColor=white" alt="Uses NFC" />
  <img src="https://img.shields.io/badge/Works_offline-231C19?style=for-the-badge" alt="Works offline" />
  <br /><br />
  <a href="#sustainable-development-goals"><b>SDGs</b></a> &nbsp;&middot;&nbsp;
  <a href="#what-is-taptrack"><b>About</b></a> &nbsp;&middot;&nbsp;
  <a href="#how-it-works"><b>How it works</b></a> &nbsp;&middot;&nbsp;
  <a href="#features"><b>Features</b></a> &nbsp;&middot;&nbsp;
  <a href="#install"><b>Install</b></a> &nbsp;&middot;&nbsp;
  <a href="#team"><b>Team</b></a> &nbsp;&middot;&nbsp;
  <a href="#for-developers"><b>For developers</b></a>
</div>

<br />

## Sustainable Development Goals

<table>
  <tr>
    <td width="170" align="center">
      <img src="docs/readme/sdg-4.png" alt="SDG 4: Quality Education" width="140" />
    </td>
    <td>
      <h3>SDG 4: Quality Education</h3>
      Roll call takes time away from the lesson. With TapTrack, students tap their ID as they walk in and the professor can start teaching. Each session also keeps a clear record of who was late or absent, so professors can follow up with those students.
    </td>
  </tr>
  <tr>
    <td width="170" align="center">
      <img src="docs/readme/sdg-12.png" alt="SDG 12: Responsible Consumption and Production" width="140" />
    </td>
    <td>
      <h3>SDG 12: Responsible Consumption and Production</h3>
      A paper attendance sheet is used once per class, then filed or thrown away. TapTrack keeps each record on the phone as a PDF, so paper is only used when someone needs a printed copy. It also uses the ID students already carry, with no new cards to make.
    </td>
  </tr>
</table>

## What is TapTrack?

TapTrack is a mobile app that replaces the paper attendance sheet. The professor opens a class on their phone, and each student taps their school ID on it. The app saves the student's name, the time, and whether they are present or late.

It does not need internet in the classroom.

<div align="center">
  <img src="docs/readme/nfc-tap.gif" alt="Illustration of a school ID tapping a phone, then the phone showing Marked Present" width="100%" />
  <br /><br />
  <sub>Illustration of an ID tap. Names and numbers are samples.</sub>
</div>

### Why we made it

| | Paper sheet | TapTrack |
| :--- | :--- | :--- |
| **Checking in** | Pass the sheet around and sign | Tap the ID on the phone |
| **Time of arrival** | Usually not written down | Saved on every tap |
| **Late students** | Professor has to remember | Marked late after the grace period |
| **Signing for a friend** | Only needs a pen | Needs the friend's ID or phone |
| **After class** | Count and encode by hand | PDF is ready to share or print |

## How it works

<table>
  <tr>
    <td width="25%" align="center" valign="top"><img src="docs/readme/step-1.png" alt="Step 1" width="100%" /><br /><b>Start the class</b><br />The professor picks a class and starts attendance.</td>
    <td width="25%" align="center" valign="top"><img src="docs/readme/step-2.png" alt="Step 2" width="100%" /><br /><b>Tap the ID</b><br />Students tap their school ID on the back of the phone.</td>
    <td width="25%" align="center" valign="top"><img src="docs/readme/step-3.png" alt="Step 3" width="100%" /><br /><b>Get marked</b><br />The app finds the student and marks them present or late.</td>
    <td width="25%" align="center" valign="top"><img src="docs/readme/step-4.png" alt="Step 4" width="100%" /><br /><b>Get the PDF</b><br />Ending the session marks the rest absent. The PDF is ready.</td>
  </tr>
</table>

### What the app does on each tap

```mermaid
flowchart TD
    A([Student taps ID]) --> B[Read the card number]
    B --> C{{Is the card registered?}}
    C -- No --> D[Professor fills in a short form]
    D --> F
    C -- Yes --> E{{Already checked in?}}
    E -- Yes --> G[Show: Already checked in]
    E -- No --> F{{Within the grace period?}}
    F -- Yes --> H[Mark present]
    F -- No --> I[Mark late]
    classDef step fill:#FFEDE3,stroke:#FF5A1F,color:#26201D
    classDef ask fill:#FFFFFF,stroke:#FF5A1F,color:#26201D
    classDef good fill:#1A7F45,stroke:#1A7F45,color:#FFFFFF
    classDef warn fill:#F5C542,stroke:#C99A1A,color:#26201D
    class A,B,D,G step
    class C,E,F ask
    class H good
    class I warn
```

The grace period is 15 minutes by default.

> [!NOTE]
> TapTrack only **reads** the card number. It never writes to the ID, so the card still works anywhere else the school uses it.

### Three ways to check in

| Method | When to use it |
| :--- | :--- |
| **NFC tap** | The student has a registered school ID. |
| **QR code** | The student forgot their ID or the phone has no NFC. The code in the student's app changes every 30 seconds. |
| **Manual entry** | Neither of the above works. The professor types the SR code and name. |

## Features

<table>
  <tr>
    <th width="50%">For professors</th>
    <th width="50%">For students</th>
  </tr>
  <tr>
    <td valign="top">
      <ul>
        <li>A folder for each course, with its students and past sessions</li>
        <li>Today's classes with present, late and absent counts</li>
        <li>Weekly schedule, typed in or imported from Schediel</li>
        <li>On-the-spot registration for new cards</li>
        <li>Attendance that can be corrected after class</li>
        <li>A4 attendance PDF to preview, share or print</li>
        <li>Home screen widget on Android</li>
        <li>4-digit PIN lock</li>
      </ul>
    </td>
    <td valign="top">
      <ul>
        <li>Digital ID with a changing QR code</li>
        <li>School ID registration from their own phone</li>
        <li>Class schedule on the phone</li>
        <li>Profile photo and editable details</li>
        <li>Light and dark themes</li>
      </ul>
    </td>
  </tr>
</table>

## Install

1. Open the [latest release](https://github.com/manalogadiel/taptrack/releases/latest) and download the APK file.
2. Open the file on your Android phone. If asked, allow installs from this source.
3. Turn on **NFC** in your phone settings.
4. Open TapTrack and create a **Professor** or **Student** account.

| | What you need |
| :--- | :--- |
| **Phone** | Android 7.0 or newer |
| **To scan IDs** | A phone with NFC |
| **To scan QR codes** | A camera |
| **Internet** | Only for syncing registrations and schedules between phones |

## Known limits

- **iPhone:** iPhones cannot read MIFARE Classic cards, the type used by the school ID we tested. Use the QR code instead.
- **Card check:** TapTrack knows the card, not the person holding it. The professor should still look at who is tapping.
- **Backup:** Attendance records are not backed up online. Share or save the PDFs you need before removing the app.

## Team

<table>
  <tr>
    <td width="20%" align="center" valign="top"><a href="https://github.com/manalogadiel"><img src="docs/readme/team/gadiel.png" alt="Gadiel Gospel L. Manalo" width="120" /></a><br /><b>Gadiel Gospel L. Manalo</b><br />Group Leader and Lead Developer</td>
    <td width="20%" align="center" valign="top"><a href="https://github.com/C4-H6-O5"><img src="docs/readme/team/mhalik.png" alt="Mhalik B. Perez" width="120" /></a><br /><b>Mhalik B. Perez</b><br />UI/UX Designer and Frontend Developer</td>
    <td width="20%" align="center" valign="top"><img src="docs/readme/team/rejc.png" alt="Rejc C. Guillo" width="120" /><br /><b>Rejc C. Guillo</b><br />Backend, Database, and Security Developer</td>
    <td width="20%" align="center" valign="top"><img src="docs/readme/team/vhenise.png" alt="Vhenise Rich Cole L. Bulaon" width="120" /><br /><b>Vhenise Rich Cole L. Bulaon</b><br />Manual QA Tester and Documentation Lead</td>
    <td width="20%" align="center" valign="top"><img src="docs/readme/team/iah.png" alt="Iah Shanelle E. Velasco" width="120" /><br /><b>Iah Shanelle E. Velasco</b><br />Automated QA Tester</td>
  </tr>
</table>

## For developers

<details>
<summary><b>Tech stack</b></summary>
<br />

| Part | Built with |
| :--- | :--- |
| App | Flutter and Dart |
| Storage on the phone | SQLite (`sqflite`) |
| Card reading | `nfc_manager` |
| QR codes | `qr_flutter`, `mobile_scanner` |
| PDF | `pdf`, `printing`, `share_plus` |
| Online sync (optional) | Cloudflare Workers and D1 |

</details>

### How the parts connect

```mermaid
flowchart TD
    ID[School ID] -- NFC --> P
    S[Student phone] -- QR code --> P[Professor phone]
    P --> DB[(SQLite on the phone)]
    DB --> PDF[Attendance PDF]
    S -. registration .-> C[(Cloudflare sync)]
    C -. registration .-> P
    P -. schedules .-> C
    C -. schedules .-> S
    classDef main fill:#FF5A1F,stroke:#D93C05,color:#26201D
    classDef part fill:#FFEDE3,stroke:#FF5A1F,color:#26201D
    class P main
    class ID,S,DB,PDF,C part
```

Solid lines work offline. Dotted lines need internet. Attendance records stay on the professor's phone.

### Run it

You need the Flutter SDK with Dart 3.13.3 or newer, and an Android phone with USB debugging on. Emulators cannot read NFC cards.

```sh
git clone https://github.com/manalogadiel/taptrack.git
cd taptrack
flutter pub get
flutter run
```

### Test and build

| Task | Command |
| :--- | :--- |
| Check the code | `flutter analyze` |
| Run the app tests | `flutter test` |
| Run the sync server tests | `node --test cloud/registration-worker.test.mjs` |
| Build the APK | `flutter build apk --release` |

The app works without the sync server. To set one up, follow the [cloud guide](cloud/README.md).

<details>
<summary><b>Project folders</b></summary>
<br />

| Folder | What is inside |
| :--- | :--- |
| [`lib/ui`](lib/ui) | Screens and widgets |
| [`lib/services`](lib/services) | NFC, QR, PDF, PIN lock, schedule import and sync |
| [`lib/data`](lib/data) | Database, models and queries |
| [`lib/core`](lib/core) | Theme and small helpers |
| [`cloud`](cloud) | Sync server and its database migrations |
| [`test`](test) | Automated tests |
| [`docs`](docs) | Design spec, plans and README images |

</details>

<details>
<summary><b>Security</b></summary>
<br />

| What | How it is handled |
| :--- | :--- |
| Professor PIN | Saved as a salted SHA-256 hash, not as plain text |
| Wrong PIN attempts | Locked for 30 seconds after 5 misses, and longer after each new miss |
| QR code | Signed and accepted only for a short time |
| Double taps | One attendance record per student per session |
| Professor sync access | Each phone must be approved before it can download registrations |

</details>

<div align="center">
  SDG icons are from the <a href="https://www.un.org/sustainabledevelopment/">United Nations Sustainable Development Goals</a>. The content of this project has not been approved by the United Nations and does not reflect its views.
</div>
