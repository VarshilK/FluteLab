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
| `lib/sheet/` | Sheet Music: uploaded pieces, page timing and PDF drawing |
| `server/` | The test coach server |
| `web/pose.js` | Body tracking in the browser |
