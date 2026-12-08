<p align="center">
  <img src="web/icons/Icon-512.png" alt="Link UP app icon" width="112" />
</p>

<h1 align="center">LINK UP</h1>

<p align="center">
  <strong>Find your people. Play your game. Level up together.</strong><br />
  A sports community app that connects people through meetups, workout partners, teams, and personal progress.
</p>

<p align="center">
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white" alt="Flutter 3.44 or later" /></a>
  <a href="https://dart.dev"><img src="https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3.12 or later" /></a>
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20Web-2E7D32" alt="Android and Web" />
  <a href="https://openrouter.ai/"><img src="https://img.shields.io/badge/AI-DeepSeek%20V4.1%20Flash-171717" alt="DeepSeek V4.1 Flash" /></a>
  <img src="https://img.shields.io/badge/Storage-Local--first-14866D" alt="Local-first storage" />
</p>

<p align="center">
  <a href="#app-preview">App Preview</a> ·
  <a href="#features">Features</a> ·
  <a href="#how-it-works">How It Works</a> ·
  <a href="#getting-started">Getting Started</a> ·
  <a href="#demo-mode">Demo Mode</a> ·
  <a href="#testing">Testing</a>
</p>

---

## About

**Link UP** brings the full workout journey into one place: discover sports activities, meet compatible workout partners, organize teams, plan sessions, and track progress.

Whether you play basketball, soccer, or run, Link UP helps turn individual workouts into shared experiences.

> **Built around local-first use.** Profiles, meetups, teams, tournaments, calendars, and workout records are stored on the current device or browser. AI-assisted tools connect to OpenRouter when an API key is configured.

## App Preview

<p align="center">
  <img src="docs/screenshots/screen-home.jpg" alt="Link UP home screen showing sports discovery, quick actions, and weekly highlights" width="220" />
</p>
<p align="center"><sub>One place to discover activities, connect with workout partners, and track progress.</sub></p>

## Features

The core experience is organized around six connected parts of an active lifestyle. Each preview below uses a real screen from the app.

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/screen-community.jpg" alt="Screenshot of the Link UP community feed with sports categories and meetup posts" width="200" />
      <h3>🏀 Community & Meetups</h3>
      <p>Discover basketball, soccer, and running meetups. Create posts, join activities, and manage participation.</p>
      <sub>Sports feeds · Meetup posts · Participation</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/screen-matching.jpg" alt="Screenshot of workout-mate matching with preferences and recommended profiles" width="200" />
      <h3>🤝 Workout-Mate Matching</h3>
      <p>Find compatible people by sport, skill, location, schedule, and goals, with AI-assisted compatibility insights.</p>
      <sub>Personal preferences · Recommendations · AI analysis</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/screen-map.jpg" alt="Screenshot of the map showing meetups, sports facilities, and running spots" width="200" />
      <h3>🗺️ Map & Sports Places</h3>
      <p>Explore nearby meetups, sports facilities, and running spots. Check weather conditions before planning an activity.</p>
      <sub>Map discovery · Sports facilities · Weather</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/screen-calendar.jpg" alt="Screenshot of the personal workout calendar and scheduled activities" width="200" />
      <h3>📅 Workout Planning</h3>
      <p>Organize your workout calendar, review AI-assisted weekly plans, record GPS runs, and import supported Android Health Connect sessions.</p>
      <sub>Calendar · Weekly plans · Running records</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <p>
        <img src="docs/screenshots/screen-teams.jpg" alt="Screenshot of team discovery and team management" width="145" />
        &nbsp;
        <img src="docs/screenshots/screen-tournaments.jpg" alt="Screenshot of tournament management and match schedules" width="145" />
      </p>
      <h3>🏆 Teams & Competitions</h3>
      <p>Create teams, manage members, join competitions, and follow match schedules.</p>
      <sub>Team management · Tournaments · Match schedules</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <p>
        <img src="docs/screenshots/screen-profile.jpg" alt="Screenshot of the profile, workout history, and personal tier" width="145" />
        &nbsp;
        <img src="docs/screenshots/screen-rankings.jpg" alt="Screenshot of sport-specific rankings" width="145" />
      </p>
      <h3>⚡ Progress & Rankings</h3>
      <p>Verify workout attendance with QR, earn XP, progress through five personal tiers, and compare sport-specific rankings.</p>
      <sub>QR verification · Personal tiers · Rankings</sub>
    </td>
  </tr>
