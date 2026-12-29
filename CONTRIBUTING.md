# Contributing to OffAI

Thank you for helping. You do not need to write code: phone test reports and
Amharic reviews are some of the most useful contributions.

## Ways to help

- **Test on a phone.** Open a "Phone test" issue with the line shown under a reply.
- **Review the Amharic.** Native speakers can check the replies described in
  [the comparison](docs/amharic-check/results.md).
- **Fix or build something.** Start with issues labelled `good first issue`.

## Set up

The app code and its tests need only Flutter:

~~~shell
flutter pub get
flutter analyze
flutter test
flutter run -d chrome   # interface only; the AI engine does not run on the web
~~~

To run the AI on a phone, follow [the native build guide](docs/android-native-build.md).

## Pull requests

1. For a large change, open an issue first so the approach can be agreed.
2. Keep each pull request to one change, and add a test when behavior changes.
3. Say what you tested and on which device. Do not report results you did not see.
4. Never commit model files, signing keys or personal data.

CI analyzes and tests the app, compiles the engine and builds an APK. Changes in
`native/` also run real prompts through the default model on ARM.

By contributing, you agree that your work is released under the [MIT license](LICENSE).
