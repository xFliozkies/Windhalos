# Photograph Windhalos

In gameplay, **T** controls the microphone. Press **P** in play or choose **Photo mode** from pause. From the F8 climate panel, **T** and **V** switch to a private photo preview. The traveler holds the current pose. First person starts in orbit. The solo world clock stays put while the preview runs. Press **Tab** or right-click to switch between mouse look and the HUD cursor.

Close chat with **Esc** before using these shortcuts. Press the keys without Ctrl, Alt or the Windows key. If you changed a binding with F2, check the shortcut bar in photo mode for the current time and weather keys. You can also click the clock or weather name at the top of the screen.

| Action | Controls |
| --- | --- |
| Move | O switches orbit and free. WASD moves, Q/E changes height. Shift moves faster and Ctrl slower. The free camera stays within 33 m. |
| Frame | Mouse looks, wheel changes lens, C toggles Sola, H hides the HUD and G toggles thirds. Shift+G opens the Meadow panel. Close it with Shift+G or Esc. |
| Time | T opens the dial. Tap it again to cycle dawn, day, dusk and night, or hold it to scrub time. Drag or click the rim. Left/right and wheel move 15 minutes. Shift changes the step to an hour. Noon is at the top. Manual selection pauses the preview clock. Space resumes it. |
| Weather | V opens the wheel. Tap it again to cycle clear, rain, mist and thunderstorm. Click or use arrows to choose, wheel for intensity, Tab for advanced controls. Tab or V returns from advanced controls to the wheel. Esc cancels edits across both views. Auto weather can still change while the clock is paused. |
| Lens and color | F opens focus, B opens bloom. Up/down selects a row. Left/right or wheel adjusts it. Hold Shift for larger steps. Click a track or its Reset link. Turn Autofocus off for manual focus. Bloom follows the quality preset. |
| Freeze | Space outside the time wheel stops preview time, wind, water, birds and weather animation. Manual settings still blend. |
| Apply | Enter confirms a panel. R resets it. Esc discards its draft. Opening another panel retains the current preview. With panels closed, R resets the whole shot and P or Esc returns to play. |
| Controller | X opens time, Y opens weather, D-pad navigates, A confirms or captures, B cancels, left shoulder opens camera and right shoulder expands weather. |
| Capture | Enter with panels closed saves a PNG in Pictures. If that fails, the game tries `user://screenshots/`. The Folder button opens the directory used for the last capture. |

The capture waits for a rendered frame without controls, guides or messages. Letterboxing and vignette stay in the image. File names include local time and use a suffix on collisions. The fallback path on Windows usually ends in `Godot/app_userdata/Windhalos/screenshots`.

## Change the interface

[photo.tscn](../game/ui/photo/photo.tscn) shares the game CanvasLayer. [photo.gd](../game/ui/photo/photo.gd) handles panel priority, input actions, draft snapshots, hit regions and capture. The camera adapter temporarily uses a private Environment and CameraAttributesPractical on the existing camera. It restores the original references and transform on exit. The traveler uses procedural poses, so there is no pose library.

Edit `theme.tres`, `dial.gd` and the original SVGs under `icons/` for styling. The two wheels use local coordinates around (240, 240). Keep drawing and pointer conversion in the same space. The Large type preference changes the fitted scale. Reduced motion disables dial tweens. Change `step_minutes` in `time_wheel.gd` for snapping. Add a camera option to `Camera.OPTIONS` with a label, range, step and default, then consume its value in `update` or `grade`. Adjust the row layout if adding more settings.

Run `./dev test integration photo` with a display. The test uses the real scene and writes review images to the run's `climate/` directory. Inspect the saved photograph, both wheels and camera settings. Try the game on the target monitor and controller. Camera collision and autofocus use the pilot's ray query, so transparent surfaces or the traveler may be skipped. The freeze control does not pause audio, remote players or unrelated shrine effects.
