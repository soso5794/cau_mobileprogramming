# AI features (OpenRouter · DeepSeek V4.1 Flash)

The app calls the OpenRouter Chat Completions API directly from Flutter. No backend server is needed.

## Model

- Provider: OpenRouter (`https://openrouter.ai/api/v1`)
- Model: `deepseek/deepseek-v4.1-flash` — multimodal (text and image input), approved by the instructor
- Key injection: `--dart-define-from-file=ai_keys.json` (the key is never stored in the source code)
- Requests ask for a direct answer (no hidden reasoning); an empty answer is retried once

## Where AI is used

| Screen | Input | What the AI does | If the AI fails |
|---|---|---|---|
| AI Coach | Text, multi-turn | Workout Q&A using the saved AI settings and (optionally) the profile | Offline coaching tip + Try again |
| Fill from a photo | Image | Reads a poster/notice/chat screenshot and returns structured meetup details that fill the form | Error message; manual input continues |
| AI post draft | Form fields | Writes a recruitment post | Template draft |
| Workout-mate matching | Public profiles | Explains why each member fits | App's own match score stays |
| Weekly AI plan | Forecast + schedule candidates | Explains the candidate plan | Rule-based candidates stay |
| Group merge | Two meetups | Reviews conflicts and merge proposal | Rule-based conflict check |

AI settings (model, style, length, reply language, personalization) are saved on the device and changed in **Me → Settings → AI settings**.

## Key setup

Create `ai_keys.json` in the project root (copy `ai_keys.example.json`) and set `OPENROUTER_API_KEY`. The file is in `.gitignore`; never commit it. A key compiled into an APK or web build can be extracted, so share builds only with the course staff. All installs using the team key share its daily limit.

## Error handling

| Status | Meaning shown to the user |
|---|---|
| 400 | Request format problem |
| 401/403 | Key or permission problem |
| 402 | Credits / daily limit |
| 404 | Model not found |
| 408/504 | Timeout |
| 413 | Input too large |
| 429 | Rate or daily limit reached |
| 5xx | OpenRouter or provider outage |
| No connection | "Not connected to the internet…" — and if Wi-Fi drops while waiting, the request stops right away with Try again |

Technical details are written only to the debug log; users see short, translated messages.