</table>

### AI-powered tools

| Tool | Purpose |
|---|---|
| **AI Coach** | Workout Q&A and personalized guidance |
| **Poster Scan** | Extract meetup details from an image |
| **Post Assistant** | Draft recruitment titles and descriptions |
| **Mate Analysis** | Explain workout-partner compatibility |
| **Weekly Planner** | Review and explain a personalized workout plan |
| **Group-Merge Review** | Compare meetup conditions and suggest compromises |

## How It Works

Link UP keeps everyday app data on the device and uses external services only for the features that need them.

```mermaid
flowchart LR
    U([User]) --> APP

    subgraph APP[Link UP · Flutter App]
        UI[App screens]
        STORE[(Local device / browser storage)]
        AI[AI-assisted features]
        GPS[GPS & device features]
    end

    UI --> STORE
    AI --> OR[OpenRouter]
    OR --> DS[DeepSeek V4.1 Flash]
    UI --> WX[Open-Meteo weather]
    UI --> MAP[OpenStreetMap data]
    GPS --> UI
    HC[Android Health Connect] --> UI
```

### Data & AI

- **Local app data:** Accounts, profiles, meetups, team and competition data, calendars, and workout records are stored in the current device or browser workspace.
- **AI requests:** AI features send the information needed for the selected task to OpenRouter, using DeepSeek V4.1 Flash.
- **Weather & maps:** Weather information comes from Open-Meteo; map tiles and place data use OpenStreetMap and public sports-facility data.
- **Device features:** GPS supports running records, QR scanning uses the device camera, and Android Health Connect can provide supported workout records.

## Getting Started

### Requirements

| Tool | Requirement |
|---|---|
| Flutter | 3.44.0 or later |
| Dart | 3.12.0 or later (included with Flutter) |
| Android development | Android Studio and Android SDK |
| Web development | Google Chrome |

### 1. Clone the repository

```bash
git clone https://github.com/soso5794/cau_mobileprogramming.git
cd cau_mobileprogramming
flutter pub get
```

### 2. Run without AI

The app can be launched without an AI key. Local features remain available, and AI-assisted features use their fallback behavior when no key is configured.

```bash
flutter run -d chrome
```

To run on a connected Android device or emulator:

```bash
flutter run
```

### 3. Enable AI features

