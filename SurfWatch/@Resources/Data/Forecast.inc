; =====================================================================
;  SURFWATCH - Weather forecast (Open-Meteo Forecast API)
;  https://open-meteo.com  -  data licensed CC BY 4.0
;
;  Current temperature and conditions, plus daily conditions and
;  high / low temperatures for 5 days, at the Weather block's location.
;
;  The including block needs a Script measure named MeasureScript
;  with OnForecast() and OnForecastError() functions.
; =====================================================================

[MeasureForecast]
Measure=WebParser
URL=about:blank
Disabled=1
UpdateRate=999999999
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnForecast()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnForecastError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnForecastError()"]
