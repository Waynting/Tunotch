# Tunotch setup guide for AI agents

This guide is for an AI agent that a person has asked to install and set up [Tunotch](https://github.com/Waynting/Tunotch) on their Mac. Tunotch shows Spotify playlist controls in the MacBook notch. "Me" and "I" below are that person.

Talk to me in the language I use. Do every step you can yourself, and tell me exactly what to click when a step needs me.

## Rules

- Never ask for, type or read my passwords, login codes or Spotify Client Secret. I sign in myself.
- Do not turn off Gatekeeper or change other macOS security settings.
- Ask before replacing or deleting anything that already exists.

## Steps

1. Check the Mac. It needs Apple silicon, a notch and macOS 14.6 or newer. If it does not qualify, stop and tell me.

2. Install the app. If /Applications/Tunotch.app already exists, ask whether to update it. Otherwise:
   - Download https://github.com/Waynting/Tunotch/releases/latest/download/Tunotch.dmg to a temporary folder.
   - Mount it, copy Tunotch.app to /Applications, then unmount it and delete the download.
   - If the Notchly app is running, ask me before quitting it, because the two overlap in the notch.
   - Open Tunotch. The app is not notarized by Apple. If macOS blocks it, ask me to choose Open Anyway in System Settings > Privacy & Security.

3. Ask whether I want to connect my Spotify account. It is optional and needs Spotify Premium. It adds a button that puts the playing song in a playlist and shows whether it is already there, a heart that adds it to my Liked Songs, plus my whole library. If I say no, skip to step 6.

4. Get a Spotify Client ID. Open https://developer.spotify.com/dashboard and let me sign in. If you can control my browser, fill in the form for me; otherwise guide me through it one field at a time.
   - Choose Create app.
   - App name: Tunotch. App description: Personal playlist controls for my Mac.
   - Redirect URI, exactly: http://127.0.0.1:43879/callback
   - If it asks which APIs you will use, choose Web API.
   - Let me read and accept the Spotify terms myself, then save.
   - Copy the Client ID from the app's page. It is 32 characters, 0-9 and a-f. Do not open or copy the Client Secret.

5. Connect it.
   - Quit Tunotch and wait until it has closed.
   - Run this with my Client ID: defaults write io.github.waynting.Tunotch spotifyClientID -string "CLIENT_ID"
   - Open Tunotch again.
   - Ask me to click the Tunotch icon in the menu bar, choose Settings > Now Playing, scroll to Connect Spotify, click Connect Spotify and approve it in the browser.
   - When I say it is done, this command succeeds if the sign-in was saved: test -s "$HOME/Library/Application Support/Tunotch/spotify-refresh-token"
     Do not print or copy that file, because it holds the token.
   - If the browser says the redirect URI is invalid, compare it with the one above, character by character.

6. Finish by telling me how to use it:
   - To pin a playlist or album, drag it from Spotify onto the notch and drop it when the notch opens up. Pasting its share link in Settings > Now Playing also works.
   - Play something in Spotify and expand the notch to see the controls. The first time I play a pinned item without a connected account, macOS asks for Automation permission, which I should allow.
   - If I connected Spotify: a checkmark next to the title means the song is already in the playlist that is playing, and a filled plus means one click adds it.
   Then summarize what you installed and changed.
