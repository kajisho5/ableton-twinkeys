# Using TwinKeys

TwinKeys fires your sound cues on two Macs at once. Open the same Live set on both Macs and map clips to keys: each key you press on the main Mac launches the same clip on the backup Mac too. If the main Mac fails, you can switch to the backup straight away.

Unofficial third-party tool. Not affiliated with Ableton.

## What you need

- Two Macs with macOS 13 or later (main and backup)
- Both on the same network: a wired network, your own router, or one Ethernet cable directly between the two Macs
- The same Live set on both Macs

## First launch

1. On both Macs, open the TwinKeys .dmg and drag TwinKeys to Applications, then open it.
2. When macOS asks about the local network, click Allow.
3. On the main Mac, click Open System Settings in the box in the window and turn on TwinKeys under Input Monitoring. Come back and click Check Again.
4. On the main Mac, also turn on TwinKeys under Accessibility (System Settings > Privacy & Security > Accessibility). It is used to keep cue keys from other apps. Without it, the window shows a note.

## Pairing code (once)

Both Macs need the same pairing code. Only Macs with the same code can connect, and their traffic is encrypted.

1. On one Mac, click Set Up Pairing Code… and then Make New Code. A code such as K7MQ2-WX9TP appears.
2. On the other Mac, click Set Up Pairing Code… > Enter Code… and type the same 10 characters. Case and hyphens do not matter.
3. The code is kept in the keychain. You do this only once.

## Live settings (both Macs)

1. Open Live's Settings (⌘,) and choose the Link, Tempo & MIDI tab (in Live 11: Preferences > Link/Tempo/MIDI).
2. If your set plays to tempo or bars, turn on Link (it keeps tempo and bar position in sync).
3. In the MIDI ports list, turn on Remote for the input TwinKeys. Track is not needed (with Track on, keys you have not mapped can play armed MIDI tracks).
4. Map your cues: press MIDI at the top right of Live (⌘M) to enter MIDI Map Mode. Click what you want to control (a clip slot, scene up/down, launch the selected scene, the Play or Stop button…), then press one of TwinKeys' cue keys (↓ and so on) on the main Mac. Press MIDI again to finish.
5. Use the same mapping on both Macs (the same Set file is the safest way).
6. If the same keys are mapped in Live's Key Map Mode (⌘K), remove them. Otherwise Live on the main Mac moves twice.
7. Keep each clip's Launch Mode at Trigger. With Gate or Repeat, the clip stops (or stops repeating) as soon as you release the cue key, and also when TwinKeys turns notes off after a network drop.
8. On the main Mac, turn off Live's Computer MIDI Keyboard (shortcut M). Otherwise letter keys also play notes in Live.

## Connecting

1. Open TwinKeys on both Macs.
2. Turn on only Send my keys on the main Mac, and only Receive notes on the backup Mac (Settings (⌘,) > Cue Keys > Sending and receiving).
3. When the other Mac's name appears in the main Mac's window, click Connect.
4. The two Macs are shown side by side, and the sentence at the top says "Both Macs are ready" or "The two Macs are connected". The delay is under the other Mac's name.

"Both Macs are ready" appears only when everything the window can check was checked on both Macs. What the other Mac has not told is shown as "Unknown", and what cannot be checked as "Cannot be checked". Anything that needs attention has a yellow × and says what it is.

If the other Mac is not listed, use Connect by IP Address… (⇧⌘K) and type its IP address. The other Mac shows its address under Settings > Pairing Code.

If the network drops, TwinKeys reconnects by itself (every second at first, slowing to every 5 seconds). To choose a different Mac while connected, click Another Mac… at the bottom.

## Cue keys

Choose the keys that fire cues in Settings (⌘,) > Cue Keys. ↑ ↓ ← → Space Return Esc are there to begin with. Any key on the Mac can be a cue key.

- Click Add Key… and press the keys you want, one after another. Letters, digits, arrows, Space, F1–F12: any key works.
- "Add A–Z and 0–9" adds all letters and digits at once.
- Remove a key with "−" at the right of its row.
- Give each key a memo (for example "Next scene"). It is shown as the name of the cue under Last cue.
- Each cue key sends its own fixed note (MIDI channel 1, from C1 up, velocity 127). Removing other keys does not change the notes of the keys left, so Live's mappings keep working.
- Keys are matched by position, not by letter: JIS and US keyboards give the same cue for the same key.
- Holding a key down sends it once. Keys pressed with ⌘, ⌃, ⌥ or Shift are not sent.
- While "Keep cue keys from other apps (recommended)" is on, cue keys do not reach other apps, Live included. Live on the main Mac then reacts only to TwinKeys' MIDI, exactly like the backup. Turn Key capture off (⌃⌘K, or in Settings > Cue Keys) to use the arrows and the other keys normally.
- The switch in the Cue keys row of the window turns sending from this Mac on or off (the same as Send my keys in Settings).

