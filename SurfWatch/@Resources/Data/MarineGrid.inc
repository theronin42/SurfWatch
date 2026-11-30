; =====================================================================
;  SURFWATCH - Marine grid data (Open-Meteo Marine API)
;  https://open-meteo.com  -  data licensed CC BY 4.0
;
;  Current wave height and direction for a grid of points around the
;  spot, in one multi-location request. The coordinate lists are long
;  and depend on settings, so the block's script builds the URL and
;  starts the download.
;
;  The including block needs a Script measure named MeasureMapScript
;  with OnGrid() and OnGridError() functions.
; =====================================================================

[MeasureGrid]
Measure=WebParser
; The script sets the address and starts each download; it saves the
; result in @Resources\Cache and reuses it while fresh. Downloading never
; happens on Rainmeter's own timer.
URL=about:blank
Disabled=1
UpdateRate=999999999
; Capture the whole response; Lua does the parsing.
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureMapScript "OnGrid()"]
OnConnectErrorAction=[!CommandMeasure MeasureMapScript "OnGridError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureMapScript "OnGridError()"]
