#!/bin/sh
# Makes the download: app/release/<version>/Dibs.dmg and Dibs.zip, signed with a Developer ID, notarized by Apple
# and stapled, so they open on any Mac without a warning, and appcast.xml, which tells Dibs on other Macs to update.
# One-time setup and the rest of a release are in docs/release.md.
#
#   app/release.sh           builds from the last commit, then signs, notarizes and packages it
#   app/release.sh --local   packages app/build/Dibs.app as it is, without notarizing. Other Macs will block it
set -e
cd "$(dirname "$0")/.."

LOCAL=
case "$1" in
    "") ;;
    --local) LOCAL=1 ;;
    *) echo "Unknown option $1. See the top of $0." >&2; exit 2 ;;
esac
PROFILE=${NOTARY_PROFILE:-dibs}
REPO=https://github.com/lookastraybug/dibs
VERSION=$(plutil -extract CFBundleShortVersionString raw app/Info.plist)
BUILD=$(plutil -extract CFBundleVersion raw app/Info.plist)
SPARKLE="${SCRATCH:-.build}/artifacts/sparkle/Sparkle/bin"
step() { printf '\n== %s\n' "$*"; }
fail() { printf '\n%s\n' "$*" >&2; exit 1; }

if [ -n "$LOCAL" ]; then
    OUT="app/release/$VERSION-local"
    # The same choice as app/build.sh.
    IDENTITY=$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { id = $2; exit } /Apple Development/ && !id { id = $2 } END { print id }')
    [ -d app/build/Dibs.app ] || fail "There is no app/build/Dibs.app yet. Run app/build.sh first."
else
    OUT="app/release/$VERSION"
    IDENTITY=$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { print $2; exit }')
    [ -n "$IDENTITY" ] || fail "There is no Developer ID Application certificate in the keychain. Make one in Xcode: Settings > Accounts > Manage Certificates > + > Developer ID Application."
    xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1 || fail "There are no notary credentials saved as \"$PROFILE\". Save them once, as docs/release.md shows."
    # A release is built from a commit, so it can always be traced back.
    [ -z "$(git status --porcelain -- app Sources directions icon Package.swift Package.resolved THIRD_PARTY_NOTICES.md)" ] ||
        fail "The app has changes that are not committed. Commit them first."
    git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null &&
        fail "v$VERSION is already released. Raise CFBundleShortVersionString and CFBundleVersion in app/Info.plist."
    # Every update is signed with this key, and Dibs installs only what it signed.
    swift package resolve --disable-keychain ${SCRATCH:+--scratch-path "$SCRATCH"} >/dev/null
    KEY=$(plutil -extract SUPublicEDKey raw app/Info.plist 2>/dev/null) || fail "app/Info.plist has no SUPublicEDKey. Make the update key once, as docs/release.md shows."
    [ "$("$SPARKLE/generate_keys" --account dibs -p 2>/dev/null)" = "$KEY" ] || fail "The update key in the keychain does not match SUPublicEDKey in app/Info.plist."
    step "Building $VERSION ($BUILD) from $(git rev-parse --short HEAD)"
    SIGN_TIMESTAMP=--timestamp app/build.sh
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
APP="$WORK/Dibs.app"
# The same names in every release keep the "latest" download link working.
DMG="$OUT/Dibs.dmg"
ZIP="$OUT/Dibs.zip"
rm -rf "$OUT"
mkdir -p "$OUT"

step "Checking the signature"
ditto app/build/Dibs.app "$APP"
codesign --verify --strict --deep "$APP"
if [ -z "$LOCAL" ]; then
    codesign -dvv "$APP" 2>&1 | grep -q '^Authority=Developer ID Application' || fail "The app is not signed with the Developer ID."
    codesign -dvv "$APP" 2>&1 | grep -q '^Timestamp=' || fail "The app's signature has no secure timestamp, which Apple needs."
fi
# Apple refuses apps that let debuggers attach.
codesign -d --entitlements - "$APP" 2>/dev/null | grep -q get-task-allow && fail "The app allows debugging, which Apple refuses. Check app/Dibs.entitlements."

notarize() {  # Sends a file to Apple and waits, usually a few minutes. Shows Apple's log if it is refused.
    xcrun notarytool submit "$1" --keychain-profile "$PROFILE" --wait --timeout 2h --output-format plist >"$WORK/notary.plist" || true
    status=$(plutil -extract status raw "$WORK/notary.plist" 2>/dev/null || echo "no answer")
    id=$(plutil -extract id raw "$WORK/notary.plist" 2>/dev/null || true)
    [ "$status" = Accepted ] && return
    [ -n "$id" ] && xcrun notarytool log "$id" --keychain-profile "$PROFILE" >&2
    fail "Apple did not accept $(basename "$1"): $status.${id:+ To check again later: xcrun notarytool info $id --keychain-profile $PROFILE}"
}

if [ -z "$LOCAL" ]; then
    step "Notarizing the app"
    ditto -c -k --keepParent "$APP" "$WORK/upload.zip"
    notarize "$WORK/upload.zip"
    xcrun stapler staple -q "$APP"
