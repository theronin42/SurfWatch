# SurfWatch

A modular Rainmeter skin for surfers: swell, wind, tide and forecast for your spot.
Each block loads separately, so you can place them anywhere on any screen.

**Status:** 1.0.0.

## Setup

Every option lives in `@Resources\Settings.inc`, in this order:

1. **Surf spot**: the beach's coordinates, which way it faces, tide station, name
2. **Weather**: the Clock & Weather block's location and name
3. **Display**: Surf block (days shown, summary view, wave map) and Clock & Weather block (12/24-hour, date order), plus each block's size and lock
4. **Session times**
5. **Thresholds**: when values turn green or red
6. **Units**
7. **Appearance**: fonts and display weight, colors, panel
8. **Advanced**: forecast point override, refresh intervals, map grid

Open it from the right-click menu (**Edit settings**), save, then choose
**Refresh skin**.

The right-click menu writes to `Settings.inc` too. If the file is open in
an editor when you use the menu, close or reload it before saving, or the
editor will write its older copy back over the menu's change. (Windows
Notepad doesn't warn you; Notepad++ and VS Code offer to reload.)

### Choosing your spot

1. In Google Maps, right-click the sand at your break and click the
   coordinates at the top of the menu to copy them. Paste them into
   `Latitude` and `Longitude`, then refresh. That's all most spots need.
2. SurfWatch works out the rest, each one overridable in `Settings.inc`:
   - **Name** (`SpotName` empty): the nearest surf break listed on
     OpenStreetMap, or the nearest place if none is listed.
   - **Beach direction** (`BeachFacing=auto`): estimated from the
     coastline; usually within about 15 degrees on a straight beach,
     less exact at points and in coves.
   - **Tide station** (`TideStation=auto`): the nearest suitable NOAA
     station with tide predictions, within 100 km, skipping stations inside
     river mouths and back bays; modeled tides beyond that.

To check what SurfWatch picked, hover over the spot name: it shows the
nearest place (e.g. "Near Pupukea, Hawaii"; if that is the wrong beach or
somewhere inland, the coordinates are off), where the name came from, the
beach direction, and the tide station with its distance. Each lookup runs
once per spot and is saved.

## Right-click menu

The menu is a shortcut: each choice is written into `Settings.inc`, so the
file always shows the current settings.

