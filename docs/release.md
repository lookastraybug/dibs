# Releasing Dibs

`app/release.sh` builds Dibs from the last commit, signs it with a Developer ID, has Apple notarize it, and makes `Dibs.dmg` and `Dibs.zip` in `app/release/<version>/`. Both open on any Mac without a warning.

## Once per Mac

1. **Developer ID certificate.** In Xcode, open Settings > Accounts, pick the team, click Manage Certificates, then + > Developer ID Application. It goes into the keychain. Export it with its private key to a password manager, since a lost key means a new certificate.
2. **Notary credentials.** Make an app-specific password at [account.apple.com](https://account.apple.com) under Sign-In and Security, then save it in the keychain as `dibs`:

   ```sh
   xcrun notarytool store-credentials dibs --apple-id <Apple ID> --team-id J47L287885
   ```

The first build signed with the Developer ID looks like a new app to macOS, so on this Mac the microphone and Accessibility have to be allowed once more.

## Each release

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `app/Info.plist`.
2. If a package changed, run `app/notices.sh` to rewrite `THIRD_PARTY_NOTICES.md`.
3. Commit, then run `app/release.sh`. Notarizing usually takes a few minutes. The script waits up to 2 hours and says how to check later if Apple is slow.
4. Open the DMG on another Mac or a new user account, drag Dibs to Applications and open it. There should be no warning.
5. Tag and upload. Uploading to a public repository publishes the release.

   ```sh
   git tag v0.1 && git push origin v0.1
   gh release create v0.1 app/release/0.1/Dibs.dmg app/release/0.1/Dibs.zip app/release/0.1/SHA256SUMS.txt --title "Dibs 0.1"
   ```

The file names stay the same in every release, so this link always gives the newest DMG once the repository is public: `https://github.com/lookastraybug/dibs/releases/latest/download/Dibs.dmg`.

## Other ways to run it

- `app/release.sh --local` packages `app/build/Dibs.app` as it is, without notarizing, to try the disk image. Other Macs block it.
- `DMG_LAYOUT=0` skips arranging the disk image window. Arranging it controls Finder, which macOS asks about once.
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
