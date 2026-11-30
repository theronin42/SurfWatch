; =====================================================================
;  SURFWATCH - Tide data (NOAA CO-OPS, US stations)
;  https://tidesandcurrents.noaa.gov  -  public domain
;
;  Hourly tide predictions for 5 days from midnight today. The URL
;  needs today's date, so the block's script fills it in and starts
;  the download. If TideStation is empty, the script uses modeled sea
;  level from Marine.inc instead and this measure stays disabled.
;
;  The including block needs a Script measure named MeasureScript
;  with OnTides() and OnTidesError() functions.
; =====================================================================

[MeasureTides]
Measure=WebParser
; The script sets the address and starts each download; it saves the
; result in @Resources\Cache and reuses it while fresh. Downloading never
; happens on Rainmeter's own timer.
URL=about:blank
Disabled=1
UpdateRate=999999999
; Capture the whole response; Lua does the parsing.
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnTides()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnTidesError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnTidesError()"]
