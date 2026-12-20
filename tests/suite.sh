#!/usr/bin/env bash
# Sourced by dev. The graphical modes run the same field/proof.gd as the export.
world_tests() {
    checked world 'PASS matching 83 shared edge heights and normals' "${headless[@]}" --script res://world/verify.gd
}
gameplay_tests() {
    checked ambience '^PASS shore and flight ambience$' "${headless[@]}" --script "$root/tests/ambience.gd"
    checked nature '^PASS nature sounds$' "${headless[@]}" --script "$root/tests/nature.gd"
    checked environment '^PASS environment$' "${headless[@]}" --script "$root/tests/environment.gd"
    checked merge '^WORLD MERGE COMPLETE$' "${headless[@]}" --script "$root/tests/world_merge.gd"
    checked gameplay 'PASS reverse generation .*cell -1 interactive transforms' "${headless[@]}" --script res://field/verify.gd
    checked legacy '^RESTORE v1 failures=0$' "${headless[@]}" --fixed-fps 30 --script "$root/tests/restore.gd"
}
physics_tests() {
    checked felling '^FELLING failures=0$' "${headless[@]}" --script "$root/tests/felling.gd"
    checked physics '^TOTAL 4356 misses 0$' "${headless[@]}" --script res://field/impacts.gd
}
emerald_tests() {
    checked emerald '^PASS channel crosses chunk seam' "${headless[@]}" --script "$root/tests/emerald/check.gd"
    checked scan '^SCAN 10 seeds failures=0$' "${headless[@]}" --script "$root/tests/emerald/scan.gd"
}
integration() {
    local name
    local modes=(journey photo safety proof outing alt orchid landing highlands lan)
    if (($#)); then modes=("$1"); fi
    for name in "${modes[@]}"; do
        local args=("$name")
        if [[ $name == alt ]]; then args=(outing alt); fi
        if [[ $name == lan || $name == rtc || $name == handoff ]]; then
            local invite_test=""
            local handoff_test=""
            if [[ $name != lan ]]; then
                [[ -n ${WINDHALOS_SIGNAL_URL:-} ]] ||
                    die "Set WINDHALOS_SIGNAL_URL for the invite integration check."
                invite_test=1
            fi
            if [[ $name == handoff ]]; then handoff_test=1; fi
            checked "$name" '^LAN COMPLETE$' env WINDHALOS_TEST_INVITE="$invite_test" WINDHALOS_TEST_HANDOFF="$handoff_test" bash "$root/tests/lan.sh" "$root/tests/lan.gd" "${engine[@]}" "${video[@]}" --max-fps 60 --resolution 960x540
            continue
        fi
        if [[ $name == highlands ]]; then
            checked highlands "^HIGHLANDS complete" "${engine[@]}" "${video[@]}" --fixed-fps 30 --script "$root/tests/highlands.gd"
            continue
        fi
        if [[ $name == photo ]]; then
            checked photo '^PHOTO failures=0$' "${engine[@]}" "${video[@]}" --fixed-fps 30 --script "$root/tests/photo.gd" -- photo
            continue
        fi
        if [[ $name == landing ]]; then
            checked landing '^LANDING COMPLETE$' "${engine[@]}" "${video[@]}" --fixed-fps 30 --script "$root/tests/landing.gd" -- landing
            continue
        fi
        checked "$name" '^END [0-9]+ failures=0$' "${engine[@]}" "${video[@]}" --fixed-fps 30 --quit-after 3600 -- "${args[@]}"
        if [[ $name == outing ]]; then
            local fixture="$profile/godot/app_userdata/Windhalos/qa-II/valley-74.dat"
            checked restore '^RESTORE outing failures=0$' "${engine[@]}" "${video[@]}" --fixed-fps 30 --script "$root/tests/restore.gd"
        fi
    done
}
suite() {
    case "${1:-}" in
        '') (($# == 0)) || usage ;;
        world|gameplay|physics) (($# == 1)) || usage ;;
        biome) [[ $# == 2 && $2 == emerald ]] || usage ;;
        integration)
            if (($# > 1)); then
                (($# == 2)) || usage
                case "$2" in
                    journey|photo|safety|proof|outing|alt|orchid|landing|highlands|lan|rtc|handoff) ;;
                    *) usage ;;
                esac
            fi
            display_required
            ;;
        *) usage ;;
    esac
    setup
    case "${1:-}" in
        world) world_tests ;;
        gameplay) gameplay_tests ;;
        physics) physics_tests ;;
        biome) emerald_tests ;;
        integration) shift; integration "$@" ;;
        *) world_tests; gameplay_tests; physics_tests; emerald_tests ;;
    esac
}
