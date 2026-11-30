# SurfWatch

![SurfWatch](images/title-image.png)

A Rainmeter skin for surfers: swell, wind, tide and a wave map for your spot,
plus a matching Clock & Weather block. Raw open-ocean forecast data, worldwide. Free.

<p align="center">
  <a href="../../releases/latest"><b>⬇ Download SurfWatch 1.0.0</b></a>
  &nbsp;·&nbsp;
  <a href="https://www.deviantart.com/theronin42">DeviantArt</a>
  &nbsp;·&nbsp;
  <a href="https://ko-fi.com/hiimrob">Buy me a bar of surf wax</a>
</p>

## Screenshots

<p align="center">
  <img src="images/stack.png" alt="Clock & Weather above the Surf block in summary view" width="300">
  &nbsp;&nbsp;
  <img src="images/full-view-5-days.png" alt="Surf block in full view with five days" width="300">
</p>
<p align="center"><em>Summary view with the wave map (left) and full view with five days (right)</em></p>

<p align="center">
  <img src="images/closeup-one-day.png" alt="One forecast day close up" width="493">
</p>
<p align="center"><em>One day up close: swell, energy, wind, temperatures and the tide curve</em></p>

<p align="center">
  <img src="images/tooltip-spot-details.png" alt="Spot details tooltip" width="549">
</p>
<p align="center"><em>Hover the spot name for what SurfWatch worked out from your coordinates</em></p>

<table align="center">
  <tr>
    <td align="center"><img src="images/waialee.png" alt="Waialee, Hawaii" width="240"><br><em>Waialee, Hawaii</em></td>
    <td align="center"><img src="images/teahupoo.png" alt="Teahupo'o, Tahiti" width="240"><br><em>Teahupo'o, Tahiti</em></td>
    <td align="center"><img src="images/kirra.png" alt="Kirra, Australia" width="240"><br><em>Kirra, Australia</em></td>
  </tr>
</table>
<p align="center"><em>Any spot in the world, in the beach's local time</em></p>

## Features

**Surf block**
- Conditions now: primary swell, nearshore energy, wind, tide and water temperature
- A forecast for up to five days at five session times: swell height, direction and
  period; energy; wind with an offshore/onshore label; tide curve; water and air temperature
- Green and red highlights for good and poor conditions, with thresholds you can adjust
- Moon phase, sunrise and sunset, and a wave height map around your spot
- A compact summary view for smaller screens

**Clock & Weather block**
- Time and date for your weather location
- Current conditions and a 5-day forecast

Paste in your break's coordinates and SurfWatch works out the rest: the spot name,
the direction the beach faces and the nearest NOAA tide station.

## Install

1. Install [Rainmeter](https://www.rainmeter.net) 4.5 or later (Windows).
2. Download **SurfWatch-1.0.0.rmskin** from the [Releases](../../releases/latest) page.
3. Double-click it and click **Install**. Both blocks appear in the top-right corner.
4. Right-click either block and choose **Edit settings** to set your spot.

Setup, settings and data notes are in [SurfWatch/README.md](SurfWatch/README.md).
Credits are in [SurfWatch/CREDITS.md](SurfWatch/CREDITS.md).

## Good to know

- Swell heights are open-ocean values from a global wave model, not breaking-wave
  height at the beach. Spots sheltered by islands, reefs or points read higher than
  what actually breaks.
- Nearshore energy is SurfWatch's own estimate; compare it with its own readings
  over time, not with other forecast sites.
- Tides come from NOAA stations on US coasts; elsewhere from a global ocean model.
- All times are the beach's local time.
- SurfWatch is a free hobby project, not a safety tool. Always check conditions at
  the beach before you paddle out.

## Feedback

Found a bug or have an idea? Open an [issue](../../issues).

## License

CC BY-NC-SA 4.0. See [LICENSE.md](LICENSE.md). Icons, the Inter font and the data
sources keep their own terms.
