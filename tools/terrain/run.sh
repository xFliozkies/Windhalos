# Sourced by dev. Scripts live outside res:// and are never exported.
mode=${1:-inspect}
export WINDHALOS_LAB="$root/tools/terrain"
if [[ ! -f game/.godot/uid_cache.bin ]]; then setup; fi
outputs
case "$mode" in
    scan|check)
        checked "$mode" '^SCAN complete' "${headless[@]}" --script "$WINDHALOS_LAB/main.gd" -- "$mode" ;;
    mountains)
        display_required
        checked mountains "^SCAN complete" "${engine[@]}" --resolution 640x360 --disable-vsync --audio-driver Dummy --fixed-fps 30 --script "$WINDHALOS_LAB/mountains.gd" ;;
    plates|bench|travel)
        display_required
        checked "$mode" '^SCAN complete' "${engine[@]}" "${video[@]}" --script "$WINDHALOS_LAB/main.gd" -- "$mode" ;;
    play)
        display_required
        (($# <= 2)) || usage
        touch "$scratch/.windhalos-test"
        XDG_DATA_HOME="$scratch" WINDHALOS_TEST_HOME="$scratch" WINDHALOS_VIEW="${2:-cone}" \
            "${engine[@]}" --script "$WINDHALOS_LAB/play.gd" ;;
    inspect)
        display_required
        bookmark=""
        if [[ -n ${2:-} ]]; then bookmark=$(realpath -e "$2"); fi
        XDG_DATA_HOME="$scratch" WINDHALOS_OUTPUT="$out" "${engine[@]}" "${video[@]}" --script "$WINDHALOS_LAB/main.gd" -- inspect "$bookmark" ;;
    *) usage ;;
esac
