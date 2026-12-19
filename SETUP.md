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
| `web/pose.js` | Body tracking in the browser |
