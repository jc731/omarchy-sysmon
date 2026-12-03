# omarchy-sysmon

A small bar widget for the [Omarchy](https://omarchy.org) shell that shows RAM,
swap and CPU usage as three percentages in one box. Each number shifts from
green through yellow to red as it climbs.

![The widget in the bar](preview.png)

- Hover for used / total GiB of RAM and swap.
- Click to open btop.
- Reads `/proc/meminfo` and `/proc/stat` directly: no network access, no
  dependencies, no background process.

## Install

```bash
omarchy plugin add https://github.com/jc731/omarchy-sysmon.git --enable
```

Drag it along the bar to move it, or place it from a script:

```bash
omarchy bar move io.github.jc731.sysmon --before omarchy.bluetooth
```

## Remove

```bash
omarchy plugin remove io.github.jc731.sysmon
```

## Settings

All optional. Set them on the widget's entry in `~/.config/omarchy/shell.json`,
or with `omarchy bar set io.github.jc731.sysmon <key> <value>`.

| Key        | Default | Meaning                                         |
|------------|---------|-------------------------------------------------|
| `interval` | `2`     | Seconds between samples                         |
| `okAt`     | `40`    | Percent at or below which a number is green     |
| `warnAt`   | `70`    | Percent at which it is fully yellow             |
| `critAt`   | `90`    | Percent at or above which it is fully red       |

## Notes

- RAM is `MemTotal - MemAvailable`, so cache that the kernel can reclaim does
  not count as used. Swap shows 0% on a machine without any.
- CPU is the busy share across all cores since the previous sample.
- The icons need a Nerd Font and the click action needs btop. Omarchy ships
  both by default; there are no other dependencies.
- If an edit to the plugin does not show up, run `omarchy restart shell`.

## License

MIT
