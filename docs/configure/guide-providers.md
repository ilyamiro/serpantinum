# Guide page providers

Guide can load additional pages from an optional local provider file:

```
$XDG_CONFIG_HOME/serpantinum/guide-tabs.json
```

The file is data only. It cannot execute code, fetch remote content, or override built-in tabs.

## Format

```json
{
  "version": 1,
  "tabs": [
    {
      "id": "Studio",
      "key": "studio",
      "name": "Studio",
      "icon": "󰏘",
      "file": "file:///home/user/.local/share/example/qml/ExampleTab.qml"
    }
  ]
}
```

## Placement

An entry may declare an optional `parent` equal to an existing built-in tab key. The entry is then
appended to that tab's subtabs instead of the top level:

```json
{ "id": "StudioAppearance", "key": "studio_appearance", "name": "Appearance",
  "parent": "bar", "file": "file:///…/StudioFallback.qml" }
```

Unknown parents are skipped. A parent without subtabs is skipped. Keys are checked globally, so a
subtab cannot duplicate a top-level tab or another subtab.

## Validation

- The file is ignored when missing, larger than 32 KiB, or `version` is not `1`.
- At most 16 entries are considered.
- `id` and `key` must match `^[A-Za-z][A-Za-z0-9_-]{0,31}$`.
- `name` must be 1 to 64 characters without control characters.
- `file` must be an absolute `file:///` URL.
- `parent`, when present, must be a built-in tab key with subtabs; it never creates a tab.
- Duplicate keys are skipped; built-in tabs always win.
- Malformed files leave the sidebar unchanged.

Only load QML from a location you trust. A provider entry has the same trust level as your own
configuration: Guide will instantiate the referenced component.

## Deep links

Provider tabs participate in the normal tab workflow, so they can be opened with:

```sh
settings.sh studio
```
