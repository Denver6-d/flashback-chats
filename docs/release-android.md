# Releasing the Android app on GitHub

Version 1.0.0 was released on 2026-12-05.

You do this yourself, by hand, on your own PC. Nothing in the repository can
sign or publish the app: there is no keystore and no password in it, and
none must ever be added. Commands are for PowerShell, from the repository
folder, unless a step says otherwise.

What you get at the end: a signed `flashback-chats-1.0.0.apk` attached to a
GitHub Release, which people can download and install on Android 7 or newer.

> A release on **Google Play** is a different road (a Play developer account,
> an `.aab` instead of an `.apk`, Play App Signing): `docs/plan.md`, M6.
> The key you make here can later be your Play *upload key*.

## 1. Make your upload keystore (once)

The keystore is the file that proves an update comes from you. **If you lose
it, or its password, you can never update the app for the people who
installed it**: they would have to uninstall and install again.

1. Make a folder **outside** the repository, for example:

   ```
   mkdir $HOME\keys
   ```

2. Make the keystore with `keytool`, which comes with Android Studio. It asks
   for a password (twice) and for a name; type them yourself, nobody else
   should see them.

   ```
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v `
     -keystore $HOME\keys\flashback-upload.jks `
     -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 `
     -alias upload
   ```

   - If `keytool.exe` is not at that path, find it with
     `Get-ChildItem "C:\Program Files\Android" -Recurse -Filter keytool.exe`.
   - "What is your first and last name?" and the following questions: a name
     is enough (for example `Flashback Chats`); the rest can stay empty.
     Answer `yes` at the end.
   - A PKCS12 keystore has one password for the store and the key.

3. Keep **two copies** of `flashback-upload.jks` and of the password in safe
   places that are not this PC only (a password manager, an encrypted USB
   stick). Never put either in the repository, in a chat or in an email.

## 2. Tell the build where the keystore is (once)

Create the file `app\android\key.properties` with this content, with your own
password and path. Use forward slashes in the path.

```
storePassword=YOUR-PASSWORD
keyPassword=YOUR-PASSWORD
keyAlias=upload
storeFile=C:/Users/YOUR-NAME/keys/flashback-upload.jks
```

- The file is ignored by git (`app/android/.gitignore` lists
  `key.properties`, `*.jks` and `*.keystore`). Check it:

  ```
  git status --short app/android
  git check-ignore -v app/android/key.properties
  ```

  The first command must not list `key.properties`; the second must print the
  ignore rule.
- `app/android/app/build.gradle.kts` reads this file. When the file exists,
  the release build is signed with your key. When it does not (on the CI, or
  on another PC), the release build is signed with Android's debug key, which
  is fine for tests and **must never be published**.

## 3. Set the version

In `app/pubspec.yaml`, the line `version: 1.0.0+1` is the version name
(`1.0.0`, what people see) and the version code (`1`, a whole number).
**Every later release needs a larger number after the `+`**, or Android
refuses to install it over the older one. Commit the change and push it, and
wait until the CI run of that commit is green.

## 4. Build and check the APK

1. Build it and check its permissions in one go (this is the same check the
   CI runs):

   ```
   dart run tool/check_apk_permissions.dart
   ```

   It must end with `check_apk_permissions: OK`. The app must not have the
   INTERNET permission.

2. Check that the APK is signed with **your** key, not the debug key, with
   `apksigner` from the Android SDK:

   ```
   $env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
   $tools = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" | Sort-Object Name | Select-Object -Last 1
   & "$($tools.FullName)\apksigner.bat" verify --print-certs app\build\app\outputs\flutter-apk\app-release.apk
   ```

   The line `Signer #1 certificate DN:` must show the name you typed in
   step 1. If it shows `CN=Android Debug`, stop: `key.properties` was not
   found or is wrong. (`keytool -printcert -jarfile` cannot be used here: an
   app for Android 7 and newer is signed in a way it does not read.)

3. Copy it under the name people will download, and note its checksum:

   ```
   Copy-Item app\build\app\outputs\flutter-apk\app-release.apk $HOME\Desktop\flashback-chats-1.0.0.apk
   Get-FileHash $HOME\Desktop\flashback-chats-1.0.0.apk -Algorithm SHA256
   ```

4. Install that file on your own phone and run a whole chat through it (the
   sample chips on the home screen are enough for a first look), with the
   phone in airplane mode.

## 5. Publish the GitHub Release

Needs the GitHub command-line tool `gh`, logged in as you (`gh auth status`).

1. Put the checksum from step 4 into `docs/release-notes-1.0.0.md` (the line
   that says `SHA-256:`), and read the notes once. Do not commit a checksum of
   a build you are not publishing.

2. Tag the commit you built from, and push the tag:

   ```
   git tag -a v1.0.0 -m "Flashback Chats 1.0.0"
   git push origin v1.0.0
   ```

3. Create the release with the APK attached. `--draft` keeps it hidden until
   you have looked at it on github.com:

   ```
   gh release create v1.0.0 "$HOME\Desktop\flashback-chats-1.0.0.apk" `
     --repo Denver6-d/flashback-chats `
     --title "Flashback Chats 1.0.0" `
     --notes-file docs/release-notes-1.0.0.md `
     --draft
   ```

4. Open the draft on github.com, read it, then publish it there, or:

   ```
   gh release edit v1.0.0 --repo Denver6-d/flashback-chats --draft=false
   ```

To take a release back: `gh release delete v1.0.0 --repo Denver6-d/flashback-chats`
(the tag stays until you delete it too).

## Later releases

1. Raise the version in `app/pubspec.yaml` (step 3), commit, push, green CI.
2. Steps 4 and 5 with the new number, and a new notes file.
3. The same keystore, always.

## What people who download it will see

- Android warns about installing an app from outside the Play Store; they
  have to allow their browser or file manager to install apps.
- Play Protect may ask to scan the app. It has no permissions to object to.
- The app's page in Android's settings shows **no permissions**.
