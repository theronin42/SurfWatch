; =====================================================================
;  SURFWATCH - NOAA tide station list (for TideStation=auto)
;  https://api.tidesandcurrents.noaa.gov/mdapi  -  public domain
;
;  Every station with tide predictions and its position. Downloaded
;  once and reused for 30 days; the script picks the nearest station.
;  The including block needs a Script measure named MeasureScript with
;  OnStations() and OnStationsError() functions.
; =====================================================================

[MeasureStations]
Measure=WebParser
URL=about:blank
Disabled=1
UpdateRate=999999999
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnStations()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnStationsError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnStationsError()"]
