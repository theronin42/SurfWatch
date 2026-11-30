-- =====================================================================
--  SURFWATCH - Weather block script
--  Downloads the forecast for the Weather location (Settings.inc) and
--  fills in conditions now and the 5-day forecast.
-- =====================================================================

local SW
local feeds = {}
local forecast, place
local version, drawn = 0, -1
local DAYS = 5

local function Var(name) return SKIN:GetVariable(name) end
local function Num(name) return tonumber(SKIN:GetVariable(name)) or 0 end
local function Metric() return Var('LengthUnit') == 'metric' end
local DEGREE = '[\\x00B0]'

-- WMO weather codes (as used by Open-Meteo): words, and which icon.
local CODES = {
	[0] = { 'CLEAR', 'clear' },
	[1] = { 'MAINLY CLEAR', 'partly' },
	[2] = { 'PARTLY CLOUDY', 'partly' },
	[3] = { 'OVERCAST', 'cloudy' },
	[45] = { 'FOG', 'fog' },
	[48] = { 'FREEZING FOG', 'fog' },
	[51] = { 'LIGHT DRIZZLE', 'drizzle' },
	[53] = { 'DRIZZLE', 'drizzle' },
	[55] = { 'HEAVY DRIZZLE', 'drizzle' },
	[56] = { 'FREEZING DRIZZLE', 'drizzle' },
	[57] = { 'FREEZING DRIZZLE', 'drizzle' },
	[61] = { 'LIGHT RAIN', 'rain' },
	[63] = { 'RAIN', 'rain' },
	[65] = { 'HEAVY RAIN', 'heavy-rain' },
	[66] = { 'FREEZING RAIN', 'rain' },
	[67] = { 'FREEZING RAIN', 'heavy-rain' },
	[71] = { 'LIGHT SNOW', 'snow' },
	[73] = { 'SNOW', 'snow' },
	[75] = { 'HEAVY SNOW', 'snow' },
	[77] = { 'SNOW GRAINS', 'snow' },
	[80] = { 'SHOWERS', 'rain' },
	[81] = { 'SHOWERS', 'rain' },
	[82] = { 'HEAVY SHOWERS', 'heavy-rain' },
	[85] = { 'SNOW SHOWERS', 'snow' },
	[86] = { 'SNOW SHOWERS', 'snow' },
	[95] = { 'THUNDERSTORM', 'thunderstorm' },
	[96] = { 'THUNDERSTORM', 'thunderstorm' },
	[99] = { 'THUNDERSTORM', 'thunderstorm' },
}

local function Condition(code)
	return CODES[code] or { '', 'cloudy' }
end

-- Icon file for a condition; clear and partly cloudy have day and
-- night versions.
local function IconFile(kind, isDay)
	local name
	if kind == 'clear' then
		name = isDay and 'clear-day' or 'clear-night'
	elseif kind == 'partly' then
		name = isDay and 'cloudy-day' or 'cloudy-night'
	else
		name = kind
	end
	return Var('@') .. 'Images\\Weather\\weather-' .. name .. '.png'
end

local function SetIcon(meter, file)
	SKIN:Bang('!SetOption', meter, 'ImageName', file)
	SKIN:Bang('!SetOption', meter .. 'Shadow', 'ImageName', file)
end

local function Round(v) return v and math.floor(v + 0.5) or nil end

-- ---------------------------------------------------------------------
--  Feeds
-- ---------------------------------------------------------------------

local function ParseForecast(json)
	local f = {
		temp  = SW.CurrentValue(json, 'temperature_2m'),
		code  = SW.CurrentValue(json, 'weather_code'),
		isDay = SW.CurrentValue(json, 'is_day'),
		dates = SW.DailyStrings(json, 'time'),
		codes = SW.DailyArray(json, 'weather_code'),
		highs = SW.DailyArray(json, 'temperature_2m_max'),
		lows  = SW.DailyArray(json, 'temperature_2m_min'),
	}
	forecast = (f.temp and f.dates) and f or { error = SW.ApiError(json) or 'UNEXPECTED DATA' }
	version = version + 1
end

local LOCALITY = { 'city', 'town', 'village', 'hamlet', 'suburb', 'municipality', 'county', 'state' }

local function ParsePlace(json)
	local address = string.match(json, '"address"%s*:%s*(%b{})') or ''
	local name
	for _, key in ipairs(LOCALITY) do name = name or SW.JsonField(address, key) end
	place = { name = name or SW.JsonField(json, 'name') }
	version = version + 1
end

-- The weather location: WeatherLatitude / WeatherLongitude, or the
-- surf spot's coordinates when those are empty. nil if neither is a
-- valid number pair.
local function Location()
	local lat, lon = Var('WeatherLatitude') or '', Var('WeatherLongitude') or ''
	if tonumber(lat) and tonumber(lon) then return lat, lon end
	if lat == '' and lon == '' then
		lat, lon = Var('Latitude') or '', Var('Longitude') or ''
		if tonumber(lat) and tonumber(lon) then return lat, lon end
	end
	return nil
end

local function SetUpFeeds()
	local lat, lon = Location()
	if not lat then
		-- Nothing to download: say which setting to fix.
		forecast = { error = 'CHECK WEATHERLATITUDE / WEATHERLONGITUDE' }
		return
	end
	feeds.forecast = { name = 'forecast', measure = 'MeasureForecast',
		maxAge = math.max(Num('RefreshMinutes'), 10) * 60, daily = true,
		Parse = ParseForecast,
		Url = function()
			return 'https://api.open-meteo.com/v1/forecast?latitude=' .. lat .. '&longitude=' .. lon
				.. '&current=temperature_2m,weather_code,is_day'
				.. '&daily=weather_code,temperature_2m_max,temperature_2m_min'
				.. '&temperature_unit=' .. (Metric() and 'celsius' or 'fahrenheit')
				.. '&timezone=auto&forecast_days=' .. DAYS
		end }
	-- The town name, only when no name is set. Looked up once and saved.
	if (Var('WeatherName') or '') == '' then
		feeds.place = { name = 'wxplace', measure = 'MeasurePlace', maxAge = 90 * 86400,
			Parse = ParsePlace,
			Url = function()
				-- Neighborhood level: at city level some places (e.g. Kirra)
				-- come back as the state.
				return 'https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=14'
					.. '&accept-language=en&lat=' .. lat .. '&lon=' .. lon
			end }
	end
