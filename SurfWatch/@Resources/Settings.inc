; =====================================================================
;  SURFWATCH - Settings
;  Every SurfWatch option lives in this file.
;
;  After saving, right-click a SurfWatch block and choose
;  "Refresh skin" (or use Rainmeter's "Refresh all").
;
;  The right-click menu is a shortcut: its choices (lock, size, days,
;  summary view, map) are written into this file, so it always shows
;  the current settings.
; =====================================================================

[Variables]

; =====================================================================
;  1. SURF SPOT (Surf block)
;
;  Changing spots? Paste the new coordinates and refresh. SurfWatch works
;  out the rest: the spot's name, which way the beach faces, and the
;  nearest NOAA tide station. To check what it picked, hover over the
;  spot name at the top of the Surf block. To override any of them, type
;  your own value in place of "auto" (or the empty name).
; =====================================================================
; The beach, in decimal degrees. In Google Maps, right-click the sand
; at your break and click the numbers at the top of the menu to copy
; them; paste the first into Latitude, the second into Longitude.
; Full precision is fine. South latitudes and west longitudes are
; negative. The forecast reads the nearest ocean point automatically,
; and the map marker sits here.
Latitude=33.65497278579398
Longitude=-118.00354473487083

; Name shown at the top of the block. Leave it empty to use the name of
; the nearest surf break on OpenStreetMap, or if none is listed, the
; nearest place. Type a name to use your own.
SpotName=

; Compass direction the beach faces, looking straight out to sea.
; Used for the nearshore energy estimate and the wind labels (offshore,
; onshore, cross).
;   auto  estimated from the coastline: usually within about 15 degrees
;         on a straight beach, less exact at points and in coves
;   0-359 your own value:
;     N    0      E   90      S  180      W  270
;     NE  45      SE 135      SW 225      NW 315
BeachFacing=auto

; NOAA tide station (US coasts and territories).
;   auto   the nearest suitable station with tide predictions, within
;          100 km (stations inside river mouths and back bays are
;          skipped); farther than that (e.g. outside the US), modeled tides
;   number a station ID of your choice, from
;          https://tidesandcurrents.noaa.gov/map/ (search a town, then
;          click a red or yellow pin; teal pins are currents, not tides)
;   empty  modeled tides from a global ocean model: rising and falling
;          are reliable, heights are approximate
TideStation=auto

; =====================================================================
;  2. WEATHER (Clock & Weather block)
; =====================================================================
; Where the forecast is read, in decimal degrees (copy them from Google
; Maps the same way as the surf spot). This can be anywhere: your town,
; or the surf spot. Leave both empty to use the surf spot's coordinates.
; The clock shows the time at this location, so set it to your town if
; you want your own time.
; Note the "Weather" in these names: a second plain "Latitude=" line
; would replace the surf spot's coordinates instead.
WeatherLatitude=33.655128429930066
WeatherLongitude=-118.00379864654325

; Name shown above the weather. Leave it empty to show the name of
; the town at those coordinates, from OpenStreetMap; type a name to use
; your own.
WeatherName=

; =====================================================================
;  3. DISPLAY (also in the right-click menu)
; =====================================================================
; The defaults (2 days, summary view, size 0.8) fit a 1080p screen with
; the Clock & Weather block stacked above. On a bigger screen, add days
; or switch to the full view from the right-click menu.

; Surf block: how many days to show (1 = today only, up to 5).
SurfDays=2

; Surf block: summary view. 1 = one row per item, key numbers only
; (primary swell, nearshore energy, wind speed and direction, water
; temperature, tide height); 0 = everything, with the tide curve.
SurfSummary=1

; Surf block: wave map under the table. 1 = show, 0 = hide.
SurfMap=1

