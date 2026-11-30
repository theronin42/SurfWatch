; =====================================================================
;  SURFWATCH - Surf break names (OpenStreetMap, via the Overpass API)
;  https://overpass-api.de  -  data (c) OpenStreetMap contributors,
;  ODbL 1.0
;
;  Looks for named surf spots (tagged sport=surfing) near the beach,
;  only when SpotName is empty. One request per spot, saved for 90 days.
;  The including block needs a Script measure named MeasureScript with
;  OnBreaks() and OnBreaksError() functions.
; =====================================================================

[MeasureBreaks]
Measure=WebParser
URL=about:blank
Disabled=1
UpdateRate=999999999
UserAgent=SurfWatch/1.0.0 (Rainmeter surf forecast skin)
CodePage=65001
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnBreaks()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnBreaksError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnBreaksError()"]
