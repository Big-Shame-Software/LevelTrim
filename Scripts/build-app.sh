#!/bin/zsh
set -euo pipefail
project_dir="${0:A:h:h}"
export CLANG_MODULE_CACHE_PATH="$project_dir/.build/ModuleCache"
export SWIFT_MODULECACHE_PATH="$project_dir/.build/ModuleCache"
swift build --disable-sandbox --package-path "$project_dir" --cache-path "$project_dir/.build/Cache" -c release -debug-info-format none
binary_dir="$(swift build --disable-sandbox --package-path "$project_dir" --cache-path "$project_dir/.build/Cache" -c release --show-bin-path)"
app_dir="$project_dir/.build/LevelTrim.app"
mkdir -p "$app_dir/Contents/MacOS"
cp "$binary_dir/LevelTrim" "$app_dir/Contents/MacOS/LevelTrim"
cat > "$app_dir/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.big-shame-software.LevelTrim</string>
<key>CFBundleName</key><string>LevelTrim</string>
<key>CFBundleExecutable</key><string>LevelTrim</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>NSHumanReadableCopyright</key><string>N©! Big Shame Software 2026. No rights reserved.</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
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