fi

step "Packaging"
ditto -c -k --keepParent "$APP" "$ZIP"
mkdir -p "$WORK/disk/.background"
ditto "$APP" "$WORK/disk/Dibs.app"
ln -s /Applications "$WORK/disk/Applications"
# The window's picture is drawn in app/dmg.
cp app/dmg/background.tiff "$WORK/disk/.background/"
hdiutil create -quiet -volname Dibs -srcfolder "$WORK/disk" -fs APFS -format UDRW -ov "$WORK/disk.dmg"
MOUNT=$(hdiutil attach -readwrite -noverify -noautoopen "$WORK/disk.dmg" 2>/dev/null | awk -F'\t' '/\/Volumes\// { print $NF }')
if [ "${DMG_LAYOUT:-1}" = 1 ]; then
    # Dibs on the left, Applications on the right, on the picture. macOS may ask once to let this terminal control Finder.
    # If not allowed, the window keeps Finder's plain layout.
    osascript - "$(basename "$MOUNT")" <<'EOF' >/dev/null || echo "Could not lay out the disk image window. It still works."
on run argv
    tell application "Finder"
        tell disk (item 1 of argv)
            open
            tell container window
                set current view to icon view
                set toolbar visible to false
                set statusbar visible to false
                set pathbar visible to false
                -- 640 by 400 points inside, the size of the picture, plus the title bar.
                set bounds to {200, 120, 840, 552}
            end tell
            set viewOptions to icon view options of container window
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to 128
            set text size of viewOptions to 13
            set label position of viewOptions to bottom
            set shows item info of viewOptions to false
            set shows icon preview of viewOptions to false
            set background picture of viewOptions to file ".background:background.tiff"
            set position of item "Dibs.app" of container window to {160, 190}
            set position of item "Applications" of container window to {480, 190}
            close
            open
            -- Again, since Finder keeps the window wide while the toolbar is still showing.
            set bounds of container window to {200, 120, 840, 552}
            update without registering applications
            delay 2
            close
        end tell
    end tell
end run
EOF
fi
# The disk shows the Dibs icon. It goes on last, since Finder drops it while laying out the window.
install -m 644 icon/Dibs.icns "$MOUNT/.VolumeIcon.icns"
SetFile -c icnC "$MOUNT/.VolumeIcon.icns"
SetFile -a C "$MOUNT"
sync
sleep 1
hdiutil detach -quiet "$MOUNT"
hdiutil convert -quiet "$WORK/disk.dmg" -format ULFO -o "$DMG"
codesign --force "--timestamp${LOCAL:+=none}" --sign "${IDENTITY:--}" "$DMG"

if [ -z "$LOCAL" ]; then
    step "Notarizing the disk image"
    notarize "$DMG"
    xcrun stapler staple -q "$DMG"
    step "Checking"
    spctl --assess --type execute "$APP"
    spctl --assess --type open --context context:primary-signature "$DMG"
    xcrun stapler validate -q "$DMG"
    echo "Gatekeeper accepts both."

    step "Signing the update"
    # Lists only the newest version. Notes in docs/releases/<version>.md, if there are any, show in the update window.
    NOTES="docs/releases/$VERSION.md"
    SIGNATURE=$("$SPARKLE/sign_update" --account dibs -p "$ZIP")
    {
        cat <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>Dibs</title>
        <item>
            <title>Dibs $VERSION</title>
            <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
            <sparkle:version>$BUILD</sparkle:version>
            <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>$(plutil -extract LSMinimumSystemVersion raw app/Info.plist)</sparkle:minimumSystemVersion>
            <sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>
            <link>$REPO/releases/tag/v$VERSION</link>
EOF
        [ -f "$NOTES" ] && printf '            <description sparkle:format="markdown"><![CDATA[%s]]></description>\n' "$(cat "$NOTES")"
        cat <<EOF
            <enclosure url="$REPO/releases/download/v$VERSION/Dibs.zip" sparkle:edSignature="$SIGNATURE" length="$(stat -f %z "$ZIP")" type="application/octet-stream"/>
        </item>
    </channel>
</rss>
EOF
    } >"$OUT/appcast.xml"
    xmllint --noout "$OUT/appcast.xml"
    # The appcast is signed too, since Dibs refuses one that is not.
    "$SPARKLE/sign_update" --account dibs "$OUT/appcast.xml"
    "$SPARKLE/sign_update" --account dibs --verify "$OUT/appcast.xml"
    "$SPARKLE/sign_update" --account dibs --verify "$ZIP" "$SIGNATURE"
fi

(cd "$OUT" && shasum -a 256 Dibs.dmg Dibs.zip >SHA256SUMS.txt)
step "Done"
ls -lh "$OUT" | awk 'NR > 1 { print $5, $NF }'
if [ -n "$LOCAL" ]; then
    echo "Not notarized: only for this Mac. Run app/release.sh without --local for the download."
else
    echo "Next: tag it and upload it, as docs/release.md shows."
fi
