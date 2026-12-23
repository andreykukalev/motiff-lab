#!/usr/bin/env bash
# Builds music-core for the iPad and the iPad simulator with NativeAOT and packages it as
# src/ipad/build/MotiffLabCore.xcframework, which the app in src/ipad/App embeds (decision record 0019).
# Runs on a Mac with Xcode and the .NET SDK from global.json (https://dot.net).
# Usage: src/ipad/Core/build.sh [simulator]: with `simulator` for the simulator alone, half the time (CI's fast run).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
build="$(cd "$here/.." && pwd)/build"
name=MotiffLabCore
# Only this script's outputs: Verovio/build.sh keeps its source and framework in build/ too.
rm -rf "$build/publish" "$build/ios-arm64" "$build/iossimulator-arm64" "$build/$name.xcframework"
mkdir -p "$build"

framework() {
  local rid=$1 platform=$2
  local publish="$build/publish/$rid"
  dotnet publish "$here/MotiffLab.NativeCore.csproj" -c Release -r "$rid" -o "$publish" -warnaserror

  local fw="$build/$rid/$name.framework"
  mkdir -p "$fw/Headers" "$fw/Modules"
  cp "$publish/$name.dylib" "$fw/$name"
  # Apple loads a framework's library from the app's Frameworks folder by its install name.
  install_name_tool -rpath @executable_path @executable_path/Frameworks "$fw/$name" 2>/dev/null || true
  install_name_tool -id "@rpath/$name.framework/$name" "$fw/$name"
  cp "$here/include/motifflab_core.h" "$fw/Headers/"
  cat > "$fw/Modules/module.modulemap" <<EOF
framework module $name {
  umbrella header "motifflab_core.h"
  export *
}
EOF
  cat > "$fw/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleIdentifier</key><string>com.andreykukalev.motifflab.core</string>
  <key>CFBundleVersion</key><string>1.0</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleExecutable</key><string>$name</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
  <key>MinimumOSVersion</key><string>17.0</string>
</dict>
</plist>
EOF
  if [ -d "$publish/$name.dylib.dSYM" ]; then
    cp -R "$publish/$name.dylib.dSYM" "$build/$rid/$name.framework.dSYM"
  fi
  echo "$rid: $(du -sh "$fw/$name" | cut -f1) ($(lipo -archs "$fw/$name"))"
}

slices=()
if [[ "${1:-}" != simulator ]]; then
  framework ios-arm64 iPhoneOS
  slices+=(-framework "$build/ios-arm64/$name.framework")
fi
framework iossimulator-arm64 iPhoneSimulator
slices+=(-framework "$build/iossimulator-arm64/$name.framework")

xcodebuild -create-xcframework "${slices[@]}" -output "$build/$name.xcframework"
echo "Built $build/$name.xcframework"
