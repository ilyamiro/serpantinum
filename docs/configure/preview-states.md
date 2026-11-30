# Preview states

Faces can render synthetic states without touching live services.

```qml
// BarFaceBase
property var previewState: null          // { muted: true, volume: 40, ... }
property bool previewHovered: false
property bool previewActive: false
```

Faces read `previewValue("field", fallback)`; a missing field falls back to the existing live or demo value.
`previewHovered`/`previewActive` force the corresponding presentation without input events.

Adopted fields: Wi-Fi (`enabled`, `ssid`, `status`, `icon`), volume (`volume`, `muted`), battery
(`percent`, `charging`), keyboard (`layout`). Hover is adopted for Wi-Fi and keyboard text. Active is
adopted for Wi-Fi.

Preview mode is read-only: no service setters are called, and no configuration is written. Unsupported
modules keep their live values and must be labelled as live.
