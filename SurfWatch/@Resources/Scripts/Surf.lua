-- =====================================================================
--  SURFWATCH - Surf block script
--  Parses the marine, weather and tide feeds and fills the block:
--  current conditions, then the forecast table and tide curve.
-- =====================================================================

local SW, slots, layout
local marine, weather, tides, place
local tidesModeled = false
local feeds = {}
local lastKey, version = '', 0
local moonWidths, nowWidths = {}, ''
local NOW_GROUPS = { 'Swell', 'Energy', 'Wind', 'Temp', 'Tide' }

local COLUMNS, DAYS = 5, 5

-- Josh Mode lines for the "near ..." spot; one is picked at random
-- each time the block loads.
local JOSH_LINES = {
	'All decisions have been made for you',
	'Now with 98% less reading',
	'Executive summary for the busy surfer',
	'Thinking is no longer required',
	'Numbers have been removed for your safety',
	'Surf forecasting, minus the forecasting',
	'See a shaka, go surf. That is the whole manual',
	'Reading comprehension not required',
	'Data available upon request. Please do not request',
	'Approved for use during meetings',
}
local joshLine

-- Spot details worked out when Settings.inc says "auto" (or is empty).
local beachFacing, facingSource = 180, 'typed'
local tideStation, stationNone -- { id, name, km } once known
local breakName -- { name, km }, false when none, nil until looked up
local feedsStarted = false
local MAX_STATION_KM = 100
local BREAK_RADIUS_M = 1500

-- Swell components; the first three are shown, wind waves count
-- toward energy only.
local COMPONENTS = { 'swell_wave_', 'secondary_swell_wave_', 'wind_wave_' }

-- Meters that use StyleUnits (small units); the script sets their size.
local UNIT_METERS = { 'MeterNowSwellText', 'MeterNowEnergyText', 'MeterNowWindText',
	'MeterNowTideText', 'MeterNowTempText' }
for d = 0, DAYS - 1 do
	for _, row in ipairs({ 'Time', 'Swell1', 'Swell2', 'EnergyNear', 'EnergyOff',
		'WindSpeed', 'TideLabel', 'TideValue', 'TempWater', 'TempAir' }) do
		for c = 1, COLUMNS do table.insert(UNIT_METERS, 'Meter' .. row .. d .. '_' .. c) end
	end
end

-- ---------------------------------------------------------------------
--  Settings helpers
-- ---------------------------------------------------------------------

local function Var(name) return SKIN:GetVariable(name) end
local function Num(name) return tonumber(SKIN:GetVariable(name)) or 0 end
local function Metric() return Var('LengthUnit') == 'metric' end

local function Units()
	if Metric() then return { height = 'm', wind = 'km/h', temp = 'C' } end
	-- Feet use the full-size foot mark (U+2032) as a character reference.
	return { height = '[\\x2032]', wind = 'mph', temp = 'F' }
end

local function Colors()
	return { normal = Var('ColorAccent'), good = Var('ColorGood'), poor = Var('ColorPoor'),
		text = Var('ColorText'), dim = Var('ColorText') .. ',90' }
end

-- ---------------------------------------------------------------------
--  Life cycle
-- ---------------------------------------------------------------------

-- Hides a group of meters and parks them at the block's top-left
-- corner, so hidden meters never make the window taller than what is
-- shown (which would stop Rainmeter's "Keep on screen" from letting
-- the block move).
function HideGroup(group)
	SKIN:Bang('!HideMeterGroup', group)
	SKIN:Bang('!SetOptionGroup', group, 'X', '0')
	SKIN:Bang('!SetOptionGroup', group, 'Y', '0')
	SKIN:Bang('!UpdateMeterGroup', group)
end

-- ---------------------------------------------------------------------
--  First-run setup
-- ---------------------------------------------------------------------

-- Height of the Clock & Weather panel at size 1 (see ClockWeather.ini:
-- TempsY plus one line of text, the padding and BottomGap).
local CLOCKWEATHER_H = 242

-- On the first start after installing: opens the Clock & Weather block,
-- stacks it above this block in the top-right corner of the main
-- screen's work area (above the taskbar), and puts both on the desktop
-- (behind open windows). Then sets SetupDone=1, so it
-- never moves anything again, updates included.
function FirstRunSetup()
	if Num('SetupDone') == 1 then return end
	local root = string.match(Var('CURRENTCONFIG') or '', '^(.-)\\') or 'SurfWatch'
	local config = root .. '\\ClockWeather'
	local margin, gap = 20, 12
	local cwScale = tonumber(Var('ClockWeatherScale')) or 1
	local function Width(scale) return (Num('Width') + 2 * Num('PanelPadding')) * scale end
	local right = Num('WORKAREAX') + Num('WORKAREAWIDTH') - margin
	local top = Num('WORKAREAY') + margin
	SKIN:Bang('!ActivateConfig', config, 'ClockWeather.ini')
	SKIN:Bang('!Move', math.floor(right - Width(cwScale)), top, config)
	SKIN:Bang('!Move', math.floor(right - Width(Num('Scale'))), math.floor(top + CLOCKWEATHER_H * cwScale + gap))
	-- Both blocks sit on the desktop, behind open windows.
	SKIN:Bang('!ZPos', '-2', config)
	SKIN:Bang('!ZPos', '-2')
	SKIN:Bang('!WriteKeyValue', 'Variables', 'SetupDone', '1', Var('@') .. 'Settings.inc')
end