; Surf block: size (1 = normal, 0.5 to 3) and lock (1 = can't be dragged).
SurfScale=0.8
SurfLocked=0

; Clock & Weather block: 24-hour time (1) or 12-hour with AM/PM (0),
; and the date order:
;   0 = SATURDAY, NOVEMBER 28, 2026   1 = SATURDAY, 28 NOVEMBER 2026
Clock24Hour=0
ClockDayFirst=0

; Clock & Weather block: size (1 = normal, 0.5 to 3) and lock
; (1 = can't be dragged).
ClockWeatherScale=0.8
ClockWeatherLocked=0

; =====================================================================
;  4. SESSION TIMES
; =====================================================================
; The first of the five column times, in 24-hour HH:MM format.
; The other four follow every 3 hours, which keeps the columns lined
; up with the tide curve. Allowed: 04:00 to 11:00.
; Default 07:00 gives 7AM, 10AM, 1PM, 4PM, 7PM.
SessionStart=07:00

; =====================================================================
;  5. THRESHOLDS: when values turn green (good) or red (poor)
;  Values in between keep their normal color: orange for primary data,
;  white for the rest. Only the number changes color, not its unit.
;  Feet / mph limits apply when LengthUnit=imperial, meters / km/h
;  limits when LengthUnit=metric.
; =====================================================================
; Swell height, all three swells: green above Good, red below Poor.
SwellGoodFt=5
SwellPoorFt=2
SwellGoodM=1.5
SwellPoorM=0.6

; Swell period in seconds, all three swells: green above Good, red below Poor.
PeriodGood=10
PeriodPoor=5

; Nearshore energy (kJ): green above Good, red below Poor.
; Offshore energy is shown for context and is never colored.
EnergyGood=200
EnergyPoor=100

; Wind speed: green below Good, red above Poor.
WindGoodMph=5
WindPoorMph=8
WindGoodKmh=8
WindPoorKmh=13

; Wind direction (fixed rule): OFF and GLASS are green, ON is red, and
; CROSS-OFF, CROSS and CROSS-ON keep their normal color.

; =====================================================================
;  6. UNITS
; =====================================================================
; imperial = feet, mph, Fahrenheit   |   metric = meters, km/h, Celsius
LengthUnit=imperial

; =====================================================================
;  7. APPEARANCE
; =====================================================================
; Fonts. Fonts placed in @Resources\Fonts load automatically.
FontHead=Inter
FontData=Inter
; Weight of the display text (spot name, clock, weekday):
; 300 = Light, 400 = Regular, 700 = Bold.
FontHeadWeight=300

; Colors as R,G,B
ColorText=255,255,255
ColorAccent=250,126,0
ColorGood=120,220,60
ColorPoor=235,50,50

; Drop-shadow strength behind text and icons (0 = off, 255 = solid).
ShadowAlpha=150

; Background panel behind each block. Opacity 0-255 (128 = 50%,
; 0 = no panel). Padding is the space between the panel edge and the
; content; Radius rounds the corners. Both in pixels before scaling.
PanelColor=0,0,0
PanelAlpha=160
PanelPadding=16
PanelRadius=24

; Map land color (R,G,B,alpha) and shoreline outline.
MapLandColor=34,34,40,255
MapCoastColor=255,255,255,150

; =====================================================================
;  8. ADVANCED
; =====================================================================
; How often to download new forecast data, in minutes (10 or more).
; Downloads are saved in @Resources\Cache and reused until then, so
; refreshing a block or changing display settings costs nothing.
RefreshMinutes=30

; Forecast point. Leave both empty (recommended): the forecast is read
; at the ocean point nearest the beach above. Set them only to read the
; forecast somewhere else, for example farther out past a reef or an
; island that blocks swell in the wave model. The map and marker stay
; on the beach.
ForecastLatitude=
ForecastLongitude=

; Map width in degrees of longitude, centered on the spot.
; Larger shows more ocean but less detail. 5 = about 460 km here.
MapSpan=5

; Map grid spacing in degrees. 0.25 matches the global wave model.
; Smaller values add points (and requests) without adding detail.
MapStep=0.25

; Map smoothing: each grid cell is drawn as this many sub-cells per
; side, blended between neighboring points. 1 = blocky, 3 = smooth.
MapSmooth=3

; How often to download new map data, in minutes (60 or more). Each
; download counts as one request per grid point against Open-Meteo's
; free allowance, so 180 or more is recommended.
MapRefreshMinutes=180

; First-run setup. On its first start, the Surf block opens the Clock &
; Weather block and stacks both in the top-right corner of the main
; screen, then sets this to 1 so it never moves them again. Set it back
; to 0 and refresh the Surf block to redo the arrangement.
SetupDone=0

