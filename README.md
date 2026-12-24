# MXS Shaders

Better graphics for MX Simulator: real-time sun shadows, ambient occlusion, HDR lighting with bloom, height fog, sun shafts, "normal maps" (parallax effect) for the dirt, motion blur, depth of field and colour grading.
Also, it makes Windowed Mode fullscreen, so alt-tabbing doesn't take 10 seconds anymore on HDR monitors.

AND YOU CAN FINALLY HIDE THE PESKY CURSOR WHEN RACING 😂

The mod is one DLL. It doesn't change `mx.exe` or the game's memory, and it only affects how the game is drawn. It works with older snapshots of the game too.

> This is an unofficial fan project, not made by or connected to the developer of MX Simulator. Wait for confirmation by JLV and rf to use it in any multiplayer race.

## Screenshots

| Game's own look | With the mod |
|---|---|
| ![The game's own look](example%20screenshots/normal.webp) | ![The same scene with the mod](example%20screenshots/shader.webp) |

## Install

1. Download `opengl32.dll` from the [Releases](../../releases) page.
2. Copy it into your game folder, next to `mx.exe`. This is usually `C:\Program Files (x86)\MX Simulator`, and Windows will ask for permission.
3. Start the game as usual.

The first person shadow only works properly after you have switched to 3rd person once (per model- afterwards it also works immediately). That's because in first person, only the riders arms are loaded. Once you switch to 3rd person, the mod caches all meshes.

To uninstall, delete `opengl32.dll` from the game folder. To remove the settings too, delete `%LOCALAPPDATA%\MX Simulator\mxs-shaders`, and `%LOCALAPPDATA%\mxs-shaders` if an older version left it.

### Linux

For the game's native Linux build, without Wine or Proton. This build is new, so if something looks wrong, please report it with `~/.local/share/mxs-shaders/mxs-shaders.log`.

1. Download `libmxs-shaders.so` and `mxs-shaders.sh` from the [Releases](../../releases) page, or build them (see [Building](#building)).
2. Copy both into your game folder, next to `mx` and `mxbin`, and make the script executable: `chmod +x mxs-shaders.sh`.3. Start the game with `./mxs-shaders.sh` instead of `./mx`. A desktop shortcut can point at the script too.

`./mx` still starts the game without the mod. The script loads the library through a link in `~/.local/share/mxs-shaders`, because `LD_PRELOAD` can't handle the space in a folder called `MX Simulator`. If the script isn't in the game folder, tell it where the game is: `MX_HOME="/path/to/MX Simulator" ./mxs-shaders.sh`.

The F8 panel needs FreeType and a bold italic font: DejaVu Sans, Liberation Sans or Noto Sans, which most distributions install. Another font can go in `~/.local/share/mxs-shaders/fonts/panel.ttf`. Borderless Window isn't needed on Linux, where fullscreen doesn't change the display mode, so it isn't in the panel.

To uninstall, delete the two files from the game folder. To remove the settings too, delete `~/.local/share/mxs-shaders`.

## Settings

Press **F8** in the game to open the settings panel. Changes apply straight away and are saved automatically, except those marked with a red `*`, which need a restart. It works best in a menu or while paused.

To use another key, click **Panel Key** at the top of the panel and press the new key. Pick one the game doesn't use, because the game sees it too. Escape or a click cancels.

**Preset**, under the shader pack at the top of the panel, sets everything that costs frame rate in one go: Shadow Quality, Antialiasing, Texture Filtering and Cloud Quality. Click it to step through Low, Medium, High and Ultra, then restart the game. Your look settings, such as bloom, haze and colours, stay as they are. It shows Custom once you change one of those four yourself.

| Preset | Shadow Quality | Antialiasing | Texture Filtering | Cloud Quality |
|---|---|---|---|---|
| Low | Low | 2x | 4x | Low |
| Medium | Medium | 4x | 8x | Low |
| High | High | 4x | 16x | Medium |
| Ultra | Ultra | 8x | 16x | High |

**Turn Shaders Off** at the bottom of the panel switches straight to the game's own look, and the same button switches back. The panel stays available, and the choice is kept for the next start. Borderless Window is the one thing that stays, since it's about the window and not the look.

Settings are stored in `%LOCALAPPDATA%\MX Simulator\mxs-shaders\mxs-shaders.ini` (on Linux `~/.local/share/mxs-shaders/mxs-shaders.ini`), which you can also edit by hand. The file is the same on both, so one can be copied to the other. For the strength settings, 0 is off.

Older versions kept everything in `%LOCALAPPDATA%\mxs-shaders`. Newer ones don't read it and start with fresh settings, so put any shader packs you added into the new folder and delete the old one.

Each shader pack remembers its own sliders. In the file, the default pack's are in `[mxs-shaders]` with the other settings, and another pack's are in a section of their own, such as `[pack psx]`.

| Setting | Default | Range | Meaning |
|---|---|---|---|
| `enabled` | 1 | 0 or 1 | 0 shows the game's own look. Turn Shaders Off in the panel sets it for you |
| `clock` | 53 | 0 to 96 | Time of Day in the panel. 0 is the track's own light, then quarter hours: 1 is 00:00, 49 is noon, 53 is 13:00 and 96 is 23:45. The sun rises around 05:00 and sets around 19:00, with twilight after, and at night a full moon lights the track and casts the shadows. Sun Turn turns the sun's whole path. It applies to every track, so change it when you change tracks. It replaces Day to Night and Sun Height, whose old values are carried over |
| `dynamic_sky` | 1 | 0 or 1 | Dynamic Sky in the panel. 1 draws a real sky with volumetric clouds over each track's skybox, keeping any mountains or trees painted into it. 0 keeps the track's own painted sky, which still darkens with Time of Day |
| `cloud_cover` | 25 | 0 to 100 | Cloud Cover in the panel: how much of the sky is cloud, from clear through scattered clouds to a grey overcast. Rain, Storm and Snow cover the sky at least as much as an overcast. It replaces the old Cloudy weather, whose setting is carried over |
| `sun_strength` | 100 | 0 to 400 | Sun Strength in the panel: how strong the sun is, on the ground, on the rider and in the sheen off both. 200 is the tuned sun, dimmer at midday than earlier versions were, whose brighter look is about 260; the scale is doubled, so the default 100 is half of it and looks the way 50 did before, which is where most tracks sit. Raise it toward 200 where the sun should bite, lower it on a track that is still too bright. 0 leaves the sky's light alone |
| `cloud_quality` | 2 | 0 to 3 | Cloud Quality in the panel: Off, Low, Medium or High. Off draws flat clouds, which cost almost nothing. Low suits older GPUs, High is sharpest |
| `fog` | 5 | 0 to 300 | Haze strength |
| `parallax` | 100 | 0 to 200 | Depth of ruts and dirt |
| `motion_blur` | 5 | 0 to 200 | Camera blur, 100 is a 1/60 second shutter |
| `dof` | 5 | 0 to 200 | Depth of field |
| `saturation` | 100 | 0 to 200 | Colour strength. 100 leaves colours as they are, 0 is black and white |
| `contrast` | 25 | 0 to 100 | Darker shadows and brighter highlights |
| `split_tone` | 25 | 0 to 100 | Cool shadows and warm highlights |
| `shadow_strength` | 50 | 0 to 100 | Shadow Strength in the panel: the share of a pixel's colour a sun shadow takes away. 100 makes shade black. Above 0 the mod draws its own shadow and hides the shadows the track baked into its ground; at 0 the mod shades nothing at all - no sun shadow, no contact shadows, no ambient occlusion, so not even the dark under a tyre - and the track's baked shadows are what you see. Raise it where the sun is strong, lower it on a track whose shade is already bright |
| `contact_strength` | 100 | 0 to 200 | Contact Shadows in the panel, saved per pack: how dark the fine shadows right where things touch the ground go. 0 turns them off. Shadow Strength 0 turns them off too |
| `contact_size` | 100 | 0 to 200 | Contact Shadow Size in the panel, saved per pack: how far from a contact those shadows reach |
| `ao_strength` | 100 | 0 to 200 | Ambient Occlusion in the panel, saved per pack: how dark the soft shade in corners, under the bike and at the foot of anything close goes. 0 turns it off. Shadow Strength 0 turns it off too |
| `bloom` | 50 | 0 to 200 | Glow around bright things, 0 turns it off |
| `shadow_size` | 2048 | 512, 1024, 2048, 4096, 8192 | Shadow sharpness. Lower it on older GPUs: 512 uses a few MB of video memory for the wide shadow map where 8192 uses about 512 MB |
| `msaa` | 8 | 0, 2, 4, 8 | Edge smoothing, 0 turns it off |
| `anisotropy` | 16 | 1, 2, 4, 8, 16 | Texture sharpness at an angle, 1 turns it off |
| `borderless` | 1 | 0 or 1 | See below |
| `hide_hud` | 0 | 0 or 1 | Hides the game's HUD in races, such as the tachometer, pitboard, messages and chat. Menus with rows stay visible |
| `hide_cursor` | 1 | 0 or 1 | Hides the mouse cursor while riding. It comes back in menus |
| `profile` | 0 | 0 or 1 | Show Profiler in the panel (Display tab, only with `debug=1`, and it does nothing without it): a table in the top right corner with the GPU and CPU time of each stage of a frame - the game's own drawing, the shadow maps, each post pass - averaged over 60 frames. It is also written to `mxs-shaders.log` every 600 frames. Costs nothing when off |
| `ui_key` | 119 | Windows virtual key code, on Linux too | The key that opens the panel, 119 is F8. Panel Key in the panel sets it for you |
| `pov_fov` | 0 | 0 to 160 | Field of View on the POV tab, in the game's own `fov` units. 0 keeps the game's |
| `pov_forward` | 0 | -200 to 200 | Camera Forward: moves the camera along its view, in hundredths of a game unit, back below 0 |
| `pov_screen_size` | 270 | 100 to 1000 | The screen's diagonal in tenths of an inch, 270 is 27". Used to bend the picture for a curved screen |
| `pov_aspect` | 0 | 0, 1333, 1250, 1600, 1778, 2370, 2389, 3556 | The screen's width over its height in thousandths, 0 takes it from the game's window |
| `pov_curve` | 0 | 0, 800, 1000, 1500, 1650, 1700, 1800, 1900, 2300, 2500, 3000, 3800, 4000 | The curve as monitors are rated, 1800 is 1800R. 0 is a flat screen, which isn't bent |

`msaa` and `anisotropy` are capped at what your GPU supports. Higher values for the others still work but may look wrong. How far shadows reach is fixed: a shorter reach saved little frame rate and made shadows pop in close by, so an old `shadow_range` line is ignored.

After editing the file by hand, restart the game to apply your changes.

### PSX look

For a PS1 style, download `psx-pack.zip` from the Releases page and extract the `psx` folder into `%LOCALAPPDATA%\MX Simulator\mxs-shaders\shaderpacks`. Then pick `psx` on the Shader Pack row of the F8 panel, and pick `default` to go back.

![The PSX look](example%20screenshots/psx.webp)

### iMoto Weather Pack

The default look with Deband, Daltonize and DisplayDepth translated from ReShade. Download `iMotoWeatherPack-pack.zip` from the Releases page, extract the `iMotoWeatherPack` folder into `%LOCALAPPDATA%\MX Simulator\mxs-shaders\shaderpacks`, and pick it on the Shader Pack row of the F8 panel.

### Field of view and camera

The POV tab of the F8 panel sets the view while riding. **Field of View** is in the same units as the game's own `fov` (Game keeps the game's), and **Camera Forward** moves the camera along its view, back below 0, to see more of the bike. The HUD stays as it is. The game still uses its own `fov` to decide what to draw, so keep it at least as wide as Field of View: **Game's Own FOV** says when it isn't, or things at the edges of the screen go missing.

For a curved screen, enter its diagonal, aspect ratio and curve rating, such as 1800R. The picture is then bent so straight lines stay straight from where you sit. That needs antialiasing on (`msaa` 2 or more). **View** shows the angle you see, and the eye distance at which it would match your screen exactly. Sitting that far away gives the true size and speed, but most players prefer a wider view. It assumes the game fills the screen and your eyes are level with its middle.
### Borderless fullscreen to avoid black screen when alt-tabbing (Windows)

Set the game's video mode to windowed. With `borderless` on, which is the default, the window then covers the whole screen and the monitor stays on. Set it to 0 for a normal window.

## Shader packs

The look comes from a shader pack. To use another one, put its folder in `%LOCALAPPDATA%\MX Simulator\mxs-shaders\shaderpacks` (on Linux `~/.local/share/mxs-shaders/shaderpacks`), set `pack=` to the folder's name in `mxs-shaders.ini`, and restart the game. Set `pack=default` to go back.

To write your own, see [docs/shader-packs.md](docs/shader-packs.md).

## Building

Needs Visual Studio 2022 or its Build Tools with the C++ workload. Run `build.bat` to get `build\opengl32.dll`.

On Linux, install gcc, make and the X11 and FreeType headers (Debian and Ubuntu: `sudo apt install build-essential libx11-dev libfreetype-dev`), then run `make` to get `build/libmxs-shaders.so`. `make test` runs the tests against a stand-in for the game, and needs `xvfb`, `libxtst6` and ImageMagick.

On either system, set `debug=1` in `mxs-shaders.ini` for frame captures with **F9**, shader dumps, GL error logging and a **Reload Current Shader** button in the panel.

## License

[MIT](LICENSE)