end

function OnForecast()
	local json = SKIN:GetMeasure('MeasureForecast'):GetStringValue()
	SW.FeedDone(feeds.forecast, json)
	-- With no saved copy to fall back on, show why there is no data.
	local reason = SW.ApiError(json)
	if reason and not forecast then
		forecast = { error = string.upper(reason) }
		version = version + 1
	end
end
function OnForecastError()
	SW.FeedFailed(feeds.forecast)
	if not forecast then forecast = { error = 'NO CONNECTION' } end
	version = version + 1
end
function OnPlace() SW.FeedDone(feeds.place, SKIN:GetMeasure('MeasurePlace'):GetStringValue()) end
function OnPlaceError() SW.FeedFailed(feeds.place) end

-- ---------------------------------------------------------------------
--  Drawing
-- ---------------------------------------------------------------------

local function Weekday(date)
	local y, m, d = string.match(date or '', '(%d+)-(%d+)-(%d+)')
	if not y then return '' end
	return string.upper(os.date('%A', os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })))
end

-- The clock shows the time at the weather location, so the whole block
-- agrees with itself (the forecast's TODAY is that location's today).
-- Until the forecast tells the location's UTC offset, it shows the
-- computer's time; for a weather location in the computer's own time
-- zone the two are the same.
local clockOffset
local function SetClockZone()
	if not SW.utcOffset or SW.utcOffset == clockOffset then return end
	clockOffset = SW.utcOffset
	for _, measure in ipairs({ 'MeasureTime', 'MeasureDate' }) do
		SKIN:Bang('!SetOption', measure, 'TimeZone', tostring(SW.utcOffset / 3600))
		-- The offset already includes daylight saving time.
		SKIN:Bang('!SetOption', measure, 'DaylightSavingTime', '0')
		SKIN:Bang('!UpdateMeasure', measure)
	end
end

local function Render()
	SetClockZone()
	local name = Var('WeatherName') or ''
	if name == '' then name = place and place.name or 'WEATHER' end
	SW.SetText('MeterName', name)

	if not forecast then return end
	if forecast.error then
		SW.SetText('MeterNow', forecast.error)
		return
	end
	local unit = Metric() and 'C' or 'F'
	local now = Condition(forecast.code)
	SW.SetText('MeterNow', now[1] .. '  ' .. Round(forecast.temp) .. DEGREE .. unit)
	SetIcon('MeterNowIcon', IconFile(now[2], forecast.isDay ~= 0))
	SKIN:Bang('!SetOption', 'MeterNow', 'ToolTipText', 'Updated ' .. os.date('%I:%M %p', feeds.forecast.fetchedAt or os.time()):gsub('^0', ''))

	local today = SW.Today()
	for d = 1, DAYS do
		local date = forecast.dates[d]
		local isToday = date == today
		SW.SetText('MeterDay' .. d, isToday and 'TODAY' or string.sub(Weekday(date), 1, 3))
		SW.SetColor('MeterDay' .. d, isToday and Var('ColorAccent') or Var('ColorText'))
		local code = forecast.codes and forecast.codes[d]
		if code then
			SetIcon('MeterDayIcon' .. d, IconFile(Condition(code)[2], true))
			SKIN:Bang('!SetOption', 'MeterDayIcon' .. d, 'ToolTipText', Condition(code)[1])
		end
		local hi, lo = Round(forecast.highs and forecast.highs[d]), Round(forecast.lows and forecast.lows[d])
		SW.SetText('MeterTemps' .. d, (hi and hi .. DEGREE or '--') .. ' ' .. (lo and lo .. DEGREE or '--'))
	end
end

-- Centers the icon and the text beside it, using the text's width.
local function PlaceHeader()
	local scale, pad = Num('Scale'), Num('PanelPadding')
	local icon, gap = Num('NowIconSize') * scale, Num('HeaderGap') * scale
	local textW = math.max(SKIN:GetMeter('MeterName'):GetW(), SKIN:GetMeter('MeterNow'):GetW())
	local left = pad * scale + (Num('Width') * scale - (icon + gap + textW)) / 2
	SKIN:Bang('!SetOption', 'MeterNowIcon', 'X', left)
	SKIN:Bang('!SetOption', 'MeterNowIconShadow', 'X', left + 1)
	SKIN:Bang('!SetOption', 'MeterName', 'X', left + icon + gap)
	SKIN:Bang('!SetOption', 'MeterNow', 'X', left + icon + gap)
end

-- ---------------------------------------------------------------------
--  Life cycle
-- ---------------------------------------------------------------------

function Initialize()
	SW = dofile(Var('@') .. 'Scripts\\Common.lua')
	SetUpFeeds()
	Render()
	for _, feed in pairs(feeds) do SW.FeedStart(feed) end
end

function Update()
	for _, feed in pairs(feeds) do SW.FeedTick(feed) end
	-- Redraw on new data, and at midnight (TODAY moves on).
	local key = version .. SW.Today()
	if key ~= drawn then
		Render()
		drawn = key
	end
	PlaceHeader()
	return ''
end