## Last cue and the delivery check

The Last cue row shows the two Macs side by side:

- The name of the cue (its memo), the key, and its number since connecting. The backup shows the same, so comparing the two numbers tells you both Macs are at the same cue. The count starts again after reconnecting.
- **✓ Arrived**: the backup received the cue.
- **× No confirmation** (yellow): no answer came even after sending the cue again every 0.1 s for about 0.3 s. Check that the cue fired on the backup. It is not sent again after that, because a cue that starts late would do more harm.
- **Delivery cannot be checked**: the other Mac runs TwinKeys older than 1.0.0. Use 1.0.0 or later on both.

Turn Key capture off (⌃⌘K) while typing in other apps.

## Shortcuts

- Connect / Disconnect — ⌘K (when only one other Mac is listed; otherwise click Connect in the list)
- Key capture on / off — ⌃⌘K
- All Notes Off — ⌃⌘P
- Connect by IP Address — ⇧⌘K
- Settings — ⌘,
- This guide — ⌘?

## Updates

- New versions are downloaded in the background (checked a minute after launch and every 6 hours).
- When one is ready, a note appears in the window. The app is replaced **only when TwinKeys quits**: never on its own during a show.
- Restart Now is offered only while not connected.
- The downloaded app is used only if it is signed by the same developer as the running one.
- Turn automatic checks off in Settings > Updates. TwinKeys > Check for Updates… checks at any time.

## Menu bar

- TwinKeys shows a keyboard icon in the menu bar: filled while connected, outlined while not, with "!" while reconnecting.
- Its menu shows the state in one sentence, and has All Notes Off, Connect, Key capture, Open TwinKeys, Settings, Open at Login, Check for Updates and Quit.
- Closing the window keeps TwinKeys running. Choose Quit TwinKeys (⌘Q) to stop it.
- Settings > General has Open at Login and Show only in the menu bar (both off to begin with).

## Stuck notes

- The red All Notes Off button at the top right of the window (⌃⌘P) stops every note on this Mac and the connected Mac.
- Quitting TwinKeys and clicking Disconnect also stop notes on both Macs.
- A note whose note-off never arrives stops after 10 seconds (notes whose keys are still held keep playing). Change this in Settings > General; 0 turns it off. Even at 1–2 seconds, notes received from the other Mac wait at least 3 seconds.
- When the network drops, only notes that came from the other Mac stop. Notes you are playing on the main Mac keep sounding.

## Controlling Live from an iPhone or iPad (TwinKeys Remote)

TwinKeys Remote controls both Lives from an iPhone or iPad: scenes and clips, play and stop, tempo, the mixer (volume, pan, mute, solo), your cue keys and All Notes Off. The iPhone connects to the main Mac, and the main Mac sends the same action to the backup Mac.

### What you need

- TwinKeys 2.0 or later on both Macs (GO, the set check and sends need 2.1)
- An iPhone or iPad with iOS 17 or later (TestFlight for now); watchOS 10 or later for the Apple Watch
- The iPhone or iPad on the same network as the Macs

### On the Macs (both)

1. Open TwinKeys Settings and choose Live on the left.
2. Click **Install into Live**. This puts a small Live part (TwinKeysBridge) into Live's folder.
3. Restart Live. In **Settings > Link, Tempo & MIDI**, choose **TwinKeysBridge** in a free **Control Surface** slot. Input and Output can stay at None.
4. TwinKeys Settings > Live shows **Live: Connected** when it works.
5. On the main Mac, turn on **Allow TwinKeys Remote to connect** in Settings > iPhone Remote.

When you update TwinKeys, TwinKeysBridge is updated too (2.2 or later). If you are asked to restart Live, do it before the show.

### Connecting the iPhone (once)

