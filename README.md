<p align="center">
  <img src="web/icons/Icon-512.png" width="240" height="240" alt="Link UP app icon">
</p>

<h1 align="center">Link UP</h1>

**Link UP** is a Flutter app that helps people find workout mates, join or organise basketball, soccer and running meetups, and play together like a game — with teams, tournaments, tiers and rankings. An AI coach powered by **DeepSeek V4.1 Flash through OpenRouter** answers training questions, reads meetup posters from photos, writes recruitment posts, explains weekly plans and reviews group merges.

> Course: Mobile Programming (56115), Chung-Ang University — Group project (LLM-agent app)
> Language: the app starts in **English**; switch to Korean on the login screen or in **Me → Settings → Language**.

---
## Contributors

| GitHub ID | Name | Student ID |
| --- | --- | --- |
| [<img src="https://wsrv.nl/?url=github.com%2Fsoso5794.png&amp;w=96&amp;h=96&amp;fit=cover&amp;mask=circle&amp;output=png" width="32" height="32" align="middle" alt="soso5794 GitHub 프로필">](https://github.com/soso5794)&nbsp; [@soso5794](https://github.com/soso5794) | 김재경 | 20256900 |
| [<img src="https://wsrv.nl/?url=github.com%2Feunjaemin.png&amp;w=96&amp;h=96&amp;fit=cover&amp;mask=circle&amp;output=png" width="32" height="32" align="middle" alt="eunjaemin GitHub 프로필">](https://github.com/eunjaemin)&nbsp; [@eunjaemin](https://github.com/eunjaemin) | 은재민 | 20252660 |
| [<img src="https://wsrv.nl/?url=github.com%2Fju-lchan.png&amp;w=96&amp;h=96&amp;fit=cover&amp;mask=circle&amp;output=png" width="32" height="32" align="middle" alt="ju-lchan GitHub 프로필">](https://github.com/ju-lchan)&nbsp; [@ju-lchan](https://github.com/ju-lchan) | 주이찬 | 20251831 |
| [<img src="https://wsrv.nl/?url=github.com%2Fjany0426.png&amp;w=96&amp;h=96&amp;fit=cover&amp;mask=circle&amp;output=png" width="32" height="32" align="middle" alt="jany0426 GitHub 프로필">](https://github.com/jany0426)&nbsp; [@jany0426](https://github.com/jany0426) | 최지한 | 20252926 |
| [<img src="https://wsrv.nl/?url=github.com%2FCircusHan.png&amp;w=96&amp;h=96&amp;fit=cover&amp;mask=circle&amp;output=png" width="32" height="32" align="middle" alt="CircusHan GitHub 프로필">](https://github.com/CircusHan)&nbsp; [@CircusHan](https://github.com/CircusHan) | 한상민 | 20250026 |

---

## Contents
1. [Main features](#main-features)
2. [Course requirements](#course-requirements)
3. [Getting started](#getting-started)
4. [Demo accounts](#demo-accounts)
5. [AI setup (OpenRouter key)](#ai-setup-openrouter-key)
6. [Error handling](#error-handling)
7. [Tests](#tests)
8. [Project structure](#project-structure)
9. [Individual contributions](#individual-contributions)
10. [Credits](#credits)

---

## Main features

| Area | What you can do |
|---|---|
| **Home** | Greeting, sport tiles, this week's top 3, upcoming schedule, quick start for running and meetups |
| **Community** | Browse and create meetups per sport, join/leave, AI post draft, **Fill from a photo**, AI group-merge recommendations and proposals, workout-mate matching with AI explanations, QR attendance |
| **Map** | OpenStreetMap with courts and fields (OSM + Korean public sports facility data), running spots, meetup pins, multi-sport filters, place search, weather index per place |
| **Rankings & Teams** | Weekly rankings (basketball win rate with 5-game minimum, soccer points, running records), teams (create, apply, manage), tournaments (join, results) — example teams and tournaments are included |
| **Me** | Profile and tiers (Bronze → Challenger, 25 levels), workout calendar with weather, phone GPS running records, weekly AI plan, **AI Coach** chat, **AI settings**, language switch |

## Course requirements

| Requirement | Where |
|---|---|
| (a) At least two screens that use a large multimodal model differently, through OpenRouter | **AI Coach** (Me → AI Coach): multi-turn text chat. **Fill from a photo** (Community → write a post → *Fill from a photo (AI)*): image input → structured meetup details that fill the form. Also: AI post draft, mate-matching analysis, weekly plan explanation, merge review. Model: `deepseek/deepseek-v4.1-flash` (text + image input), approved by the instructor. |
| (b) Sign-in and registration screens | Login screen and Sign-up screen |
| (c) A screen that remembers the user's AI settings | AI Coach shows the saved settings (model · style · length · language); the photo scan shows model and language. Saved on the device and kept after restart. |
| (d) A screen that changes those settings | **AI settings** (Me → Settings → AI settings, or tap the settings bar in the AI Coach) |

## Getting started

Requirements: Flutter 3.x (Dart 3), Chrome or an Android device/emulator (Android 8.0+).

```bash
git clone https://github.com/soso5794/cau_mobileprogramming.git
cd cau_mobileprogramming
flutter pub get
flutter run -d chrome --dart-define-from-file=ai_keys.json   # real AI
flutter run -d chrome                                         # without AI key
```

All member, meetup, team and calendar data is stored **on the device** (no server needed). Only AI requests go to OpenRouter.

### Build the APK

```bash
flutter build apk --release --dart-define-from-file=ai_keys.json
# output: build/app/outputs/flutter-apk/app-release.apk
```

Always build the submitted APK **with** the key file; otherwise the AI screens use rule-based fallbacks.

## Demo accounts

Tap **DEMO** on the login screen and pick an account:

| Account | Focus |
|---|---|
| `demo-basketball` | Basketball profile, teams and tournaments |
| `demo-soccer` | Soccer profile |
| `demo-running` | Running profile and records |
| `demo-all-sports` | All sports in one profile |

Demo data (sample meetups, example teams and tournaments, simulated approvals) stays on the device and is separate from real accounts. You can also sign up with any email.

## AI setup (OpenRouter key)

1. Copy `ai_keys.example.json` to `ai_keys.json` (git-ignored).
2. Put the team key in it:
   ```json
   { "OPENROUTER_API_KEY": "sk-or-v1-..." }
   ```
3. Run or build with `--dart-define-from-file=ai_keys.json`.

**Never commit `ai_keys.json` or paste the key anywhere public.** The key is compiled into the APK at build time only. Each team key has a daily usage limit.

More details: [docs/AI_FEATURES.md](docs/AI_FEATURES.md)

## Error handling

| Situation | What the user sees |
|---|---|
| Internet lost (any screen) | A banner on top of every screen: *You're offline — saved data still works; AI, weather and maps need internet* + retry; *Back online* when it returns |
| Wi-Fi off **during** an AI request | The waiting state stops right away: *Connection lost while waiting for the AI…* + **Try again** (late answers are ignored) |
| AI busy / limit reached / timeout | Clear message; AI Coach also shows an offline tip; post draft, plans and merge review fall back to rule-based results |
| Weather or map tiles fail | Message + retry; saved places and lists keep working |
| Long text | Every text field has a length limit and is validated again before saving |
| Invalid input | Field-level messages (email, password, people count min ≤ max, end time after start, dates) |
| Rotation, small screens, 200% text, dark mode | Layouts are tested at 320 px and 1100 px wide with large text |
| Photo too large / unreadable / permission denied | Specific message; nothing is sent |

## Tests

```bash
flutter analyze
flutter test
```

400+ widget and unit tests cover sign-in, community, map, rankings, teams and tournaments, calendar and weather, running, AI (mocked HTTP), offline handling and responsive layouts.

## Project structure

```
lib/
  ai/            OpenRouter client, AI settings, AI Coach gateway, offline tips
  community/     meetups, cards, mate matching UI
  group_merge/   merge recommendations, proposals, AI review
  league/        teams, tournaments, example data
  map/           map layers, places (OSM + public data), place sheet
  members/       accounts, profiles, demo accounts, settings
  recruitment/   post creation, AI draft, photo scan, place picker
  ranking/       ranking data and widgets
  running/       GPS running sessions and records
  calendar/ weather/ features/ screens/ design/ l10n/ shared/ theme/
test/            widget and unit tests
docs/            feature documents (some in Korean), Korean development log: docs/README_KO.md
```

## Individual contributions

<details>
<summary><b>Jaemin Eun (은재민) — @eunjaemin</b></summary>

### 1. AI-Powered Recruitment Post Generation

- Implemented AI-powered automatic recruitment post generation.
- Designed a structured input system for sports, dates, times, locations, participant limits, exercise intensity, and sport-specific requirements.
- Implemented automatic generation of recruitment titles, descriptions, and additional requirements based on user inputs.
- Enabled users to edit AI-generated recruitment posts or create posts manually.
- Structured recruitment data for subsequent matchmaking and group merging.
- Integrated map-based sports venue selection and address search functionality.
- Implemented latitude and longitude storage for recruitment locations.
- Integrated recruitment post creation with sport-specific community screens.

### 2. AI-Assisted Group Merging System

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

### 3. Community and Recruitment Matching

- Implemented recruitment post filtering based on sport, date, and detailed requirements.
- Implemented profile-based recruitment recommendations and sorting.
- Developed recommendation explanations based on user preferences and matching criteria.
- Organized community features into sections for finding groups, managing personal groups, finding workout mates, and viewing previous workout mates.
- Implemented personal recruitment and participation history.
- Implemented recent workout-mate history based on QR attendance records.
- Improved access to group-merging recommendations and merge request management.

### 4. Recruitment Post Management

- Implemented recruitment post deletion for post owners.
- Implemented deletion confirmation and ownership validation.
- Prevented unauthorized deletion of other users' recruitment posts.
- Implemented expiration handling for pending merge requests associated with deleted recruitment posts.
- Implemented notifications for participants affected by recruitment post deletion.

### 5. In-App Notification System

- Designed and implemented the in-app notification center.
- Implemented notification icons and unread notification counters.
- Implemented notifications for group-merge requests, revised proposals, acceptance, rejection, expiration, and final confirmation.
- Implemented notifications for recruitment participation and cancellation.
- Implemented separate views for all notifications and unread notifications.
- Implemented individual and bulk read-state management.
- Enabled navigation from notifications to relevant recruitment posts and merge request screens.
- Implemented account-specific notification persistence and duplicate notification prevention.
- Implemented notification preferences for recruitment and group-merging activities.

### 6. Calendar and AI Workout Planner Improvements

- Implemented collapsible sections for workout schedules and weather information.
- Configured workout schedule and weather sections to be collapsed by default when entering the calendar.
- Integrated manual workout scheduling and AI weekly workout planning into the schedule section.
- Implemented selective saving of AI-generated weekly workout recommendations.
- Implemented individual selection, select-all, and deselection functionality.
- Preserved existing workout schedules when saving selected AI recommendations.
- Implemented duplicate detection and scheduling-conflict checks when saving recommended workouts.

### 7. Map Filtering Improvements

- Removed the redundant all-sports filter.
- Implemented multi-selection functionality for basketball, running, and soccer recruitment filters.
- Enabled independent selection and deselection of individual sports.
- Configured the map to display all recruitment posts when no specific sport is selected.
- Preserved independent operation of recruitment and sports facility filters.
- Applied consistent filtering to map markers, recruitment post lists, and recruitment counts.

### 8. Application-Wide UI/UX and Brand Design

#### Overall Design System

- Applied a consistent monochrome visual identity throughout the application.
- Established a unified light-mode design system.
- Applied lime green as the primary accent color for selection states and interactive elements.
- Established sport-specific color schemes: orange for basketball, blue for running, and green for soccer.
- Standardized buttons, cards, selection states, typography, spacing, and visual hierarchy.
- Improved the design of home, community, recruitment, map, ranking, calendar, profile, and settings screens.
- Improved sports photography selection and image placement.
- Improved responsive UI layouts to accommodate different screen sizes and orientations.

#### Bottom Navigation

- Implemented a translucent, glass-style floating bottom navigation bar.
- Implemented animated navigation selection indicators.
- Applied background blur and transparency effects.
- Optimized navigation icon sizes, label sizes, spacing, and screen utilization.

#### Community and Recruitment Design

- Redesigned the community and recruitment discovery interfaces.
- Refined sport-selection cards and date-selection interfaces.
- Improved recruitment card imagery, colors, and information layouts.
- Applied a consistent floating recruitment creation button.
- Improved access to QR attendance functionality and redesigned the workout QR ticket interface.

#### Ranking Design

- Improved the visual presentation of individual and team ranking screens.
- Standardized gold, silver, and bronze indicators for the top three positions.
- Refined ranking cards, summary sections, medals, and trophy designs.
- Improved the running distance selection interface.
- Maintained consistent sport-specific accent colors throughout ranking screens.

#### Calendar and AI Workout Planner Design

- Redesigned the workout calendar interface and date-selection states.
- Reorganized the calendar layout to prioritize workout schedules over weather information.
- Improved the placement of manual workout scheduling and AI weekly workout planning buttons.
- Applied lime green selection states to selected AI-generated workout recommendations.
- Refined weather-related instructions and layouts.

#### Map Design

- Changed recruitment marker backgrounds to white.
- Applied sport-specific colors to recruitment marker text and icons.
- Improved visual consistency between recruitment and sports facility filters.

#### Brand Identity — Link UP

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

#### Login Screen Design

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
