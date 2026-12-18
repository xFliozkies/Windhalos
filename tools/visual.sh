#!/usr/bin/env bash
# Sourced by dev. All scripted work uses checked() and a fresh profile.
benchmark() {
    case "$1" in
        garden) setup; "${engine[@]}" -- garden ;;
        canopy)
            setup
            local mode
            for mode in baseline replace extend; do
                checked "$mode" "^PASS ridge $mode$" "${engine[@]}" --resolution 1600x900 --audio-driver Dummy --disable-vsync --script "$root/tools/canopy_ridge.gd" -- "$mode"
            done
            ;;
        flora)
            setup
            checked flora '^CAPTURE flora_bed.png' "${engine[@]}" --resolution 1600x900 --audio-driver Dummy --disable-vsync --script res://flora/inspect.gd -- test-bed
            grep '^Instances ' "$out/flora.log"
            ;;
        profile|presets)
            source tools/build.sh
            build_linux
            local release=("$root/builds/Windhalos.x86_64" --disable-vsync --audio-driver Dummy --resolution 1600x900)
            if [[ $1 == profile ]]; then
                checked profile '^END [0-9]+ failures=0$' "${release[@]}" -- profile
                grep -q '^PERF flight .* frames 1800 ' "$out/profile.log" || die "Incomplete profile"
            else
                local q
                for q in low medium high ultra cinema; do
                    checked "$q" '^PERF ' "${release[@]}" -- check "$q"
                done
            fi
            ;;
        *) usage ;;
    esac
}

showroom() {
    local studio=("${engine[@]}" --resolution 1600x900 --audio-driver Dummy --disable-vsync)
    case "$1" in
        interactive) "${engine[@]}" -- gallery ;;
        plates|catalog)
            checked catalog 'CATALOG COMPLETE' "${headless[@]}" --script res://index_assets.gd
            if [[ $1 == plates ]]; then
                checked plates '^CAPTURE ' "${engine[@]}" --resolution 896x640 --disable-vsync --audio-driver Dummy -- plates
                local image
                while read -r image; do
                    [[ -s $out/$image ]] || die "Missing plate $image"
                done < <(tail -n +2 "$out/catalog.csv" | cut -d, -f10 | sort -u)
            fi
            ;;
        emerald)
            checked kit '^CAPTURE emerald/Wildflowers_09.png' "${studio[@]}" -- plates emerald-kit
            checked sheet '^CAPTURE emerald/AssetSheet.png' "${headless[@]}" --script "$root/tools/sheet.gd"
            ;;
        studio) checked studio '^CAPTURE studio/flare.png' "${studio[@]}" --script res://traveler/studio.gd ;;
        previews)
            checked canopy '^CAPTURE maple9.png' "${studio[@]}" --script res://canopy/preview.gd
            checked flora '^CAPTURE flora_1_6.png' "${studio[@]}" --script res://flora/inspect.gd
            checked halos '^CAPTURE halo4.png' "${studio[@]}" --script res://shrines/proof.gd
            ;;
        *) usage ;;
    esac
}

capture() {
    local mode=$1
    local fixed=("${engine[@]}" --disable-vsync --resolution 1600x900 --audio-driver Dummy --fixed-fps 30)
    case "$mode" in
        views) checked views '^VIEWS COMPLETE$' "${fixed[@]}" --script "$root/tools/views.gd" -- views ;;
        shoot) checked shoot '^CAPTURE benchmark/fog.png' "${fixed[@]}" -- shoot ;;
        survey) checked survey '^CAPTURE survey/hills.png' "${fixed[@]}" -- survey ;;
        rocks) checked rocks '^CAPTURE rocks/Rock20-2.png' "${fixed[@]}" -- rocks ;;
        menu) checked menu '^CAPTURE returned.png' "${fixed[@]}" -- menu ;;
        still|cross|flightpass)
            local movie=()
            if [[ $mode != still ]]; then movie=(--write-movie "$out/$mode.avi"); fi
            checked "$mode" "^TOUR COMPLETE $mode" "${engine[@]}" --resolution 1280x720 --fixed-fps 24 --disable-vsync --audio-driver Dummy "${movie[@]}" --script "$root/tools/tour.gd" -- "$mode"
            ;;
        soar) checked soar '^END [0-9]+ failures=0$' "${fixed[@]}" --write-movie "$out/soar.avi" -- soar ;;
        tracking) checked tracking '^END [0-9]+ failures=0$' "${fixed[@]}" --write-movie "$out/tracking.avi" --script "$root/tools/tracking.gd" -- soar ;;
        *) usage ;;
    esac
    case "$mode" in
        cross|flightpass|soar|tracking) [[ -s $out/$mode.avi ]] || die "Missing recording: $mode.avi" ;;
    esac
}

visual() {
    (($# <= 1)) || usage
    if [[ $cmd != showroom || ${1:-} != catalog ]]; then display_required; fi
    case "$cmd" in
        benchmark) benchmark "${1:-profile}" ;;
        showroom) setup; showroom "${1:-interactive}" ;;
        capture) setup; capture "${1:-views}" ;;
    esac
}
