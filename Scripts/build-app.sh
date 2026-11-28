#!/bin/zsh
# Builds LevelTrim.app (Release, ad hoc signed, local symbols stripped) with SwiftPM.
# Optional argument: output folder (default <repo>/.build). The app lands at <folder>/LevelTrim.app
# and the SwiftPM build products under <folder>/swiftpm. For a release build, use a folder outside
# your home folder, e.g. /Users/Shared/bss-release, so no home path ends up in the binary.
set -euo pipefail
project_dir="${0:A:h:h}"
out="${1:-$project_dir/.build}"
out="${out:A}"
scratch="$out/swiftpm"
export CLANG_MODULE_CACHE_PATH="$scratch/ModuleCache"
export SWIFT_MODULECACHE_PATH="$scratch/ModuleCache"
build=(swift build --disable-sandbox --package-path "$project_dir" --scratch-path "$scratch"
       --cache-path "$scratch/Cache" -c release -debug-info-format none)
"${build[@]}"
binary_dir="$("${build[@]}" --show-bin-path)"
app_dir="$out/LevelTrim.app"
rm -rf "$app_dir"
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$binary_dir/LevelTrim" "$app_dir/Contents/MacOS/LevelTrim"
strip -S -x "$app_dir/Contents/MacOS/LevelTrim"

# App icon: compile the Icon Composer file (light, dark and tinted appearances) with actool.
xcrun actool "$project_dir/Packaging/LevelTrim.icon" --compile "$app_dir/Contents/Resources" \
    --platform macosx --minimum-deployment-target 27.0 --app-icon LevelTrim \
    --output-partial-info-plist "$scratch/icon-partial.plist" --output-format human-readable-text >/dev/null
# Publisher mark for the About window.
cp "$project_dir/.github/big-shame-logo.png" "$app_dir/Contents/Resources/big-shame-logo.png"

cat > "$app_dir/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.big-shame-software.LevelTrim</string>
<key>CFBundleName</key><string>LevelTrim</string>
<key>CFBundleExecutable</key><string>LevelTrim</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.1</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleIconFile</key><string>LevelTrim</string>
<key>CFBundleIconName</key><string>LevelTrim</string>
<key>NSHumanReadableCopyright</key><string>N©! Big Shame Software 2026. No rights reserved.</string>
<key>LSMinimumSystemVersion</key><string>27.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.music</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundleDocumentTypes</key><array><dict>
<key>CFBundleTypeName</key><string>Audio</string>
<key>CFBundleTypeRole</key><string>Viewer</string>
<key>LSHandlerRank</key><string>Alternate</string>
<key>LSItemContentTypes</key><array><string>public.audio</string></array>
</dict></array>
</dict></plist>
PLIST
codesign --force --sign - "$app_dir"
print "Built $app_dir"
