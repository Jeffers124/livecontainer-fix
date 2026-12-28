#!/bin/bash
# Builds SideStore with the Apple sign-in fix on your own Mac. Needs Xcode 26 or newer, nothing else.
# Everything stays in ~/sidestore-build; the result is ~/Downloads/SideStore-fixed.ipa
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PATCH="$HERE/patches/sidesign-signin.patch"
COMMIT=6c257acf15ef95a47759aaf4ff73819d5305d03a
WORK="$HOME/sidestore-build"
OUT="$HOME/Downloads/SideStore-fixed.ipa"
stop() { echo "STOPPED: $*" >&2; exit 1; }

[ "$(uname)" = Darwin ] || stop "this only runs on a Mac"
[ -f "$PATCH" ] || stop "patch not found at $PATCH"
if [ -z "${DEVELOPER_DIR:-}" ]; then
    for app in /Applications/Xcode.app "$HOME/Downloads/Xcode.app"; do
        [ -d "$app" ] && export DEVELOPER_DIR="$app/Contents/Developer" && break
    done
fi
[ -n "${DEVELOPER_DIR:-}" ] || stop "Xcode not found. Put Xcode.app in the Applications folder."
version=$(xcodebuild -version 2>&1 | awk '/^Xcode/{print $2}') || true
[ -n "$version" ] || stop "Xcode is not ready. Open it once and accept its terms, then run this again."
[ "${version%%.*}" -ge 26 ] || stop "Xcode $version is too old, 26 or newer is needed"
xcodebuild -showsdks 2>/dev/null | grep -q iphoneos || stop "iOS support is missing. In Xcode: Settings > Components > iOS > Get."
free=$(df -g "$HOME" | awk 'NR==2{print $4}')
[ "$free" -ge 15 ] || stop "only $free GB free, 15 GB is needed"
echo "Using Xcode $version"

mkdir -p "$WORK/bin"
# SideStore's Makefile calls "ldid -S<entitlements> <program>". Do the same with Apple's codesign.
cat > "$WORK/bin/ldid" <<'SHIM'
#!/bin/bash
set -euo pipefail
entitlements="${1#-S}"; program="$2"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cp "$program" "$tmp/program"
codesign --force --sign - --entitlements "$entitlements" "$tmp/program"
cat "$tmp/program" > "$program"
SHIM
chmod +x "$WORK/bin/ldid"
export PATH="$WORK/bin:$PATH"

[ -d "$WORK/SideStore/.git" ] || git clone https://github.com/LiveContainer/SideStore.git "$WORK/SideStore"
cd "$WORK/SideStore"
git checkout --quiet "$COMMIT"
git submodule update --init --recursive
if git -C Dependencies/SideSign apply --reverse --check "$PATCH" 2>/dev/null; then
    echo "Patch already applied"
else
    git -C Dependencies/SideSign apply "$PATCH"
    echo "Patch applied"
fi

echo "Building. This can take 10 to 40 minutes. Details: $WORK/build.log"
make -B build > "$WORK/build.log" 2>&1 || { grep -n "error:" "$WORK/build.log" | head -20; stop "the build failed, see $WORK/build.log"; }
make fakesign >> "$WORK/build.log" 2>&1 || stop "signing failed, see $WORK/build.log"
make ipa >> "$WORK/build.log" 2>&1 || stop "packing failed, see $WORK/build.log"

check=$(mktemp -d); trap 'rm -rf "$check"' EXIT
unzip -q SideStore.ipa -d "$check"
app="$check/Payload/SideStore.app"
[ -f "$app/SideBackup.ipa" ] && [ -f "$app/PlugIns/AltWidgetExtension.appex/AltWidgetExtension" ] || stop "the app is incomplete"
for h in X-Apple-Client-App-Name X-Apple-I-Client-Bundle-Id; do
    grep -aq "$h" "$app/SideStore" || stop "the sign-in fix is missing from the app"
done
codesign -d --entitlements - --xml "$app/SideStore" 2>/dev/null | grep -aq "application-groups" || stop "the app group entitlement is missing"
cp SideStore.ipa "$OUT"
echo "DONE: $OUT"