Link UP uses **DeepSeek V4.1 Flash** through [OpenRouter](https://openrouter.ai/).

Create a local key file from the example:

**Windows PowerShell**

```powershell
Copy-Item ai_keys.example.json ai_keys.json
```

**macOS / Linux**

```bash
cp ai_keys.example.json ai_keys.json
```

Add your OpenRouter API key to `ai_keys.json`:

```json
{
  "OPENROUTER_API_KEY": "YOUR_OPENROUTER_API_KEY"
}
```

Run the app with AI enabled:

```bash
flutter run -d chrome --dart-define-from-file=ai_keys.json
```

For Android:

```bash
flutter run --dart-define-from-file=ai_keys.json
```

> [!IMPORTANT]
> Never commit `ai_keys.json`. It is excluded by `.gitignore`. A key included in an Android or Web build can be extracted from the application, so use a restricted key, set a spending limit, and monitor its usage. Everyone using a build with the same key shares that key's usage allowance.

## Demo Mode

Try Link UP without creating an account. On the login screen, select **Explore with a DEMO account**, then choose one of the sample profiles.

<table>
  <tr>
    <td width="50%" align="center" valign="middle">
      <img src="docs/screenshots/screen-login.jpg" alt="Link UP login screen with demo entry" width="145" />
      <p align="center"><sub>1 · Choose the DEMO option on the login screen</sub></p>
    </td>
    <td width="50%" align="center" valign="middle">
      <img src="docs/screenshots/screen-demo-accounts.jpg" alt="Choose a DEMO account screen" width="145" />
      <p align="center"><sub>2 · Select a sample sports profile</sub></p>
    </td>
  </tr>
</table>

| Demo profile | Sports | Sample location |
|---|---|---|
| **Court Mate** | Basketball · Running | Dongjak-gu, Seoul |
| **Dawn Runner** | Running | Songpa-gu, Seoul |
| **Weekend Futsal** | Soccer | Mapo-gu, Seoul |
| **All-Round Mate** | Basketball · Running · Soccer | Dongjak-gu, Seoul |

These are built-in sample profiles with fictional activity data for exploring the app. Choose **Explore with this account** to enter; no email or password is required. You can also create your own local account from the sign-up screen.

## Build

### Android APK

```bash
flutter build apk --release --dart-define-from-file=ai_keys.json
```

APK output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

### Flutter Web

```bash
flutter build web --release --dart-define-from-file=ai_keys.json
```

To build without AI, omit `--dart-define-from-file=ai_keys.json` from either command.

## Testing

Run static analysis and the Flutter test suite from the project root:

```bash
flutter analyze
flutter test
```

The test suite includes coverage for navigation, local persistence, recruitment, workout-mate matching, rankings, weather, calendar behavior, running records, QR-related flows, and AI request handling.

## Technology Stack

| Area | Technology |
|---|---|
| Framework | [Flutter](https://flutter.dev/) · [Dart](https://dart.dev/) |
| State management | [Provider](https://pub.dev/packages/provider) |
| Navigation | [GoRouter](https://pub.dev/packages/go_router) |
| Local persistence | [SharedPreferences](https://pub.dev/packages/shared_preferences) |
| Maps & location | [flutter_map](https://pub.dev/packages/flutter_map) · OpenStreetMap · Geolocator |
| Weather | [Open-Meteo](https://open-meteo.com/) |
| AI | [DeepSeek V4.1 Flash](https://openrouter.ai/deepseek/deepseek-v4.1-flash) via [OpenRouter](https://openrouter.ai/) |
| Device integration | GPS · Camera · QR scanning · Android Health Connect |

## Project Structure

```text
cau_mobileprogramming/
├── android/          # Android application configuration
├── assets/           # Branding, sports images, and sample assets
├── docs/             # Feature notes and project documentation
├── lib/
│   ├── ai/            # AI integration
│   ├── calendar/      # Workout calendar
│   ├── community/     # Community and meetup features
│   ├── features/      # Matching, weekly plans, QR, and tiers
│   ├── group_merge/   # Meetup merge workflow
│   ├── map/           # Maps, places, and location
│   ├── members/       # Accounts, profiles, teams, and settings
│   ├── ranking/       # Sport rankings
│   ├── screens/       # App screens
│   ├── shared/        # Shared models and local storage
│   └── weather/       # Weather and forecasts
├── test/              # Unit and widget tests
├── web/               # Flutter Web assets
├── ai_keys.example.json
├── pubspec.yaml
└── README.md
```

## Support & Feedback

Found a bug or have an idea for Link UP? Please [open an issue](https://github.com/soso5794/cau_mobileprogramming/issues) with steps to reproduce the problem, screenshots when useful, and your Flutter/device information. Do not include passwords, API keys, or other private information in an issue.

## Team

**Mobile Programming · Chung-Ang University**

| GitHub | Contributor |
|---|---|
| [@soso5794](https://github.com/soso5794) | 김재경 |
| [@eunjaemin](https://github.com/eunjaemin) | 은재민 |
| [@ju-lchan](https://github.com/ju-lchan) | 주이찬 |
| [@jany0426](https://github.com/jany0426) | 최지한 |
| [@CircusHan](https://github.com/CircusHan) | 한상민 |

## Acknowledgements

- **Map data:** © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)
- **Weather data:** [Open-Meteo](https://open-meteo.com/) · CC BY 4.0
- **Public sports facilities:** Korea Public Data Portal
- **Font:** [Pretendard](https://github.com/orioncactus/pretendard) · SIL Open Font License 1.1
- **Icons:** Flutter Material Icons · Apache 2.0
- **AI model access:** [OpenRouter](https://openrouter.ai/)
- **Branding and sample poster:** Link UP team

---

<p align="center">
  <strong>Link UP — Better workouts start with better connections.</strong>
</p>
