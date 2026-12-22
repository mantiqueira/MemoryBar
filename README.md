<img src="docs/icon.png" width="96" alt="">

# MemoryBar

A quiet macOS menu bar app that shows how much memory your Mac is using, how much swap it has written, and which apps are using the most.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/calm-dark.png">
  <img src="docs/calm-light.png" width="320" alt="MemoryBar panel showing memory in use, swap, and the top apps">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/critical-dark.png">
  <img src="docs/critical-light.png" width="320" alt="MemoryBar panel when memory is full, with a red dot and a red bar">
</picture>

The menu bar shows the percentage of memory in use. The panel stays neutral, and color appears only when something needs attention.

## Install

You need macOS 14 or later, on Apple silicon or Intel.

1. Download [MemoryBar.zip](https://github.com/mantiqueira/MemoryBar/releases/latest/download/MemoryBar.zip) and unzip it.
2. Move **MemoryBar** to your Applications folder and open it.
3. macOS says it cannot verify the app. Click **Done**.
4. Open **System Settings > Privacy & Security**, scroll down to Security and click **Open Anyway**.

macOS asks this only the first time. It happens because the app is not notarized by Apple, which requires a paid developer account. If you prefer not to bypass the warning, build it yourself (see [Development](#development)).

MemoryBar appears in the menu bar, not in the Dock. It starts with your Mac. To turn that off, open the panel, click the three dots and choose **Open at Login**.

## Close an app

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/quit-dark.png">
  <img src="docs/quit-light.png" width="320" alt="A highlighted row with a Close button">
</picture>

Hover over an app and click **Close**. The app is asked to quit normally, so it can save your work, and then leaves the list. If it is still open after a few seconds, the row offers **Force Quit**, which closes it immediately and loses unsaved changes. You can also right-click a row to choose either one.

## What the numbers mean

- **Memory** uses the same formula as Activity Monitor: app memory, wired memory and compressed memory.
- **Swap** is memory written to disk. It is medium from one eighth of your memory and high from one third. On a Mac with 18 GB, that is 2.3 GB and 6 GB. You can change these limits in `SystemMemory.swift`.
- **Status** follows the memory pressure reported by macOS, not the percentage. A Mac at 80% can be perfectly fine.
- **Top apps** counts each app together with its helper processes. The total can exceed your physical memory because it includes compressed and swapped memory.
- **Show All** lists everything running, including background tools that are not apps.
- **Can't be closed** groups macOS, background tools and apps that reopen by themselves. Hover over a row to see why.
- **macOS** covers only software in the folders macOS protects. Everything else appears under its own name, and a process with no readable path appears as "Unidentified". The number is an estimate, because the system does not share exact figures for its own processes.
- MemoryBar is not a security tool. An unfamiliar name is not proof of a problem, and a clean list is not proof of safety.

## Good to know

- No network access and no data collection.
- Memory updates every 5 seconds. The app list updates only while the panel is open.
- To group helpers under their app, MemoryBar uses a private macOS function. If Apple removes it, helpers are matched by their file path instead. This also means the app is not suited to the Mac App Store.

## Development

You need Xcode, or its command line tools for everything except `--release`.

```bash
swift build                                                      # compile
swift test                                                       # run the tests
scripts/build.sh                                                 # build build/MemoryBar.app
scripts/build.sh --install                                       # build, copy to /Applications and open
scripts/build.sh --release                                       # pack a zip for Apple silicon and Intel
build/MemoryBar.app/Contents/MacOS/MemoryBar --print             # print current readings
build/MemoryBar.app/Contents/MacOS/MemoryBar --snapshot docs     # render the README images with sample data
```

## License

[MIT](LICENSE)
