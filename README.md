# Vimp

Vimp is an Android app that adds a business's logo to videos and photos, straight from the phone's Share button. It can also add a short animated intro and outro, made from the logo.

Everything happens on the phone. There is no account, no server and no upload.

> **Status:** in development. There is nothing to install yet. The pictures below show how the app will work, and the [build order](#build-order) shows what comes next.

![The logo on a plain colour as an intro, the video with a logo in the corner, then the logo on the same colour as an outro.](docs/journeys/what-you-get.svg)

## How it works

### Set up your brand once

The first time, Vimp asks for your logo. Then you choose a colour, a logo size, an animation and a length for your intro and outro, or keep the ones already chosen. They are stored on your phone and you can change them at any time. If your logo is hard to see on light videos, add a darker one and Vimp picks the right one for each video.

![Add a logo, choose how the intro and outro look, then tap Done.](docs/journeys/set-up-your-brand.svg)

### Brand a video

Share a video from your gallery, tap **Vimp**, then tap **Save & share**. Your logo, intro and outro are already on. You can play the finished video before you send it.

To do several at once, select them in your gallery first. They all get the same logo, intro and outro.

![Pick a video, tap Share, tap Vimp, tap Save and share, then send the finished video.](docs/journeys/brand-a-video.svg)

### Change it for one video

Move the logo, change its size, or leave it out. Each change is one tap, and Vimp remembers it for next time.

![Tap a dotted box to move the logo, and tap a size button to resize it.](docs/journeys/change-one-video.svg)

### Brand photos

Photos follow the same steps and get the logo only. The new photo doesn't include where it was taken.

![Pick several photos, share them to the app, and save them all with the logo.](docs/journeys/brand-photos.svg)

### Any business can use it

There is one Vimp app. Each business adds its own logo on its own phone.

![The same app on three phones: a bakery, a surf school and a flower shop, each with its own logo on its own video.](docs/journeys/any-business.svg)

## File rules

These rules keep the finished videos and photos looking good.

| | Rule |
| --- | --- |
| **Logo file** | PNG with a see-through background, 800 to 4000 px on the longest side, up to 10 MB |
| **Logo on videos and photos** | At 1x, its longest side is 18% of the picture's shorter side. It can also be 2, 2.5 or 4 times that. It has a 4% margin and 85% opacity |
| **Saved files** | Videos as MP4, up to 1080p. Photos as JPEG, at full size up to 32 megapixels |
| **Intro and outro** | 1 to 3 seconds, in black, white, maroon or gold, with the logo in the middle at 2, 3 or 5 times its 1x size. They match the shape of your video |

## How it is built

- **Flutter** draws the screens.
- **Kotlin and [Media3 Transformer](https://developer.android.com/media/media3/transformer)** create the video, using the phone's own video hardware.
- **Android 8.0 or later** is the planned minimum.

## Build it yourself

You need [Flutter 3.50.4](https://docs.flutter.dev/install) and the Android SDK, version 36. Then, from this folder:

```bash
flutter pub get
```

```bash
flutter build apk --debug
```

The app is saved as `build/app/outputs/flutter-apk/app-debug.apk`. To run it on a connected phone instead, use `flutter run`.

For small, fast files to install, make one for each type of processor. Most phones need the `arm64-v8a` one.

```bash
flutter build apk --release --split-per-abi --split-debug-info=build/symbols
```

Run the Dart tests:

```bash
flutter test
```

Run the Kotlin tests, after building the app once:

```bash
cd android && ./gradlew :app:testDebugUnitTest
```

Save real videos on a connected phone or emulator, and check the pictures in them:

```bash
cd android && ./gradlew :app:connectedDebugAndroidTest
```

| Folder | What is in it |
| --- | --- |
| `lib/` | The screens, in Dart. All on-screen words are in `lib/l10n/app_en.arb`, and the words in notifications are in `android/app/src/main/res/values/strings.xml` |
| `android/app/src/main/kotlin/` | The video code, in Kotlin |
| `pigeons/` | The definition of the calls between Dart and Kotlin |

After changing `pigeons/native_api.dart`, run `dart run pigeon --input pigeons/native_api.dart` to update both sides.

## Size and speed

Each pull request builds the release files and runs `tool/check_size.sh`, which fails if one grows past its limit.

| File | Size | Limit |
| --- | --- | --- |
| `arm64-v8a`, for most phones | 16.2 MB | 17.0 MB |
| `armeabi-v7a`, for older phones | 13.6 MB | 14.3 MB |
| `x86_64`, for emulators | 17.4 MB | 18.3 MB |

Flutter itself is most of this. How fast Vimp opens and saves on a real phone is still to be measured in [issue 16](https://github.com/shubhamt619/vimp/issues/16).

## Build order

1. [Write the README with animated user journeys](https://github.com/shubhamt619/vimp/issues/1)
2. [Create the Flutter app and automatic checks](https://github.com/shubhamt619/vimp/issues/2)
3. [Give the app its own look](https://github.com/shubhamt619/vimp/issues/19)
4. [Receive videos and photos from the Share button](https://github.com/shubhamt619/vimp/issues/4)
5. [Your brand screen: add and change the logo](https://github.com/shubhamt619/vimp/issues/5)
6. [Put the logo on a video](https://github.com/shubhamt619/vimp/issues/6)
7. [Put the logo on photos](https://github.com/shubhamt619/vimp/issues/7)
8. [Your video screen: everything on, one button](https://github.com/shubhamt619/vimp/issues/8)
9. [Save to the gallery and share the result](https://github.com/shubhamt619/vimp/issues/9)
10. [Keep exporting when the app is in the background](https://github.com/shubhamt619/vimp/issues/10)
11. [Choose intro and outro scenes](https://github.com/shubhamt619/vimp/issues/11)
12. [Join the intro and outro with fades](https://github.com/shubhamt619/vimp/issues/12)
13. [Pick the light or dark logo automatically](https://github.com/shubhamt619/vimp/issues/13)
14. [Brand several videos and photos at once](https://github.com/shubhamt619/vimp/issues/14)
15. [Handle difficult videos and explain problems simply](https://github.com/shubhamt619/vimp/issues/15)
16. [Keep the app small and fast](https://github.com/shubhamt619/vimp/issues/16)
17. [Test on real phones and prepare the first release](https://github.com/shubhamt619/vimp/issues/17)

## Contributing

`main` is the only long-lived branch. Each issue is built on its own short-lived branch and merged back into `main`. To help, comment on an issue before you start so that work is not done twice.

The app and the pictures above use [Barlow Semi Condensed](https://github.com/jpt/barlow), under the [SIL Open Font License](assets/fonts/OFL.txt).