function Initialize()
	SW = dofile(Var('@') .. 'Scripts\\Common.lua')
	slots = SW.SessionSlots(Var('SessionStart'))

	-- Days shown and summary view: hide what is not used.
	layout = SW.Layout()
	local unused = {}
	for d = layout.days, DAYS - 1 do table.insert(unused, 'Day' .. d) end
	if layout.josh then
		-- Josh Mode: times and shakas only.
		table.insert(unused, 'NowRow')
		table.insert(unused, 'Rows')
	else
		table.insert(unused, 'JoshOnly')
		if layout.summary then
			table.insert(unused, 'Detail')
			table.insert(unused, 'Curve')
		else
			table.insert(unused, 'SummaryOnly')
		end
	end
	for _, group in ipairs(unused) do HideGroup(group) end
	-- The line under the title is Josh Mode's alone.
	if not layout.josh then
		SKIN:Bang('!HideMeter', 'MeterPlace')
		SKIN:Bang('!SetOption', 'MeterPlace', 'X', '0')
		SKIN:Bang('!SetOption', 'MeterPlace', 'Y', '0')
	end

	-- Small units, and a little extra letter spacing for data text.
	-- The inline slot used for spacing follows each meter's own slots.
	local scale = Num('Scale')
	local small = 'Size | ' .. string.format('%.1f', Num('SizeSmall') * scale)
	local spacing = 'CharacterSpacing | 0 | ' .. string.format('%.1f', Num('LetterSpacing') * scale)
	for _, meter in ipairs(UNIT_METERS) do
		SKIN:Bang('!SetOption', meter, 'InlineSetting', small)
		SKIN:Bang('!SetOption', meter, 'InlineSetting4', spacing)
	end
	-- Slot 5 patterns: the swell period (number before the final "s")
	-- and the wind direction (letters at the end).
	local period, direction = '\\d+(?=s$)', '[NSEW]+$'
	SKIN:Bang('!SetOption', 'MeterNowSwellText', 'InlinePattern5', period)
	SKIN:Bang('!SetOption', 'MeterNowWindText', 'InlinePattern5', direction)
	for d = 0, DAYS - 1 do
		for c = 1, COLUMNS do
			SKIN:Bang('!SetOption', 'MeterWindLabel' .. d .. '_' .. c, 'InlineSetting', spacing)
			for row = 1, 2 do
				SKIN:Bang('!SetOption', 'MeterSwell' .. row .. d .. '_' .. c, 'InlinePattern5', period)
			end
			SKIN:Bang('!SetOption', 'MeterWindSpeed' .. d .. '_' .. c, 'InlinePattern5', direction)
		end
		SKIN:Bang('!SetOption', 'MeterSun' .. d, 'InlineSetting2', spacing)

		-- Southern hemisphere: moon phases appear mirrored.
		if Num('Latitude') < 0 then
			SKIN:Bang('!SetOption', 'MeterMoon' .. d, 'ImageFlip', 'Horizontal')
			SKIN:Bang('!SetOption', 'MeterMoon' .. d .. 'Shadow', 'ImageFlip', 'Horizontal')
		end
	end

	-- Beach direction: a number from Settings.inc, or estimated from the
	-- coastline ("auto").
	local typed = tonumber(Var('BeachFacing'))
	if typed then
		beachFacing, facingSource = typed % 360, 'typed'
	else
		local auto = SW.FacingFromCoast(Num('Latitude'), Num('Longitude'))
		beachFacing, facingSource = auto or 180, auto and 'auto' or 'unknown'
	end

	-- Data: saved copies are reused while fresh (see Common.lua).
	-- Tides: a station ID from Settings.inc, "auto" for the nearest NOAA
	-- station, or empty for modeled tides.
	local station = string.match(Var('TideStation') or '', '^%s*(.-)%s*$')
	tidesModeled = true
	SetUpFeeds(string.lower(station) == 'auto')
	if station ~= '' and string.lower(station) ~= 'auto' then UseStation({ id = station }) end
	-- Start each feed (a copy of the list: starting one can add another).
	-- Forecasts first: their saved copies tell the beach's time zone,
	-- which the others use to judge which day they belong to.
	local list = {}
	for _, feed in pairs(feeds) do table.insert(list, feed) end
	local first = { marine = 1, weather = 2 }
	table.sort(list, function(a, b) return (first[a.name] or 9) < (first[b.name] or 9) end)
	feedsStarted = true
	for _, feed in ipairs(list) do SW.FeedStart(feed) end

	-- Title: the user's spot name, or the name found for the spot.
	RenderPlace()

	FirstRunSetup()
end

function Update()
	-- Re-download data that is old, or from before midnight.
	for _, feed in pairs(feeds) do SW.FeedTick(feed) end
	Render()
	PlaceMoon()
	PlaceNow()
	return ''
end

-- ---------------------------------------------------------------------
--  Feeds
-- ---------------------------------------------------------------------

local function Json(measure)
	return SKIN:GetMeasure(measure):GetStringValue()
end

local function HourlyUnit(json, key)
	local units = string.match(json, '"hourly_units"%s*:%s*(%b{})') or ''
	return string.match(units, '"' .. key .. '"%s*:%s*"(.-)"')
end

-- Converts a Celsius series to Fahrenheit when the user wants imperial.
local function TempSeries(json, key)
	local series = SW.HourlyArray(json, key)
	if series and not Metric() and not string.find(HourlyUnit(json, key) or '', 'F') then
		for i, v in pairs(series) do series[i] = v * 9 / 5 + 32 end
	end
	return series
end

local function ParseMarine(json)
	local parsed = { toMeters = (HourlyUnit(json, 'swell_wave_height') == 'ft') and 0.3048 or 1 }
	for _, key in ipairs(COMPONENTS) do
		parsed[key] = {
			height = SW.HourlyArray(json, key .. 'height'),
			period = SW.HourlyArray(json, key .. 'period'),
			dir    = SW.HourlyArray(json, key .. 'direction'),
		}
	end
	-- Modeled sea level, converted to feet when needed.
	local sea = SW.HourlyArray(json, 'sea_level_height_msl')
	if sea and HourlyUnit(json, 'sea_level_height_msl') == 'm' and not Metric() then
		for i, v in pairs(sea) do sea[i] = v * 3.28084 end
	end
	parsed.seaLevel = sea
	parsed.water = TempSeries(json, 'sea_surface_temperature')
	marine = parsed.swell_wave_.height and parsed or { error = 'UNEXPECTED DATA' }
	version = version + 1
end

local function ParseWeather(json)
	weather = {
		speed   = SW.HourlyArray(json, 'wind_speed_10m'),
		dir     = SW.HourlyArray(json, 'wind_direction_10m'),
		air     = TempSeries(json, 'temperature_2m'),
		sunrise = SW.DailyStrings(json, 'sunrise'),
		sunset  = SW.DailyStrings(json, 'sunset'),
	}
	version = version + 1
end

-- NOAA tides, aligned to the beach's midnight. The download is kept so
-- the hourly series can be rebuilt when the beach's date changes.
local tidesJson, tidesDay
local function ParseTides(json)
	tidesJson = json
	tides, tidesDay = SW.NoaaSeries(json, 120), SW.Today()
	version = version + 1
	-- The spot details mention whether station data has arrived.
	if RenderPlace then RenderPlace() end
