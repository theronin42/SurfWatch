; =====================================================================
;  SURFWATCH - Nearest place name (OpenStreetMap Nominatim)
;  https://nominatim.openstreetmap.org  -  data (c) OpenStreetMap
;  contributors, ODbL 1.0
;
;  Looks up the place nearest the spot's coordinates once, then reuses
;  the saved answer until the coordinates change (or after 90 days).
;  Nominatim's usage policy asks apps to identify themselves and to
;  make no more than one request per second; SurfWatch makes one
;  request per spot.
;
;  The including block needs a Script measure named MeasureScript
;  with OnPlace() and OnPlaceError() functions.
; =====================================================================

[MeasurePlace]
Measure=WebParser
URL=about:blank
Disabled=1
UpdateRate=999999999
UserAgent=SurfWatch/1.0.0 (Rainmeter surf forecast skin)
CodePage=65001
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnPlace()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnPlaceError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnPlaceError()"]
