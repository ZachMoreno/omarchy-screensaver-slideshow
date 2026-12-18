# omarchy-screensaver-slideshow

A screensaver for [Omarchy](https://omarchy.org) that works like a phone's lock screen. It
crossfades through your current theme's backgrounds with a slow zoom, and shows:

- a large clock with seconds
- the date
- the current temperature with a weather icon
- your recent notifications as cards above the clock

Colors and font come from your Omarchy theme and font, so it matches whatever theme you switch
to. It's a single [Quickshell](https://quickshell.org) QML file, so it's easy to tweak.

![The screensaver showing a launch pad at sunset, two notification cards, the time 9:56:55 PM, the date and 42°F](screenshots/screensaver.jpg)

## Install

```bash
git clone https://github.com/ZachMoreno/omarchy-screensaver-slideshow
cd omarchy-screensaver-slideshow
./install.sh
```

Then preview it with `omarchy-screensaver-slideshow`. It also starts on its own when your
machine idles (after `idle.screensaver` seconds in `~/.config/omarchy/shell.json`), and from
**Menu → System → Screensaver**.

Any key, click, scroll or real mouse movement closes it, and so does the screen locking.

### What the installer does

1. Copies the launcher to `~/.local/bin/omarchy-screensaver-slideshow` and the screensaver to
   `~/.config/omarchy/screensaver/slideshow/shell.qml`. If you already have a `shell.qml`
   there, it's kept so your tweaks survive a reinstall. `./install.sh --force` replaces it.
2. Runs `omarchy plugin clone omarchy.idle` (unless you already have a clone) and changes two
   lines in the clone. One makes the idle timeout launch the slideshow; the other lets the idle
   service close it when you come back.
3. Points the Screensaver item in the Omarchy menu at the slideshow, in
   `~/.config/omarchy/extensions/omarchy-menu.jsonc`.
4. Restarts the Omarchy shell so the idle service change takes effect.

Because the idle service is your own clone from then on, Omarchy updates to the built-in idle
service won't reach it. To pick them up, run `./uninstall.sh`, then `./install.sh` again.

### Uninstall

```bash
./uninstall.sh          # keeps your shell.qml
./uninstall.sh --purge  # removes it too
```

This puts Omarchy's stock screensaver back. If the installer created the idle service clone,
the clone is removed. If you already had one, only the two changed lines are put back.

## Customize

Open `~/.config/omarchy/screensaver/slideshow/shell.qml`. All the settings are in the
**Rice knobs** block at the top:

| Knob | Default | What it does |
|---|---|---|
| `slideSeconds` | `12` | How long each background shows |
| `fadeMs` | `2500` | Crossfade length |
| `zoom` | `1.12` | Ken Burns zoom at the end of a slide (`1.0` turns it off) |
| `shuffle` | `true` | Random order instead of folder order |
| `dim` | `0.25` | Darkens the images (0 to 1) |
| `clockFormat` | `"h:mm"` | Qt time format; `"HH:mm"` for 24-hour |
| `showSeconds`, `showAmPm` | `true` | Seconds and AM/PM beside the clock |
| `dateFormat` | `"dddd, MMMM d"` | Qt date format |
| `clockSize`, `margin` | `150`, `90` | Pixels at 1080p; scaled to each screen |
| `clockCorner` | `"bottom-left"` | Also `bottom-right`, `top-left`, `top-right`, `center` |
| `showWeather` | `true` | Temperature with an icon |
| `weatherRefreshMinutes` | `15` | How often the weather updates |
| `showNotifications` | `true` | Notification cards |
| `showNotificationBody` | `true` | Set to `false` to show only the title, for privacy |
| `maxNotifications` | `4` | Most cards shown at once |
| `notificationLookbackMinutes` | `10` | Also shows notifications from shortly before it started |
| `cardWidth` | `460` | Card width in pixels at 1080p |

Run `omarchy-screensaver-slideshow` to see your changes.

## Where things come from

- **Backgrounds:** the current theme's `backgrounds/` folder plus any you added in
  `~/.config/omarchy/backgrounds/<theme>/`. Videos are skipped.
- **Colors and font:** the current theme's `colors.toml` (`foreground`, `accent`, `muted`,
  `background`) and `omarchy font current`.
- **Weather:** the same sources as Omarchy's bar weather widget. It uses the place you pinned in
  the widget's settings (`~/.config/omarchy/weather.json`), or a location detected by
  `geo.omarchy.org` if you haven't pinned one, then gets the current conditions from
  [Open-Meteo](https://open-meteo.com). Celsius or Fahrenheit is chosen the same way the widget
  does it, and the icons are the widget's own.
- **Notifications:** read from the Omarchy shell's `~/.local/state/omarchy/notifications/`
  (`live.json` and `history.json`) and updated as new ones arrive. Repeats are folded into one
  card with a count.

## Notes

- Notifications are visible on screen until the lock kicks in. If others can see your screen,
  set `showNotificationBody: false`, or lower `idle.lock` in `shell.json`.
- The weather icon helpers are imported from
  `/usr/share/omarchy/shell/plugins/panels/weather/Model.js`. If an Omarchy update moves that
  file, the screensaver won't start. Please open an issue if that happens.
- Tested on Omarchy with Quickshell 0.3.2.

## License

[MIT](LICENSE)
