#!/usr/bin/env bash
# relinks the static apple python into one dynamic Python.framework per platform
#
#   Tools/make-dynamic-xcframework.sh <static Python.xcframework> [<output Python.xcframework>]
#
# a static libpython linked into several dylibs gives each of them its own interpreter,
# so anything that shares python across libraries, like openusd, needs it dynamic

set -euo pipefail

from="$(cd "$1" && pwd)"
root="$(cd "$(dirname "$0")/.." && pwd)"
out="${2:-$root/Frameworks/3.11/Python.xcframework}"
version="3.11"
full="$(sed -n 's/^Python version: *\([0-9.]*\).*/\1/p' "$root/Frameworks/$version/VERSIONS")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# slice, sdk, targets, minimum os, plist platform
slices=(
  "macos-arm64_x86_64|macosx|arm64-apple-macos14.0 x86_64-apple-macos14.0|14.0|MacOSX"
  "ios-arm64|iphoneos|arm64-apple-ios17.0|17.0|iPhoneOS"
  "ios-arm64_x86_64-simulator|iphonesimulator|arm64-apple-ios17.0-simulator x86_64-apple-ios17.0-simulator|17.0|iPhoneSimulator"
  "xros-arm64|xros|arm64-apple-xros1.0|1.0|XROS"
  "xros-arm64-simulator|xrsimulator|arm64-apple-xros1.0-simulator|1.0|XRSimulator"
)

plist() {
  cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>Python</string>
  <key>CFBundleIdentifier</key>
  <string>org.python.python</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Python</string>
  <key>CFBundlePackageType</key>
  <string>FMWK</string>
  <key>CFBundleShortVersionString</key>
  <string>$full</string>
  <key>CFBundleVersion</key>
  <string>$full</string>
  <key>CFBundleSupportedPlatforms</key>
  <array>
    <string>$2</string>
  </array>
  <key>MinimumOSVersion</key>
  <string>$1</string>
</dict>
</plist>
EOF
}

modulemap() {
  cat <<EOF
framework module Python {
  umbrella header "Python.h"
  export *
}
EOF
}

frameworks=()
for entry in "${slices[@]}"; do
  IFS="|" read -r slice sdk targets minimum platform <<<"$entry"
  static="$from/$slice/libpython$version.a"
  headers="$from/$slice/Headers"
  [ -f "$static" ] || { echo "missing $static" >&2; exit 1; }

  # every architecture links on its own, then they are merged
  thin=()
  for target in $targets; do
    arch="${target%%-*}"
    xcrun --sdk "$sdk" clang -target "$target" -dynamiclib \
      -Wl,-all_load "$static" \
      -install_name "@rpath/Python.framework/$([ "$sdk" = macosx ] && echo "Versions/$version/")Python" \
      -compatibility_version "$version" -current_version "$full" \
      -lz -lbz2 -framework CoreFoundation -framework SystemConfiguration \
      -Wl,-headerpad_max_install_names \
      -o "$work/$slice-$arch"
    thin+=("$work/$slice-$arch")
  done

  fw="$work/$slice/Python.framework"
  if [ "$sdk" = macosx ]; then
    # macos frameworks are versioned, the others are flat
    contents="$fw/Versions/$version"
    mkdir -p "$contents/Resources" "$contents/Modules"
    lipo -create "${thin[@]}" -output "$contents/Python"
    cp -R "$headers" "$contents/Headers"
    rm -f "$contents/Headers/module.modulemap"
    modulemap >"$contents/Modules/module.modulemap"
    plist "$minimum" "$platform" >"$contents/Resources/Info.plist"
    ln -s "$version" "$fw/Versions/Current"
    for link in Python Headers Modules Resources; do ln -s "Versions/Current/$link" "$fw/$link"; done
  else
    mkdir -p "$fw/Modules"
    lipo -create "${thin[@]}" -output "$fw/Python"
    cp -R "$headers" "$fw/Headers"
    rm -f "$fw/Headers/module.modulemap"
    modulemap >"$fw/Modules/module.modulemap"
    plist "$minimum" "$platform" >"$fw/Info.plist"
  fi
  frameworks+=(-framework "$fw")
  echo "$slice linked"
done

rm -rf "$out"
xcodebuild -create-xcframework "${frameworks[@]}" -output "$out" >/dev/null
echo "dynamic xcframework written to $out"