| Menu item | What it does |
|---|---|
| Lock / Unlock this block | Stops (or allows) dragging |
| Larger / Smaller / Reset size | Resizes in 10% steps (50% to 300%) |
| Edit settings | Opens `Settings.inc` |
| Days shown | Cycles 1 to 5 (Surf block) |
| Summary view | One row per item, key numbers only: primary swell, nearshore energy, wind, water temperature, tide height |
| Wave map | Shows or hides the map (Surf block) |
| 24-hour time | Switches the clock between 12- and 24-hour time (Clock & Weather block) |
| Date order | November 26 or 26 November (Clock & Weather block) |
| Buy me a bar of surf wax | Tip the author on Ko-fi (https://ko-fi.com/hiimrob) |

The block shrinks to fit when days, detail rows or the map are turned off.

Rainmeter's own **Settings** submenu still works alongside these.
**Draggable** does the same job as Lock; after a refresh, the Lock setting
in `Settings.inc` applies again. If you turn on **Click through**, the
block ignores the mouse, right-click included, so turn it off again from
Rainmeter's Manage window.

## Blocks

| Block | Shows |
|---|---|
| `Surf` | Spot name, conditions now, a forecast table for up to five days at five session times, and a wave height map |
| `ClockWeather` | Time, weekday and date; weather now and a 5-day forecast (conditions, high and low) for its own location. Same width and panel as the Surf block, so they stack |

On the first start after installing, the Surf block opens the Clock &
Weather block and stacks both in the top-right corner of the main screen.
The defaults (2 days, summary view, size 0.8) fit a 1080p screen. On a
bigger screen, right-click the Surf block to add days, switch to the full
view (with the tide curve), or make it larger.

### Surf block

The top row shows conditions **now**: primary swell, nearshore energy,
wind, tide (rising or falling) and water temperature.

The table below shows each session time. Hover any icon for a reminder
of what its rows mean.

| Icon | Rows |
|---|---|
| Wave | Primary swell (orange), then secondary (white): height, direction it comes from, period |
| Bolt | Nearshore energy estimate (orange), offshore energy (white) |
| Wind | Speed and direction it comes from; below it, wind relative to the beach |
| Ruler | Tide curve with a dot and height at each time; shaded before sunrise and after sunset |
| Thermometer | Water temperature (orange), air temperature (white) |

Next to the day: the moon phase, then sunrise and sunset times.
Times already past today are dimmed.

**Wind labels:** OFF = offshore, CROSS-OFF = cross-offshore, CROSS = cross-shore,
CROSS-ON = cross-onshore, ON = onshore, GLASS = under about 3 mph.

**Green and red:** swell height and period (all three swells), nearshore
energy and wind speed turn green when good and red when poor; the wind
direction turns green for OFF and GLASS and red for ON. Offshore energy,
tide and temperature are never colored, since what counts as good varies
too much from spot to spot. All limits are in the THRESHOLDS section near
the top of `Settings.inc`.

**Session times:** set the first time with `SessionStart` in `Settings.inc`
(04:00 to 11:00). The other four follow every 3 hours, which keeps the
columns lined up with the tide curve.

### Wave map

At the bottom of the Surf block (turn it off with `SurfMap=0` or the menu): a wave
height map around your spot, drawn from a grid of Open-Meteo marine
forecasts. Colors stretch to fit the heights on the map: deep blue is
the smallest, then white, orange and red for the largest, and the legend
shows the actual range. Arrows show the direction the swell is traveling, and the
ringed marker is your spot. Land and islands are drawn solid from
Natural Earth's coastline data, which ships with SurfWatch
(`Data\Coast.txt`). The map refreshes every `MapRefreshMinutes` (default 3 hours).

### Background panel

Each block sits on a rounded, semi-transparent panel, which keeps it
readable on busy wallpapers. Set `PanelAlpha` in `Settings.inc` (0-255;
0 = no panel), plus `PanelColor`, `PanelPadding` and `PanelRadius`.

## Data notes

Good to know before comparing SurfWatch with other forecasts:

- **Swell heights are open-ocean values,** not breaking-wave height at the
  beach. They come from a global wave model at the nearest ocean grid
  point, often several kilometers offshore, before the swell reaches the
  beach. The model is too coarse to show swell blocked by islands, so
  spots sheltered by islands, reefs or points read higher than what
  breaks; exposed beaches read closer to it.
- **Energy is SurfWatch's own estimate.** Offshore energy is the energy of
  one wave per meter of wave crest, `rho * g^2 * H^2 * T^2 / (16 * pi)`,
  summed over the swells and wind waves. Nearshore energy (est.) weights
  each swell by how directly it points at the beach, using `BeachFacing`;
  it does not model islands, reefs or sandbars. Other forecast sites
  calculate energy differently, so compare SurfWatch's numbers with its own
  readings over time rather than with other sites.
- **Tides come from NOAA in the US:** predictions from the nearest station,
  or the one in `TideStation` (US coasts and territories). Some stations
  ("subordinate" stations) publish only high and low tide times; SurfWatch
  draws the hourly curve between them itself. With no station nearby,
  tides come from a global ocean model: rising and falling are reliable,
  heights are approximate. Hovering over the spot name shows which applies.
- **Wind, temperatures, sunrise and sunset:** Open-Meteo forecasts,
  worldwide.
- **Times are the beach's local time.** The forecast times, TODAY, the
  dimmed past times and the NOW row all follow the clock at the beach, so
  a spot on the other side of the world shows its own day. Likewise, the
  Clock & Weather block's clock shows the time at its weather location
  (your own time when that location is your town).
- **SurfWatch is a free hobby project, not a safety tool.** Always check
  conditions at the beach before you paddle out.

## Data cache

SurfWatch saves each download in `@Resources\Cache\` (one small file per
data source) and reuses it while it is fresh: forecasts for
`RefreshMinutes` (default 30), the map for `MapRefreshMinutes` (default
180). Refreshing a block, using the right-click menu or editing display
settings costs no downloads. Changing the spot or units downloads fresh
data automatically, and forecast data is always re-downloaded after
midnight. The files stay inside the skin folder, hold only forecast data,
and are overwritten rather than added to. Deleting them is harmless.

## Folder structure

```
SurfWatch\
  @Resources\
    Settings.inc   User settings (the only file most people edit)
    Common.inc     Shared right-click menu, per-block lock and size controls
    Styles.inc     Shared fonts, colors and shadows
    Data\          One file per data source; blocks include only what they need
      Marine.inc     Open-Meteo marine (swell, sea level)
      Weather.inc    Open-Meteo forecast (wind, sunrise, sunset)
      Tides.inc      NOAA tide predictions
      MarineGrid.inc Open-Meteo marine data for the map grid
      Forecast.inc   Open-Meteo forecast for the Clock & Weather block
      Place.inc      Place names (OpenStreetMap Nominatim)
      Breaks.inc     Surf break names (OpenStreetMap Overpass)
      Stations.inc   NOAA tide station list (for TideStation=auto)
      Coast.txt      World coastline for the map (Natural Earth)
    Cache\         Saved downloads (safe to delete)
    Fonts\         Bundled fonts (loaded automatically)
    Images\        Icons and moon phases
    Scripts\       Lua scripts (Common.lua holds shared helpers)
  Surf\
    Surf.ini       Surf forecast table and wave map
  ClockWeather\
    ClockWeather.ini  Time, date and weather
```

## Code conventions

- Measures are named `Measure...`, meters `Meter...`, styles `Style...`.
- Every size, position and font size is written as `(value * #Scale#)`.
- Colors, fonts and shadow strength come only from `Settings.inc`.
- Every block includes `Common.inc` first, then only the `Data\` files it needs.
- Block files contain layout only; parsing and calculations live in `Scripts\`.

## Credits

See `CREDITS.md`.

## License

SurfWatch is licensed under Creative Commons Attribution-NonCommercial-
ShareAlike 4.0 (CC BY-NC-SA 4.0): share and adapt it freely with credit,
not for commercial use, and under the same license. To credit it, write:

> "Based on SurfWatch by Rob (theronin42), https://www.deviantart.com/theronin42,
> licensed under CC BY-NC-SA 4.0", plus a note of what you changed.

Icons, the Inter font and the data sources keep their own terms. See
LICENSE.md and CREDITS.md.
