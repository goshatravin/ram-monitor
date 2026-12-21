#!/usr/bin/env bash
# Builds ram-monitor and installs it as a SwiftBar plugin refreshing every 5 seconds.
set -euo pipefail

cd "$(dirname "$0")/.."
swift build -c release

plugin_dir=$(defaults read com.ameba.SwiftBar PluginDirectory 2>/dev/null || true)
if [[ -z "$plugin_dir" ]]; then
    plugin_dir="$HOME/Library/Application Support/SwiftBar/Plugins"
    defaults write com.ameba.SwiftBar PluginDirectory "$plugin_dir"
fi
mkdir -p "$plugin_dir"

# SwiftBar reads the refresh interval only from name.interval.ext, so the binary needs an extension.
rm -f "$plugin_dir/ram-monitor.5s"
target="$plugin_dir/ram-monitor.5s.bin"
cp "$(swift build -c release --show-bin-path)/ram-monitor" "$target"
chmod +x "$target"

# A compiled plugin can't carry SwiftBar metadata in comments; SwiftBar reads it from this
# extended attribute (base64). Hide SwiftBar's default items; keep its own submenu for Settings.
metadata='<xbar.title>RAM Monitor</xbar.title>
<xbar.desc>RAM usage always visible in the menu bar</xbar.desc>
<xbar.abouturl>https://github.com/goshatravin/ram-monitor</xbar.abouturl>
<swiftbar.hideAbout>true</swiftbar.hideAbout>
<swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>
<swiftbar.hideLastUpdated>true</swiftbar.hideLastUpdated>
<swiftbar.hideDisablePlugin>true</swiftbar.hideDisablePlugin>'
xattr -w com.ameba.SwiftBar "$(printf '%s' "$metadata" | base64)" "$target"
echo "Installed: $target"
