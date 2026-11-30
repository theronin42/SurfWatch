; =====================================================================
;  SURFWATCH - Marine data (Open-Meteo Marine API)
;  https://open-meteo.com  -  data licensed CC BY 4.0
;
;  Hourly for 5 days: primary and secondary swell, wind
;  waves (height, period, direction), water temperature, and modeled
;  sea level (used for tides when no NOAA station is set).
;
;  The including block needs a Script measure named MeasureScript
;  with OnMarine() and OnMarineError() functions.
; =====================================================================

[MeasureMarine]
Measure=WebParser
; The script sets the address and starts each download; it saves the
; result in @Resources\Cache and reuses it while fresh. Downloading never
; happens on Rainmeter's own timer.
URL=about:blank
Disabled=1
UpdateRate=999999999
; Capture the whole response; Lua does the parsing.
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnMarine()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnMarineError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnMarineError()"]
