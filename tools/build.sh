#!/bin/bash
# Builds the game on a Mac. Usage: tools/build.sh [macos|ios-sim|ios]
#   macos    build/macos/Bluebird Descent.app, for Apple and Intel chips
#   ios-sim  build/ios/sim/BluebirdDescent.app, for the iPhone and iPad simulator
#   ios      build/ios/BluebirdDescent.xcodeproj, and a signed app for a real iPhone when TEAM is set to an Apple team ID
# Godot is downloaded into .tools and checked against the published SHA-512 sums. Nothing is installed system-wide.
set -euo pipefail
cd "$(dirname "$0")/.."; root=$PWD; what=${1:-macos}
gd=.tools/godot; app=$gd/Godot.app/Contents/MacOS/Godot; tpl=$gd/editor_data/export_templates/4.8.stable
base=https://github.com/godotengine/godot-builds/releases/download/4.8-stable
verified(){ # file: download into .tools/dl, stop if the sum differs
  mkdir -p .tools/dl; [ -f ".tools/dl/$1" ] || curl -fL --retry 3 -o ".tools/dl/$1" "$base/$1"
  curl -fsL "$base/SHA512-SUMS.txt" | grep " $1\$" | (cd .tools/dl && shasum -a 512 -c -) || { rm -f ".tools/dl/$1"; echo "Checksum mismatch: $1"; exit 1; }; }
if [ ! -x "$app" ]; then
  arch=$(uname -m); z=Godot_v4.8-stable_macos.$arch.zip; verified "$z"; mkdir -p $gd; ditto -x -k ".tools/dl/$z" $gd; touch $gd/._sc_
fi
if [ ! -f $tpl/macos.zip ] || [ ! -f $tpl/ios.zip ]; then
  z=Godot_v4.8-stable_export_templates.tpz; verified $z; mkdir -p $tpl
  unzip -oqj .tools/dl/$z templates/macos.zip templates/ios.zip templates/version.txt -d $tpl; rm ".tools/dl/$z"
fi
mkdir -p build/macos build/ios; touch build/.gdignore
$app --headless --path . --import > /dev/null
notices(){ cp LICENSE LICENSING.md THIRD_PARTY.md assets/fonts/OFL-Barlow.txt "$1"; }
case $what in
macos)
  $app --headless --path . --export-release macOS "build/macos/Bluebird Descent.app"
  notices build/macos; codesign --verify --deep --strict "build/macos/Bluebird Descent.app"
  echo "Built $root/build/macos/Bluebird Descent.app";;
ios|ios-sim)
  mode=release; conf=Release; [ $what = ios-sim ] && mode=debug && conf=Debug
  rm -rf build/ios; mkdir -p build/ios
  $app --headless --path . --export-$mode iOS build/ios/BluebirdDescent.xcodeproj
  if [ $what = ios-sim ]; then
    # Godot's ready-made simulator library is for Intel only, so on Apple chips it is built from the official source.
    lib=.tools/src/bin/libgodot.ios.template_debug.arm64.simulator.a
    if [ "$(uname -m)" = arm64 ]; then
      if [ ! -f $lib ]; then
        z=godot-4.8-stable.tar.xz; verified $z; mkdir -p .tools/src; tar xf .tools/dl/$z -C .tools/src --strip-components 1
        [ -x .tools/py/bin/scons ] || { python3 -m venv .tools/py; .tools/py/bin/pip -q install scons; }
        (cd .tools/src && ../py/bin/scons platform=ios arch=arm64 simulator=yes target=template_debug vulkan=no metal=no)
      fi
      cp $lib build/ios/BluebirdDescent.xcframework/ios-arm64_x86_64-simulator/libgodot.a
    fi
    xcodebuild -project build/ios/BluebirdDescent.xcodeproj -scheme BluebirdDescent -configuration $conf -sdk iphonesimulator \
      -destination 'generic/platform=iOS Simulator' -derivedDataPath .tools/xcode ARCHS="$(uname -m)" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CONFIGURATION_BUILD_DIR="$root/build/ios/sim" -quiet
    echo "Built $(ls -d "$root"/build/ios/sim/*.app)"
  elif [ -n "${TEAM:-}" ]; then
    xcodebuild -project build/ios/BluebirdDescent.xcodeproj -scheme BluebirdDescent -configuration $conf -sdk iphoneos \
      -destination 'generic/platform=iOS' -derivedDataPath .tools/xcode DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CONFIGURATION_BUILD_DIR="$root/build/ios/device" -allowProvisioningUpdates -quiet
    echo "Built $(ls -d "$root"/build/ios/device/*.app)"
  else echo "Built $root/build/ios/BluebirdDescent.xcodeproj. Open it in Xcode, pick your team, and run it on your iPhone."; fi;;
*) echo "Usage: tools/build.sh [macos|ios-sim|ios]"; exit 2;;
esac
