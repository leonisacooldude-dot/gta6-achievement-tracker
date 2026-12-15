# GTA VI achievement tracker

Console-style achievements for Grand Theft Auto VI on a Linux desktop: a popup when you unlock one, a
panel that slides in over the game, and a window with all 55, worth 1,000 stars.

![The window](shots/window.png)

| Panel | A category |
|---|---|
| <img src="shots/guide.png" alt="Panel" width="260"> | ![A category](shots/category.png) |

![Popup](shots/popup.png)

Having all the others unlocks the last one, with a popup of its own:

![The last popup, with a turning diamond](shots/finale.gif)

- The 28 secret achievements stay hidden until you unlock them or click one to reveal it.
- Everyone gets their own profile: a name and a photo or icon, kept on your computer. No email, no password,
  no account anywhere.
- Can take a screenshot when something unlocks, with Spectacle, grim, Flameshot or GNOME Screenshot,
  whichever you have. Off until you turn it on in the settings.
- Works offline. It never connects to anything and doesn't touch the game.
- **It can't see into the game by itself.** Tick achievements off by hand, or have something write them to
  a file (see [Automatic unlocks](#automatic-unlocks)).

## Install

You need a Wayland desktop with layer-shell (KDE Plasma, Hyprland, Sway; not GNOME),
[Quickshell](https://quickshell.org), Python 3 and PipeWire (for the sound).

```
git clone https://github.com/leonisacooldude-dot/gta6-achievement-tracker.git
cd gta6-achievement-tracker
./install.sh          # adds "GTA VI Achievements" to your app menu; --remove takes it out again
```

## Use

| Command | |
|---|---|
| `./gta-achievements` | the window |
| `./gta-achievements guide` | the panel; again to close it. Bind this to a key in your desktop's settings |
| `./gta-achievements start` | wait in the background for unlocks; run it when the game starts |
| `./gta-achievements stop` | stop waiting |
| `./gta-achievements test` | show a popup |
| `./gta-achievements finale` | show the popup for having them all |
| `./gta-achievements list` | print the list |

On a controller, the Xbox button (or PS, or home) opens and closes the panel while the app is running:
up and down move, A reveals a secret one, B closes. Until it closes, the game doesn't get the controller. It
can be turned off in the settings. Steam uses the same button for its own overlay; if both open, turn one off.

The panel's top right shows your playtime: this session, and all time for the profile in use. It counts
from `start` to `stop`, so it only knows about the game when the app is started with it. Time from before
can be read once from records other programs kept: see `history` under Settings.

The first time, you make a profile. Click your name at the bottom left to add another, switch, edit or
delete one. A photo you upload is cropped and saved as a small copy without its location or camera details.
Unlocks go to the profile in use. Profiles keep people's lists apart; they don't lock anything,
so anyone who uses your computer account can open them.

To tick one off, pick it in the window and click "I have this".

## Automatic unlocks

The tracker watches `~/.local/share/gta-achievements/unlocks.jsonl`. Add a line to it and the popup appears:

```
echo '{"slug": "whip-it-good"}' >> ~/.local/share/gta-achievements/unlocks.jsonl
```

Each line is one JSON object:

| Field | |
|---|---|
| `slug` | which achievement, from [achievements.json](app/achievements.json) |
| `id` | its Xbox number, instead of `slug` |
| `percent` | 0 to 100; below 100 shows as progress. Left out: 100 |
| `time_ms` | when, in milliseconds since 1970. Left out: now |

`{"achievements": [...]}` holds several at once. Lines that make no sense are passed over, and something
you already have is never announced twice. While there is no profile yet, unlocks wait in the file. The
Xbox numbers 1 to 54 are built in; 15 of them were checked against the game and the rest follow from the
order. A number the tracker doesn't know shows up in the window for you to name once.

## Settings

Sound and screenshots have switches in the window (the button beside your name). Everything is in
`~/.config/gta-achievements/config.json`, and all of it is optional:

```json
{
  "sources": ["~/somewhere/unlocks.jsonl"],
  "screen": "DP-1",
  "sound": true,
  "volume": 0.6,
  "screenshots": true,
  "screenshotTool": "grim",
  "screenshotFolder": "~/Pictures/GTA VI achievements",
  "history": [{ "tsv": "~/somewhere/sessions.tsv" }, { "logs": "~/somewhere/logs/play-*.log" }]
}
```

`history` is playtime from before, read once per entry into the profile in use; time counted twice
is counted once. `tsv`: one line a session, `start<TAB>end`, times in ISO 8601, optionally followed by
`<TAB>seconds open<TAB>seconds played` (then only the played seconds count). `logs`: one file a session,
named with its start (`...YYYYMMDD-HHMMSS...`); the file's last change is taken as the end.

`screen` is where the popup and panel open. Colours are in [Theme.qml](app/Theme.qml). Profiles
and their unlocks are in `~/.local/share/gta-achievements`; delete that folder to remove everything.

## Good to know

- Tests: `python3 tests/test_tracker.py` and `python3 tests/test_pad.py`
- The icons and the sound were made for this project. Nothing here comes from the game or from Xbox.
- A fan project, not connected to Rockstar Games, Take-Two or Microsoft. The names belong to their owners.

MIT licence.
