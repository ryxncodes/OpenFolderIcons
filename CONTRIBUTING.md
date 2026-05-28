# Contributing

Open Folder Icons is intentionally data-driven. Most improvements should start in `Sources/FolderIconCore/Resources/icon-rules.json`.

Good rule changes:

- add common folder names people actually use
- keep category keywords specific enough to avoid surprising matches
- prefer recognizable SF Symbols over clever but ambiguous ones
- keep palettes bright enough to distinguish folders in Finder

Before opening a pull request:

```sh
swift test
Scripts/package-app.sh
```

Please avoid adding network services, telemetry, or closed icon assets. The app should remain offline-first and easy to audit.