1. Open TwinKeys Remote, type the same pairing code as on the Macs and tap **Save**.
2. If iOS asks to find devices on your local network, tap **Allow**.
3. When the main Mac appears under **TwinKeys nearby**, tap **Connect**.
4. The iPhone shows 4 digits and the Mac asks **Allow this iPhone?** with a code. Click **Allow** on the Mac only if the digits match.
5. From then on the app connects when you open it. To take the permission back, click **Remove** under Allowed devices in the Mac's Settings > iPhone Remote.

### The screens

- **Top bar**: link status (main Mac, latency to the backup), play, stop, tempo, position, All Notes Off and the show lock.
- **Session**: the clip grid. Tap a clip to launch it, an empty slot to stop that track, ▶ at the right to launch the scene. Playing clips show the time left.
- **Mixer**: drag anywhere in a column to set the volume (or pan). The dashed line is 0 dB. M is mute, S is solo.
- **Cues**: the same buttons as the cue keys on the Mac, showing what each one does (the memo written on the Mac), plus the last cue and whether it reached the backup.
- **GO**: uses Live's scene list as the script. Tap the big GO to launch the scene selected in Live on both Macs and move the selection down one. Back and Next only choose; they never play. A second GO within 0.5 s is ignored.
- **Mixer sends**: Send A and Send B in the mixer move the sends to the return tracks (when the set has return tracks).
- The iPhone is meant to be held sideways. In landscape the screen switcher is at the right edge. On an iPad or an open iPhone Duo the screen spreads into two or three columns.

### Checking both Macs

- The Mac window shows Live, QLab (when TwinKeys drives it) and the console (when on) of both Macs side by side. The Remote row shows how many iPhones are connected and their Apple Watch. On the backup Mac it says the iPhone is connected to the main Mac. Click the Remote row to open Settings.
- On the iPhone, an Apple Watch mark appears next to the Mac's name in the top bar (green: connected, yellow: not reachable). Tap it to open Settings > Connection.
- "Backup ✓ · Live ✓" in the top bar means the backup Mac and its Live both answer. With "Live ✗ no answer", check Live and TwinKeysBridge on the backup Mac.
- When the two Macs have different sets open, a yellow bar "Backup's set differs" appears (on the Mac too). Tap it for the tracks and scenes that differ. Only track and scene counts and names are compared, and nothing is changed automatically.
- Fader, pan, tempo, mute and solo changes made while the link to the backup was down are sent when it is back. Clip and scene launches are not sent late, because a late launch is dangerous.
- The backup Mac reports whether each action also ran in its Live (TwinKeys 2.2 or later). If it did not, you see for example "Ran on the main Mac, but the backup's Live refused it."
- When Live is slow to answer you see "No answer from Live". If it then runs after all, you see "Live ran it after all (late). Do not tap again."
- If Live's tracks or scenes changed since the screen was drawn (for example right after adding a track), the action is not sent and you see "Live's tracks or scenes changed, so it was not sent." Tap again.

### Safety during the show

- **Stop** and **Stop all clips** need a long press.
- The **show lock** (the lock button) freezes tempo and the mixer. Play, stop, clips, scenes and cues still work. Hold the lock for 1 second to unlock.
- Choose what the show lock stops in Settings > What the show lock stops (tempo, mixer, clip and scene launches, stops, cue buttons). GO, All Notes Off and unlocking are never stopped. These cannot be changed while the lock is on.
- With **Faders stop at 0 dB** on (in Settings), the volume never goes above 0 dB.

### When the main Mac stops (switching to the backup)

TwinKeys 2.2 or later. On the backup Mac, also turn on **Allow TwinKeys Remote to connect**, and allow this iPhone there once.

- When the main Mac has not answered for 3 seconds, the iPhone shows "The main Mac is not answering". The screens stay usable (they show the last state).
- Tap "Switch to the backup" and hold "Hold to switch" for 1 second. The iPhone connects to the backup Mac and that Mac becomes the main; its keyboard fires the cues too.
- To switch on the Macs alone, click "Make This Mac the Main" on the backup Mac. It is offered only when the link to the main Mac dropped (not after clicking Disconnect, or when TwinKeys was quit on the main Mac).
- When the old main Mac comes back, it only receives (the two Macs never send keys at the same time). To switch back, click "Make This Mac the Main" on the old main Mac, or "Return to Main" on the current main Mac ("Return to Main" works only while the two Macs are linked).

### Apple Watch

