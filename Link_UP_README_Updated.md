<p align="center">
  <img src="web/icons/Icon-512.png" width="200" height="200" alt="Link UP app icon">
</p>

<h1 align="center">Link UP</h1>

<p align="center">
  <strong>Find your people. Play your game. Level up together.</strong>
</p>

**Link UP** is a Flutter-based sports community app that connects people who want to play basketball, soccer, and run together. Users can discover workout partners, create and join meetups, manage teams and tournaments, track running activity, and build a personal workout routine. AI features powered by **DeepSeek V4.1 Flash through OpenRouter** help users create recruitment posts, understand workout-mate matches, review group merges, and plan their training.

> **Course project:** Mobile Programming (56115), Chung-Ang University — LLM-agent application  
> **App language:** English by default. Korean is available from the login screen and **Me → Settings → Language**.

> [!IMPORTANT]
> **This repository currently runs in local-data mode.** Member accounts, profiles, meetups, teams, tournaments, calendars, and workout records are stored on the current device or browser. AI requests are sent directly from the Flutter app to OpenRouter when the build includes an API key. The Node.js service in `server/` is retained as a reference implementation and is **not connected to the current Flutter startup flow**.

---

## Contributors

| GitHub ID | Name | Student ID |
| --- | --- | --- |
| [@soso5794](https://github.com/soso5794) | 김재경 | 20256900 |
| [@eunjaemin](https://github.com/eunjaemin) | 은재민 | 20252660 |
| [@ju-lchan](https://github.com/ju-lchan) | 주이찬 | 20251831 |
| [@jany0426](https://github.com/jany0426) | 최지한 | 20252926 |
| [@CircusHan](https://github.com/CircusHan) | 한상민 | 20250026 |

---

## Contents

1. [Overview](#overview)
2. [Features](#features)
3. [Application architecture and data storage](#application-architecture-and-data-storage)
4. [Course requirements](#course-requirements)
5. [Getting started](#getting-started)
6. [Demo profiles](#demo-profiles)
7. [AI configuration](#ai-configuration)
8. [Build](#build)
9. [Testing and analysis](#testing-and-analysis)
10. [Project structure](#project-structure)
11. [Known limitations](#known-limitations)
12. [Troubleshooting](#troubleshooting)
13. [Project documentation](#project-documentation)
14. [Implementation contribution notes](#implementation-contribution-notes)
15. [Credits](#credits)

---

## Overview

Link UP brings sports discovery, workout planning, community participation, and personal progress into one app.

| Area | Main purpose |
|---|---|
| **Home** | View sport shortcuts, weekly highlights, upcoming activities, and quick actions such as starting a run |
| **Community** | Browse and create sport-specific meetups, join or leave activities, find workout mates, and coordinate group merges |
| **Map** | Explore meetups, sports facilities, running spots, and saved places on an OpenStreetMap-based map |
| **Ranking · Team** | Check sport rankings, create and manage teams, and participate in tournaments |
| **Me** | Manage a profile, workout calendar, running records, QR attendance history, AI workout plans, and app settings |

## Features

### 1. Accounts and sports profiles

- Local sign-up and sign-in with a persistent session on the current device or browser.
- Profile setup for preferred sports, region, available times, workout goals, and sport-specific experience.
- Separate demo profiles for basketball, soccer, running, and multi-sport scenarios.
- Profile and AI preferences are stored locally and restored when the app is reopened.

### 2. Sports community and meetups

- Browse and create basketball, soccer, and running recruitment posts.
- Add a sport, date and time, venue, participant range, intensity, and sport-specific requirements.
- Join or leave meetups and manage posts created by the current account.
- Use map-based venue selection to attach a place name, address, and coordinates to a post.
- Generate a recruitment-post draft with AI, then edit it before publishing.
- Extract meetup details from a poster or notice image and use the extracted information to pre-fill the post form.

### 3. Workout-mate matching

- Find individual member profiles rather than treating recruitment posts as people to match with.
- Compare available profile information such as sport, skill level, region, available time, workout purpose, position, and running pace.
- Show matching candidates with an app-calculated compatibility result.
- When the AI key is available, request an explanation of the candidates' shared interests, relevant similarities, and practical workout ideas.
- Keep account identifiers and email addresses out of the matching explanation prompt; matching uses public sports-profile information.

### 4. Group-merge recommendations

- Identify meetups that may be compatible based on sport, location, time, participant limits, intensity, and additional requirements.
- Present merge candidates and support proposal, response, and confirmation steps.
- Use AI to review free-text condition conflicts and suggest ways to resolve them when AI is enabled.
- Retain rule-based compatibility checks when an AI review is unavailable.

### 5. Map, sports facilities, and saved places

- Display meetup pins on an OpenStreetMap-based map.
- Filter meetups by sport and date range, and independently filter basketball courts, soccer/futsal facilities, running spots, and saved places.
- Browse facility details when available, including address, facility type, opening hours, fees, contact details, and booking information. Unknown values are shown as unavailable rather than guessed.
- View related meetups near a selected facility and open their detail pages.
- Save frequently used places and start a recruitment post with the selected place pre-filled.
- The bundled Korean facility dataset combines selected places, public sports-facility data, and OpenStreetMap court data. Coverage and facility details may vary by location.

### 6. Weather and AI workout planning

- Retrieve current conditions and forecasts from **Open-Meteo**.
- Show weather information alongside supported map, calendar, and workout-planning views.
- Build weekly workout candidates using the user's schedule, selected sports, locations, and available forecast data.
- Review the candidate plan with AI while keeping the original candidate dates, times, locations, and durations unchanged.
- Keep rule-based workout suggestions available when an AI request fails. Weather and map data still require an internet connection.

### 7. Rankings, teams, and tournaments

- Browse basketball, soccer, and running rankings.
- Basketball team rankings require at least five recorded games and compare win rate, then wins. Soccer rankings use points and goal-based tie-breakers. Running rankings compare personal bests by distance.
- Create teams, discover teams, apply to join, review applications, manage members, and update team information.
- Create and manage tournaments, view schedules and match details, and submit or confirm match results through the available on-device workflow.
- Demo data includes sample teams, tournaments, and simulated approval actions so that the main flows can be explored without setting up a real competition.
- Team, tournament, and match data in this build are stored locally; they are not synchronized between different devices.

### 8. Workout calendar and running records

- View personal workout schedules and activities linked to meetups, tournaments, accepted workout appointments, and running records.
- Add and manage personal workout events.
- Start a GPS-based running session, pause or resume it, and save the measured distance, duration, pace, and route.
- Import eligible running sessions and GPS routes from **Android Health Connect** on supported Android devices.
- View running records and supported distance-based personal rankings.
- Direct GPS measurement runs only while the measurement screen is active. It pauses when the app becomes inactive; continuous background tracking is not supported.

### 9. QR workout attendance and personal tiers

- Issue a workout QR ticket, scan another participant's ticket, and review attendance history.
- **Issuing a QR ticket alone does not award XP.** Experience points are awarded through the attendance confirmation flow.
- Progress through five tiers — **Bronze, Silver, Gold, Master, and Challenger** — with five levels in each tier.
- Demo flows provide simulated participant or approval actions for presentation purposes. They are not proof of real-world attendance or official match results.

### 10. AI features

The app uses `deepseek/deepseek-v4.1-flash` through OpenRouter for the following tasks when an API key is included in the build:

| AI feature | Input | Result |
|---|---|---|
| **AI Coach** | Multi-turn text conversation | Workout guidance and answers using the user's saved AI preferences |
| **Poster / photo scan** | A selected image | Structured meetup details that can pre-fill the recruitment form |
| **AI recruitment draft** | Meetup form fields | Suggested recruitment title, body, and requirements |
| **Workout-mate analysis** | Public sports-profile information | Explanations of candidate similarities and possible activities |
| **Weekly plan explanation** | Schedule and weather-based plan candidates | Explanations and practical notes for the generated plan |
| **Group-merge review** | Candidate meetup conditions | Review of conflicts and proposed compromises |

AI preferences can be changed in **Me → Settings → AI settings**. The saved preferences include the model, response tone, answer length, response language, and whether the user's favorite sports may be used for personalization.

---

## Application architecture and data storage

### Local-first runtime

The current Flutter entry point initializes local repositories and local services. In this source snapshot, `lib/shared/app_mode.dart` defines `useServer` as `false`; passing `--dart-define=USE_SERVER=true` does not switch the app into server mode.

| Data or service | Current behavior |
|---|---|
| Member accounts and profiles | Stored on the current device or browser |
| Meetups and community activity | Stored locally; not automatically shared with another device |
| Teams, tournaments, and matches | Stored in the device-specific league store |
| Calendar and AI preferences | Stored locally |
| Directly measured or imported running records | Stored on the device |
| AI requests | Sent from the Flutter app directly to OpenRouter when a key is included in the build |
| Weather and map tiles | Retrieved from their respective online services |

Local data is not a cloud backup. Clearing browser/site data or uninstalling the app may remove locally stored information. Running the app from a different browser profile, device, or web origin creates a separate local workspace.

### What about `server/`?

The `server/` directory contains a retained Node.js backend implementation with SQLite-backed account and shared-data APIs, email-related services, place search, and OpenRouter proxy endpoints. It is **not wired into the current Flutter app startup path** and is not needed to run this version of Link UP. See [`server/README.md`](server/README.md) for its reference-only setup and scope.

---

## Course requirements

| Requirement | Implementation in Link UP |
|---|---|
| Two different large multimodal model interactions | **AI Coach** uses multi-turn text input; **photo scan** sends an image and extracts structured meetup information. Additional AI workflows include post generation, matching explanations, weekly-plan explanations, and merge review. |
| Sign-in and registration screens | Login and sign-up screens with local account persistence |
| A screen that remembers AI settings | AI Coach and AI-enabled screens display the saved AI configuration; preferences persist on the device |
| A screen that changes AI settings | **Me → Settings → AI settings** |

---

## Getting started

### Requirements

| Tool | Requirement |
|---|---|
| Flutter | 3.44.0 or later |
| Dart | 3.12.0 or later (included with Flutter) |
| Android | Android SDK; app minimum SDK is API 26 (Android 8.0) |
| Web | Chrome is recommended for local development and testing |
| Node.js | **Not required** for the current Flutter app |

Check your installation:

```bash
flutter --version
dart --version
```

### 1. Get the source and install packages

```bash
git clone https://github.com/soso5794/cau_mobileprogramming.git
cd cau_mobileprogramming
flutter pub get
```

### 2. Run without an AI key

```bash
flutter run -d chrome
```

The app can be explored without an OpenRouter key. AI-dependent features use the available rule-based or offline fallback behavior; image-based AI poster scanning requires an AI-enabled build.

### 3. Run with AI enabled

Create a local key file from the example:

```bash
cp ai_keys.example.json ai_keys.json
```

On Windows PowerShell:

```powershell
Copy-Item ai_keys.example.json ai_keys.json
```

Edit `ai_keys.json` and replace the placeholder value:

```json
{
  "OPENROUTER_API_KEY": "YOUR_OPENROUTER_API_KEY"
}
```

Then run the app:

```bash
flutter run -d chrome --dart-define-from-file=ai_keys.json
```

For Android, start an emulator or connect a device and run:

```bash
flutter run --dart-define-from-file=ai_keys.json
```

`ai_keys.json` is excluded by `.gitignore`. Do not commit it, upload it to a public repository, or include it in screenshots or logs.

---

## Demo profiles

On the login screen, choose **DEMO** and select a profile. Available demo profiles include:

| Demo profile | Example scenario |
|---|---|
| `demo-basketball` | Basketball-focused profile, with additional running preferences |
| `demo-soccer` | Soccer-focused profile |
| `demo-running` | Running-focused profile |
| `demo-all-sports` | Basketball, soccer, and running in one profile |

The app also includes sample member profiles, meetups, teams, tournaments, and running records for demonstration. Demo information is clearly separate from a real-world verification system and remains within the local device/browser workspace. A user can also create a local account through the sign-up screen.

---

## AI configuration

### Provider and model

```text
Provider: OpenRouter
API endpoint: https://openrouter.ai/api/v1/chat/completions
Default model: deepseek/deepseek-v4.1-flash
```

The model ID is configured in the app. The API key is supplied at build or run time using `--dart-define-from-file=ai_keys.json`.

### API-key security

> [!WARNING]
> A key passed to a Flutter web or mobile build is embedded in the client application and **cannot be treated as secret**. A recipient may be able to extract it from the compiled web assets or APK.

- Use a dedicated key with a strict spending limit and usage monitoring for classroom demonstrations.
- Do not use a personal or production key in a distributed client build.
- Do not commit `ai_keys.json` or any real key file.
- If a key is exposed, revoke it in the OpenRouter dashboard and issue a replacement.
- For a public production release, move provider credentials to a secured backend instead of embedding them in the app. The retained `server/` code is not automatically used by this build.

All installations built with the same key share its provider-side usage and rate limits. Check the current model availability and usage in the [OpenRouter model page](https://openrouter.ai/deepseek/deepseek-v4.1-flash) and [Activity dashboard](https://openrouter.ai/activity).

### AI fallback behavior

- Without a configured key, the app uses supported rule-based or offline responses where available.
- If an AI request fails because of connectivity, timeout, rate limits, credits, permissions, or provider availability, the app shows a user-facing error and retains the applicable non-AI workflow.
- Photo scanning requires the AI-enabled build; users can still enter meetup information manually.
- The app sends the information needed for the requested AI task. Depending on the feature and saved personalization settings, this may include your prompt, selected image, recruitment-form fields, public sports-profile details, or workout-plan context. Review the information before sending and do not submit sensitive or private material.

More details: [`docs/AI_FEATURES.md`](docs/AI_FEATURES.md) and [`docs/OPENROUTER_SETUP.md`](docs/OPENROUTER_SETUP.md).

---

## Build

### Android APK

```bash
flutter build apk --release --dart-define-from-file=ai_keys.json
```

On Windows, the helper script validates the local key file and builds the APK:

```powershell
./scripts/build_android_ai.ps1
```

Output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

To build an APK without AI access, omit `--dart-define-from-file=ai_keys.json`; AI-dependent screens will use their fallback behavior where available.

### Flutter Web

```bash
flutter build web --release --dart-define-from-file=ai_keys.json
```

The generated web build is in `build/web/`.

---

## Testing and analysis

Run the Flutter static analyzer and test suite from the project root:

```bash
flutter analyze
flutter test
```

The test suite includes coverage for account flows, profiles, community posts, matching, group merging, maps, weather, calendar planning, running records, QR flows, rankings, teams, tournaments, localization, offline behavior, AI request handling, and responsive layouts. AI network calls are tested with mocked responses; passing the automated tests does not verify that a live OpenRouter key has sufficient credits or model access.

---

## Project structure

```text
.
├── android/                # Android app and native Health Connect integration
├── assets/                 # Branding, sports photos, sample images, weather data, fonts
├── docs/                   # Feature specifications and implementation notes
├── lib/
│   ├── ai/                 # OpenRouter client, AI settings, AI Coach, fallback helpers
│   ├── calendar/           # Personal calendar and linked workout events
│   ├── community/          # Community and meetup experiences
│   ├── design/             # Shared UI components and visual identity
│   ├── features/           # QR attendance, workout tiers, weekly AI planner
│   ├── group_merge/        # Group compatibility and merge workflows
│   ├── league/              # Local teams, tournaments, matches, and standings
│   ├── l10n/               # English and Korean localization
│   ├── map/                # OpenStreetMap layers, sports places, saved places
│   ├── members/            # Local accounts, profiles, and settings
│   ├── notifications/      # In-app notification center
│   ├── ranking/            # Sport ranking data and widgets
│   ├── recruitment/        # Meetup creation, photo scan, and post drafting
│   ├── running/            # GPS sessions and Health Connect records
│   ├── shared/             # Local persistence, sample data, app utilities
│   ├── weather/            # Open-Meteo forecasts and workout-weather data
│   └── screens/            # Main app screens and navigation shell
├── server/                 # Retained Node.js backend reference implementation
├── test/                   # Flutter widget and unit tests
├── tool/                   # Data-generation and development utilities
├── web/                    # Flutter Web entry point and app icons
├── ai_keys.example.json    # Example OpenRouter key configuration
├── pubspec.yaml            # Flutter dependencies and assets
└── README.md
```

---

## Known limitations

- **No cross-device synchronization:** local accounts and app data are isolated to the current device or browser origin.
- **No cloud backup:** clearing site data, app data, or uninstalling the app may remove locally stored information.
- **Client-side AI key:** a key included in an APK or web build can be extracted. This configuration is intended for controlled demonstrations, not secure public distribution.
- **Internet dependency:** AI, weather forecasts, and online map tiles require network access. Locally stored data remains available when supported screens are offline.
- **GPS behavior:** direct running measurement pauses when the app becomes inactive. Background tracking is not supported.
- **Health Connect:** importing running sessions is supported only on compatible Android devices with Health Connect available and the required permissions granted.
- **QR and competition verification:** the app's QR, demo approval, and match-result flows are prototype features. They do not independently prove physical attendance or officially certify a competition result.
- **Weather and exercise indicators:** app-generated weather/activity indicators are informational and are not a medical or official safety assessment.
- **Facility data:** opening hours, fees, booking details, and access conditions may be incomplete or change over time. Confirm with the facility before visiting.

---

## Troubleshooting

### AI responses are rule-based or AI features report that no key is configured

1. Confirm that `ai_keys.json` exists in the project root.
2. Confirm that `OPENROUTER_API_KEY` contains a valid key.
3. Confirm that the run or build command includes `--dart-define-from-file=ai_keys.json`.
4. Rebuild or restart the app after changing the key file.

### OpenRouter returns an error

| Status or symptom | Possible cause / action |
|---|---|
| `400` | Request rejected; shorten the prompt or reduce the image size |
| `401` / `403` | Key is invalid, revoked, or lacks permission |
| `402` | Credits or provider-side spending limit reached |
| `404` | Model identifier is unavailable or incorrect |
| `408` / `504` | Request timed out; retry when the connection is stable |
| `413` | Request payload is too large; use a smaller image or shorter input |
| `429` | Rate limit or usage limit reached; wait or check the usage dashboard |
| `5xx` | Temporary OpenRouter or model-provider issue |

Never include a real API key in an issue report, screenshot, or log shared with others.

### Map or weather information does not load

Check the internet connection and retry. Map tiles and weather forecasts are online services; they may fail independently of locally stored meetups, profile data, or calendar entries.

### GPS running measurement does not start

Enable device location services, grant the app location permission, and use a supported device/browser context. Web location access generally requires HTTPS or localhost. GPS quality depends on the device and surroundings; the app does not invent distance values when valid location data is unavailable.

---

## Project documentation

The `docs/` directory contains feature-specific design, implementation, and testing notes. Useful starting points:

- [Local mode and data scope](docs/LOCAL_MODE.md)
- [AI feature behavior](docs/AI_FEATURES.md)
- [OpenRouter configuration](docs/OPENROUTER_SETUP.md)
- [Workout-mate matching](docs/AI_MATCH_REDESIGN.md)
- [Group merge workflow](docs/GROUP_MERGE.md)
- [Map places and filters](docs/MAP_PLACES.md)
- [Running measurement and Health Connect import](docs/RUNNING_RECORDS.md)
- [Device-local teams, tournaments, and calendar integration](docs/DEVICE_LEAGUE_CALENDAR.md)
- [In-app notifications](docs/APP_NOTIFICATIONS.md)
- [Korean project notes](docs/README_KO.md)

## Implementation contribution notes

<details>
<summary><b>Jaemin Eun (은재민) — @eunjaemin</b></summary>

### Selected implementation details — Jaemin Eun (@eunjaemin)

#### AI-Powered Recruitment Post Generation

- Implemented AI-powered automatic recruitment post generation.
- Designed a structured input system for sports, dates, times, locations, participant limits, exercise intensity, and sport-specific requirements.
- Implemented automatic generation of recruitment titles, descriptions, and additional requirements based on user inputs.
- Enabled users to edit AI-generated recruitment posts or create posts manually.
- Structured recruitment data for subsequent matchmaking and group merging.
- Integrated map-based sports venue selection and address search functionality.
- Implemented latitude and longitude storage for recruitment locations.
- Integrated recruitment post creation with sport-specific community screens.

#### AI-Assisted Group Merging System

- Designed and implemented a recommendation algorithm for merging sports groups with insufficient participants.
- Implemented compatibility checks based on sport, geographical distance, exercise time, participant limits, exercise intensity, and sport-specific requirements.
- Implemented weighted compatibility scoring and candidate ranking based on distance, time compatibility, and exercise intensity.
- Developed group-merging recommendations involving combinations of two or three recruitment groups.
- Implemented AI-assisted analysis of conflicts between free-text requirements.
- Implemented AI-powered condition negotiation and compromise generation.
- Developed workflows for merge requests, acceptance, rejection, and revised proposals.
- Designed a consent-based group-merging process.
- Implemented validation to prevent duplicate participants, incompatible merges, and expired merge requests.
- Implemented final group consolidation once all required participants provide their consent.

#### Community and Recruitment Matching

- Implemented recruitment post filtering based on sport, date, and detailed requirements.
- Implemented profile-based recruitment recommendations and sorting.
- Developed recommendation explanations based on user preferences and matching criteria.
- Organized community features into sections for finding groups, managing personal groups, finding workout mates, and viewing previous workout mates.
- Implemented personal recruitment and participation history.
- Implemented recent workout-mate history based on QR attendance records.
- Improved access to group-merging recommendations and merge request management.

#### Recruitment Post Management

- Implemented recruitment post deletion for post owners.
- Implemented deletion confirmation and ownership validation.
- Prevented unauthorized deletion of other users' recruitment posts.
- Implemented expiration handling for pending merge requests associated with deleted recruitment posts.
- Implemented notifications for participants affected by recruitment post deletion.

#### In-App Notification System

- Designed and implemented the in-app notification center.
- Implemented notification icons and unread notification counters.
- Implemented notifications for group-merge requests, revised proposals, acceptance, rejection, expiration, and final confirmation.
- Implemented notifications for recruitment participation and cancellation.
- Implemented separate views for all notifications and unread notifications.
- Implemented individual and bulk read-state management.
- Enabled navigation from notifications to relevant recruitment posts and merge request screens.
- Implemented account-specific notification persistence and duplicate notification prevention.
- Implemented notification preferences for recruitment and group-merging activities.

#### Calendar and AI Workout Planner Improvements

- Implemented collapsible sections for workout schedules and weather information.
- Configured workout schedule and weather sections to be collapsed by default when entering the calendar.
- Integrated manual workout scheduling and AI weekly workout planning into the schedule section.
- Implemented selective saving of AI-generated weekly workout recommendations.
- Implemented individual selection, select-all, and deselection functionality.
- Preserved existing workout schedules when saving selected AI recommendations.
- Implemented duplicate detection and scheduling-conflict checks when saving recommended workouts.

#### Map Filtering Improvements

- Removed the redundant all-sports filter.
- Implemented multi-selection functionality for basketball, running, and soccer recruitment filters.
- Enabled independent selection and deselection of individual sports.
- Configured the map to display all recruitment posts when no specific sport is selected.
- Preserved independent operation of recruitment and sports facility filters.
- Applied consistent filtering to map markers, recruitment post lists, and recruitment counts.

#### Application-Wide UI/UX and Brand Design

##### Overall Design System

- Applied a consistent monochrome visual identity throughout the application.
- Established a unified light-mode design system.
- Applied lime green as the primary accent color for selection states and interactive elements.
- Established sport-specific color schemes: orange for basketball, blue for running, and green for soccer.
- Standardized buttons, cards, selection states, typography, spacing, and visual hierarchy.
- Improved the design of home, community, recruitment, map, ranking, calendar, profile, and settings screens.
- Improved sports photography selection and image placement.
- Improved responsive UI layouts to accommodate different screen sizes and orientations.

##### Bottom Navigation

- Implemented a translucent, glass-style floating bottom navigation bar.
- Implemented animated navigation selection indicators.
- Applied background blur and transparency effects.
- Optimized navigation icon sizes, label sizes, spacing, and screen utilization.

##### Community and Recruitment Design

- Redesigned the community and recruitment discovery interfaces.
- Refined sport-selection cards and date-selection interfaces.
- Improved recruitment card imagery, colors, and information layouts.
- Applied a consistent floating recruitment creation button.
- Improved access to QR attendance functionality and redesigned the workout QR ticket interface.

##### Ranking Design

- Improved the visual presentation of individual and team ranking screens.
- Standardized gold, silver, and bronze indicators for the top three positions.
- Refined ranking cards, summary sections, medals, and trophy designs.
- Improved the running distance selection interface.
- Maintained consistent sport-specific accent colors throughout ranking screens.

##### Calendar and AI Workout Planner Design

- Redesigned the workout calendar interface and date-selection states.
- Reorganized the calendar layout to prioritize workout schedules over weather information.
- Improved the placement of manual workout scheduling and AI weekly workout planning buttons.
- Applied lime green selection states to selected AI-generated workout recommendations.
- Refined weather-related instructions and layouts.

##### Map Design

- Changed recruitment marker backgrounds to white.
- Applied sport-specific colors to recruitment marker text and icons.
- Improved visual consistency between recruitment and sports facility filters.

##### Brand Identity — Link UP

- Developed the final application name, **Link UP**, representing connections between people through sports.
- Designed a custom high-five logo symbolizing friendship, teamwork, and shared physical activity.
- Refined the logo's body proportions, line thickness, and minimalist visual style.
- Rebranded the application from Exercise Assist to Link UP.
- Developed a horizontal brand composition combining the high-five logo and the Link UP wordmark.
- Optimized wordmark typography, font weight, and letter spacing.
- Redesigned Android launcher icons and web application icons.
- Implemented Android Adaptive Icons featuring a white background and a black logo.
- Redesigned the application startup and splash screens.
- Updated application display names and branding-related resources.

##### Login Screen Design

- Redesigned the login screen to align with the Link UP brand identity.
- Integrated the high-five logo and Link UP wordmark into the login screen.
- Refined the size and appearance of Korean and English language-selection controls.
- Removed unnecessary character counters while preserving input length validation.
- Reduced the visual prominence of local prototype instructions and administrator login controls.
- Preserved existing login, registration, password reset, and DEMO account functionality.

</details>


## Credits

| Resource | Source and license |
|---|---|
| Font `AssistSans` | Subset of [Pretendard](https://github.com/orioncactus/pretendard) (SIL Open Font License 1.1) — see `assets/fonts/` |
| Map tiles and places | © OpenStreetMap contributors (ODbL) |
| Public sports facilities | Korea Public Data Portal (전국공공시설개방정보표준데이터) |
| Weather | [Open-Meteo](https://open-meteo.com/) (CC BY 4.0) |
| AI | DeepSeek V4.1 Flash via [OpenRouter](https://openrouter.ai/) |
| Icons | Flutter Material Icons (Apache 2.0) |
| Sample poster | Made by the team for the photo-scan demo |
| Link UP logo and app icon | Designed by the team for this project |

The design was inspired by the mood of sports apps (large photos, bold white text); no images, logos or layouts were copied.