end

-- ---------------------------------------------------------------------
--  Nearest place (OpenStreetMap Nominatim reverse lookup)
-- ---------------------------------------------------------------------

local LOCALITY = { 'hamlet', 'village', 'suburb', 'town', 'city', 'municipality', 'county' }

local function ParsePlace(json)
	if string.find(json, '"error"%s*:') then
		place = { none = true }
	else
		local address = string.match(json, '"address"%s*:%s*(%b{})') or ''
		-- Top-level name: the part of the response before the address.
		local top = string.match(json, '^(.-)"address"%s*:') or json
		local p = { name = SW.JsonField(top, 'name'), full = SW.JsonField(top, 'display_name'),
			road = string.match(top, '"category"%s*:%s*"highway"') ~= nil }
		for _, key in ipairs(LOCALITY) do
			p.locality = p.locality or SW.JsonField(address, key)
		end
		p.region = SW.JsonField(address, 'state') or SW.JsonField(address, 'country')
		place = (p.name or p.locality) and p or { none = true }
	end
	RenderPlace()
end

-- What SurfWatch worked out for the spot, for the "near ..." tooltip:
-- where the name, beach direction and tides come from.
local function SpotDetails()
	local lines = {}
	if (Var('SpotName') or '') ~= '' then
		table.insert(lines, 'Name: from Settings')
	elseif breakName then
		table.insert(lines, string.format('Name: surf break on OpenStreetMap, %.1f km away', breakName.km))
	elseif breakName == false then
		table.insert(lines, 'Name: nearest place (no named surf break on OpenStreetMap nearby)')
	end
	local dir = SW.Compass(beachFacing) .. ' (' .. beachFacing .. '[\\x00B0])'
	if facingSource == 'typed' then
		table.insert(lines, 'Beach faces ' .. dir .. ', from Settings')
	elseif facingSource == 'auto' then
		table.insert(lines, 'Beach faces ' .. dir .. ', estimated from the coastline')
	else
		table.insert(lines, 'Beach direction unknown (no coast found nearby): set BeachFacing')
	end
	if tideStation then
		if tideStation.km then
			table.insert(lines, string.format('Tides: NOAA %s (%s), %.1f km away', tideStation.name or 'station', tideStation.id, tideStation.km))
		else
			table.insert(lines, 'Tides: NOAA station ' .. tideStation.id .. ', from Settings')
		end
		-- Until the station's data arrives (or if it can't be had), the
		-- block shows modeled tides: say so.
		if not tides then
			table.insert(lines, '   no data from this station yet: showing modeled tides')
		end
	elseif stationNone then
		table.insert(lines, 'Tides: modeled (no NOAA station within ' .. MAX_STATION_KM .. ' km)')
	elseif feeds.stations then
		table.insert(lines, 'Tides: finding the nearest NOAA station...')
	else
		table.insert(lines, 'Tides: modeled')
	end
	return table.concat(lines, '#CRLF#')
end

