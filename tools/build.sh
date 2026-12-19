#!/usr/bin/env bash
# Sourced by dev. Publish each local file only after the corresponding step succeeds.
build_linux() {
    [[ -s $template ]] || die "Install the Godot 4.8 Linux release template at $template or set GODOT_TEMPLATES to its directory."
    setup
    local binary=Windhalos.x86_64 asset
    mkdir -p builds
    checked export 'DONE.*savepack' "${headless[@]}" --export-release Linux "$scratch/$binary"
    [[ -x $scratch/$binary && -s $scratch/$binary ]] || die "No Linux executable produced."
    for asset in traveler/sola.bin stone/crag{0..11}_{0,1}.bin ui/{cinzel,manrope}.ttf.import; do
        grep -Fq "res://$asset" "$out/export.log" || die "Missing export input: $asset"
    done
    mv -fT -- "$scratch/$binary" "builds/$binary"
    echo "Built builds/$binary"
}

package_linux() {
    local folder=Windhalos archive=Windhalos-Linux.tar.gz
    local stage="$scratch/$folder"
    mkdir -p "$stage/licenses"
    cp builds/Windhalos.x86_64 CREDITS.md docs/PLAY.md tools/Play.sh "$stage/"
    cp licenses/{Godot,Godot-COPYRIGHT,cinzel-OFL,manrope-OFL,heroicons-MIT}.txt "$stage/licenses/"
    (
        cd "$stage"
        sha256sum Windhalos.x86_64 Play.sh PLAY.md CREDITS.md licenses/*.txt > SHA256SUMS
        sha256sum -c SHA256SUMS
    )
    # Keep the builder's account, group and personal umask out of release metadata.
    LC_ALL=C tar --format=ustar --sort=name --numeric-owner --owner=0 --group=0 \
        --mode='u+rwX,go+rX,go-w' -C "$scratch" -czf "$scratch/$archive" "$folder"
    (cd "$scratch" && sha256sum "$archive" > "$archive.sha256")
    mv -fT -- "$scratch/$archive" "builds/$archive"
    mv -fT -- "$scratch/$archive.sha256" "builds/$archive.sha256"
    (cd builds && sha256sum -c "$archive.sha256")
    echo "Packaged builds/$archive"
}

package_online() {
    local endpoint=${WINDHALOS_SIGNAL_URL:-}
    if [[ -z $endpoint ]]; then
        endpoint=$(sed -n 's|^network/signaling_url="\(.*\)"$|\1|p' game/project.godot)
    fi
    [[ $endpoint =~ ^https://[A-Za-z0-9.-]+(:[0-9]+)?(/[A-Za-z0-9._/-]*)?$ ]] ||
        die "Set WINDHALOS_SIGNAL_URL to the public HTTPS invite service URL."
    [[ -s $template && -s $template_dir/windows_release_x86_64.exe ]] ||
        die "Install the Godot 4.8 Linux and Windows release templates in $template_dir."
    for dep in curl unzip zip; do command -v "$dep" >/dev/null || die "Missing $dep."; done
    curl -fsS --max-time 15 "${endpoint%/}/v2/health" | grep -Eq '"version"[[:space:]]*:[[:space:]]*2([[:space:]]*[,}])' ||
        die "The configured invite service did not report protocol version 2."

    source tools/webrtc.sh
    local stage="$scratch/online-project"
    mkdir -p "$stage" builds
    tar --exclude='./.godot' --exclude='./addons/webrtc_native' --exclude='./override.cfg' \
        --exclude='./export_credentials.cfg' -C game -cf - . | tar -C "$stage" -xf -
    install_webrtc "$stage" || die "Could not bundle the WebRTC Native extension."
    printf '%s\n' "${endpoint%/}" > "$stage/network/service.cfg"

    local online_headless=("$godot" --path "$stage" --headless)
    checked import 'DONE.*loading_editor_layout' "${online_headless[@]}" --import
    local linux="$scratch/linux/Windhalos" windows="$scratch/windows/Windhalos"
    mkdir -p "$linux/licenses" "$windows/licenses"
    checked export 'DONE.*savepack' "${online_headless[@]}" --export-release Linux "$linux/Windhalos.x86_64"
    checked export-windows 'DONE.*savepack' "${online_headless[@]}" --export-release Windows "$windows/Windhalos.exe"
    [[ -s $linux/Windhalos.x86_64 && -s $windows/Windhalos.exe ]] || die "Online executables were not produced."
    [[ -s $linux/libwebrtc_native.linux.template_release.x86_64.so &&
       -s $windows/libwebrtc_native.windows.template_release.x86_64.dll ]] ||
        die "WebRTC release libraries were not exported."
    grep -Fq 'res://network/service.cfg' "$out/export.log" &&
        grep -Fq 'res://network/service.cfg' "$out/export-windows.log" ||
        die "The invite service URL was not exported."

    local platform
    for platform in "$linux" "$windows"; do
        cp CREDITS.md docs/PLAY.md "$platform/"
        cp licenses/{Godot,Godot-COPYRIGHT,cinzel-OFL,manrope-OFL,heroicons-MIT}.txt "$platform/licenses/"
        cp "$stage"/addons/webrtc_native/LICENSE.* "$platform/licenses/"
    done
    cp tools/Play.sh "$linux/"
    tar -C "$scratch/linux" -czf "$scratch/Windhalos-Linux-Online.tar.gz" Windhalos
    (cd "$scratch/windows" && zip -qr "$scratch/Windhalos-Windows-Online.zip" Windhalos)
    mv -- "$scratch/Windhalos-Linux-Online.tar.gz" "$scratch/Windhalos-Windows-Online.zip" builds/
    (cd builds && sha256sum Windhalos-Linux-Online.tar.gz Windhalos-Windows-Online.zip > Windhalos-Online-SHA256SUMS)
    echo "Packaged Linux and Windows online releases in builds/"
}
