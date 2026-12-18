#!/usr/bin/env bash
# Sourced by dev. Use the same pinned extension for source play and exports.
install_webrtc() {
    local destination=$1 archive="$scratch/webrtc.zip"
    local url=https://github.com/godotengine/webrtc-native/releases/download/1.2.2-stable/godot-extension-webrtc_native.zip
    local digest=98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5
    command -v curl >/dev/null && command -v unzip >/dev/null || return 1
    curl -fLSs --connect-timeout 8 --max-time 90 "$url" -o "$archive" || return 1
    printf '%s  %s\n' "$digest" "$archive" | sha256sum -c - || return 1
    mkdir -p "$scratch/webrtc-native" "$destination/addons" || return 1
    unzip -oq "$archive" 'addons/webrtc_native/*' -d "$scratch/webrtc-native" || return 1
    cp -a "$scratch/webrtc-native/addons/webrtc_native" "$destination/addons/"
}
