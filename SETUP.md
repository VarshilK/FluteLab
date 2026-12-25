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

The test server gives canned answers, so no Anthropic account is needed. You need [Node.js](https://nodejs.org) 18 or later. In one terminal:

```
node server/mock_coach.mjs
```

In another:

```
flutter run -d chrome --dart-define=COACH_URL=http://localhost:8787/coach/chat
```

Questions starting with `/fail`, `/cut` or `/slow` test a server error, a dropped connection and a slow answer. Each device gets 5 questions a day; restart the server to reset. Without `COACH_URL`, the coach shows "Coming soon".

On an Android emulator, use `http://10.0.2.2:8787/coach/chat` instead. A real phone needs your computer's network address, and Android and iPhone block plain `http` addresses unless you allow them for testing.

## Connect Supabase (accounts)

Until this is done, the app works without accounts and the sign-in screen says "Accounts are not set up yet."

1. Create a project at supabase.com.
2. In the project, open the SQL Editor, paste all of `supabase/schema.sql` and run it. It makes the `profiles`, `coach_chats` and `pieces` tables, the private `sheet-music` file bucket, and the rules that let each person see only their own data.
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
| `supabase/` | The database setup to run in Supabase |
| `lib/sheet/` | Sheet Music: uploaded pieces, page timing and PDF drawing |
| `server/` | The test coach server |
| `web/pose.js` | Body tracking in the browser |
