#!/bin/bash
# Takes the App Store screenshots into store-assets/screenshots.
#
#   Tools/screenshots.sh          every device
#   Tools/screenshots.sh ios      the simulators only
#   Tools/screenshots.sh mac      the Mac only
#   Tools/screenshots.sh ipad-13  one simulator, by its folder name
#   Tools/screenshots.sh iphone-duo-inner
#                                 the iPhone Duo's inner display. Nothing on the command line
#                                 can unfold the simulator, so this one waits until you unfold
#                                 it in Xcode's Device Hub, and is left out of "all" and "ios".
#
# It runs a debug build with `-demo YES`, which starts from made-up progress and saves
# nothing, so real progress, iCloud and Game Center are never touched. Simulators are
# created the first time they are needed. Mac pictures come out at the resolution of the
# display the window opens on: 1440 x 900 on a standard display, 2880 x 1800 on Retina.
# Each Mac picture brings the app to the front for a few seconds, so leave the Mac alone
# while that part runs.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." >/dev/null && pwd)
support="$root/Tools/screenshot-support"
out="$root/store-assets/screenshots"
build="$root/.build/screenshots"
bundle=com.irendi.coronet
what=${1:-all}

# File name | launch arguments. See the `debug…` arguments in the app's source.
scenes=(
    "01-hexagons|-debugRoute honeycomb:72 -debugQueens 5 -debugElapsed 154"
    "02-squares|-debugRoute shapes:73 -debugQueens 4 -debugElapsed 97"
    "03-hint|-debugRoute patchwork:60 -debugQueens 4 -debugElapsed 208 -debugHint YES"
    "04-packs|"
    "05-stained-glass|-themeID glass -debugRoute grand-boards:13 -debugQueens 6 -debugElapsed 431"
    "06-blackboard|-themeID chalk -debugRoute patchwork:88 -debugQueens 5 -debugElapsed 183"
    "07-watercolor|-themeID watercolor -debugRoute honeycomb:23 -debugQueens 4 -debugElapsed 126"
    "08-enamel-tiles|-themeID tiles -debugRoute patchwork:104 -debugQueens 5 -debugElapsed 262"
    "09-how-to-play|-debugSheet rules"
    "10-themes|-themeID watercolor -debugSheet settings"
)
# One board in each theme the store pictures do not show, for the website. Saved in a "themes" folder beside
# the store pictures, which are already at Apple's limit of ten.
theme_scenes=(
    "themes/night-ink|-themeID night -debugRoute patchwork:30 -debugQueens 4 -debugElapsed 141"
    "themes/patterns|-themeID patterns -debugRoute honeycomb:40 -debugQueens 4 -debugElapsed 176"
    "themes/blossom|-themeID blossom -debugRoute patchwork:52 -debugQueens 4 -debugElapsed 132"
    "themes/starlight|-themeID starlight -debugRoute honeycomb:64 -debugQueens 5 -debugElapsed 219"
    "themes/atlas|-themeID atlas -debugRoute honeycomb:55 -debugQueens 5 -debugElapsed 233"
    "themes/cats|-themeID cats -debugRoute patchwork:66 -debugQueens 4 -debugElapsed 127"
    "themes/dogs|-themeID dogs -debugRoute honeycomb:48 -debugQueens 5 -debugElapsed 158"
    "themes/llamas|-themeID llamas -debugRoute patchwork:58 -debugQueens 4 -debugElapsed 194"
    "themes/quilt|-themeID quilt -debugRoute patchwork:75 -debugQueens 5 -debugElapsed 118"
    "themes/risograph|-themeID riso -debugRoute shapes:40 -debugQueens 4 -debugElapsed 87"
    "themes/neon|-themeID neon -debugRoute grand-boards:20 -debugQueens 6 -debugElapsed 305"
    "themes/blueprint|-themeID blueprint -debugRoute patchwork:100 -debugQueens 5 -debugElapsed 249"
    "themes/pixel|-themeID pixel -debugRoute shapes:20 -debugQueens 4 -debugElapsed 162"
)
# The Mac shows the rules in a window of their own and settings in a small sheet, so it
# gets the pack list and a pack's puzzles instead.
mac_scenes=("${scenes[@]:0:8}" "09-puzzles|-debugRoute honeycomb" "${theme_scenes[@]}")
scenes+=("${theme_scenes[@]}")

