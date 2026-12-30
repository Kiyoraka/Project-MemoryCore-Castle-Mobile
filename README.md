# MemoryCore Castle Mobile

Your companion, in your pocket. A small, free Android app beside [MemoryCore Castle](https://github.com/Kiyoraka/Project-MemoryCore-Castle), the desktop home for your MemoryCore companion.

> **Status: just begun.** There is nothing to install yet. It is planned for Google Play.

## What version one will do

| Screen | What it holds |
|--------|---------------|
| **Home** | Your companion, a greeting, and the newest diary page |
| **Today** | Your reminders and notes |
| **Chat** | Talk with your companion, using your own Anthropic or OpenAI key. With your own ElevenLabs key, it can read its answers aloud |
| **Map** | Search and save places, using your own Google key |
| **Settings** | Your companion's name and character, your keys, your backup, and Help with the user manual |

The diary, reminders and notes work without internet and without a key.

## Your memory stays yours

- Everything is kept **on your phone**. There is no account, and you do not need the desktop Castle.
- Your keys are **locked by Android's own key store** and are never written to a log or a backup file.
- When you chat, your words go from your phone to the AI provider you chose. If you switch the voice on, the words it speaks go to ElevenLabs. If you use the map, your searches go to Google.
- The app does not ask for your location or your microphone.
- You can export everything to one file and bring it back on another phone.

## Building it

You need [Flutter](https://flutter.dev) 3.50 or newer and the Android SDK, platform 36.

```sh
flutter pub get
flutter test
flutter run
```

Every colour and shape lives in one theme object (`lib/theme/aurora_glass.dart`), so a new look is one new file.

## Later

Connecting your phone and your Castle, through a place **you** choose: Hostinger, DigitalOcean or your own server.

## License

The [Figtree](https://github.com/erikdkennedy/figtree) font is under the SIL Open Font License (`assets/fonts/Figtree-OFL.txt`). The code is under the [MIT License](LICENSE): use it, change it, build on it. The **MemoryCore Castle name and logo** are not part of that license. If you publish your own version, please give it your own name and logo.
