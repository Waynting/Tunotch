# Recording a real demo

`site/media/demo.mp4` is an animation made from `site/demo.html`. A real screen recording is more convincing on social media. It follows the same shots, so either can replace the other.

## Before you record

- Use playlists that are yours or obviously public, with covers you are fine showing. Make four, or pick four, with clearly different covers.
- Unpin everything except three of them. Keep the fourth visible in the Spotify window.
- Connect your Client ID, and start a song that is **not** in the playlist you are playing from, so the add button shows a filled `+`.
- Hide desktop icons: `defaults write com.apple.finder CreateDesktop false && killall Finder` (undo with `true`).
- Turn on Do Not Disturb, close other apps, pick a plain wallpaper.
- Show the pointer larger in **System Settings → Accessibility → Display → Pointer size** if you want it easier to follow.

## Record

Press **⇧⌘5**, choose **Record Selected Portion** and select the top third of the screen, centred on the notch, about 16:9. Under **Options**, turn on **Show Mouse Clicks**. Move slowly and pause about a second after each step.

| # | Shot | What to do |
|---|------|------------|
| 1 | Compact | Music playing, island closed. Wait 2 s. |
| 2 | Play a pin | Hover the notch, click the second cover. Wait until the title changes. |
| 3 | Pin by dragging | Move away so it closes. Drag the fourth playlist from Spotify onto the notch, hold until it opens up, drop. Wait for "Pinned …". |
| 4 | Reorder | Hover again, drag the new cover two places to the left. |
| 5 | Remove | Right-click a cover, click × on one pin, click **Done**. |
| 6 | Add song | Click the filled `+` next to the title. Wait for the checkmark. |
| 7 | Close | Move away and let it close. |

## Edit

Trim the recording and export it at the repository root. Replace `recording.mov` with your file's name:

```sh
# MP4 for posts and the website, 1280 px wide
ffmpeg -i recording.mov -vf "scale=1280:-2" -c:v libx264 -crf 20 -pix_fmt yuv420p -movflags +faststart -an site/media/demo.mp4

# GIF for the README, 720 px wide, 15 fps
ffmpeg -i recording.mov -vf "fps=15,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" site/media/demo.gif

# Poster frame at 8 seconds
ffmpeg -ss 8 -i recording.mov -frames:v 1 site/media/poster.png
```

For Instagram Reels or Stories, crop to 9:16 with `-vf "crop=ih*9/16:ih,scale=1080:1920"` and add the captions in the Instagram editor.

## Re-rendering the animation

After you change `site/demo.html`:

```sh
npm i --prefix /tmp/tunotch-render playwright-core
npx --prefix /tmp/tunotch-render playwright-core install chromium-headless-shell
NODE_PATH=/tmp/tunotch-render/node_modules node scripts/render-demo.mjs
```

Open `site/demo.html` in a browser to preview it; it loops.