TwinKeys Remote 1.2 or later. TwinKeys appears on the Apple Watch (watchOS 10 or later). The watch works through the iPhone, so keep TwinKeys Remote open on the iPhone and connected to the main Mac. The show lock applies as on the iPhone.

- **GO**: plays the scene shown as Next on both Macs. Turn the Digital Crown to choose back or next (choosing does not play). A second GO within 0.5 seconds is ignored.
- **Choose scene**: the scene list. Tap a scene to make it Next (does not play).
- **All Notes Off**: stops every note on both Macs. The link status and the last cue are shown too.
- Swipe left or right to switch pages.

### Trying it without a Mac

At the bottom of the pairing screen, under "NO MAC NEEDED TO TRY", there are two buttons (TwinKeys Remote 1.4 or later):

- **Live sample**: scenes and clips (Session, Mixer, Cues and GO for Ableton Live).
- **QLab sample**: the cue list and GO of QLab mode. It opens on the GO screen.

Both use made-up data and work only on the screen. Nothing is sent to a Mac. "· Sample" is added to the Mac's name in the top bar, and the Apple Watch shows the same sample.

In Settings, the "Sample" section shows which sample you are looking at. Tap "Switch to the QLab sample" (or "Switch to the Live sample") to try the other one. To end it, tap "End the sample and connect to a Mac".

## Switching a Yamaha console's faders too (experimental)

An experimental feature of TwinKeys 2.4 or later, off to begin with. Until it has been checked on real consoles, always try it in a rehearsal before a show.

When the main Mac stops, the other Mac moves the faders of a Yamaha console: it pulls the channels that carry the stopped Mac's sound to −∞, and at the same time raises the channels of the Mac still running to the level the stopped Mac's channels had just before.

### What it moves

- Only fader levels. EQ, dynamics, routing, scenes and channel ON are never touched.
- Both Macs connect to the console and read the levels. Only the Mac that is not the main (the one still running) ever moves faders; while a Mac is the main it only reads.
- The same works after the roles switch: if the current main stops, the other Mac moves the faders the same way.

### Consoles