# Folder | simulator name | device type | display to capture (blank for the only one) | "unfold"
# The iPhone Duo has two displays: "primary" is the outer one, which is lit while it is folded,
# and "primary-1" is the inner one, which stays black until the simulator is unfolded by hand.
devices=(
    "iphone-6.9|Coronet screenshots iPhone 6.9|com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro-Max"
    "iphone-6.3|Coronet screenshots iPhone 6.3|com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro"
    "iphone-duo|Coronet screenshots iPhone Duo|com.apple.CoreSimulator.SimDeviceType.iPhone-Duo|primary"
    "iphone-duo-inner|Coronet screenshots iPhone Duo|com.apple.CoreSimulator.SimDeviceType.iPhone-Duo|primary-1|unfold"
    "ipad-13|Coronet screenshots iPad 13|com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB"
)

build_for() {
    xcodebuild -project "$root/App/Coronet.xcodeproj" -scheme Coronet -configuration Debug \
        -destination "$1" -derivedDataPath "$build" -quiet build
}

simulator() {  # prints the identifier of the named simulator, creating it if needed
    local id
    id=$(xcrun simctl list devices | grep -F "$1 (" | grep -v unavailable | grep -oE '[0-9A-F-]{36}' | head -1 || true)
    if [ -z "$id" ]; then
        id=$(xcrun simctl create "$1" "$2")
    fi
    echo "$id"
}

case $what in all | ios | mac) only= ;; *) only=$what ;; esac

if [ "$what" != mac ]; then
    build_for 'generic/platform=iOS Simulator'
    app="$build/Build/Products/Debug-iphonesimulator/Coronet.app"
    for device in "${devices[@]}"; do
        IFS='|' read -r folder name type display manual <<<"$device"
        if [ -n "$only" ] && [ "$only" != "$folder" ]; then continue; fi
        if [ -n "$manual" ] && [ "$only" != "$folder" ]; then continue; fi
        id=$(simulator "$name" "$type")
        xcrun simctl boot "$id" 2>/dev/null || true
        until xcrun simctl list devices | grep -F "$id" | grep -q Booted; do sleep 1; done
        sleep 15
        xcrun simctl status_bar "$id" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
        xcrun simctl install "$id" "$app"
        sleep 6
        mkdir -p "$out/$folder/themes"
        if [ -n "$manual" ]; then
            # A black picture of this size is about 100 KB; anything on the screen makes it far larger.
            echo "Unfold \"$name\" in Xcode's Device Hub. Waiting for its inner display to light up…"
            until xcrun simctl io "$id" screenshot --display="$display" "$out/$folder/raw.png" >/dev/null 2>&1 &&
                [ "$(stat -f%z "$out/$folder/raw.png")" -gt 400000 ]; do sleep 3; done
            rm "$out/$folder/raw.png"
            sleep 3
        fi
        for scene in "${scenes[@]}"; do
            IFS='|' read -r file arguments <<<"$scene"
            xcrun simctl terminate "$id" $bundle 2>/dev/null || true
            # shellcheck disable=SC2086
            xcrun simctl launch "$id" $bundle -demo YES -debugUnlock YES $arguments >/dev/null
            sleep 4
            xcrun simctl io "$id" screenshot ${display:+--display="$display"} "$out/$folder/raw.png" >/dev/null 2>&1
            swift "$support/flatten.swift" "$out/$folder/raw.png" "$out/$folder/$file.png"
            rm "$out/$folder/raw.png"
            echo "$folder/$file.png"
        done
        xcrun simctl terminate "$id" $bundle 2>/dev/null || true
        xcrun simctl shutdown "$id"
    done
fi

if [ "$what" = all ] || [ "$what" = mac ]; then
    build_for 'platform=macOS'
    app="$build/Build/Products/Debug/Coronet.app"
    mkdir -p "$out/mac/themes"
    for scene in "${mac_scenes[@]}"; do
        IFS='|' read -r file arguments <<<"$scene"
        # shellcheck disable=SC2086
        open -n "$app" --args -demo YES -debugUnlock YES -debugWindow 1200x750 $arguments
        sleep 4
        pid=$(pgrep -f "$app/Contents/MacOS/Coronet" | head -1)
        screencapture -x -l"$(swift "$support/window-id.swift" "$pid")" "$out/mac/raw.png"
        kill "$pid"
        swift "$support/flatten.swift" "$out/mac/raw.png" "$out/mac/$file.png" 1440x900
        rm "$out/mac/raw.png"
        echo "mac/$file.png"
        sleep 1
    done
fi
