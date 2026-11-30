# Bar module styles

Module faces can resolve per-module colours from `bar.moduleStyles` in `settings.json`.

## Schema

```json
{
  "bar": {
    "moduleStyles": {
      "kb": {
        "background": "#78966C",
        "foreground": "#101713",
        "accent": "#B6AD7A",
        "hoverBackground": "#86A579",
        "activeBackground": "#67835C",
        "radius": 10
      }
    }
  }
}
```

Roles: `background`, `foreground`, `accent`, `border`, `hoverBackground`, `hoverForeground`,
`activeBackground`, `activeForeground`, and `radius` (integer 0-32). Invalid values are ignored.

## Resolution

1. Explicit state role (`hoverBackground`, `activeBackground`, …).
2. Base role (`background`, `foreground`, …).
3. The face's existing `ThemeBackend` expression.

Without a `moduleStyles` entry, rendering is unchanged. The global palette is never mutated and no
value crosses module boundaries.

Faces call:

```qml
root.styleColor("background", <legacy expression>)
root.styleColorFor("foreground", isActive ? "active" : "base", <legacy expression>)
root.styleFace("accent", isActive, <active expression>, <inactive expression>)
root.styleValue("radius", <legacy value>)
```

`BarFaceBase.styleResolverVersion` is `1` when the contract is available.

## Adoption matrix

| Module | Roles consumed today | Notes |
|---|---|---|
| `kb` | background, foreground | both pill variants |
| `wifi` | background, foreground, accent | active/inactive |
| `bt` | background, foreground, accent | on/off |
| `vol` | background, foreground, accent | active/idle |
| `bat` | background | battery level colours stay semantic |
| `sysmon` | accent | gauges inherit |
| `left` | background, accent | menu buttons |
| `weather` | accent | icon |
| `tray` | accent | icon tint |
| `timedate` | accent | pill variant only |
| `media` | background | button fill |
| `workspaces` | background | pills variant only |
| `focus`, `vis`, `info` | none | no conventional face roles |

Roles listed in the schema but not consumed by a face have no runtime effect; Studio must gate controls
per module. Border, radius, hover/active foreground and the non-pill workspaces/timedate faces are not
adopted yet and must be reported as unsupported until they are.

## Tests

```sh
qmltestrunner -input tests/module-style -platform offscreen
```
