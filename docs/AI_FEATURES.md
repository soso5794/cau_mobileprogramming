# AI features (OpenRouter, free multimodal models)

Workout Assist uses **free large multimodal models through OpenRouter**.
In the default local mode the app calls OpenRouter directly; no server is needed.

## Course requirements

| Requirement | Where in the app |
|---|---|
| (a) At least two screens that use free multimodal models differently | **AI Coach** (Me → AI Coach): multi-turn text chat. **Fill from a photo** (Community → Write a post → *Fill from a photo (AI)*): reads a poster, court notice, schedule or chat screenshot (image input) and returns structured meetup details. The **AI draft** button on the same form also turns the form into a post (text → JSON). |
| (b) Sign-in and registration screens | Login screen and Sign-up screen |
| (c) A screen that remembers the AI settings | The AI Coach shows the saved settings on top (model · style · length · language). The photo scan screen shows the model and language. Settings are stored on the device (`shared_preferences`) and survive restarts. |
| (d) A screen that changes the AI settings | **AI settings** (Me → Settings → AI settings, or tap the banner on the AI Coach): model, coach style, answer length, reply language, personalization. |

## Models

All options are free:

- `openrouter/free` – Free auto router. Picks an available free model and automatically chooses one that can read images when a photo is attached. **Default.**
- `inclusionai/ling-3.0-flash-vl:free` – free vision-language model.

If the selected model is unavailable, the app retries once with `openrouter/free`.

## Trying it without your own photos

The photo scan screen has a **Try a sample poster** button that loads a built-in English pickup-game poster (`assets/samples/sample_poster.png`), so the feature can be tested on any tablet.

## Example teams and tournaments

The app adds example data once per workspace (`lib/league/example_league.dart`): 6 teams (3 basketball, 3 soccer), 3 open tournaments (basketball 3x3, futsal league, Han River night run) and 1 finished cup with results. Example rows belong to fictional members and are marked `example: true`; users can apply to the teams and join the tournaments.

## Running with real AI

1. Create a key at <https://openrouter.ai/settings/keys>. Use a **new key only for this app** and delete it after the evaluation.
2. Copy `ai_keys.example.json` to `ai_keys.json` (ignored by git) and paste the key.
3. Run or build:

```bash
flutter run -d chrome --dart-define-from-file=ai_keys.json
flutter build apk --release --dart-define-from-file=ai_keys.json
```

Without the key the app still works: the AI Coach falls back to rule-based answers and the photo scan explains that the AI-enabled APK is needed.

## Error handling

| Situation | What the user sees |
|---|---|
| Wi-Fi / data off | AI Coach: the reason + an **offline tip** so the user still gets an answer. Photo scan: "No internet connection…" + Try again |
| Free-tier rate limit (429) | "Too many AI requests right now (free plan limit)…" — AI Coach also shows an offline tip |
| Slow model (timeout 45 s) | "The AI took too long to answer…" |
| Model removed / unavailable | Automatic retry with the free auto router |
| Empty or non-JSON answer | Clear message; the form can still be filled manually |
| Photo too large / unreadable / permission denied | Specific message; nothing is sent |
| AI returns past dates, invalid times or people counts | Those fields are ignored; only valid fields are filled |
| Settings cannot be saved | Snackbar; previous settings are kept |

Only the question, recent chat messages and (if allowed) the user's favourite sports are sent. Email, calendar and location are never sent.
