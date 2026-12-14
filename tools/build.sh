#!/usr/bin/env bash
# Sourced by dev. Publish each local file only after the corresponding step succeeds.
build_linux() {
    [[ -s $template ]] || die "Install the Godot 4.7.2 Linux release template at $template or set GODOT_TEMPLATES to its directory."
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
    cp licenses/{Godot,Godot-COPYRIGHT,cinzel-OFL,manrope-OFL}.txt "$stage/licenses/"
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
