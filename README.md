# Smart Home

SwiftUI control panel for **Philips Hue**, **Sonos**, and **macOS Calendar** (Zoom-style meeting detection). Runs on macOS, iPhone, iPad, and visionOS targets from a single Xcode project.

**Repository:** [github.com/shanmufti/smart-home](https://github.com/shanmufti/smart-home)

## Features

- Dashboard with quick “meeting” / “daytime” scenes, Sonos transport, calendar summary, and Hue room counts
- Room list: power on/off per Hue group
- Scene browser: filter by room and recall scenes
- Optional automation: about one minute before the next Zoom-linked calendar event, recall a configured scene and pause Sonos

## Requirements

- Xcode 26+ (project uses Swift 6-era defaults)
- Philips Hue Bridge on your LAN (classic REST API)
- Sonos speaker with HTTP API reachable on your network
- macOS: Calendar access for the calendar you configure (sandbox entitlements included)

## Configuration

Secrets and device IDs are **not** committed. The app loads, in order:

1. `SmartHome/Secrets.plist` — create this locally (see below)
2. Otherwise `SmartHome/Secrets.example.plist` — placeholder values so the project still builds

After cloning:

```bash
cp SmartHome/Secrets.example.plist SmartHome/Secrets.plist
```

Edit `Secrets.plist` with your bridge IP, [Hue API username](https://developers.meethue.com/develop/hue-api-v2/getting-started/), room/group ID, scene IDs for your quick actions, Sonos IP, and the **exact title** of the macOS Calendar calendar that holds your work meetings.

`Secrets.plist` is listed in `.gitignore` and must not be pushed.

## Hue scene and group IDs

Use the Hue REST API or a tool like the official Hue app / debug clip to discover group and scene identifiers for `HueDefaultGroupID`, `HueStorybookSceneID`, and `HueDaytimeSceneID`.

## License

MIT — see [LICENSE](LICENSE).
