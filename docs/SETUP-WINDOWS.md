# Run Windhalos in Godot on Windows

1. Get the Windhalos source checkout and install or extract the standard [Godot 4.8 stable Windows x86-64 editor](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable).
2. In the Windhalos checkout, double-click **Setup-Windows.cmd**. It downloads and verifies WebRTC Native, then puts the add-on in `game\addons\webrtc_native\`. It skips the download if the Windows debug DLL and manifest are already present. Run it once per checkout before opening the editor.
3. Open Godot, choose **Import**, and select `game\project.godot`. If the project was already open, restart Godot so it can load the add-on. Press **F5** to play.
4. To invite a friend, load a world and choose **Esc → Host world → Host by code**. The guest opens **Join world** and pastes the code.

Windhalos uses the official invite service by default. The add-on stays in the checkout, and packaged builds ship with it included. If the download is unavailable, solo play and direct IP connections still work.
