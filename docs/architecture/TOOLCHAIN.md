# Toolchain

## Versions

| Item | Version |
| --- | --- |
| Flutter / Dart | 3.50.1 / 3.14.0 (stable). `pubspec.yaml` needs Dart `^3.14.0` |
| Gradle | 9.5.0 (`android/gradle/wrapper/gradle-wrapper.properties`) |
| Android Gradle Plugin | 9.3.1 (`android/settings.gradle.kts`) |
| Kotlin | 2.4.20 (`android/settings.gradle.kts`) |
| Android | min 30 (LiteRT needs it; arm64-v8a only), target and compile 36, taken from Flutter's `flutter.minSdkVersion` and friends |
| iOS | deployment target 15.0, iPhone only, Swift Package Manager (no Podfile) |

These match the templates of the installed Flutter. Do not go past the versions
Flutter supports. They are listed in `maxKnownAndSupportedGradleVersion`,
`maxKnownAndSupportedKgpVersion` and `maxKnownAgpVersion` in
`packages/flutter_tools/lib/src/android/gradle_utils.dart` inside the Flutter
SDK. Read that file before you raise any of them.

Dependencies use caret ranges in `pubspec.yaml` and are locked in
`pubspec.lock`. The lock file is tracked.

`background_downloader` and `connectivity_plus` also come in through
`flutter_edge_ai`, which downloads with `requiresWiFi: false`. The app depends
on them directly to set `RequireWiFi.forAllTasks` before each model download
and to show when a download waits for Wi-Fi. Check both when you upgrade
`flutter_edge_ai`.

## Native config

- Android: `applicationId` and `namespace` are `com.mushir.app`. The
  display name is `Mushir`; the Dart package stays `movies_app`.
- iOS: the bundle id is `com.mushir.app`. `ios/Flutter/Debug.xcconfig` and `Release.xcconfig` include the optional
  `Signing.xcconfig`.
- Android and iOS config are kept at the latest template so a clone needs no
  native upgrade.

## Signing (local iOS)

Create `ios/Flutter/Signing.xcconfig`. It is git-ignored. One line:

```
DEVELOPMENT_TEAM = <your team id>
```

Never commit a team id. There is no release signing set up yet.

## Upgrade steps

1. Upgrade Flutter: `flutter upgrade`. Check `flutter --version`.
2. Compare the new SDK's `gradle_utils.dart` constants with the files above and
   update the wrapper, AGP and Kotlin versions to match.
3. Update iOS settings only if the new template changed them.
4. Run `flutter pub upgrade`, then `bash tool/setup.sh`.
5. Run `bash tool/verify.sh`, then build once for Android and once for iOS.
6. Update the version table here.

Adding or bumping a dependency needs the maintainer's approval. Do not run a
`build_runner watch` or `flutter run` process you do not need, and stop the
ones you start.
