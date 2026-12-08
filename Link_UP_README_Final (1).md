<p align="center">
  <img src="web/icons/Icon-512.png" alt="Link UP app icon" width="112" />
</p>

<h1 align="center">LINK UP</h1>

<p align="center">
  <strong>Find your people. Play your game. Level up together.</strong><br />
  A sports community app for meeting workout partners, joining activities, and tracking your progress.
</p>

<p align="center">
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white" alt="Flutter 3.44 or later" /></a>
  <a href="https://dart.dev"><img src="https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3.12 or later" /></a>
  <a href="https://openrouter.ai/"><img src="https://img.shields.io/badge/AI-DeepSeek%20V4.1%20Flash-171717" alt="DeepSeek V4.1 Flash" /></a>
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20Web-2E7D32" alt="Android and Web" />
</p>

<p align="center">
  <a href="#features">Features</a> &nbsp;·&nbsp;
  <a href="#getting-started">Get Started</a> &nbsp;·&nbsp;
  <a href="#ai-setup">AI Setup</a> &nbsp;·&nbsp;
  <a href="#build">Build</a> &nbsp;·&nbsp;
  <a href="#team">Team</a>
</p>

---

## About Link UP

**Link UP** brings sports discovery, community activities, workout planning, and personal progress together. Find people to play with, organize meetups, explore places to exercise, and stay motivated with AI-powered workout tools.

> **Local-first app:** Accounts, profiles, meetups, teams, tournaments, calendars, and workout records are saved on the current device or browser. AI features connect directly to OpenRouter when an API key is provided.

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🏀 Community & Meetups</h3>
      Create and join basketball, soccer, and running activities. Draft recruitment posts with AI or extract details from a poster image.
    </td>
    <td width="50%" valign="top">
      <h3>🤝 Smart Matching</h3>
      Discover workout partners by sport, skill, location, schedule, and goals. Get AI explanations and group-merge suggestions.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🗺️ Explore & Weather</h3>
      Find meetups, sports facilities, running spots, and saved places on the map. Check local weather before heading out.
    </td>
    <td width="50%" valign="top">
      <h3>📅 Plan & Track</h3>
      Manage your workout calendar, generate weekly plans, record GPS runs, and import supported sessions from Android Health Connect.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏆 Teams & Competition</h3>
      Create teams, manage members, join tournaments, check schedules, and explore basketball, soccer, and running rankings.
    </td>
    <td width="50%" valign="top">
      <h3>⚡ Progress & AI Coach</h3>
      Use QR-based workout attendance, earn XP, progress through five personal tiers, and get workout guidance from the AI Coach.
    </td>
  </tr>
</table>

## App Navigation

| Home | Community | Map | Ranking · Team | Me |
|:---:|:---:|:---:|:---:|:---:|
| Daily overview | Meetups & matching | Places & facilities | Rankings & teams | Profile & calendar |

## Getting Started

### Requirements

- [Flutter](https://docs.flutter.dev/get-started/install) **3.44 or later**
- Dart **3.12 or later** (included with Flutter)
- Android Studio and Android SDK for Android builds
- Chrome for web development

### 1. Clone the project

```bash
git clone https://github.com/soso5794/cau_mobileprogramming.git
cd cau_mobileprogramming
flutter pub get
```

### 2. Run the app

Start without an AI key:

```bash
flutter run -d chrome
```

Local app features are available immediately. AI-powered features use their built-in fallback behavior until an API key is configured.

## AI Setup

Link UP uses **DeepSeek V4.1 Flash** through [OpenRouter](https://openrouter.ai/).

1. Create a local key file from the example:

   ```powershell
   Copy-Item ai_keys.example.json ai_keys.json
   ```

   macOS / Linux:

   ```bash
   cp ai_keys.example.json ai_keys.json
   ```

2. Add your OpenRouter key to `ai_keys.json`:

   ```json
   {
     "OPENROUTER_API_KEY": "YOUR_OPENROUTER_API_KEY"
   }
   ```

3. Run the app with AI enabled:

   ```bash
   flutter run -d chrome --dart-define-from-file=ai_keys.json
   ```

   For a connected Android device or emulator:

   ```bash
   flutter run --dart-define-from-file=ai_keys.json
   ```

> [!WARNING]
> A key included in a Flutter web or Android build can be extracted from the client application. Use a dedicated key with a spending limit, and **never commit `ai_keys.json`**. The file is already excluded by `.gitignore`.

### AI-powered tools

| Tool | What it does |
|---|---|
| **AI Coach** | Provides workout guidance through conversation. |
| **Poster Scan** | Extracts meetup information from a selected image. |
| **Post Assistant** | Drafts recruitment titles, descriptions, and requirements. |
| **Mate Analysis** | Explains profile compatibility and shared workout interests. |
| **Weekly Planner** | Helps review and explain a personalized workout plan. |
| **Group-Merge Review** | Checks meetup conditions and suggests practical compromises. |

## Demo Profiles

Choose **DEMO** on the login screen to explore the app with sample data.

| Profile | Scenario |
|---|---|
| `demo-basketball` | Basketball-focused profile |
| `demo-soccer` | Soccer-focused profile |
| `demo-running` | Running-focused profile |
| `demo-all-sports` | Basketball, soccer, and running |

You can also create an account from the sign-up screen. Each profile and its activity data are kept in the current device or browser workspace.

## Build

**Android APK**

```bash
flutter build apk --release --dart-define-from-file=ai_keys.json
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

**Flutter Web**

```bash
flutter build web --release --dart-define-from-file=ai_keys.json
```

## Technology

| Area | Technology |
|---|---|
| App | Flutter · Dart |
| Navigation & state | GoRouter · Provider |
| Local persistence | SharedPreferences |
| Maps | OpenStreetMap · flutter_map |
| Weather | [Open-Meteo](https://open-meteo.com/) |
| AI | [DeepSeek V4.1 Flash](https://openrouter.ai/deepseek/deepseek-v4.1-flash) via [OpenRouter](https://openrouter.ai/) |
| Device features | GPS · Camera & QR scanning · Android Health Connect |

## Team

**Mobile Programming · Chung-Ang University**

| GitHub | Contributor | Student ID |
|---|---|---:|
| [@soso5794](https://github.com/soso5794) | 김재경 | 20256900 |
| [@eunjaemin](https://github.com/eunjaemin) | 은재민 | 20252660 |
| [@ju-lchan](https://github.com/ju-lchan) | 주이찬 | 20251831 |
| [@jany0426](https://github.com/jany0426) | 최지한 | 20252926 |
| [@CircusHan](https://github.com/CircusHan) | 한상민 | 20250026 |

## Credits

- **Map data:** © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)
- **Weather data:** [Open-Meteo](https://open-meteo.com/) · CC BY 4.0
- **Public sports facilities:** Korea Public Data Portal
- **Font:** [Pretendard](https://github.com/orioncactus/pretendard) · SIL Open Font License 1.1
- **AI model access:** [OpenRouter](https://openrouter.ai/)
- **Branding and sample poster:** Designed by the Link UP team

---

<p align="center">
  <strong>Link UP — Better workouts start with better connections.</strong>
</p>
