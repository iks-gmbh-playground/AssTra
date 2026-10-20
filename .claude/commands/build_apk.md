---
description: Build an installable APK of the current state for an Android device
allowed-tools: Bash(flutter pub get:*), Bash(flutter build apk:*), Bash(flutter devices:*), Bash(git status:*), Bash(git rev-parse:*), Bash(ls:*), Bash(test:*), Bash(cp -f build/app/outputs/flutter-apk/*.apk AssTra.apk), Bash(adb devices:*)
---

Build an APK of the current working tree that can be installed on an Android device:

1. Run `git status --short` and `git rev-parse --short HEAD`. Note the commit and whether there are uncommitted changes (the APK contains them too).
2. Check that the release keystore is available: `android/key.properties` must exist and the file named by its `storeFile` entry must exist. Never print the passwords or other values from `key.properties`.
3. Run `flutter pub get`, then:
   - keystore available: `flutter build apk --split-per-abi`. The APK to install is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (ignore the other ABI APKs).
   - keystore missing: do not stop, but fall back to `flutter build apk --debug` and say clearly that this is a debug build (larger and slower, but installable).
   Before building, check the launcher icon (`android:icon` in `android/app/src/main/AndroidManifest.xml` and the matching `mipmap-*` files) and the manifest (permissions, label, `exported`), and mention anything suspicious.
   If the release build fails because of signing, fall back to the debug build the same way. Any other build error: show the relevant part of the output and stop.
4. Copy the resulting APK (`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` or `app-debug.apk`) to the workspace root as `AssTra.apk` (`cp -f`, replacing an earlier one). That copy is the final result.
5. Report the absolute path of `AssTra.apk` in the workspace root, its size, build type, the commit hash and whether there were uncommitted changes.
6. Run `adb devices`. If a device or emulator is connected, offer the install command `adb -s <id> install -r <path to AssTra.apk>`, but do not run it unless asked. Otherwise remind the user that the APK can be copied to the device and opened there (installing from unknown sources must be allowed).

Extra instructions from the user: $ARGUMENTS
