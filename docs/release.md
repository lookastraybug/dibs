# Releasing Dibs

`app/release.sh` builds Dibs from the last commit, signs it with a Developer ID, has Apple notarize it, and makes `Dibs.dmg` and `Dibs.zip` in `app/release/<version>/`. Both open on any Mac without a warning. It also writes `appcast.xml`, which tells copies already installed that there is a new version.

## Once per Mac

1. **Developer ID certificate.** In Xcode, open Settings > Accounts, pick the team, click Manage Certificates, then + > Developer ID Application. It goes into the keychain. Export it with its private key to a password manager, since a lost key means a new certificate.
2. **Notary credentials.** Make an app-specific password at [account.apple.com](https://account.apple.com) under Sign-In and Security, then save it in the keychain as `dibs`:

   ```sh
   xcrun notarytool store-credentials dibs --apple-id <Apple ID> --team-id J47L287885
   ```

3. **Update key.** Dibs installs an update only if it was signed with this key. Make it in the keychain, put its public half in `app/Info.plist`, and keep a copy of the private half in a password manager. If it is lost, copies already installed can no longer update and need a new download.

   ```sh
   swift package resolve
   .build/artifacts/sparkle/Sparkle/bin/generate_keys --account dibs
   plutil -insert SUPublicEDKey -string "$(.build/artifacts/sparkle/Sparkle/bin/generate_keys --account dibs -p)" app/Info.plist
   .build/artifacts/sparkle/Sparkle/bin/generate_keys --account dibs -x ~/Desktop/dibs-update-key
   ```

   Move `dibs-update-key` into the password manager, then delete it. On another Mac, `generate_keys --account dibs -f <file>` puts it back in the keychain. The public key is safe to commit.

The first build signed with the Developer ID looks like a new app to macOS, so on this Mac the microphone and Accessibility have to be allowed once more.

## Each release

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `app/Info.plist`.
2. If a package changed, run `app/notices.sh` to rewrite `THIRD_PARTY_NOTICES.md`.
3. To show notes in the update window, write them in `docs/releases/<version>.md`, in Markdown.
4. Commit, then run `app/release.sh`. Notarizing usually takes a few minutes. The script waits up to 2 hours and says how to check later if Apple is slow.
5. Open the DMG on another Mac or a new user account, drag Dibs to Applications and open it. There should be no warning.
6. Tag and upload. Uploading to a public repository publishes the release, and installed copies find it within a day.

   ```sh
   git tag v1.0 && git push origin v1.0
   gh release create v1.0 app/release/1.0/{Dibs.dmg,Dibs.zip,appcast.xml,SHA256SUMS.txt} --title "Dibs 1.0" --notes-file docs/releases/1.0.md
   ```

The file names stay the same in every release, so these links always give the newest release once the repository is public. The site links to the first, and Dibs checks the second:

- `https://github.com/lookastraybug/dibs/releases/latest/download/Dibs.dmg`
- `https://github.com/lookastraybug/dibs/releases/latest/download/appcast.xml`

Drafts and pre-releases are not the latest, so a draft can be checked before anyone gets it. A release without `appcast.xml` breaks the update check until the next one, since the second link then finds nothing.

## Other ways to run it

- `app/release.sh --local` packages `app/build/Dibs.app` as it is, without notarizing, to try the disk image. Other Macs block it.
- `DMG_LAYOUT=0` skips arranging the disk image window. Arranging it controls Finder, which macOS asks about once.

## The disk image window

The window shows Dibs on the left and Applications on the right, on a picture of a spoken word turning into an arrow. The picture is `app/dmg/background.html`, at 640 by 400 points. After changing it, run `app/dmg/render.sh` to make `background.tiff` at 1x and 2x, and commit both. Finder always writes the names under the icons in black on a picture, even in dark mode, so the picture stays light.
- `NOTARY_PROFILE=<name>` uses credentials saved under another name.

## README pictures

The pictures in `docs/readme/` are the app's own windows, taken by the test copy. To take them again:

```sh
app/build.sh test
mkdir -p /tmp/dibs-screens/project  # An empty folder, so your own voice setup is not used
open -g -W -n "app/build-test/Dibs Test.app" --args -project /tmp/dibs-screens/project -theme native -screens /tmp/dibs-screens
for n in pill:pill voice:setup-08-voice-reading try:setup-12-try-heard settings:settings; do for l in light dark; do
    sips -s format jpeg -s formatOptions 85 "/tmp/dibs-screens/native-${n#*:}-$l.png" --out "docs/readme/${n%%:*}-$l.jpg"
done; done
```
