# FluteLab: audit and build plan

Audited 2026-12-19 at commit `a3b5d59` (`main`; `origin/development` is at the same commit). This was a source review. Flutter is not installed on the audit machine, so nothing was compiled, analyzed or run on a device.

**Contents:** [1. Summary](#1-summary) · [2. Audit](#2-audit) · [3. Target app](#3-target-app) · [4. Architecture](#4-architecture) · [5. Audio capture and analysis](#5-audio-capture-and-analysis) · [6. Angle Check](#6-angle-check-video-capture-and-analysis) · [7. Ask Your Coach](#7-ask-your-coach) · [8. Tuning for accuracy](#8-tuning-for-accuracy) · [9. Build order](#9-build-order) · [10. Decisions](#10-decisions) · [11. Sources](#11-sources) · [12. Change log](#12-change-log)

## 1. Summary

Everything except Ask Your Coach now works without any AI model:

| Feature | At the audit | Now |
|---|---|---|
| Metronome | No sound, timing drifted | Working |
| Tuner | Random numbers | Working |
| Vibrato scanner | Random numbers | Working |
| Fingering chart | All 37 fingerings wrong | Corrected and checked against two published charts |
| Credits and settings | Nothing saved | Working and saved |
| Scales practice | Randomly graded | Working |
| Angle check | Camera preview only | Beta, web only |
| Ask your coach | Could not work | Interface ready; needs the server in section 7 |

"Working" means tested with generated sounds and in one desktop browser. No real flute or phone has been tested yet. See [section 12](#12-change-log).

**Central design choice:** code on the phone *measures* pitch, timing, vibrato and angles. The language model only *explains* those measurements and answers questions. Language models are not reliable at judging a few cents of pitch or a few degrees of angle from raw media, so they should never produce the score.

## 2. Audit

*This section describes the code at commit `a3b5d59`, including its line numbers. For what has been fixed since, see [section 12](#12-change-log).*

### 2.1 The suspected exposed API key

**There is no real API key in the repo.** `lib/pages/ai_training_page.dart:22` contains:

```dart
final String _apiKey = 'gen-lang-client-0988992559';
```

That has the format of a Google Cloud **project ID**, not a key. It identifies a project but does not grant access. I searched the current files, all commits on all branches, and `files (1).zip` for common key formats and found nothing else.

It is still a serious problem:

- The comment above it says "PASTE YOUR GEMINI API KEY BELOW". Following it would put a live key in git and inside every installed app, where it can be extracted.
- Chat cannot authenticate with this value.

**Do this:**
1. Remove the constant and the comment. Never ship a model key in the app (see section 4).
2. The owner of that Google project should check its API keys, and rotate any key that was ever pasted into a build that was shared.
3. Enable GitHub secret scanning and push protection.

Rewriting git history is unnecessary, since no credential was committed.

### 2.2 Critical

| # | Issue | Where |
|---|---|---|
| C1 | **Tuner is fake.** It shows random drift of up to 15 cents around A4, whatever is played. | `lib/widgets/tuner_sheet.dart:43` |
| C2 | **Vibrato scanner is fake.** Random values are always inside the "ideal" range, so every user is told "Beautiful Vibrato". | `lib/widgets/vibrato_sheet.dart:45-52` |
| C3 | **Scale grading is fake.** On average about 20% "correct", 33% "close", 47% "wrong", even in silence. | `lib/widgets/practice_sheet.dart:119-131` |
| C4 | **All 37 fingerings (C4 to C7) are wrong** against the Woodwind Fingering Guide. For example, the chart's G is really the fingering for B. Students would learn wrong fingerings. Many text tips are wrong too. | `lib/widgets/fingering_sheet.dart:14-311` |
| C5 | **Chat cannot work.** The key is not a key, and `gemini-1.5-flash` is listed by Google as shut down. | `lib/pages/ai_training_page.dart:22,33` |
| C6 | **The Gemini API terms do not fit this audience.** They forbid use in apps "directed towards or likely to be accessed by individuals under the age of 18". Many flute students are minors. | Provider choice |
| C7 | **Angle check does not exist.** The camera preview sits under a green "LIVE" badge, which shows even when the camera is off. No frame is analyzed. | `lib/pages/ai_training_page.dart:137-207` |

### 2.3 High

| # | Issue | Where |
|---|---|---|
| H1 | Metronome makes no sound. `assets/tick.mp3` is **0 bytes** and `just_audio` is never used. | `assets/tick.mp3`, `metronome_sheet.dart` |
| H2 | Metronome drifts: it chains `Future.delayed`, so each beat adds scheduling delay. | `metronome_sheet.dart:48-60` |
| H3 | Quick stop then start runs two loops at once (metronome, tuner, vibrato). In scale practice, old timers are not cancelled and write results into the new run. | `metronome_sheet.dart:62`, `tuner_sheet.dart:39`, `vibrato_sheet.dart:37`, `practice_sheet.dart:113-136` |
| H4 | Switching tabs destroys the page: chat history is lost, the camera restarts, and the mic tools lock again. | `lib/shell.dart:33`, `home_page.dart:17` |
| H5 | Camera has no error handling, no lifecycle handling (backgrounding, calls), and can leak if the page closes during startup. It also opens as soon as the tab does, before the user asks. | `ai_training_page.dart:52-68` |
| H6 | Android release builds lack the `INTERNET` permission; only the debug and profile manifests have it. | `android/app/src/main/AndroidManifest.xml` |
| H7 | iOS permissions probably fail. With CocoaPods, `permission_handler` needs `PERMISSION_CAMERA=1` and `PERMISSION_MICROPHONE=1` in a Podfile, and no Podfile is committed. **Confirm on a device.** | `ios/` |
| H8 | `flutter/` is a git link with no `.gitmodules`, so recursive clones fail. It looks like an accidentally added Flutter SDK. | `flutter` |
| H9 | The only test cannot compile: wrong package name, a `MyApp` class that does not exist, and no `flutter_test` dependency. | `test/widget_test.dart`, `pubspec.yaml` |
| H10 | `google_generative_ai` is deprecated by Google. | `pubspec.yaml:21` |
| H11 | No privacy policy, consent flow, age handling or data deletion, for an app that uses a camera and mic with likely minors. | Whole app |

### 2.4 Medium

| # | Issue | Where |
|---|---|---|
| M1 | B♭4 and B♭5 are drawn three staff positions too low. | `practice_sheet.dart:56-58` |
| M2 | Notes from E6 up are drawn above the sheet music box and clipped. This affects G major, F major and A minor. | `practice_sheet.dart:439-470` |
| M3 | Stem direction flips at the wrong line (`< 6`; the middle line is position 4). | `practice_sheet.dart:539` |
| M4 | "Close" allows 8% error, about 133 cents, which is more than a semitone. The `wrongTime` result never measures time. | `practice_sheet.dart:125-128` |
| M5 | Every chat failure says "Connection error", hiding key, model and quota faults. | `ai_training_page.dart:87` |
| M6 | Chat can be sent again while a reply is pending. No length limit, retry, or cancel. | `ai_training_page.dart:70` |
| M7 | `setState` and `context` are used after an `await` without a `mounted` check. | `home_page.dart:19-31` |
| M8 | Permanently denied mic permission gives no route to system settings. | `home_page.dart:23` |
| M9 | Settings are not saved; theme resets on restart. | `lib/main.dart:4-5` |
| M10 | SDK constraint says Dart `>=3.0.0`, but the code uses newer APIs and the lockfile needs Dart 3.12 and Flutter 3.38.4. | `pubspec.yaml` |
| M11 | `analysis_options.yaml` includes `flutter_lints`, which is not a dependency. | `analysis_options.yaml` |
| M12 | Android still uses `com.example.flute_ai` and signs releases with the debug key. | `android/app/build.gradle.kts` |
| M13 | macOS lacks camera, mic and outgoing network entitlements and usage text. Other desktop and web targets are untouched templates. | `macos/`, `web/`, `windows/`, `linux/` |
| M14 | Controls are bare `GestureDetector`s without screen-reader labels; results rely heavily on color. | All widgets |

### 2.5 Low

- Dead files: root `tool_card.dart` (a duplicate) and `files (1).zip` (old source).
- `assets/varshil.png` (310 KB) is bundled but never shown.
- Unused code: `bgColor` in the metronome and `_currentLine` in scale practice.
- Deprecated `withOpacity` calls in `fingering_sheet.dart`.
- "Liquid Glass" only changes the bar's color and border; there is no blur.
- Score labels are white in light mode, so nearly invisible (`practice_sheet.dart:622`).
- Sheets fill the full height without a safe area, so the title can sit under the notch.
- `SETUP.md` is out of date: it says 50 to 1000 BPM (code: 500), lists three tools (there are four), and mentions a founder card for Swarup that does not exist.
- Colors are copied into every file instead of living in the theme.

## 3. Target app

Three tabs: **Home · About · Advanced Tools** (named AI Training until December 2026).

### Home
- **Metronome:** audible accented click, 30 to 300 BPM, tap tempo, time signatures, optional haptics.
- **Tuner:** note, cents and Hz from the mic; adjustable A4 (default 440 Hz).
- **Vibrato scanner:** rate, width, evenness and a live pitch trace.
- **Fingering chart:** corrected C4 to C7, including the thumb B♭ and trill keys, with a generated sound for each note. Low B only for B-foot flutes.

### About
- **Credits:** team, open-source licenses, fingering sources, teacher reviewers.
- **Settings:** theme, A4 reference, sharps or flats, latency calibration, flute type (C or B foot), AI and privacy controls, "delete my data".

### Advanced Tools
Four cards, each opening its own screen:
- **Scales Practice:** pick scale, octaves and tempo; get a count-in; play; see each note's pitch and timing; get a short coach summary.
- **Angle Check:** guided setup, live angle readout, then a short summary.
- **Sheet Music:** upload a PDF and read it full screen, with pages that flip by themselves at your tempo (below).
- **Ask Your Coach:** ask any flute question in free text, optionally attaching a recent practice result.

The camera and mic start only when the user presses Start. Each feature requests only its own permission, and a visible indicator shows when capture is active.

### Sheet Music (in Advanced Tools)

Students upload a PDF of their music and read it full screen while they play.

- **Upload:** a PDF from the device. The app asks once: the title, then whether they want pages to flip automatically. Only if they do, it asks whether the piece has repeats, D.S., D.C. or a coda. With repeats it says "No auto-flip available (yet)"; without, it asks the beats per measure and the number of measures.
- **Automatic flipping:** only for pieces without repeats, since the page order of the others is not predictable. Each page lasts (measures / pages) x beats per measure x 60 / tempo seconds, taking the measures as spread evenly. A semi-transparent arrow flashes on the right for a measure or 2 seconds before each flip (never more than 40% of the page). Changing the tempo keeps the place on the page; a manual flip restarts the page timer.
- **By hand, always:** tap the right or left side, swipe, use the arrow buttons, or the arrow and Page Up/Down keys (which page-turner pedals send). The auto flip switch is on the same screen.
- **Screen:** the player fills the screen (browser full screen on the web, hidden system bars on phones) and keeps the screen awake.
- **Stored only on this device, for now:** pieces last while the app is open. Saving them to an account is in 9.1.
- **Later:** a test or practice mode that checks the notes played against the score. That needs the notes read off the PDF (optical music recognition), which is a separate project.

## 4. Architecture

```
PHONE                                              SERVER
mic ----> pitch / onset / vibrato analysis --+
                                             +--> measurements --> coach endpoint --> model API
camera -> body landmarks / angle analysis  --+     (JSON only)      - holds the key
                                                                    - app check, rate limits
live UI <---- instant feedback, no network                          - validates the reply
                                                   <-- feedback ----+
```

**Why split it this way**
- Live feedback needs no network and stays fast.
- Raw audio and video never leave the phone, which matters most for minors.
- The app sends small JSON summaries, so cost is low and the provider can be swapped.

**Server:** a Supabase Edge Function, `supabase/functions/coach` (practice feedback later). It:
- keeps the model key as a Supabase secret;
- counts questions by account when signed in, by device otherwise (App Check can be added later against abuse);
- enforces per-user limits, a daily pool, size limits;
- logs metadata, not message content.

**Coach model: Gemini** (decided 2026-12-24, because of existing credits). C6 still applies: Google's terms limit use by people under 18, so get written confirmation from Google, or restrict the coach to adults, before a public release that minors may use. See section 7.1.

### 4.1 What leaves the phone

Only the data needed for feedback is extracted. Raw media is analyzed in memory and discarded.

| Feature | Stays on the phone, never saved | May be sent to the coach |
|---|---|---|
| Scales | Audio, pitch track | Scale, tempo, and per-issue note, cents and milliseconds |
| Vibrato | Audio, waveform | Rate, width, evenness |
| Angle Check | Video frames, body landmarks | Angle averages, how often each was out of range, and data quality |
| Chat | Full history | The question, recent turns, and results the student chose to attach |

Never sent: audio, video, photos, faces, landmarks, names, email or location. The server accepts only an allowlisted set of fields and rejects anything else, so a later app change cannot leak more by accident. Recordings for accuracy testing (section 8) are collected separately, with consent, not from normal app use.

### 4.2 Web app

Chat, fingering chart, settings and metronome carry over most easily. Two parts need separate work:
- **Angle Check:** ML Kit supports only iOS and Android. Web needs MediaPipe Pose Landmarker, with its own accuracy tests.
- **Audio:** browsers may ignore requests to turn off noise suppression and auto gain. Test the tuner, vibrato and scales in Safari and Chrome, on phones and computers.

Keep capture code behind an interface so the analysis and grading code is shared.

**Code layout**

```
lib/
  app/        theme, routing, settings store
  audio/      mic capture, pitch, onset, vibrato, click engine
  vision/     camera capture, landmarks, angle math
  coach/      API client, message models
  data/       fingerings.json, scales, thresholds.json
  features/   metronome, tuner, vibrato, fingering, scales, angle, coach, about
server/       coach endpoints, prompts, reply validation
test/         unit tests, recorded audio and video fixtures
```

**Candidate packages:** `record` (mic stream), `google_mlkit_pose_detection` (body landmarks), `camera`, `permission_handler`, `shared_preferences`, `firebase_app_check`. ML Kit needs iOS 15 or later (its docs have listed both 15.0 and 15.5); the project targets 13.0, so this must be raised.

## 5. Audio capture and analysis

### 5.1 Capture

| Setting | Value | Reason |
|---|---|---|
| Format | Mono 16-bit PCM stream | Uncompressed; no codec artifacts |
| Sample rate | 44.1 or 48 kHz; read the actual rate from the device | A wrong assumed rate shifts every pitch |
| Auto gain, noise suppression, echo cancellation | **All off** | They are designed for speech and can distort sustained tones and vibrato |
| Window / hop | 2048 / 512 samples | About 46 ms of sound, updated about every 12 ms |
| Threading | Analysis in a background isolate | Keeps the UI smooth |

Before the first session, record one second of silence to set the noise floor. Warn if the room is too loud or the input clips.

### 5.2 Pitch detection (shared by tuner, vibrato and scales)

1. Remove low rumble with a high-pass filter at about 150 Hz.
2. Estimate pitch with the McLeod or YIN method, limited to about 230 to 2,400 Hz. This covers low B (247 Hz) to high C (2,093 Hz).
3. Refine between samples by interpolation. At high C one cycle is only about 21 samples, so without this the error is many cents.
4. Reject frames that are too quiet or have low periodicity (starting cutoff 0.9).
5. Use a short median filter for the **tuner display only**. Vibrato analysis uses the unsmoothed track.
6. Guard against octave errors by comparing candidates with their half and double frequencies.

When the signal is unreliable, show "Can't hear a clear note". Never show a guess.

### 5.3 Tuner
Show note and cents from the A4 setting, averaged over about 200 ms. Start with: in tune within 5 cents, slightly off within 15, off beyond that.

### 5.4 Vibrato
1. Require a held note of at least 1.5 seconds.
2. Remove slow pitch drift, then find the strongest modulation between 3 and 9 Hz.
3. Report **rate** (Hz), **width** (cents) and **evenness** (cycle-to-cycle variation).
4. Measure **loudness** modulation too. Flute vibrato is often as much loudness as pitch, so a pitch-only scanner can miss good vibrato.
5. Correct for the analysis window, which hides about 12% of the width at 6 Hz.
6. Say "no vibrato detected" when there is no clear peak.

Describe 5 to 7 Hz as "typical", not "ideal"; good vibrato varies with style.

### 5.5 Scales practice
1. Play a one-bar count-in. Recommend headphones, because clicks from the speaker leak into the mic. Without headphones, use a visual beat during playing.
2. Measure audio delay once per device and output route, and subtract it from timing results. Bluetooth needs its own calibration or a warning.
3. Detect note starts from changes in pitch, loudness and spectrum. Slurred notes have no loudness dip, so pitch change is required.
4. Align the played notes to the expected scale **in sequence**, so one skipped note does not mark everything after it wrong.
5. Grade pitch, intonation and timing **separately**:

| Check | Starting rule |
|---|---|
| Right note | Nearest semitone equals the target |
| Wrong octave | Right note name, wrong octave (a common flute fault; report it by name) |
| Intonation | Green within 15 cents, yellow within 30, using the steady middle of the note |
| Timing | On time within 80 ms or 10% of a beat, whichever is larger; otherwise early or late |
| Missed / extra | No aligned note / unexpected note |
| Not graded | Low confidence; excluded from the score |

The metronome and scales share one click engine that schedules beats on the audio clock, not with Dart timers.

## 6. Angle Check: video capture and analysis

### 6.1 Capture
- Front camera, 720p, sampled at 10 to 15 frames per second. If analysis is busy, drop frames rather than queue them.
- Setup screen with a body outline: phone upright at chest height, about 1.5 to 2 m away, player facing it, waist-up, **with the whole flute in frame**.
- Use the phone's motion sensor to correct for a tilted phone.
- Do not start until light, distance and visibility checks pass. Say exactly what to fix: "Move back, the end of your flute is cut off".
- Handle front-camera mirroring once, at input. The flute points to the player's right.

### 6.2 What is measured

| Measurement | How | Version |
|---|---|---|
| Head tilt | Eye or ear line against true horizontal | 1 |
| Shoulder level | Shoulder line against true horizontal | 1 |
| Elbow position | Shoulder, elbow and wrist angle, both arms | 1 |
| Flute angle | Line along the tube, from the crown end to the foot end (`web/flute.js`) | 1 |
| Flute angle in hard light or backgrounds | Custom detector for the flute's crown, lip plate and foot end | 2 |
| Flute against the lip line | Flute angle minus mouth line | 2 |

A body landmark model finds people, **not flutes**. Version 1 therefore uses the mouth and right hand only to know where to look, then searches the picture for the two long edges of the tube and follows them to each end. Body shadows or a cluttered background can still mislead it, so the angle stays labeled as an estimate. Version 2 needs a small on-device model trained on labeled frames. Start with about 1,500 consented images across different people, skin tones, clothing, rooms, lighting and flute finishes.

**Not claimed:** forward or backward flute angle (one camera judges depth poorly), finger placement, and embouchure quality. Each needs a close-up view and its own validation.

### 6.3 From frames to feedback
1. Ignore low-confidence landmarks.
2. Smooth angles with a One Euro filter to reduce jitter without much lag.
3. Judge over a 3-second window. Give advice only if the issue appears in at least 70% of valid frames.
4. Show one correction at a time, so the student is not flooded.
5. If too few frames are valid, say so and give no verdict.

**Starting target ranges** (assumptions for flute teachers to correct, not established standards): head tilt within 10°, shoulders within 5°, flute level to 15° below horizontal at the foot end. Flute and head should tilt *together*: a lowered flute is fine when the head follows, so version 2 should grade the relationship, not only the absolute angle.

## 7. Ask Your Coach

Students can ask any flute question: tone, breathing, fingerings, practice plans, repertoire, care and maintenance.

### 7.1 Which model

The coach uses **Gemini** (`gemini-3.5-flash-lite` by default), because the team already has Gemini credits. It runs as a Supabase Edge Function, `supabase/functions/coach`, which holds the key and streams answers in the same format as the test server. The model can be changed with the `GEMINI_MODEL` setting without updating the app. None of the models has been tested on flute questions yet; run the coach targets in section 8.2 before release.

| Device | Coach |
|---|---|
| All phones and the web | Gemini through the coach function |
| Over the limit or offline | Prewritten tips |

An on-device option (Apple's Foundation Models) can be added later; it would use the same rules.

### 7.1.1 Limits and cost

At Flash-Lite prices (about $0.30 in and $2.50 out per million tokens; check the current pricing page), a typical question with about 1,500 tokens in and 300 out costs about $0.0012.

- **Per student:** 10 questions a day signed in, 3 a day signed out (by device). Counted on the server in `coach_usage`, by account when signed in, so clearing the browser cannot reset it.
- **Daily pool:** 120 questions a day across everyone, about $4.30 a month at most. When it is used up: "The coach is resting until tomorrow." All practice tools keep working.
- **Failed answers** (blocked, errors, cut off before any text) give the question back.
- **Smaller requests:** only the last 10 turns are sent, answers are asked to be short, and thinking is off unless `GEMINI_THINKING` is set.
- **Backstop:** a budget alert or cap in Google Cloud on the key's project.
- All limits are function settings (SETUP.md, Turn on the coach), so they can grow as credits allow.

### 7.2 How integration works

**Chat**
1. The student sends a question, optionally attaching a recent result.
2. The app calls the coach function, with the sign-in token when signed in. It never calls Gemini directly and holds no model key.
3. The server checks the token, limits and allowed fields, then adds the stored system prompt.
4. The server calls Gemini's streaming endpoint.
5. Later: fingering and scale lookup tools answered from the verified table, so the model never makes up a fingering.
6. The answer streams back to the phone as it is written.

**Practice feedback**
1. The phone finishes its analysis and shows the score at once, with no network.
2. It sends the findings JSON to `/coach/feedback`.
3. The model returns JSON in a fixed schema. The server checks it **before** anything is shown.
4. If the check, network or model fails, the app shows a prewritten tip.

**Request settings**

| Setting | Value | Reason |
|---|---|---|
| `maxOutputTokens` | 1,500 (`GEMINI_MAX_TOKENS`) | Room for a short answer, and for thinking if it is turned on |
| `thinkingConfig.thinkingLevel` | Off unless `GEMINI_THINKING` is set | Cheaper and faster |
| `responseMimeType` with a schema | Practice feedback only, later | Guarantees the shape, not the facts; the server still checks facts |

Blocked prompts (`promptFeedback.blockReason`) and blocked answers get a polite message and the question back. The model name and limits live in function settings, so they change without an app update.

### 7.3 Rules in the prompt
- Say "I measured" only for supplied measurements. Never claim to have heard or seen the student otherwise.
- Admit uncertainty. Ask one clarifying question when the answer depends on it.
- Match the student's level. Give one or two fixes plus a short exercise.
- For pain, numbness or dizziness: advise stopping, and speaking to a teacher, parent or doctor.
- Politely redirect off-topic requests. Do not ask for personal details.

### 7.4 Practice feedback format

Scales and angle feedback uses a fixed format. The model receives something like this illustrative input:

```json
{"type":"scale","scale":"G major","bpm":72,"graded":14,"not_graded":1,
 "findings":[
   {"id":"f1","issue":"sharp","notes":["E6","F#6"],"median_cents":24},
   {"id":"f2","issue":"late","notes":["C6"],"median_ms":130}]}
```

It must return a schema-checked reply: a summary, up to two corrections each citing a finding ID, and one exercise. The server rejects replies that cite unknown findings or include numbers not in the input. On failure, the app shows a prewritten tip for that finding, so feedback still works offline.

**App behavior:** streamed replies, stop and retry buttons, specific error messages, a "report this answer" button, a clear "AI coach" label, and history stored on the device with a delete option.

See section 7.1.1 for cost and capacity.

## 8. Tuning for accuracy

"Tuning" here means calibrating the measurements against real flute playing. Fine-tuning a language model is not needed.

### 8.1 Test data
- **Synthetic audio:** tones with known pitch, vibrato, noise and timing. The correct answer is exact, so this runs on every change.
- **Real flute audio:** at least 20 players from beginner to advanced, several phones, quiet and noisy rooms, full range, plus deliberate mistakes.
- **Video:** at least 30 people, with angles labeled by hand on sampled frames.
- **Coach questions:** about 150, with teacher-written key points, including trick questions and safety cases.

Get written consent, and a parent's consent for minors. Keep the people in the final test set separate from those used for tuning. Two flute teachers should label independently; where they disagree, the app should not be strict.

**Before teachers are involved (MVP):** use synthetic audio, a reference tuner, hand-measured angles and published fingering charts. These can verify measurements, but not whether the coaching advice is good. Teacher-labeled data and targets apply after the MVP.

### 8.2 Release targets (proposed)

| Area | Target |
|---|---|
| Pitch, synthetic | Median error within 1 cent, 95% within 3 |
| Pitch, real flute | 95% within 5 cents of a reference tuner; octave errors under 0.5% |
| Vibrato | Rate within 0.3 Hz; width within 5 cents |
| Scale notes | At least 97% correct decisions; under 2% of good notes marked wrong |
| Note timing | 90% within 30 ms of hand labels after calibration |
| Angles | Average error within 3° (body), 4° (flute, version 2) |
| Posture advice | At least 90% of warnings agreed by teachers (after MVP) |
| Coach answers | MVP: no invented measurements or fingerings. After MVP: at least 95% rated correct by a teacher |
| Metronome | Under 5 ms beat error; no drift over 10 minutes |

Prefer missing a small fault over criticizing good playing. False criticism teaches bad habits and loses trust.

### 8.3 The tuning loop
1. Run the test set and list the worst misses.
2. Fix capture problems first, then detection, then thresholds, then wording.
3. Keep thresholds in `data/thresholds.json`, versioned, not scattered in widgets.
4. Re-run everything, and compare by phone model and skill level to catch uneven results.
5. Add each confirmed user-reported error as a new test.

## 9. Build order

Each phase ends with something testable. Phases 2 and 5 can run in parallel after phase 1.

**Phase 0: make it safe and buildable**

*Status 2026-12-19: code complete, uncommitted. Web and Android release builds pass. Still open: an iPhone build, and a run on a real iPhone and Android phone. See [section 12](#12-change-log).*

- Remove the key constant and fake results. Until real versions exist, show "Coming soon".
- **Hide the fingering chart until phase 1 corrects it.**
- Fix dependencies, permissions, app IDs and the `flutter` link. Delete dead files.
- Replace the broken test; add CI for format, analyze and test.
- *Done when:* clean clone builds and runs on one iPhone and one Android phone.

**Phase 1: structure, chart and metronome**
- Three-tab layout, shared theme, saved settings, state kept across tabs.
- Correct fingering data, taken from the Woodwind Fingering Guide, cross-checked against a second published chart, and locked by tests.
- Audio-clock metronome with a real click sound.
- *Done when:* all 37 notes match both charts and the metronome meets its target.
- *Status 2026-12-19:* built. Both charts match. The metronome still needs a timing check on phones.

**Phase 2: real audio**
- Mic capture, pitch engine, tuner, then vibrato.
- *Done when:* pitch and vibrato targets pass on real phones.
- *Status 2026-12-19:* built. Targets pass with generated sounds; real flutes and phones are untested.

**Phase 3: scales practice**
- Note detection, alignment, latency calibration, separate grading; fix the notation bugs (M1 to M3).
- *Done when:* scale and timing targets pass.
- *Status 2026-12-19:* built. Grading passes with generated performances; real playing is untested.

**Phase 4: coach**
- Done: coach function, limits, chat. Left: lookup tools, practice summaries.
- Privacy policy, age and parental consent flow, AI disclosure, data deletion.
- Compare Gemini Flash-Lite and Flash on the same questions.
- Then add the optional Apple on-device coach.
- *Done when:* the MVP coach targets pass and no key is present in the built app.

**Phase 5: Angle Check version 1**
- Guided setup, body landmarks, smoothing, "can't judge" states.
- Show measured angles with gentle hints, labeled "beta". Do not show a pass/fail posture score yet.
- *Done when:* angles meet the body-angle target against hand measurements.
- *Status 2026-12-19:* web beta built, without the guided setup or elbow check. Phones and hand measurements are still to do.

**MVP complete here.** Release only to a small test group until the review below is done.

**Phase 6: teacher review**
- Teachers check fingerings, posture ranges, grading strictness and a sample of coach answers.
- Update `fingerings.json`, `thresholds.json` and the server prompt. These are data files, so corrections need no redesign.
- *Done when:* the teacher targets in section 8.2 pass. Then remove the "beta" label.

**Phase 7: flute detector and public release**
- Train the flute model, upgrade the flute angle, then submit to the stores.

### 9.1 Accounts with Supabase

The app side is built and tested against a local stand-in for Supabase. What remains is creating the Supabase project and Google sign-in keys (SETUP.md, Connect Supabase). Until then the app runs without accounts, as before.

- **Sign-in:** Google, or email and password. New accounts pick a username (3 to 30 letters, numbers, dots, dashes or underscores), checked for uniqueness before sign-up. Email accounts confirm their address. "Forgot password?" sends a reset link.
- **Saved to the account:** the instrument, coach chats, and uploaded sheet music (the PDF in a private `sheet-music` bucket, plus its settings and last page in `pieces`). Everything is behind Row Level Security, so each user reaches only their own rows and files (`supabase/schema.sql`).
- **Signing in is optional, any time:** from About, or from prompts in Sheet Music, Saved chats, and the coach when a signed-out student runs out of questions. Signed out, chats stay on the device (the last 30) and sheet music lasts until the app closes; at sign-in both move into the account.
- **Instrument:** chosen in About, Settings (Flute, Clarinet, Saxophone, Trumpet, Violin) and remembered on the device. At sign-in the account's choice wins; a new account takes the device's.
- **Keys:** the app holds only the publishable key, passed at build time. The secret key never goes in the app.
- **Privacy:** audio and video still never leave the device.
- **Cost:** the free tier (500 MB database, 1 GB storage) covers early use.
- **Later:** headings and tool cards that change with the instrument (such as "Flute Studio").

## 10. Decisions

**Decided**
- Extract only relevant measurements; raw audio and video stay on the phone (section 4.1).
- Teacher review happens after the MVP (phase 6).
- Model usage costs no more than $5 a month in total (section 7.1.2).
- **Coach model: Gemini** (2026-12-24), because the team already has Gemini credits. This replaces the Claude Haiku plan in section 7.1. The coach server keeps the same protocol, so the app and saved chats do not change. Robot playback of sheet music and instrument-specific headings and cards come later.

**Open**
1. **Who is it for?** Recommended: assume minors will use it. This determines consent, privacy and store setup.
2. **Gemini terms for minors:** have them reviewed before public release.
3. **Who owns the Google Cloud (Gemini) and Supabase accounts and pays for usage?**
4. **When does the web app ship?** Recommended: after the phone MVP (section 4.2).

## 11. Sources

- Gemini API terms, age requirements: https://ai.google.dev/gemini-api/terms
- Firebase AI Logic FAQ, shut-down models: https://firebase.google.com/docs/ai-logic/faq-and-troubleshooting
- Deprecated Dart SDK and migration: https://firebase.google.com/docs/ai-logic/migrate-from-google-ai-client-sdks
- Firebase App Check for AI Logic: https://firebase.google.com/docs/ai-logic/app-check
- Anthropic guidelines for products serving minors: https://support.claude.com/en/articles/9307344-responsible-use-of-anthropic-s-models-guidelines-for-organizations-serving-minors
- Claude models and pricing: https://platform.claude.com/docs/en/models/overview
- Claude Sonnet 5.5 and Haiku 5.5: https://platform.claude.com/docs/en/models/sonnet-5-5/overview, https://platform.claude.com/docs/en/models/haiku-5-5/overview
- Claude API limits: https://platform.claude.com/docs/en/api/rate-limits
- Apple Intelligence devices: https://support.apple.com/en-us/121115
- MediaPipe Pose Landmarker for web: https://ai.google.dev/edge/mediapipe/solutions/vision/pose_landmarker/web_js
- Claude effort and structured outputs: https://platform.claude.com/docs/en/build-with-claude/effort, https://platform.claude.com/docs/en/build-with-claude/structured-outputs
- Woodwind Fingering Guide, flute: https://www.wfg.woodwind.org/flute/
- ML Kit pose detection: https://developers.google.com/ml-kit/vision/pose-detection/android
- Flutter packages: https://pub.dev/packages/record, https://pub.dev/packages/google_mlkit_pose_detection, https://pub.dev/packages/permission_handler

Detection thresholds, posture ranges and release targets in this plan are proposed starting points, not published standards.

## 12. Change log

### 2026-12-19: phase 0 (uncommitted)

**App**
- Removed the key placeholder and all Gemini code.
- Removed the random results from the tuner, vibrato scanner and scale practice. Their screens are kept for later phases and show "--" or no score until real measurements exist.
- Tuner, Vibrato Scanner, Fingering Chart, Scales Practice, Angle Check and Ask Your Coach now show "Coming soon" and do not open. Only the metronome opens.
- Rebuilt the AI Training page with its three cards. Removed the camera preview and its "LIVE" badge.
- Removed the "Enable Microphone" button from Home. Each feature will ask for its own permission.
- Vibrato ranges now say "Typical", not "Ideal".
- The scale practice button shrinks its text to fit instead of overflowing.

**Build and project**
- Removed unused packages: `google_generative_ai`, `camera`, `permission_handler`, `just_audio`. The lockfile and generated desktop plugin files were updated to match. Capture and audio packages return with their features.
- Added `flutter_test` and `flutter_lints`. The project now requires Dart 3.12 or later.
- Android: added internet permission, changed the app ID to `com.varshilkaipu.fluteai`, and updated Gradle (9.1.0 to 9.5.0), the Android Gradle plugin (9.0.1 to 9.3.1) and Kotlin (2.3.20 to 2.4.20). Flutter 3.50.3 rejects the old Gradle version.
- Deleted the broken `flutter` link, the root `tool_card.dart` and `files (1).zip`.
- `analysis_options.yaml` now skips build and platform folders (added by Flutter's own upgrade step).
- Replaced the broken test with six working tests, and added a GitHub workflow that runs analysis and tests.

**Checked:** analysis has no errors or warnings (minor notices remain), all six tests pass, and web and Android release builds succeed on Flutter 3.50.3. Home and AI Training were viewed in a browser. Not checked: iPhone build, or any real phone.

### 2026-12-19: new design and all tools that need no AI (uncommitted)

**Design**
- Renamed to FluteLab everywhere users see it, and in the Dart package and desktop projects. The phone app ID stays `com.varshilkaipu.fluteai`, and Android's internal `com.example.flute_ai` code namespace is unchanged.
- New light and dark themes from one set of colors: icy blue in both, flat buttons, no gradients, glow or shadows. Tests check that text contrast is at least 4.5 to 1.
- Removed emojis, page and card subtitles, founder bios, the "Built in" line, the em dash and Liquid Glass. Added Ryan Dennis as cofounder.
- Wide screens get a side bar and two columns. Tabs keep their state. Tools open as full pages.
- Added Inter and a small music-symbol font to the app, so ♯, ♭ and the clef look the same everywhere.

**Tools**
- **Metronome:** real accented click, 30 to 300 BPM, 2 to 6 beats, tap tempo. A whole measure is made as one exact-length sound and looped, so it cannot drift.
- **Tuner:** note, cents and Hz, with an adjustable A (430 to 450 Hz).
- **Vibrato Scanner:** speed, evenness, pitch swing, loudness swing and a pitch trace.
- **Fingering Chart:** all 37 notes rebuilt from the Woodwind Fingering Guide and compared with Yamaha's chart, plus alternates for F♯ and B♭.
- **Scales Practice:** major and natural minor in 12 keys, one or two octaves, 40 to 160 BPM. Grades note, octave, timing and tuning separately. It measures sound delay from the count-in clicks. If the microphone cannot hear them, timing is judged against the player's own steady beat, and the results say so.
- **Angle Check (web beta):** head tilt, shoulder level and an estimated flute angle, with one hint at a time.
- Sound and video are analyzed on the device and are never saved or sent. The web version downloads its body-tracking library and model from jsDelivr and Google.

**Differences from the plan**
- Audio analysis runs on the main thread, not a background isolate.
- Fingerings are in `lib/data/fingerings.dart`, not a JSON file.
- Angle Check uses the median of three seconds instead of a One Euro filter.

**Checked**
- 40 tests pass. In generated flute sounds, the typical pitch error is under 1 cent on every note.
- In headless Edge with generated microphone sound: the tuner read 445 Hz as 20 cents sharp, vibrato read 5.0 per second and 25 cents as generated, and scales practice found the one wrong note in 15. The metronome stayed within 3 ms of perfect time over 13 seconds, which is the limit of the measurement.
- Angle Check tracked a person in a still photo and released the camera on closing. The accuracy of its angles was not measured.
- Analysis has no errors or warnings. Web and Android release builds succeed (Android package: 56.8 MB).

**Not checked:** a real flute, a real microphone, any phone, the iPhone build, Safari and Firefox.

### 2026-12-19: sharps or flats (uncommitted)

- Added one saved switch, A♯ or B♭, with sharps as the default. It is on the Tuner, Fingering Chart, Scales Practice and About pages.
- In Scales Practice it renames a key only when both names are standard, such as F♯ and G♭ major. Other keys keep their correct spelling: A♯ major, for example, would need double sharps.
- Names of flute keys, such as the B♭ thumb key, do not change.

### 2026-12-19: live marks (uncommitted)

- Scales Practice has two modes. **Practice** colors each note and names any problem while you play. **Test** shows marks only at the end. Practice is the default, and the choice is saved.
- The Fingering Chart title and staff show both names again, with the chosen one first.

### 2026-12-19: coach interface and fuller pages (uncommitted)

**Ask Your Coach (interface only)**
- The chat is on the AI Training page: beside the tools on wide screens, below them on phones. The tools hide while the phone keyboard is open.
- It has suggested questions, streamed answers, stop, try again, clear, a 500 character limit and an "AI answers can be wrong" note. The last scale result can be attached to one question.
- No server exists yet, so it says "Coming soon", and sending a question says it was not sent. Nothing leaves the device.
- To connect it, write a class that implements `Coach` in `lib/coach/coach.dart` and return it from `createCoach`. Limits and other server messages are shown by throwing `CoachException`.
- Still to add with the server: reporting an answer, saved history, and the privacy steps in phase 4.

**Layout**
- Home has four large tiles that fill the screen. The metronome, tuner and vibrato pages stretch to fill it too.
- Scales Practice and the Fingering Chart use two columns on wide screens.

### 2026-12-19: Angle Check follows the flute (uncommitted)

- The flute line used to run from the mouth to the right hand. It now runs along the flute itself, from the crown end to the foot end. If the lips or a hand hide the crown, it starts at the mouth.
- If no long straight tube is found near the mouth and right hand, no line is drawn and no flute angle is given. Known limit: without a flute in playing position, another straight edge there (a microphone stand, stage rigging) can be mistaken for one.
- The flute angle and its advice now use this line, not the hand.
- Checked on openly licensed photos, including seven of silver flutes, and in the app with three of them as the camera picture. Not yet tested with a live player or on a phone.

### 2026-12-20: coach test server, fewer comments (uncommitted)

- `server/mock_coach.mjs` answers with canned text using the same protocol as the coach function, including the daily limits. Nothing is sent to Gemini. See SETUP.md.
- The app connects to a server when built with `--dart-define=COACH_URL=...`. Answers stream on the web, Android and iPhone. A random device ID, stored on the device, lets the server count each device's daily questions.
- Each answer tells the app how many questions are left today and when they reset. After the last one, the text box and suggested questions are disabled until the reset, even after a reload. If the limit is hit some other way, such as the shared daily total running out, the unanswered question is removed and the same notice shows.
- Pressing Enter to send no longer leaves the web text box looking active but not accepting typing.
- Removed most code comments. The ones left explain units, sign conventions, the fingering table's letters and the reasoning behind the measurements. The web files, which anyone can read in the browser, keep almost none.

### 2026-12-22: note sounds, smaller camera picture (uncommitted)

- The Fingering Chart has a **Play note** button. The sound is generated on the device, like the metronome click, so it needs no recordings or internet. It follows the tuning reference (A = 430 to 450 Hz) and is labeled as computer-made. It is not a recording of a real flute.
- The Angle Check picture fills the space left in the window, so it grows and shrinks with the window and browser zoom. Only very small windows scroll, and never to reach the button.
- The Angle Check Start and Stop button, and any error, stay at the bottom of the window while the rest scrolls.
- Computers ask the camera for a wide 16:9 picture (854 by 480) instead of 4:3, to fit more of the flute in view. Phones and tablets still ask for 640 by 480.

### 2026-12-22: metronome options, C major register (uncommitted)

- The metronome shows the tempo name under the BPM, from Grave to Prestissimo, using the ranges printed on most metronomes.
- **Volume:** a slider that changes the sound while it plays. The default, 50%, is about as loud as the old click, and the top is much louder.
- **Sound:** Click, Woodblock, Beep or Cowbell, all generated on the device.
- **Change color on each click:** off by default. The beat dot and the BPM number change color, not the whole screen, because large fast flashes can trigger seizures.
- All three are saved. Sound and color are also on the About page. Start and Tap tempo stay at the bottom of the window.
- The Scales Practice count-in keeps its old click and loudness, because the app listens for that click to measure sound delay.
- C major in Scales Practice now starts on C5, so two octaves reach C7. Other keys, including C minor, still start in octave 4.

### 2026-12-22: Review fixes

- Vibrato Scanner now reads the note being held, up to its last 2 seconds, instead of rejecting any window with a note change or a short dropout. On a public domain recording of Debussy's Syrinx, windows that give results went from 73 to 149 of 968. It also fixed a crash when the latest reading was off the note. The trace shows an ideal vibrato (5 pulses a second, 15 cents) as a dashed line, with a small key.
- The metronome's color setting now changes the whole screen on each click, alternating light and dark colors, with black or white text, whichever reads better.
- Scales Practice draws the key signature. Notes leave out sharps and flats that the key signature already gives.
- "AI Training" is now "Advanced Tools".
- Test colors: white with green rgb(22, 163, 74) in light mode, black with purple rgb(139, 92, 246) in dark mode. The green gives 3.3:1 on white, below the 4.5:1 normally needed for small text, so button labels on it are black.
- Removed: the "Computer-made flute sound" line, the Practice and Test mode descriptions, "Use headphones", the vibrato footnote and the coach's "AI answers can be wrong" note. The Angle Check camera note stays.

### 2026-12-24: Metronome volume, Angle Check note, vibrato stats

- The metronome has no volume slider. It plays at full level and the phone or computer volume buttons control it. The saved volume setting is gone.
- Angle Check note now reads "Video is stored only on this device".
- Vibrato Scanner fills all four sections for every held note. A note without vibrato shows "None" pulses, "Steady", and the small pitch and loudness swings it measured, instead of "--". It also copes better with room noise: a note counts after 1 second, dropouts up to 0.15 seconds are allowed, and the evenness cut-off went from 0.5 to 0.4. On the Syrinx recording with added room noise and echo, readings with vibrato rose from 33 to 65. Straight test notes in the same noise were never called vibrato.

### 2026-12-24: Sheet Music

- New Sheet Music tool on Advanced Tools (section 3): PDF upload with the repeats question, a full-screen player with automatic flipping by tempo, a flashing arrow before each flip, manual flipping at any time and an auto flip switch.
- New packages: `pdfrx` (draws PDFs on every platform, using PDFium; on the web it ships its own WebAssembly build), `file_picker` and `wakelock_plus`.
- iOS minimum raised from 13 to 15 and macOS from 10.15 to 12, which `pdfrx` requires. Building the Windows app needs Windows Developer Mode.
- Accounts with Supabase are planned for later (9.1).

### 2026-12-25: Sign in from the tools, live fix

- Sign-in prompts in Sheet Music, Saved chats and the coach's limit message. Chats and music from before sign-in move into the account.
- Live "Your account could not be reached": the project does not open new tables to the app automatically. `supabase/grants.sql` (now also in `schema.sql`) grants signed-in users access; Row Level Security still limits them to their own rows.
- Later, from the pasted list: test or practice mode with uploaded music.

### 2026-12-24: Gemini coach

- Coach function `supabase/functions/coach` (Gemini, streaming), daily limits in `supabase/coach.sql`, tests in `handler_test.ts`.
- The app uses it automatically when Supabase is set; it sends the instrument and, when signed in, the sign-in token. Signed-out students who run out are told they can sign in for more.

### 2026-12-24: Accounts (app side)

- Sign-in screen (Google, email and password, account creation with a username, password reset) and an Account section in About.
- Saved coach chats with a Saved chats list and a New chat button (replacing "Clear conversation").
- Sheet music saved to the account when signed in, with tempo and last page.
- Instrument setting, remembered on the device and in the account.
- `supabase/schema.sql` for the database, `supabase_flutter` package, sign-in return link for Android and iOS, and the deploy workflow reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from repository variables.

### Audit issue status

| Status | Issues |
|---|---|
| **Fixed** | Key placeholder (2.1), C1 to C4, H1 to H4, H6, H8 to H10, M1 to M4, M7, M9 to M11 |
| **Built for web; phones still to do** | C7, H5 |
| **Faulty code removed; coach still to build** | C5, M5, M6 |
| **Partly done** | M12: app ID done, release signing key still needed. M8: a blocked microphone is explained, but there is no link to system settings. M14: controls have screen-reader labels; not tested with a screen reader |
| **Avoided** | C6: Gemini removed. H7: `permission_handler` removed; microphone permission needs a check on iPhone |
| **Open** | H11, M13 (desktop only) |

The low-severity list is done, except that the unused photo `assets/varshil.png` is still in the project. It is no longer included in builds.
