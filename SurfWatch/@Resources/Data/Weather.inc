; =====================================================================
;  SURFWATCH - Weather data (Open-Meteo Forecast API)
;  https://open-meteo.com  -  data licensed CC BY 4.0
;
;  Hourly wind (speed in km/h, direction), air temperature (Celsius)
;  and daily sunrise/sunset for 5 days. The script converts to mph and
;  Fahrenheit when LengthUnit=imperial.
;
;  The including block needs a Script measure named MeasureScript
;  with OnWeather() and OnWeatherError() functions.
; =====================================================================

[MeasureWeather]
Measure=WebParser
; The script sets the address and starts each download; it saves the
; result in @Resources\Cache and reuses it while fresh. Downloading never
; happens on Rainmeter's own timer.
URL=about:blank
Disabled=1
UpdateRate=999999999
; Capture the whole response; Lua does the parsing.
RegExp=(?s)^(.*)$
FinishAction=[!CommandMeasure MeasureScript "OnWeather()"]
OnConnectErrorAction=[!CommandMeasure MeasureScript "OnWeatherError()"]
OnRegExpErrorAction=[!CommandMeasure MeasureScript "OnWeatherError()"]