-- Title (and, in Josh Mode, the line under it).
function RenderPlace()
	local spot = Var('SpotName') or ''
	local found = (breakName and breakName.name)
		or (place and not place.none and ((place.road and place.locality) or place.name or place.locality))
	SW.SetText('MeterTitle', spot ~= '' and spot or found or 'SURFWATCH')

	if layout and layout.josh then
		if not joshLine then
			math.randomseed(os.time())
			joshLine = JOSH_LINES[math.random(#JOSH_LINES)]
		end
		SW.SetText('MeterPlace', 'JOSH MODE [\\x00B7] ' .. joshLine)
		local josh = 'To bring the numbers back, click the name five times quickly. If you must.'
		SKIN:Bang('!SetOption', 'MeterPlace', 'ToolTipText', josh)
		SKIN:Bang('!SetOption', 'MeterTitle', 'ToolTipText', josh)
		return
	end

	-- Hovering over the name shows what SurfWatch found for the spot.
	local tip = SpotDetails()
	if place and not place.none then
		local parts, seen = {}, {}
		local candidates = { place.name, place.locality, place.region }
		for i = 1, 3 do
			local part = candidates[i]
			if part and not seen[part] then
				table.insert(parts, part)
				seen[part] = true
			end
		end
		if #parts > 0 then tip = 'Near ' .. table.concat(parts, ', ') .. '#CRLF#' .. tip end
	end
	SKIN:Bang('!SetOption', 'MeterTitle', 'ToolTipText', tip
		.. '#CRLF##CRLF#Place and break names [\\x00A9] OpenStreetMap contributors.')
end

-- ---------------------------------------------------------------------
--  Tide station, surf break name
-- ---------------------------------------------------------------------

local function UrlEncode(text)
	return (string.gsub(text, '[^%w%-%._~]', function(c) return string.format('%%%02X', string.byte(c)) end))
end

-- NOAA tides for a station. Hourly predictions where the station has
-- them. Subordinate stations only publish high and low tides: those are
-- fetched from the day before (so the first hours have a tide on each
-- side) and turned into an hourly curve. A station found to need
-- high/low is remembered through its saved copy.
local function TidesFeed(station)
	local saved = SW.CachedUrl('tides') or ''
	local hilo = string.find(saved, 'interval=hilo', 1, true)
		and string.find(saved, '&station=' .. station .. '&', 1, true)
	local feed
	feed = { name = 'tides', measure = 'MeasureTides', daily = true,
		maxAge = math.max(Num('RefreshMinutes'), 10) * 60,
		mode = hilo and 'hilo' or 'h',
		Parse = ParseTides,
		Url = function()
			return 'https://api.tidesandcurrents.noaa.gov/api/prod/datagetter'
				.. '?product=predictions&application=SurfWatch&datum=MLLW&format=json'
				.. '&time_zone=lst_ldt&interval=' .. feed.mode
				-- From yesterday (the computer's), so the beach's today is
				-- covered whatever its time zone; high/low reaches further
				-- so the first and last hours have a tide on each side.
				.. '&begin_date=' .. os.date('%Y%m%d', os.time() - 86400)
				.. (feed.mode == 'h' and '&range=144' or '&range=168')
				.. '&station=' .. station
				.. '&units=' .. (Metric() and 'metric' or 'english')
		end }
	return feed
end

-- Switches tides to a NOAA station ({ id, name, km }).
function UseStation(station)
	if tideStation and tideStation.id == station.id then return end
	tideStation, stationNone, tidesModeled = station, nil, false
	tides = nil
	feeds.tides = TidesFeed(station.id)
	if feedsStarted then SW.FeedStart(feeds.tides) end
	version = version + 1
end

-- NOAA's station list: picks the best station near the beach.
--   - Stations NOAA marks "(inside)" (river mouths, back bays) are
--     skipped: their tides are muted and late compared with the beach.
--   - Full-prediction ("harmonic") stations are preferred over
--     high/low-only ("subordinate") ones, many of which sit in bays: a
--     subordinate station counts as twice as far away, so it wins only
--     when it is less than half the distance of the nearest harmonic one.
local SUBORDINATE_WEIGHT = 2
function ParseStations(json)
	local list = string.match(json, '"stations"%s*:%s*(%b[])')
	if not list then return end
	local lat, lon = Num('Latitude'), Num('Longitude')
	local best
	for item in string.gmatch(list, '%b{}') do
		-- Only the station's own fields, not those of nested objects.
		local top = string.gsub(string.gsub(string.sub(item, 2, -2), '%b{}', ''), '%b[]', '')
		local id = string.match(top, '"id"%s*:%s*"([^"]+)"')
		local sLat = tonumber(string.match(top, '"lat"%s*:%s*"?([%-%d%.]+)'))
		local sLon = tonumber(string.match(top, '"lng"%s*:%s*"?([%-%d%.]+)'))
		local name = string.lower(string.match(top, '"name"%s*:%s*"([^"]*)"') or '')
		local subordinate = string.match(top, '"type"%s*:%s*"S"') ~= nil
		if id and sLat and sLon and not string.find(name, 'inside', 1, true) then
			local km = SW.Distance(lat, lon, sLat, sLon)
			local score = km * (subordinate and SUBORDINATE_WEIGHT or 1)
			if km <= MAX_STATION_KM and (not best or score < best.score) then
				best = { id = id, km = km, score = score, top = top }
			end
		end
	end
	if best and best.km <= MAX_STATION_KM then
		UseStation({ id = best.id, name = SW.JsonField(best.top, 'name'), km = best.km })
	else
		stationNone = true
	end
	RenderPlace()
end

-- Named surf spots near the beach: the nearest one becomes the title.
function ParseBreaks(json)
	local list = string.match(json, '"elements"%s*:%s*(%b[])') or '[]'
	local lat, lon = Num('Latitude'), Num('Longitude')
	local best
	for item in string.gmatch(list, '%b{}') do
		local tags = string.match(item, '"tags"%s*:%s*(%b{})') or ''
		local name = SW.JsonField(tags, 'name')
		-- Areas (ways) carry a center; points carry their own position.
		local at = string.match(item, '"center"%s*:%s*(%b{})') or item
		local bLat = tonumber(string.match(at, '"lat"%s*:%s*([%-%d%.]+)'))
		local bLon = tonumber(string.match(at, '"lon"%s*:%s*([%-%d%.]+)'))
		local km = (bLat and bLon) and SW.Distance(lat, lon, bLat, bLon)
		if name and km and km <= BREAK_RADIUS_M / 1000 * 1.2 then
			if not best or km < best.km then best = { name = name, km = km } end
		end
	end
	breakName = best or false
	RenderPlace()
end

-- The forecast point: the spot itself unless the advanced
-- ForecastLatitude / ForecastLongitude override is set.
local function ForecastPoint()
	local lat, lon = Var('ForecastLatitude') or '', Var('ForecastLongitude') or ''
	if tonumber(lat) and tonumber(lon) then return lat, lon end
	return Var('Latitude'), Var('Longitude')
end

-- The downloads this block uses. Addresses include the coordinates and
-- units, so changing either fetches fresh data.
function SetUpFeeds(autoStation)
	local refresh = math.max(Num('RefreshMinutes'), 10) * 60
	local lat, lon = ForecastPoint()
	feeds.place = { name = 'place', measure = 'MeasurePlace', maxAge = 90 * 86400,
		Parse = ParsePlace,
		Url = function()
			return 'https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=16'
				.. '&accept-language=en&lat=' .. Var('Latitude') .. '&lon=' .. Var('Longitude')
		end }
	feeds.marine = { name = 'marine', measure = 'MeasureMarine', maxAge = refresh, daily = true,
		Parse = ParseMarine,
		Url = function()
			return 'https://marine-api.open-meteo.com/v1/marine?latitude=' .. lat .. '&longitude=' .. lon
				.. '&hourly=swell_wave_height,swell_wave_period,swell_wave_direction'
				.. ',secondary_swell_wave_height,secondary_swell_wave_period,secondary_swell_wave_direction'
				.. ',wind_wave_height,wind_wave_period,wind_wave_direction'
				.. ',sea_level_height_msl,sea_surface_temperature'
				.. '&length_unit=' .. Var('LengthUnit') .. '&timezone=auto&forecast_days=5&cell_selection=sea'
		end }
	feeds.weather = { name = 'weather', measure = 'MeasureWeather', maxAge = refresh, daily = true,
		Parse = ParseWeather,
		Url = function()
			return 'https://api.open-meteo.com/v1/forecast?latitude=' .. lat .. '&longitude=' .. lon
				.. '&hourly=wind_speed_10m,wind_direction_10m,temperature_2m&daily=sunrise,sunset'
				.. '&wind_speed_unit=kmh&timezone=auto&forecast_days=5'
		end }
	if autoStation then
		feeds.stations = { name = 'stations', measure = 'MeasureStations', maxAge = 30 * 86400,
			Parse = ParseStations,
			Url = function()
				return 'https://api.tidesandcurrents.noaa.gov/mdapi/prod/webapi/stations.json?type=tidepredictions'
			end }
	end
	-- Surf break name from OpenStreetMap, only when no name is typed.
	if (Var('SpotName') or '') == '' then
		feeds.breaks = { name = 'breaks', measure = 'MeasureBreaks', maxAge = 90 * 86400,
			Parse = ParseBreaks,
			Url = function()
				local query = '[out:json][timeout:15];nwr(around:' .. BREAK_RADIUS_M .. ','
					.. Var('Latitude') .. ',' .. Var('Longitude') .. ')["sport"="surfing"]["name"];out center tags;'
				return 'https://overpass-api.de/api/interpreter?data=' .. UrlEncode(query)
			end }
	end
end

-- Download callbacks (from the measures in Data\*.inc).
function OnMarine()
	local json = Json('MeasureMarine')
	SW.FeedDone(feeds.marine, json)
	-- With no saved copy to fall back on, show why there is no data.
	local reason = SW.ApiError(json)
	if reason and not marine then
		marine = { error = reason }
		version = version + 1
	end
end
function OnWeather() SW.FeedDone(feeds.weather, Json('MeasureWeather')) end
function OnTides()
	local json, feed = Json('MeasureTides'), feeds.tides
	-- No hourly predictions: a subordinate station. Ask for high/low on
	-- the next update (a download can't be restarted from inside its own
	-- finish handler, so it is scheduled rather than started here).
	if feed.mode == 'h' and not SW.NoaaArray(json) then
		feed.pending, feed.retryAt, feed.fetchedAt = false, nil, nil
		feed.mode = 'hilo'
		return
	end
	SW.FeedDone(feed, json)
end
function OnPlace() SW.FeedDone(feeds.place, Json('MeasurePlace')) end
-- Station list and surf breaks: a reply without the expected list (an
-- error page, a busy server) is retried later instead of being saved.
function OnStations()
	local json = Json('MeasureStations')
	if not string.find(json, '"stations"', 1, true) then return SW.FeedFailed(feeds.stations) end
	SW.FeedDone(feeds.stations, json)
end
function OnStationsError()
	SW.FeedFailed(feeds.stations)
	RenderPlace()
end
function OnBreaks()
	local json = Json('MeasureBreaks')
	if not string.find(json, '"elements"', 1, true) then return SW.FeedFailed(feeds.breaks) end
	SW.FeedDone(feeds.breaks, json)
end
function OnBreaksError() SW.FeedFailed(feeds.breaks) end
function OnPlaceError() SW.FeedFailed(feeds.place) end

function OnMarineError()
	SW.FeedFailed(feeds.marine)
	if not marine then marine = { error = 'NO CONNECTION' } end
	version = version + 1
end
function OnWeatherError() SW.FeedFailed(feeds.weather) end
function OnTidesError() SW.FeedFailed(feeds.tides) end

-- ---------------------------------------------------------------------
--  Values
-- ---------------------------------------------------------------------

local function WindSpeed(kmh)
	if not kmh then return nil end
	return Metric() and kmh or kmh / 1.609344
end

-- NOAA when available, otherwise modeled sea level. Second value is
-- true when the tide is modeled.
local function TideSeries()
	if tidesModeled or not tides then
		return marine and marine.seaLevel, true
	end
	return tides, false
end

-- Nearshore estimate and offshore energy, in kJ.
local function Energy(index)
	local facing = beachFacing
	local near, off = 0, 0
	for _, key in ipairs(COMPONENTS) do
		local comp = marine[key]
		local h = comp.height and comp.height[index]
		local p = comp.period and comp.period[index]
		local d = comp.dir and comp.dir[index]
		local e = SW.WaveEnergy(h and h * marine.toMeters, p)
		off = off + e
		near = near + e * SW.Exposure(d, facing)
	end
	return near, off
end

-- "6.4'W 11s" for one swell component, or nil if there is none.
local function SwellText(comp, index, unit)
	local h = comp.height and comp.height[index]
	if not h or h <= 0 then return nil, nil end
	local p = comp.period and comp.period[index]
	local d = comp.dir and comp.dir[index]
	return SW.Fixed(h, 1) .. unit .. SW.Compass8(d) .. ' ' .. SW.Fixed(p, 0) .. 's', h
end

-- Limits for the green / red colors, in the user's units.
local function Limits()
	if Metric() then
		return { swellGood = Num('SwellGoodM'), swellPoor = Num('SwellPoorM'),
			windGood = Num('WindGoodKmh'), windPoor = Num('WindPoorKmh'),
			periodGood = Num('PeriodGood'), periodPoor = Num('PeriodPoor'),
			energyGood = Num('EnergyGood'), energyPoor = Num('EnergyPoor') }
	end
	return { swellGood = Num('SwellGoodFt'), swellPoor = Num('SwellPoorFt'),
		windGood = Num('WindGoodMph'), windPoor = Num('WindPoorMph'),
		periodGood = Num('PeriodGood'), periodPoor = Num('PeriodPoor'),
		energyGood = Num('EnergyGood'), energyPoor = Num('EnergyPoor') }
end

-- ---------------------------------------------------------------------
--  Drawing helpers
-- ---------------------------------------------------------------------

-- Sets a meter's text and colors: base (whole text), units, and the
-- leading number.
local function SetCell(meter, text, base, number, units, extra)
	SW.SetText(meter, text or '')
	SKIN:Bang('!SetOption', meter, 'FontColor', base)
	SKIN:Bang('!SetOption', meter, 'InlineSetting2', 'Color | ' .. units)
	SKIN:Bang('!SetOption', meter, 'InlineSetting3', 'Color | ' .. number)
	-- Slot 5 colors a second part (the swell period, or the wind
	-- direction) on meters that have a slot-5 pattern. Without a pattern
	-- it would color the whole text, so it is only set when given.
	if extra then SKIN:Bang('!SetOption', meter, 'InlineSetting5', 'Color | ' .. extra) end
end

-- Green / red for a value past its limits, otherwise the given color.
local function Rate(value, good, poor, higherIsBetter, normal, col)
	return SW.Rate(value, good, poor, higherIsBetter,
		{ normal = normal, good = col.good, poor = col.poor })
end

-- Wind direction color from its label: OFF and GLASS good, ON poor.
local function LabelColor(label, normal, col)
	if label == 'OFF' or label == 'GLASS' then return col.good end
	if label == 'ON' then return col.poor end
	return normal
end

-- Text and number / period colors for one swell component.
local function SwellCell(comp, index, unit, normal, lim, col)
	local text, h = SwellText(comp, index, unit)
	if not text then return '---', normal, normal end
	local p = comp.period and comp.period[index]
	return text, Rate(h, lim.swellGood, lim.swellPoor, true, normal, col),
		Rate(p, lim.periodGood, lim.periodPoor, true, normal, col)
end

local function HourOf(isoTime)
	local h, m = string.match(isoTime or '', 'T(%d%d):(%d%d)')
	if not h then return nil end
	return tonumber(h) + tonumber(m) / 60
end

local function ClockLabel(isoTime)
	local hour = HourOf(isoTime)
	if not hour then return '' end
	return SW.ClockText(isoTime) .. (hour < 12 and ' AM' or ' PM')
end

-- ---------------------------------------------------------------------
--  Current conditions
-- ---------------------------------------------------------------------

local function RenderNow(hour, u, col, lim)
	if not marine or marine.error then
		for _, n in ipairs(NOW_GROUPS) do SW.SetText('MeterNow' .. n .. 'Text', '') end
		SW.SetText('MeterNowSwellText', marine and ('DATA ERROR: ' .. string.upper(marine.error)) or 'LOADING')
		return
	end
	local i = SW.HourIndex(0, hour)

	local swell, hc, pc = SwellCell(marine.swell_wave_, i, u.height, col.normal, lim, col)
	SetCell('MeterNowSwellText', swell, col.normal, hc, col.text, pc)

	local near = Energy(i)
	SetCell('MeterNowEnergyText', SW.Fixed(near, 0) .. 'kJ', col.normal,
		Rate(near, lim.energyGood, lim.energyPoor, true, col.normal, col), col.text)

	if weather and weather.speed then
		local speed = WindSpeed(weather.speed[i])
		local dir = weather.dir and weather.dir[i]
		local label = SW.WindLabel(dir, weather.speed[i], beachFacing)
		SetCell('MeterNowWindText', SW.Fixed(speed, 0) .. u.wind .. ' ' .. SW.Compass8(dir), col.normal,
			Rate(speed, lim.windGood, lim.windPoor, false, col.normal, col), col.text,
			LabelColor(label, col.normal, col))
	end

	local series = TideSeries()
	if series and series[i] then
		local before = series[i - 1] or series[i]
		local after = series[i + 1] or series[i]
		SetCell('MeterNowTideText', SW.Fixed(series[i], 1) .. u.height .. ' ' .. (after >= before and SW.UP or SW.DOWN),
			col.normal, col.normal, col.text)
	end

	if marine.water and marine.water[i] then
		SetCell('MeterNowTempText', SW.Fixed(marine.water[i], 0) .. u.temp, col.normal, col.normal, col.text)
	end
end

-- ---------------------------------------------------------------------
--  Forecast table
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
--  Josh Mode
-- ---------------------------------------------------------------------

-- The shaka: every rating known, at least one green, none red.
function ShowShaka(d, c, verdicts, isPast, col)
	local good, poor = false, false
	for _, v in ipairs(verdicts) do
		if v == col.good then good = true end
		if v == col.poor then poor = true end
	end
	local meter = 'MeterShaka' .. d .. '_' .. c
	if #verdicts == 5 and good and not poor then
		SKIN:Bang('!SetOption', meter, 'ImageAlpha', isPast and '90' or '255')
		SKIN:Bang('!ShowMeter', meter)
	else
		SKIN:Bang('!HideMeter', meter)
	end
end

-- Five quick clicks on the spot name switch Josh Mode on or off.
local clicks = {}
function TitleClick()
	local now = os.time()
	table.insert(clicks, now)
	while clicks[1] and clicks[1] < now - 3 do table.remove(clicks, 1) end
	if #clicks >= 5 then
		clicks = {}
		SKIN:Bang('!WriteKeyValue', 'Variables', 'SurfJosh', layout.josh and '0' or '1', Var('@') .. 'Settings.inc')
		SKIN:Bang('!Refresh')
	end
end

local function RenderColumn(d, c, slot, isPast, u, col, lim)
	local i = SW.HourIndex(d, slot.dataHour)
	local function M(row) return 'Meter' .. row .. d .. '_' .. c end
	-- Past times today are dimmed throughout.
	local accent = isPast and col.dim or col.normal
	local white = isPast and col.dim or col.text
	-- Colors for this column: everything dims once a time has passed.
	local function Pick(color) return isPast and col.dim or color end

	SetCell(M('Time'), slot.label, white, white, white)
	-- Ratings that decide Josh's shaka: primary swell height and period,
	-- nearshore energy, wind speed and wind direction.
	local verdicts = {}

	if marine and not marine.error then
		-- Swell rows: primary orange, secondary white; height and period
		-- turn green / red by the thresholds. (No tertiary row: the wave
		-- model SurfWatch uses doesn't provide a third swell.)
		for row, key in ipairs({ 'swell_wave_', 'secondary_swell_wave_' }) do
			local normal = row == 1 and col.normal or col.text
			local text, hc, pc = SwellCell(marine[key], i, u.height, normal, lim, col)
			if row == 1 and text ~= '---' then
				table.insert(verdicts, hc)
				table.insert(verdicts, pc)
			end
			SetCell(M('Swell' .. row), text, Pick(normal), Pick(hc), white, Pick(pc))
		end

		local near, off = Energy(i)
		if near then table.insert(verdicts, Rate(near, lim.energyGood, lim.energyPoor, true, col.normal, col)) end
		SetCell(M('EnergyNear'), SW.Fixed(near, 0) .. 'kJ', accent,
			Pick(Rate(near, lim.energyGood, lim.energyPoor, true, col.normal, col)), white)
		SetCell(M('EnergyOff'), SW.Fixed(off, 0) .. 'kJ', white, white, white)

		local water = marine.water and marine.water[i]
		SetCell(M('TempWater'), water and (SW.Fixed(water, 0) .. u.temp) or '', accent, accent, white)
	end

	if weather and weather.speed then
		local speed = WindSpeed(weather.speed[i])
		local dir = weather.dir and weather.dir[i]
		local label = SW.WindLabel(dir, weather.speed[i], beachFacing)
		if speed then
			table.insert(verdicts, Rate(speed, lim.windGood, lim.windPoor, false, col.normal, col))
			table.insert(verdicts, LabelColor(label, col.normal, col))
		end
		SetCell(M('WindSpeed'), SW.Fixed(speed, 0) .. u.wind .. ' ' .. SW.Compass8(dir), accent,
			Pick(Rate(speed, lim.windGood, lim.windPoor, false, col.normal, col)), white,
			Pick(LabelColor(label, col.normal, col)))
		SW.SetText(M('WindLabel'), label or '')
		SW.SetColor(M('WindLabel'), Pick(LabelColor(label, col.text, col)))
		local air = weather.air and weather.air[i]
		SetCell(M('TempAir'), air and (SW.Fixed(air, 0) .. u.temp) or '', white, white, white)
	end

	if layout.josh then ShowShaka(d, c, verdicts, isPast, col) end
end

-- ---------------------------------------------------------------------
--  Tide curve
-- ---------------------------------------------------------------------

local function F(n) return string.format('%.1f', n) end

local function RenderTide(d, now, u, col)
	local meter = 'MeterTideCurve' .. d
	local series, modeled = TideSeries()
	local scale = Num('Scale')
	local step = Num('ColStep') * scale / SW.SLOT_STEP -- pixels per hour
	local x1 = Num('Col1X') * scale
	local first = slots[1].hour
	local function X(hour) return x1 + (hour - first) * step end

	local t0, t1 = first - 1.1, slots[COLUMNS].hour + 1.1
	local h = Num('CurveH') * scale
	local pad = 6 * scale

	local samples, vmin, vmax = {}, nil, nil
	if series then
		for t = t0, t1 + 0.001, 0.2 do
			local v = SW.Interpolate(series, d * 24 + t)
			if v then
				table.insert(samples, { t = t, v = v })
				vmin = math.min(vmin or v, v)
				vmax = math.max(vmax or v, v)
			end
		end
	end

	local hidden = 'Rectangle 0,0,0,0 | Fill Color 0,0,0,0 | StrokeWidth 0'
	if #samples < 2 then
		for s = 2, 11 do SKIN:Bang('!SetOption', meter, 'Shape' .. s, hidden) end
		for c = 1, COLUMNS do SW.SetText('MeterTideLabel' .. d .. '_' .. c, '') end
		return
	end
	local range = math.max(vmax - vmin, 0.1)
	local function Y(v) return pad + (vmax - v) / range * (h - 2 * pad) end

	-- Night shading before sunrise and after sunset.
	local rise = weather and weather.sunrise and HourOf(weather.sunrise[d + 1])
	local set = weather and weather.sunset and HourOf(weather.sunset[d + 1])
	-- Both shaded areas use the same whole-pixel top and bottom.
	local shade = 'Fill Color 0,0,0,70 | StrokeWidth 0'
	local function Band(fromX, toX)
		local left, right = math.floor(fromX + 0.5), math.floor(toX + 0.5)
		return 'Rectangle ' .. left .. ',0,' .. (right - left) .. ',' .. math.floor(h + 0.5) .. ' | ' .. shade
	end
	SKIN:Bang('!SetOption', meter, 'Shape2', (rise and rise > t0) and Band(X(t0), X(math.min(rise, t1))) or hidden)
	SKIN:Bang('!SetOption', meter, 'Shape3', (set and set < t1) and Band(X(math.max(set, t0)), X(t1)) or hidden)

	-- Full curve (dim), and its daylight part (bright).
	local all, day = {}, {}
	for _, s in ipairs(samples) do
		local point = F(X(s.t)) .. ',' .. F(Y(s.v))
		table.insert(all, point)
		if (not rise or s.t >= rise) and (not set or s.t <= set) then table.insert(day, point) end
	end
	local width = F(1.5 * scale)
	SKIN:Bang('!SetOption', meter, 'TidePath', table.concat(all, ' | LineTo '))
	SKIN:Bang('!SetOption', meter, 'Shape4', 'Path TidePath | StrokeWidth ' .. width
		.. ' | Stroke Color 0,0,0,' .. Var('ShadowAlpha') .. ' | Fill Color 0,0,0,0 | Offset 1,1')
	SKIN:Bang('!SetOption', meter, 'Shape5', 'Path TidePath | StrokeWidth ' .. width
		.. ' | Stroke Color ' .. col.text .. ',90 | Fill Color 0,0,0,0')
	if #day >= 2 then
		SKIN:Bang('!SetOption', meter, 'DayPath', table.concat(day, ' | LineTo '))
		SKIN:Bang('!SetOption', meter, 'Shape6', 'Path DayPath | StrokeWidth ' .. width
			.. ' | Stroke Color ' .. col.text .. ',230 | Fill Color 0,0,0,0')
	else
		SKIN:Bang('!SetOption', meter, 'Shape6', hidden)
	end

	-- A dot and a height label at each session time.
	local top = (Num('PanelPadding') + layout.DayTop(d) + layout.curveY) * scale
	for c = 1, COLUMNS do
		local slot = slots[c]
		local v = SW.Interpolate(series, d * 24 + slot.hour)
		local label = 'MeterTideLabel' .. d .. '_' .. c
		if v then
			local isPast = d == 0 and slot.dataHour < now.hour
			local dot = isPast and col.dim or col.normal
			SKIN:Bang('!SetOption', meter, 'Shape' .. (6 + c), 'Ellipse ' .. F(X(slot.hour)) .. ',' .. F(Y(v)) .. ','
				.. F(4.5 * scale) .. ' | Fill Color ' .. dot .. ' | Stroke Color 0,0,0,' .. Var('ShadowAlpha')
				.. ' | StrokeWidth ' .. F(scale))
			SetCell(label, SW.Fixed(v, 1) .. u.height, dot, dot, isPast and col.dim or col.text)
			SKIN:Bang('!SetOption', label, 'Y', F(top + Y(v) + 6 * scale))
		else
			SKIN:Bang('!SetOption', meter, 'Shape' .. (6 + c), hidden)
			SW.SetText(label, '')
		end
	end

	local tip = modeled and 'Tide (modeled, heights approximate).' or 'Tide (NOAA).'
	if rise and set then
		tip = tip .. ' Shaded: before sunrise ' .. ClockLabel(weather.sunrise[d + 1])
			.. ' and after sunset ' .. ClockLabel(weather.sunset[d + 1]) .. '.'
	end
	SKIN:Bang('!SetOption', 'MeterTide' .. d, 'ToolTipText', tip)
end

-- Summary view: tide height and a rising / falling arrow at each time,
-- in place of the curve.
function RenderTideValues(d, now, u, col)
	local series = TideSeries()
	for c = 1, COLUMNS do
		local slot = slots[c]
		local meter = 'MeterTideValue' .. d .. '_' .. c
		local v = series and SW.Interpolate(series, d * 24 + slot.hour)
		if v then
			local before = SW.Interpolate(series, d * 24 + slot.hour - 0.5) or v
			local after = SW.Interpolate(series, d * 24 + slot.hour + 0.5) or v
			local isPast = d == 0 and slot.dataHour < now.hour
			local color = isPast and col.dim or col.normal
			SetCell(meter, SW.Fixed(v, 1) .. u.height .. ' ' .. (after >= before and SW.UP or SW.DOWN),
				color, color, isPast and col.dim or col.text)
		else
			SW.SetText(meter, '')
		end
	end
end

-- ---------------------------------------------------------------------
--  Day header
-- ---------------------------------------------------------------------

local MOON_NAMES = { 'New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous',
	'Full moon', 'Waning gibbous', 'Last quarter', 'Waning crescent' }

local function RenderDay(d)
	SW.SetText('MeterDay' .. d, d == 0 and 'TODAY' or string.upper(os.date('%A', SW.Noon(d))))

	local icon = SW.MoonIcon(SW.MoonPhase(SW.Noon(d)))
	local image = Var('@') .. 'Images\\Moon' .. icon .. '.png'
	SKIN:Bang('!SetOption', 'MeterMoon' .. d, 'ImageName', image)
	SKIN:Bang('!SetOption', 'MeterMoon' .. d .. 'Shadow', 'ImageName', image)
	local tip = MOON_NAMES[icon + 1]
	if weather and weather.sunrise and weather.sunset then
		tip = tip .. '. Sunrise ' .. ClockLabel(weather.sunrise[d + 1])
			.. ', sunset ' .. ClockLabel(weather.sunset[d + 1]) .. '.'
	end
	SKIN:Bang('!SetOption', 'MeterMoon' .. d, 'ToolTipText', tip)

	local sun = ''
	if weather and weather.sunrise and weather.sunset then
		sun = ClockLabel(weather.sunrise[d + 1]):gsub(' ', '') .. ' RISE#CRLF#'
			.. ClockLabel(weather.sunset[d + 1]):gsub(' ', '') .. ' SET'
	end
	SW.SetText('MeterSun' .. d, sun)
end

-- Keeps each day's moon and sunrise/sunset just right of its
-- centered day name.
function PlaceMoon()
	local scale = Num('Scale')
	local changed = false
	for d = 0, layout.days - 1 do
		local dayMeter = SKIN:GetMeter('MeterDay' .. d)
		local w = dayMeter and dayMeter:GetW() or 0
		if w ~= moonWidths[d] then
			moonWidths[d] = w
			changed = true
			local x = (Num('PanelPadding') + Num('Width') / 2) * scale + w / 2 + 8 * scale
			SKIN:Bang('!SetOption', 'MeterMoon' .. d, 'X', F(x))
			SKIN:Bang('!SetOption', 'MeterMoon' .. d .. 'Shadow', 'X', F(x + 1))
			SKIN:Bang('!SetOption', 'MeterSun' .. d, 'X', F(x + (Num('MoonSize') + 6) * scale))
		end
	end
	if changed then
		SKIN:Bang('!UpdateMeter', '*')
		SKIN:Bang('!Redraw')
	end
end

-- Spreads the NOW groups (icon + text) evenly across the data columns,
-- using the real text widths so any font and scale lines up.
function PlaceNow()
	if layout.josh then return end
	local widths, key = {}, {}
	for i, n in ipairs(NOW_GROUPS) do
		local meter = SKIN:GetMeter('MeterNow' .. n .. 'Text')
		widths[i] = meter and meter:GetW() or 0
		key[i] = widths[i]
	end
	key = table.concat(key, ',')
	if key == nowWidths then return end
	nowWidths = key

	-- Spread across the data columns, from the left edge of the first
	-- column to the right edge of the last.
	local scale = Num('Scale')
	local icon, gapIcon = Num('IconSize') * scale, 4 * scale
	local left = (Num('PanelPadding') + Num('Col1X') - Num('ColStep') / 2) * scale
	local span = Num('ColStep') * COLUMNS * scale
	local total = 0
	for _, w in ipairs(widths) do total = total + icon + gapIcon + w end
	local gap = math.max((span - total) / (#NOW_GROUPS - 1), 6 * scale)
	local x = left
	for i, n in ipairs(NOW_GROUPS) do
		SKIN:Bang('!SetOption', 'MeterNow' .. n, 'X', F(x))
		SKIN:Bang('!SetOption', 'MeterNow' .. n .. 'Shadow', 'X', F(x + 1))
		SKIN:Bang('!SetOption', 'MeterNow' .. n .. 'Text', 'X', F(x + icon + gapIcon))
		x = x + icon + gapIcon + widths[i] + gap
	end
	SKIN:Bang('!UpdateMeter', '*')
	SKIN:Bang('!Redraw')
end

-- ---------------------------------------------------------------------
--  Render
-- ---------------------------------------------------------------------

function Render()
	-- The beach's own clock (see Common.lua): "now", "today" and which
	-- times have passed follow the location's local time.
	local now = SW.BeachNow()
	local today = SW.Today()
	local key = table.concat({ today, now.hour, version }, '|')
	if key == lastKey then return end
	lastKey = key
	if tidesJson and tidesDay ~= today then
		tides, tidesDay = SW.NoaaSeries(tidesJson, 120), today
	end

	local u, col, lim = Units(), Colors(), Limits()
	RenderNow(now.hour, u, col, lim)

	for d = 0, layout.days - 1 do
		RenderDay(d)
		for c = 1, COLUMNS do
			local slot = slots[c]
			-- Only today has times already gone.
			RenderColumn(d, c, slot, d == 0 and slot.dataHour < now.hour, u, col, lim)
		end
		if layout.josh then
			-- Nothing else to draw.
		elseif layout.summary then
			RenderTideValues(d, now, u, col)
		else
			RenderTide(d, now, u, col)
		end
	end

	SKIN:Bang('!UpdateMeter', '*')
	SKIN:Bang('!Redraw')
end
