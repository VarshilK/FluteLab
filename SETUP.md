# Set up FluteLab

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50.3 or later.

## Run in a browser

```
flutter pub get
flutter run -d chrome
```

The browser asks for the microphone or camera the first time a tool needs it. A hosted version must use `https`, or the browser will block both. Angle Check downloads its body-tracking files the first time, so it needs internet.

## Run on a phone

Connect the phone, then:

```
flutter devices
flutter run -d <device id>
```

iPhone builds need a Mac with Xcode. Angle Check is only in the web version for now.

## Try the coach with the test server

The test server gives canned answers, so no Gemini key is needed. You need [Node.js](https://nodejs.org) 18 or later. In one terminal:

```
node server/mock_coach.mjs
```

In another:

```
flutter run -d chrome --dart-define=COACH_URL=http://localhost:8787/coach/chat
```

Questions starting with `/fail`, `/cut` or `/slow` test a server error, a dropped connection and a slow answer. Each device gets 5 questions a day; restart the server to reset. `COACH_URL` overrides the Supabase coach. Without either, the coach shows "Coming soon".

On an Android emulator, use `http://10.0.2.2:8787/coach/chat` instead. A real phone needs your computer's network address, and Android and iPhone block plain `http` addresses unless you allow them for testing.

## Connect Supabase (accounts)

Until this is done, the app works without accounts and the sign-in screen says "Accounts are not set up yet."

1. Create a project at supabase.com.
2. In the project, open the SQL Editor, paste all of `supabase/schema.sql` and run it. It makes the `profiles`, `coach_chats` and `pieces` tables, the private `sheet-music` file bucket, and the rules that let each person see only their own data. (If you ran an older copy, also run `supabase/grants.sql`.)
3. Under Authentication, Sign In / Providers:
   - Email: leave it on, with "Confirm email" on.
   - Google: turn it on and paste a client ID and secret. Make them in Google Cloud Console under APIs & Services, Credentials, as an OAuth client of type "Web application", with this authorized redirect URI: `https://<your project ref>.supabase.co/auth/v1/callback`.
4. Under Authentication, URL Configuration:
   - Site URL: `https://varshilk.github.io/Soundworks-Studio/`
   - Redirect URLs: add `https://varshilk.github.io/Soundworks-Studio/`, `http://localhost:8080/` (or whichever port you test on) and `soundworksstudio://login-callback` (the phone apps).
5. Under Project Settings, API Keys, copy the project URL and the publishable key. The publishable key is meant to be public; never put the secret key in the app.
6. Run the app with them:
   ```
   flutter run -d chrome --web-port 8080 --dart-define=SUPABASE_URL=https://<ref>.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable key>
   ```
7. For the live site, add the same two values in GitHub under the repository's Settings, Secrets and variables, Actions, Variables, named `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. The deploy workflow passes them to the build.

What is saved to the account: the username and instrument, coach chats, and sheet music PDFs with their settings and last page. Audio and video are never saved.

## Turn on the coach (Gemini)

The coach runs as a Supabase Edge Function (`supabase/functions/coach`), so the Gemini key stays on Supabase and never goes in the app. Once accounts are connected, the app uses it automatically.

1. In the SQL Editor, run all of `supabase/coach.sql`. It adds the daily question limits.
2. Make a Gemini API key at aistudio.google.com (Get API key). In Google Cloud, set a budget alert or spending cap on the project that owns the key.
3. With [Node.js](https://nodejs.org) installed, from the project folder:
   ```
   npx supabase login
   npx supabase secrets set GEMINI_API_KEY=<your key> --project-ref cjsibvbefzokdkwuwutg
   npx supabase functions deploy coach --no-verify-jwt --project-ref cjsibvbefzokdkwuwutg
   ```
   `--no-verify-jwt` is needed because signed-out students can ask too; the function checks sign-in itself.
4. Ask the coach a question in the app. If it fails, open Edge Functions, coach, Logs in Supabase.

Optional settings, each set the same way as the key (`npx supabase secrets set NAME=value ...`):

| Setting | Default | What it does |
|---|---|---|
| `GEMINI_MODEL` | `gemini-3.5-flash-lite` | Which Gemini model answers |
| `COACH_PER_USER` | 10 | Questions a day for each signed-in student |
| `COACH_PER_DEVICE` | 3 | Questions a day for each signed-out device |
| `COACH_PER_DAY` | 120 | Questions a day for everyone together, so one busy day cannot use up the budget |
| `GEMINI_THINKING` | off | A thinking level such as `LOW`, if answers need more reasoning (costs more) |

To test changes to the function: `node --test supabase/functions/coach/handler_test.ts`.


## Check your changes

```
flutter analyze --no-fatal-infos
flutter test
flutter build web --release
```

## Where things are

| Folder | Contents |
|---|---|
| `lib/app/` | Theme, settings, navigation, shared widgets |
| `lib/audio/` | Microphone, pitch, vibrato, clicks, scale grading |
| `lib/data/` | Fingerings and scales |
| `lib/vision/` | Camera and body angles |
| `lib/features/` | One file for each page or tool |
| `lib/coach/` | Ask Your Coach and its server connection |
| `lib/account/` | Sign-in, the Supabase connection and saved coach chats |
| `supabase/` | The database setup to run in Supabase, and the coach function (`functions/coach`) |
| `lib/sheet/` | Sheet Music: uploaded pieces, page timing and PDF drawing |
| `server/` | The test coach server |
| `web/pose.js` | Body tracking in the browser |