- QL1 (inputs 1–32, ST IN 1–8), QL5 (inputs 1–64, ST IN 1–8)
- DM3 / DM3 Standard (inputs 1–16, ST IN 1)
- DM7 (inputs 1–120), DM7 Compact (inputs 1–72)
- DM5 (inputs 1–60), DM5 Compact (inputs 1–48)
- Reading levels (`get` and the console's `NOTIFY` on TCP 49280) is not in Yamaha's documents; there are only reports from people who use it (QL5, DM7, DM7 Compact). Whether DM5 and DM5 Compact can be read has not been checked yet.
- Writing levels uses Yamaha's own script example for QL (TCP 49280) and Yamaha's OSC specifications for DM3, DM5 and DM7 (UDP 49900).
- When levels cannot be read, the channels go to the level set in each row (with "Raise to set levels" on; DM consoles get it over Yamaha's OSC). QL has no OSC, so while it cannot be reached it cannot be moved.
- How many connections a console takes at once (two TwinKeys plus StageMix, Editor and so on) has not been checked yet.

### Setting it up (on either Mac)

The console settings are the same on both Macs: a change on one Mac is copied to the other automatically (over the Macs' usual encrypted link; both need TwinKeys 2.4 or later). Only the "Also switch the console's faders" checkbox of the confirmation is remembered per Mac.

1. Find the console's "For Mixer Control" IP address and connect both Macs to the same network as the console.
2. Open Settings (⌘,) > Console (Yamaha) and check "Turn on the experimental feature".
3. Choose the console model, type its IP address and click Check Connection. ✓ and "Connected to QL5 · Reading fader levels" mean levels are read; "Both Macs are connected" means the other Mac is connected to the console as well. A yellow × with "Levels cannot be read: raises to the set levels" means the channels go to each row's set level. A yellow × also tells when the console cannot be reached.
4. Under Channel assignment, click "Add Row" and enter, row by row, the Main Ch (the channel that carries the main Mac's sound) and the Backup Ch. The Macs' names are under the headings. The channels belong to the Macs, so when the main Mac changes, the two columns swap places. Numbers are as on the console (from 1); numbers above the model's limit cannot be entered. An ST IN row moves L and R together.
5. A table made before the other Mac was linked gets that Mac's column when they link.
6. While levels are read, Level now in each row shows the level of the main Mac's channel. Move a fader on the console and it changes right away.
7. Choose How to switch (After confirming, Automatically), the Fade time (Instant, 0.5 s, 1 s, 2 s) and "Pull the main channels to −∞".

### Switching

- **After confirming** (the default): on the Mac that is not the main, "Make this Mac the main Mac?" also shows "Also switch the console's faders (QL5: 4 rows, 0.5 s)". Leave it checked and click Make It the Main to switch the console too. Your answer is remembered and also used when an iPhone switches to this Mac.
- When the console is not connected, or the levels read are old (not updated for 2 seconds or more), the confirmation says "The console cannot be moved" and only the Mac switches.
- **Automatically**: when the main Mac has not answered for 3 seconds, the Mac that is not the main switches only the console's faders, once (the Macs' roles still switch only by a person or an iPhone, as before). It may also move when the network drops for a moment, so choosing it asks first. It never moves the console when it is not connected or the levels are old.
- After switching, the window says "Console switched (0.5 s)". The levels are read back from the console; any channel that did not end up where it should is shown in yellow.
- "Restore the Console" makes the Mac that switched put its own channels back to their levels before the switch and the other Mac's channels back to theirs.
- The window has a "Console QL5" row on both Macs: "Reading levels" when all is well, or a yellow × with "Raises to set levels", "Not connected" and so on.

### Trying it without a console

- A small fake console, `scripts/fake-yamaha-desk.py` (Python 3 only), is in the source code on GitHub. Any number of Macs can connect to it.
- Run `python3 scripts/fake-yamaha-desk.py --model ql5 --set 1=-6 --set 9=-inf` in Terminal and enter the IP address of the Mac running it in TwinKeys (127.0.0.1 on the same Mac).
- Type `in 1 -10` in its Terminal window to move a fader as if on the console; every connected Mac hears about it. `--no-read` acts like a console whose levels cannot be read, and `--model dm5` (and so on) changes the model.

## Running QLab on two Macs

TwinKeys can keep Figure 53's QLab 5 on two Macs together, as it does for Live. There are two ways.

- Both Macs GO at once: MIDI notes Yes · QLab mode Yes
- Delivery check (✓ / red): MIDI notes No · QLab mode Yes (QLab's own answer)
- Notices and fixes a different playhead: MIDI notes No · QLab mode Yes
- Cue names and time left on the iPhone and Apple Watch: MIDI notes No · QLab mode Yes

Remote control of QLab (OSC, MIDI) works in the free, unlicensed QLab too.

### With MIDI notes (settings only, works today)

TwinKeys sends each cue key as a note to the virtual MIDI port "TwinKeys" on both Macs. Map the same notes to GO and so on in both QLabs and both Macs run.

1. Open the same workspace file (same cues, same numbers) on both Macs.
2. In QLab, open Workspace Settings → Controls → Workspace MIDI and choose "TwinKeys" as the MIDI input (not yet checked with a real QLab).
3. Map a cue key's note to "GO" (Space is note 40, E1, by default; see TwinKeys' Settings → Cue Keys). Map "Panic" the same way.
4. Make the same mapping in the other Mac's QLab.

This cannot show cue names or time left, check delivery, or notice a different playhead: if someone moves one QLab's playhead, TwinKeys does not know.

### Using QLab mode

Each Mac's TwinKeys sends OSC to the QLab on its own Mac only (TCP 127.0.0.1:53000); it never sends to the other Mac's QLab. Keys pressed on the main Mac and GO on the iPhone go to the backup's TwinKeys over the usual encrypted link, and the backup's TwinKeys runs its own QLab.

1. Open the same workspace file on both Macs (the two are matched by cue number).
2. In QLab's Workspace Settings → Network → OSC Access, check the passcode (4 digits) and its permissions. TwinKeys needs "view" and "control" ("edit" is not needed).
3. On both Macs, open TwinKeys' Settings (⌘,) → QLab and set "TwinKeys drives" to QLab or Both. The default is Ableton Live, which leaves QLab alone.
4. Wait for ✓ and "Connected to QLab 5.6.5". With several workspaces open, choose one. Type the passcode and click Save (it goes into this Mac's keychain and is never sent to the other Mac).
5. Under "Cue key → QLab action", choose for each key: GO, Next, Previous, Panic, Stop, GO cue number, or None. By default Space = GO, ↓ = Next, ↑ = Previous, Esc = Panic.
6. Set up the other Mac the same way (differences show in yellow under "The two QLabs").

With "QLab" only, cue keys send no MIDI notes (if QLab's Workspace MIDI is also mapped to TwinKeys, cues would run twice). Turn on "Also send MIDI notes (QLab only mode)" if you need them. With "Both", one key sends the Live note and the QLab action.

### How the two Macs stay together

- GO carries the number of the cue standing by on the main Mac. If the backup's playhead is elsewhere, it GOes that cue ("corrected"). If the backup has no cue with that number, it plays nothing (safer than playing a different cue).
- "Move the backup's playhead to the main's" (on by default): each time the main's playhead moves, the backup moves to the cue with the same number.
- "No GO when “next” differs from what the iPhone showed" (on by default): right after someone moved the playhead on the Mac, a GO from the iPhone plays nothing unexpected. "QLab's next cue changed" shows; check, then press again.
- If the main Mac's QLab is not connected, GO is not sent to the backup either (so that only one Mac never plays). Panic and Stop are still sent.
- The delivery check works as for cues: resent every 0.1 s, and a yellow × with "No answer from the backup" after 0.3 s without an answer.
- Cues without a number cannot be matched between the Macs: move to them with Next / Previous.

### iPhone and Apple Watch (QLab mode)

- Top bar: MAIN · BACKUP · QLAB lamps, WORKSPACE, RUNNING (cues running), LIST, and **PANIC (both)**. Pressed again during the fade, QLab stops at once. With "Both" the button is "All Notes Off + PANIC".
- GO: the running cue (time left), the cue standing by (number, name, type, length) and "BACKUP standing by on 13 too". ▲ Back / Next ▼ move both playheads. STOP is a long press.
- List: with QLab only it replaces Session and Mixer. A tap moves both playheads there (no GO); with the show lock on, hold 0.5 s. On the right: whether the backup's cue count and playhead are the same.
- The Cues screen is unchanged: a button runs the QLab action set on the Mac.
- GO, PANIC and the playhead work with the show lock on. STOP does not when the lock stops "Stop".
- Apple Watch: swipe between GO (the ring is the running cue's time left), the cue list, and PANIC (both).
- QLab mode needs the TwinKeys and TwinKeys Remote versions that have it on both Macs and the iPhone. An older iPhone app shows no QLab screens (the connection stays up).

### Trying it without QLab

The source code on GitHub has a test script that acts like QLab, `scripts/fake-qlab.py` (Python 3 only; it is not Figure 53's software and does not behave like QLab in every detail). Run `python3 scripts/fake-qlab.py --port 53100`, then start TwinKeys with `TWINKEYS_QLAB_PORT=53100` and it connects to that port. Passcodes: 1234 (every permission) or 5678 (view only). On its terminal you can type `go`, `next`, `move 15` (as if done on the Mac), `drop`, `mute`.

## Troubleshooting

**"Local Network: Not allowed" is shown**
- TwinKeys could not announce itself on the network. Turn TwinKeys on in System Settings > Privacy & Security > Local Network, then reopen TwinKeys.

**The other Mac does not appear**
- Check that both Macs are on the same network.
- Check that TwinKeys is on in System Settings > Privacy & Security > Local Network.
- Turn off VPN software. Some VPNs send all traffic, including traffic to the other Mac, through the VPN. Also turn off Limit IP Address Tracking for the Wi-Fi network.
- If the firewall is on, open System Settings > Network > Firewall > Options and check that TwinKeys allows incoming connections and that "Block all incoming connections" is off.

**Using one cable between the Macs (no router)**
- Connect the two Macs with one Ethernet cable (or a Thunderbolt/USB-C cable). No settings are needed. After a short wait, System Settings > Network shows "Self-assigned IP" with a yellow dot. That is normal here, and TwinKeys still finds the other Mac.

**The other Mac does not appear on venue or hotel Wi-Fi**
- Many public Wi-Fi networks block devices from seeing each other. Connect the Macs with a cable, or bring your own router.
- Both Macs must be on the same network. If one is on Wi-Fi and the other on a different router or VLAN, they cannot find each other.
- A phone hotspot may work, but some phones block devices from seeing each other. For shows, use a cable or a router.

**Both Wi-Fi and a cable are connected**
- TwinKeys uses the cable. For the steadiest timing, turn Wi-Fi off during the show.

**Live moves twice for one cue key**
- Turn on "Keep cue keys from other apps" in Settings and allow TwinKeys under Accessibility.
- Check that the same key is not left in Live's Key Map Mode (⌘K).

**Keys make no sound**
- Check that Input Monitoring is allowed (shown at the bottom of the window).
- Check that Send my keys and Key capture are on.
- Check that the key is one of the cue keys.
- Check that Remote is on for TwinKeys in Live's MIDI settings.
- While you type in a password field (macOS Secure Input), keys are hidden from TwinKeys. The window shows "Key capture: Paused (password field)", and held notes are ended when that starts.

**"Different pairing code" next to the other Mac**
- The two Macs use different codes. On one Mac, choose Connection > Set Up Pairing Code… (or Settings > Pairing Code), click Enter Code… and type the other Mac's code.

**Only Live on the main Mac plays, or it moves twice**
- Turn off Live's Computer MIDI Keyboard on the main Mac.

**Key capture stopped working after an update**
- Turn TwinKeys off and on again in the Input Monitoring and Accessibility lists.

**"Different TwinKeys version" next to the other Mac**
- Install the same version on both Macs.

**The Mac does not appear on the iPhone**
- Check that the iPhone and the Mac are on the same network.
- On the iPhone, turn on TwinKeys Remote in Settings > Privacy & Security > Local Network.
- On the main Mac, check that **Allow TwinKeys Remote to connect** is on.

**The iPhone says the pairing code does not match the Mac**
- Use the same pairing code on the iPhone as in the Mac's Settings > Pairing Code.

**Nothing happens in Live when you use the iPhone**
- The Mac's Settings should show **Live: Connected**. If not, check that **TwinKeysBridge** is chosen as a Control Surface in Live.
- While the show lock is on, tempo and the mixer do not move.

## Files

- Settings — ~/Library/Application Support/TwinKeys/settings.json
- Logs — ~/Library/Logs/TwinKeys/ (open from the Help menu)

## Windows (test version)

> **This is a test version that has not yet been tried on a real Windows PC.** Try it with your own PC and Live before any show. So far it is only built and tested by GitHub Actions (Windows Server 2025 and Windows 11 Arm64).

TwinKeys for Windows 11 (x64 and ARM64). It speaks the same network protocol as the Mac version, so a **Mac main with a Windows backup**, a **Windows main with a Mac backup**, and two PCs all work. From 0.2.0 it also has the Live link (TwinKeysBridge) and the iPhone remote server (TwinKeys Remote). Neither has **been tried on a real Windows PC, with Live on Windows, or with a real iPhone** yet.

### Installing

1. Download `TwinKeys-Windows-x64-….zip` (`arm64` for an ARM PC) from the GitHub releases (or the Actions artifacts) and unzip it anywhere.
2. Open `TwinKeys.exe`. It is not signed: if "Windows protected your PC" appears, click More info > Run anyway.
3. When Windows Firewall asks, allow TwinKeys on **private networks** (it listens on UDP port 47801). Do not allow public networks. If you missed the prompt: Windows Security > Firewall & network protection > Allow an app through firewall, and tick TwinKeys.

### Getting cues into Live (create the loopback MIDI port "TwinKeys")

Windows has no standard way yet for an app to create its own MIDI input (as the Mac does), so you create a **loopback MIDI port** yourself. TwinKeys only sends to it.

- **Windows 11 with Windows MIDI Services**: in the MIDI Settings app, create a loopback (Basic Loopback) and name one side "TwinKeys". TwinKeys sends to "TwinKeys"; Live reads the other side as an input.
- **With loopMIDI**: install loopMIDI (by Tobias Erichsen, https://www.tobias-erichsen.de/software/loopmidi.html) and create a port named "TwinKeys". It is not included with TwinKeys.

Which of the two works with your PC and Live has not been checked yet.

1. In "TwinKeys Setup" (shown the first time), choose "Loopback MIDI port "TwinKeys"" and click Send a Test. When the port is found, "Found: TwinKeys" appears.
2. In Live's Settings > Link, Tempo & MIDI, turn on Track and Remote for the loopback input.
3. If Live's MIDI indicator lights up on Send a Test, you are ready. Map the keys in MIDI Map Mode as on the Mac (cues on channel 1, from C1 = 36 upwards, velocity 127: the same notes as the Mac).

If you create the port later, TwinKeys finds it within a few seconds.

### Mixing a Mac and a PC

1. Make a pairing code on one computer (Mac or PC) and enter the same 10 characters on the other (on Windows: Settings > Pairing Code). Windows keeps it encrypted for your Windows user.
2. Put both on the same network. When the other appears under Nearby TwinKeys, click Connect.
3. If it is not listed, use Connect by IP Address… (Ctrl+Shift+K) and type its IP address. The PC's IP address is shown under Settings > Pairing Code.
4. Main and backup, the delivery check, the cue count and All Notes Off work as between two Macs.

The Mac version lists a Windows PC it finds (both use `_twinkeys._udp`). Whether a Mac and a PC find each other has not been checked on real machines yet; if they do not, connect by IP address.

QLab runs on macOS only, so TwinKeys for Windows does not drive it (QLab mode is Mac only). With a Mac and a PC, the Mac's Settings → QLab says that QLab runs on that Mac only.

### The Live link (TwinKeysBridge) on Windows

The same TwinKeysBridge as on the Mac (a small script inside Live). Cues still reach Live over MIDI. With the Bridge:

- A backup PC runs the Live actions the main computer (Mac or PC) forwards from the iPhone on its own Live, and reports "delivered" and "ran in Live" (as a Mac backup does).
- The two computers compare their Live sets (track and scene counts and names) and the window warns when they differ.
- The bottom line of the window shows "Live: Connected / Not connected".

To install:

1. In Settings > Live, click Install into Live. It is copied to `Documents\Ableton\User Library\Remote Scripts\TwinKeysBridge`.
2. Restart Live and choose "TwinKeysBridge" as a Control Surface in Settings > Link, Tempo & MIDI (leave Input and Output at None).
3. If you moved Live's User Library (Live's Settings > Library), choose that folder with Choose User Library… before installing.

The `Remote Scripts` place is the default that third-party guides give; Ableton's own article could not be read to confirm it. If Live does not list TwinKeysBridge, choose the User Library folder shown in Live's Settings > Library again.

### When the main computer has stopped (Windows)

When the link to the main drops unexpectedly, a backup PC shows "⚠ When the main computer has stopped" at the top of the window. Make This PC the Main fires the cues from this PC's keyboard; when the old main comes back, it only receives. Return to Main gives the role back (as on the Mac).

### The iPhone remote (TwinKeys Remote) on Windows

1. In Settings > iPhone Remote, turn on "Allow TwinKeys Remote to connect" (off at first). A pairing code is needed.
2. When Windows Firewall asks, allow it on private networks (TCP port 47803, or another port if that one is taken).
3. Choose this PC in TwinKeys Remote on the iPhone. The PC's window shows "… asks to control Live through TwinKeys (code 1234)"; click Review… and Allow only if the iPhone shows the same 4 digits. TwinKeys never opens a window over Live by itself, and the question ends after 60 seconds.
4. Allowed devices are listed in Settings > iPhone Remote; Remove takes one off at any time.

Actions from the iPhone run on this PC's Live and are forwarded to the backup (Mac or PC). **Not yet tried with a real iPhone and a real Windows PC.**

### Keys and shortcuts on Windows

- Cue keys are matched by **key position** (the same place on a JIS or US keyboard is the same cue). The defaults are ↑ ↓ ← → Space Enter Esc.
- "Keep cue keys from other apps (recommended)" needs no special permission, but **it does not work while an app running as administrator is in front**. Start Live as usual.
- While you type in a TwinKeys text box or dialog, keys go there (as on the Mac).
- Ctrl+K connect / disconnect, Ctrl+Shift+K connect by IP address, Ctrl+, settings, F1 this help. **Ctrl+Alt+K** (key capture on/off) and **Ctrl+Alt+P** (All Notes Off) work whichever app is in front.
- Closing the window keeps TwinKeys running in the notification area (system tray). To quit, right-click its icon > Quit TwinKeys.

### Files on Windows

- Settings: `%LOCALAPPDATA%\TwinKeys\settings.json`
- Pairing code: `%LOCALAPPDATA%\TwinKeys\pairing.dat` (encrypted, readable only by your Windows user)
- Logs: `%LOCALAPPDATA%\TwinKeys\Logs\` (open from Settings > General)
- TwinKeysBridge: the `TwinKeysBridge` folder inside the app (Install into Live copies it to the User Library)

## Credits

Shogo Kajiyama / SEVENTHWELL · MIT License
