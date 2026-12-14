# Contributing to Windhalos

Start with [setup and tests](docs/DEVELOPMENT.md) and find the feature in [the task index](docs/INDEX.md). Work on a branch in your own local clone. No project license has been approved. Before sharing code or art, ask the maintainer to confirm the permissions and attribution for the proposed contribution.

## Make a small change

1. Record the behavior you want to change, including a seed and coordinates for world issues. Reproduce with a disposable profile. Use `XDG_DATA_HOME="$(mktemp -d)" ./dev run` for manual play.
2. Follow nearby code conventions. Keep changes focused and preserve script and resource sidecars. The terrain, placement sequence, save identity and two camera modes need explicit regression checks when affected.
3. Add a minimal assertion or reproducible route. Run the focused command in the index, then `./dev test`. For movement or persistence also run `./dev test integration`. State any skipped checks and why.
4. For visual changes, compare [matched captures](docs/VISUALS.md) at the same settings. For generated assets, include the editable input, reviewed runtime output and source terms. Check the [catalog](docs/ASSETS.md) and Linux export where relevant.
5. Review `git diff --check`, file sizes and `git status --short`. Update affected guides. Keep credentials, saves, private paths, captures, local dependencies, binaries from builds and engine caches out of the change.

## Report an issue

Give the Godot version, platform, device, renderer, preset and steps from a fresh profile. Include the seed and journal coordinates for world problems, plus time, weather and perspective if visible. Small cropped screenshots or a short redacted log excerpt are helpful. Never attach personal saves, credentials or unrelated desktop content.
