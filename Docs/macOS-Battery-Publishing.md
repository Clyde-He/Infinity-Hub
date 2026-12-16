# macOS Accessory Battery Publishing

## Purpose

Infinity Hub publishes device-reported values to macOS so the native
Batteries widget can show Mouse and Receiver/Base independently for both the
AM Infinity .97 and original AM Infinity 8K profiles.

The app currently uses the following IOKit power-source symbols:

```text
IOPSCreatePowerSource
IOPSSetPowerSourceDetails
IOPSReleasePowerSource
```

The created sources are process-owned. When the app exits or releases them,
the accessory entries disappear from macOS. Start at Login is therefore a
user-controlled convenience, not merely an app preference.

## Published dictionary

The `.97` sources publish:

| Key | Mouse | Base |
| --- | --- | --- |
| `Name` | `AM Infinity .97` | `AM Infinity .97 Base` |
| `Type` | `Accessory Source` | `Accessory Source` |
| `Transport Type` | `USB` | `USB` |
| `Current Capacity` | reported percentage | reported percentage |
| `Max Capacity` | `100` | `100` |
| `Is Present` | parsed exists/availability | parsed exists/availability |
| `Is Charging` | derived from status `1` | derived from status `1` |
| `Is Charged` | status `2`, or external at 100% | same |
| `Power Source State` | AC or Battery Power | AC or Battery Power |
| `Vendor ID` | `0x0E8D` | `0x0E8D` |
| `Product ID` | `0x0880` | `0x0703` |
| `Accessory Category` | `Mouse` | `Unknown` |
| `Accessory Identifier` | stable project identifier | stable project identifier |

`Transport Type = USB` describes the Mac-facing transport. A wireless Mouse
queried through the USB receiver still reaches macOS through USB.

The original 8K sources use:

| Key | Mouse | Receiver |
| --- | --- | --- |
| `Name` | `AM Infinity 8K` | `AM Infinity 8K Receiver` |
| `Vendor ID` | `0x3151` | `0x3151` |
| `Product ID` | `0x5007` | `0x5007` |
| `Accessory Category` | `Mouse` | `Unknown` |
| `Accessory Identifier` | `angrymiao.am-infinity-8k.mouse` | `angrymiao.am-infinity-8k.receiver` |

That profile reports percentages and a Mouse online flag, but no charging
status. Its published `Is Charging` and `Is Charged` values therefore remain
false rather than being inferred from the USB connection.

## Widget icon behavior

`Accessory Category` is a hint, not a guaranteed icon selector. Mouse produces
the expected mouse presentation. Base has used a neutral `Unknown` category,
but testing showed that changing categories did not reliably force a visibly
different icon on the current macOS version.

The Batteries widget may use internal category mapping, accessory identity,
cached presentation, or other private properties. Do not make core application
behavior depend on a particular widget glyph.

## Lifetime and stale readings

The panel and Batteries widget use the same retained readings. Each Mouse or Base percentage can be kept for up to 24 hours after its last successful read. A kept reading preserves its last connection label and clears charging information. The corresponding USB-backed widget source stays present with `Is Charging = false` and `Is Charged = false`. A fresh reading immediately replaces the kept value.

- With the receiver plugged in, a missing 2.4 GHz Mouse or Base reading can be kept while the app retries. A missing wired Mouse reading can be kept while its USB cable or a receiver for its model is present.
- Unplugging a receiver clears its Base and 2.4 GHz Mouse readings on the next poll, including for the original 8K. Unplugging a wired Mouse without a receiver for its model clears its reading on the next poll. The app releases ineligible or expired widget sources.
- A Bluetooth Mouse reading can be kept in the panel without a receiver. macOS owns the native Bluetooth widget entry.
- The app saves the last percentages and timestamps. After relaunch, it waits for the first poll before restoring eligible readings and drops expired or ineligible ones.
- Quitting releases every Infinity Hub widget source. A kept source can be created again once the first poll after relaunch confirms it is eligible.

## Polling

- Startup retry: 5 seconds until the first valid Mouse value arrives
- Normal polling: 60 seconds
- Manual refresh: available in the menu-bar UI

Polling and power-source publishing are read-only with respect to the Angry
Miao device.

## API stability

These power-source creation symbols are not a polished public framework for
third-party accessory vendors. They have worked on the tested macOS version,
but a future macOS update could change symbol availability, dictionary keys,
widget filtering, or icon selection.

A production Hub should:

- isolate publishing behind a small adapter
- tolerate source creation/update failure
- keep the menu-bar UI useful even if the widget bridge breaks
- test symbol availability and OS behavior on every supported macOS release
