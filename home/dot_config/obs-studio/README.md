# OBS

The whole OBS setup: scenes, profile, camera masks and plugins. This file is for
whoever has to reproduce it, most likely an agent. chezmoi does not deploy it.

Target: MacBook Air M1, Omarchy (Arch Linux ARM, kernel `linux-aurora`), OBS from
the package, not Flatpak. Last known to work with OBS 33.0.3, FFmpeg 9.1 and
kernel 7.3.0.aurora21, in December 2026.

## Rules

- **Check that OBS is not live before doing anything heavy.** The last
  `Streaming Start` / `Streaming Stop` line in the newest file of
  `~/.config/obs-studio/logs` tells. Builds load every core and have coincided
  with the camera freezing on air. Never restart OBS yourself during a stream.
- **Edit OBS files only while OBS is closed.** It rewrites them on exit.
- **Do not start a second OBS to test something.** `global.ini` holds absolute
  paths, so even with another `XDG_CONFIG_HOME` it opens the real scenes and
  profile. The `bwrap` way is in the README of
  [obs-stuff](https://github.com/wierdbytes/obs-stuff#try-a-change).
- **This repository is public.** The stream key, account tokens and the
  obs-websocket password must not get into it.

## What is where

| Here | Deployed to | How |
| --- | --- | --- |
| `create_*.tmpl` | `~/.config/obs-studio` | created only if missing, never overwritten: OBS owns these files |
| `masks/` | `~/.config/obs-studio/masks` | kept equal to the repository |
| `plugins/` | `~/.config/obs-studio/plugins` | same, arm64 only |
| `home/dot_local/share/obs-studio/plugins/lenslink` | `~/.local/share/obs-studio/plugins/lenslink` | same, arm64 only |

`*.png`, `*.webm` and `*.so` are in Git LFS (`.gitattributes` in the root).
`home/.chezmoiignore` limits all of it to Linux.

## Set up a machine

1. Install the packages. `usbmuxd` connects the iPhone over USB.

   ```bash
   sudo pacman -S --needed chezmoi git-lfs obs-studio usbmuxd easyeffects
   git lfs install
   ```

2. Get the repository and deploy only OBS:

   ```bash
   chezmoi init wierdbytes
   git -C "$(chezmoi source-path)" lfs pull
   chezmoi apply ~/.config/obs-studio ~/.local/share/obs-studio
   ```

   Do this before the first start of OBS: the settings are not created over the
   ones OBS makes itself. To replace existing ones, close OBS, move
   `~/.config/obs-studio` away and apply again.

3. Check that the binaries are real and that the plugins find their libraries.
   `file` must say `ELF`, not `ASCII text` (an LFS pointer), and `ldd` must print
   nothing. Otherwise [rebuild the plugins](#rebuild-the-plugins).

   ```bash
   so=(~/.config/obs-studio/plugins/*/bin/64bit/*.so ~/.local/share/obs-studio/plugins/*/*.so)
   file "${so[@]}"
   ldd "${so[@]}" | grep 'not found'
   ```

4. Check the hardware encoder: `journalctl -k -b | grep apple-ave` must show
   `firmware build`. If it does not, see [the encoder driver](#the-encoder-driver).

5. The person has to do the rest:
   - start OBS and choose the monitor when the screen capture asks for it;
   - enter the stream key in **Settings -> Stream** (YouTube - RTMPS);
   - install [LensLink Camera](https://apps.apple.com/app/lenslink-camera/id6790673163)
     on the iPhone, connect it with a data cable, tap **Trust**, choose the main
     camera, 4K, 30 fps, HEVC, and tap **Start Camera**;
   - set up the microphone, see below.

6. Check the newest log: `obs-v4l2m2m.so`, `obs-system-monitor.so` and
   `lenslink.so` are in the list of loaded modules, and after a short test
   recording there is a line `rate control: CBR`.

## The configuration

**Video:** canvas and output 2560x1440, 30 fps. **Output Mode: Advanced**, encoder
`V4L2 M2M H.264 (Hardware)`, 13500 kbps. Recording uses the stream encoder: the
driver holds one session, so a second hardware encoder next to the stream fails.

**Scene:** the screen, and the group `cam` in the corner:

- `Media`: the animated frame, on top;
- `Image`: a plain white frame, hidden, a spare;
- `LensLink Camera`: cropped by 1100 px left and right **in its transform**.

The rounded corners are an Image Mask/Blend filter **on the group**
(`cam-4k-mask-r130.png`, Alpha Mask (Color Channel), Stretch Image). Keep filters
off the camera itself: they belong to the source and would show up in every
scene. One phone feeds only one LensLink source, so other scenes must add the
existing source, not a new one.

**Scene 2:** the same camera, whole, on the full canvas.

**Microphone:** Mic/Aux listens to `easyeffects_source`, the virtual microphone of
Easy Effects, with its preset `podcast` (RNNoise, equalizer, compressor, limiter).
**The preset is not in this repository.** Without it, choose the real microphone
in the properties of Mic/Aux and turn on its five filters. They are kept there
disabled; together with Easy Effects they would process the voice twice.

**LensLink:** `gpu_pipeline` must stay on (**Tools -> LensLink Settings**). Without
it 4K60 decoding cannot keep up and the delay grows to over a second.

## Masks

The camera is 3840x2160, 1640x2160 after the crop. Everything in `masks/` is made
for that size; after changing the crop, make them again. `r80`, `r130` and `r200`
are corner radii. The plain ones, with ImageMagick:

```bash
W=1640 H=2160 R=130 B=20 h=$((B / 2))
magick -size ${W}x$H xc:black -fill white \
  -draw "roundrectangle 0,0 $((W-1)),$((H-1)) $R,$R" -colorspace sRGB PNG24:cam-4k-mask-r$R.png
magick -size ${W}x$H xc:none -fill none -stroke white -strokewidth $B \
  -draw "roundrectangle $h,$h $((W-1-h)),$((H-1-h)) $((R-h)),$((R-h))" PNG32:cam-4k-frame-r$R.png
```

The animated one is a VP9 video with alpha, at half size to be cheap to decode, so
its scale in the scene is twice that of the camera. This OBS build has no browser
source, hence a video. Colors, speed, width and radius are at the top of the script:

```bash
uv run cam-frame-anim.py cam-4k-frame-r130-tokyonight.webm
```

## Rebuild the plugins

Needed when a plugin is missing from the log or `ldd` reports `not found`, usually
after a major update of OBS or FFmpeg. Not during a stream.

| Plugin | Source | Built from |
| --- | --- | --- |
| `obs-system-monitor` | [obs-stuff/system-monitor](https://github.com/wierdbytes/obs-stuff) | `587b5c9` |
| `obs-v4l2m2m` | [obs-stuff/v4l2m2m](https://github.com/wierdbytes/obs-stuff#v4l2m2m), a patched copy from Aurora | `47e0fc7` |
| `lenslink` | [MyNamesEMurray/LensLink](https://github.com/MyNamesEMurray/LensLink), not changed | tag `v1.17.1` |

```bash
sudo pacman -S --needed git base-devel cmake qt6-base ffmpeg obs-studio simde

git clone https://github.com/wierdbytes/obs-stuff.git
obs-stuff/system-monitor/install.sh
obs-stuff/v4l2m2m/install.sh

git clone --depth 1 -b v1.17.1 https://github.com/MyNamesEMurray/LensLink
cd LensLink/obs-plugin
cmake -B build -DCMAKE_BUILD_TYPE=Release -DLENSLINK_VERSION=1.17.1
cmake --build build --parallel
P=~/.local/share/obs-studio/plugins/lenslink
mkdir -p "$P"
install -m755 build/lenslink.so "$P/"
cp -r data "$P/"
```

The patch in `obs-v4l2m2m` selects constant bitrate; the original ignores the
bitrate set in OBS. Do not replace it with an upstream build without checking that.
A newer LensLink must match the version of the app on the phone.

Then restart OBS, check the log, [save](#save-changes) the new binaries and update
the table above.

## The encoder driver

Hardware encoding needs the kernel module `apple-ave`. In `linux-aurora`
7.3.0.aurora21 it does not accept the macOS 13.5 firmware (22G74) of this M1 and
logs `unexpected firmware segment sizes`. The fix is merged upstream in
[aurora-silicon/linux#5945](https://github.com/aurora-silicon/linux/pull/5945).

After a kernel update, first look at `journalctl -k -b | grep apple-ave`: with
`firmware build 22G74` the new kernel has the fix and nothing has to be done.
Otherwise build the module for the running kernel. It is an unsigned module that
replaces the one from the package, so ask before installing it.

```bash
sudo pacman -S --needed linux-aurora-headers clang llvm lld github-cli
V=$(uname -r | cut -d- -f1,2)   # 7.3.0-21, the tag is aurora-7.3.0-21
git clone --depth 1 --filter=blob:none --sparse -b "aurora-$V" https://github.com/omacom/linux-aurora
cd linux-aurora
git sparse-checkout set drivers/media/platform/apple/ave
gh pr diff 5945 -R aurora-silicon/linux | git apply \
  --include='*/ave/ave-drv.c' --include='*/ave/ave-fw.c' \
  --include='*/ave/ave-layout.c' --include='*/ave/ave.h'
A=$PWD/drivers/media/platform/apple/ave
make -C "/lib/modules/$(uname -r)/build" M="$A" LLVM=1 \
  CONFIG_VIDEO_APPLE_AVE=m CONFIG_VIDEO_APPLE_AVE_KUNIT_TEST=n -j8 modules
sudo install -Dm644 "$A/apple-ave.ko" "/lib/modules/$(uname -r)/updates/apple-ave.ko"
sudo depmod
```

Reboot and check the journal again. To go back, delete the file from `updates`,
run `sudo depmod` and reboot. Without the module OBS works, but the hardware
encoders are missing: choose x264 `veryfast`.

## Save changes

Changes made in OBS do not get here by themselves. Close OBS, then in the
repository:

```bash
scripts/obs-save.sh
git add -A home/dot_config/obs-studio home/dot_local/share/obs-studio
git diff --cached
```

The script leaves out the secrets, the screen capture permission (it is only valid
on one machine), logs and caches. It replaces everything here except this file.
If the setup itself has changed, update this file too.
