-- =====================================================================
--  SURFWATCH - Shared Lua helpers
--  Loaded by each block's script with:
--    SW = dofile(SKIN:GetVariable('@') .. 'Scripts\\Common.lua')
--  Rainmeter runs Lua 5.1; keep this file free of later features.
-- =====================================================================

local SW = {}

SW.MAX_SLOTS = 5

-- ---------------------------------------------------------------------
--  Session times
-- ---------------------------------------------------------------------

-- Reads one time typed by a user. Accepts 7, 07:00, 0700, 7:30, 7a,
-- 7:30p, 19:00. Returns hour, minute (24-hour) or nil if unreadable.
function SW.ParseTime(text)
	text = string.lower(text or '')
	local suffix = string.match(text, '([ap])m?%s*$')
	local h, m = string.match(text, '^%s*(%d%d?):(%d%d)')
	if not h then
		local digits = string.match(text, '^%s*(%d+)')
		if not digits then return nil end
		if #digits <= 2 then
			h, m = digits, '0'
		elseif #digits <= 4 then
			h, m = string.sub(digits, 1, -3), string.sub(digits, -2)
		else
			return nil
		end
	end
	h, m = tonumber(h), tonumber(m)
	if suffix == 'p' and h < 12 then h = h + 12 end
	if suffix == 'a' and h == 12 then h = 0 end
	if h > 23 or m > 59 then return nil end
	return h, m
end

-- One slot table: hour as a decimal, nearest data hour, label, text.
function SW.MakeSlot(h, m)
	local h12 = h % 12
	if h12 == 0 then h12 = 12 end
	local label = tostring(h12)
	if m > 0 then label = label .. string.format(':%02d', m) end
	label = label .. (h < 12 and 'AM' or 'PM')
	-- Forecast data is hourly: use the nearest whole hour.
	local dataHour = math.min(math.floor(h + m / 60 + 0.5), 23)
	return { hour = h + m / 60, dataHour = dataHour, label = label,
		text = string.format('%02d:%02d', h, m) }
end

-- Five session slots, 3 hours apart, from a start time like "07:00".
-- The start is limited to 04:00-11:00 so the last slot stays in the day.
SW.SLOT_STEP = 3

function SW.SessionSlots(startText)
	local h, m = SW.ParseTime(startText)
	if not h then h, m = 7, 0 end
	local start = math.max(4, math.min(11, h + m / 60))
	h, m = math.floor(start), math.floor((start % 1) * 60 + 0.5)
	local slots = {}
	for i = 0, SW.MAX_SLOTS - 1 do
		table.insert(slots, SW.MakeSlot(h + i * SW.SLOT_STEP, m))
	end
	return slots
end

-- ---------------------------------------------------------------------
--  JSON (Open-Meteo and NOAA responses)
-- ---------------------------------------------------------------------

-- Error text if the response is an error, otherwise nil.
function SW.ApiError(json)
	if json == nil or json == '' then return 'NO DATA' end
	return string.match(json, '"reason"%s*:%s*"(.-)"')
		or string.match(json, '"error"%s*:%s*{%s*"message"%s*:%s*"(.-)"')
end

local function ArrayIn(json, section, key)
	local block = string.match(json, '"' .. section .. '"%s*:%s*(%b{})')
	if not block then return nil end
	return string.match(block, '"' .. key .. '"%s*:%s*%[(.-)%]')
end

-- Open-Meteo hourly array as numbers (nil where null). Index 1 = 00:00 today.
function SW.HourlyArray(json, key)
	local list = ArrayIn(json, 'hourly', key)
	if not list then return nil end
	local values, i = {}, 0
	for item in string.gmatch(list, '[^,]+') do
		i = i + 1
		values[i] = tonumber(item)
	end
	return values
end

-- Open-Meteo daily array of strings, e.g. sunrise times.
function SW.DailyStrings(json, key)
	local list = ArrayIn(json, 'daily', key)
	if not list then return nil end
	local values = {}
	for item in string.gmatch(list, '"(.-)"') do
		table.insert(values, item)
	end
	return values
end

-- Open-Meteo daily array as numbers (nil where null). Index 1 = today.
function SW.DailyArray(json, key)
	local list = ArrayIn(json, 'daily', key)
	if not list then return nil end
	local values, i = {}, 0
	for item in string.gmatch(list, '[^,]+') do
		i = i + 1
		values[i] = tonumber(item)
	end
	return values
end

-- Open-Meteo "current" value as a number.
function SW.CurrentValue(json, key)
	local block = string.match(json, '"current"%s*:%s*(%b{})')
	if not block then return nil end
	return tonumber(string.match(block, '"' .. key .. '"%s*:%s*([%-%d%.]+)'))
end

-- Reads the JSON string that starts at the quote at position i, with
-- escapes decoded (\uXXXX becomes UTF-8).
local function JsonString(json, i)
	local out, j = {}, i + 1
	while j <= #json do
		local ch = json:sub(j, j)
		if ch == '"' then return table.concat(out) end
		if ch == '\\' then
			local e = json:sub(j + 1, j + 1)
			if e == 'u' then
				local code = tonumber(json:sub(j + 2, j + 5), 16) or 63
				if code < 0x80 then
					table.insert(out, string.char(code))
				elseif code < 0x800 then
					table.insert(out, string.char(0xC0 + math.floor(code / 64), 0x80 + code % 64))
				else
					table.insert(out, string.char(0xE0 + math.floor(code / 4096),
						0x80 + math.floor(code / 64) % 64, 0x80 + code % 64))
				end
				j = j + 6
			else
				local map = { n = ' ', t = ' ', r = '', b = '', f = '' }
				table.insert(out, map[e] or e)
				j = j + 2
			end
		else
			table.insert(out, ch)
			j = j + 1
		end
	end
	return nil
end

-- Value of a string field inside a JSON object (text).
function SW.JsonField(json, key)
	local _, finish = string.find(json, '"' .. key .. '"%s*:%s*"')
	if not finish then return nil end
	local value = JsonString(json, finish)
	if value then
		-- Keep Rainmeter from reading names as variables or section names.
		value = value:gsub('[#%[%]]', ''):gsub('^%s+', ''):gsub('%s+$', '')
		if value ~= '' then return value end
	end
	return nil
end

-- NOAA predictions as numbers. Index 1 = 00:00 today.
function SW.NoaaArray(json)
	local values, i = {}, 0
	for v in string.gmatch(json, '"v"%s*:%s*"(.-)"') do
		i = i + 1
		values[i] = tonumber(v)
	end
	if i == 0 then return nil end
	return values
end

-- NOAA predictions as hourly heights, index 1 = 00:00 today at the beach
-- (stations report in their local time). Hourly predictions are placed
-- by their own timestamps. High/low tides only (subordinate stations)
-- are joined by a half cosine between each high and low, the usual way
-- tide tables are interpolated.
function SW.NoaaSeries(json, hours)
	local today = SW.BeachNow()
	-- isdst=false on both sides: plain calendar arithmetic, unaffected by
	-- the computer's own daylight saving changes.
	local midnight = os.time({ year = today.year, month = today.month, day = today.day,
		hour = 0, min = 0, sec = 0, isdst = false })
	local points = {}
	for t, v in string.gmatch(json, '"t"%s*:%s*"(.-)"%s*,%s*"v"%s*:%s*"(.-)"') do
		local y, mo, d, h, mi = string.match(t, '(%d+)-(%d+)-(%d+) (%d+):(%d+)')
		local value = tonumber(v)
		if y and value then
			local when = os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d),
				hour = tonumber(h), min = tonumber(mi), sec = 0, isdst = false })
			table.insert(points, { h = (when - midnight) / 3600, v = value })
		end
	end
	if #points < 2 then return nil end
	table.sort(points, function(a, b) return a.h < b.h end)

	local values = {}
	if not string.find(json, '"type"%s*:') then
		-- Hourly predictions.
		for _, p in ipairs(points) do
			local hour = math.floor(p.h + 0.5)
			if math.abs(p.h - hour) < 0.01 and hour >= 0 and hour < hours then values[hour + 1] = p.v end
		end
		return next(values) and values or nil
	end

	local k = 1
	for hour = 0, hours - 1 do
		while points[k + 1] and points[k + 1].h <= hour do k = k + 1 end
		local a, b = points[k], points[k + 1]
		if b and a.h <= hour then
			local f = (hour - a.h) / (b.h - a.h)
			values[hour + 1] = a.v + (b.v - a.v) * (1 - math.cos(math.pi * f)) / 2
		end
	end
	return next(values) and values or nil
end

-- Array index for a day offset and hour (arrays start at 00:00 today).
function SW.HourIndex(dayOffset, hour)
	return dayOffset * 24 + hour + 1
end

-- ---------------------------------------------------------------------
--  Surf calculations
-- ---------------------------------------------------------------------

local RHO, G = 1025, 9.81 -- seawater density (kg/m^3), gravity (m/s^2)

-- Energy of one wave per meter of crest, in kJ:
-- rho * g^2 * H^2 * T^2 / (16 * pi), with H in meters and T in seconds.
function SW.WaveEnergy(heightM, period)
	if not heightM or not period then return 0 end
	return RHO * G * G * heightM * heightM * period * period / (16 * math.pi) / 1000
end

-- Smallest angle between two compass directions (0-180).
function SW.AngleBetween(a, b)
	return math.abs(((a - b + 180) % 360) - 180)
end

-- Share of a swell's energy aimed at the beach: 1 head-on, falling to
-- 0 when it runs parallel to the beach or comes from behind it.
function SW.Exposure(fromDeg, beachFacing)
	if not fromDeg then return 0 end
	local diff = SW.AngleBetween(fromDeg, beachFacing)
	if diff >= 90 then return 0 end
	return math.cos(math.rad(diff))
end

-- Wind relative to the beach. Offshore wind blows from land to sea,
-- i.e. from the direction opposite the way the beach faces.
function SW.WindLabel(fromDeg, speedKmh, beachFacing)
	if not fromDeg or not speedKmh then return nil end
	if speedKmh < 5 then return 'GLASS' end
	local diff = SW.AngleBetween(fromDeg, (beachFacing + 180) % 360)
	if diff <= 30 then return 'OFF'
	elseif diff <= 67.5 then return 'CROSS-OFF'
	elseif diff <= 112.5 then return 'CROSS'
	elseif diff <= 150 then return 'CROSS-ON'
	end
	return 'ON'
end

-- Value at a fractional hour from an hourly series (index 1 = 00:00
-- today), smoothed with a Catmull-Rom spline so curves look natural.
function SW.Interpolate(series, hour)
	if not series then return nil end
	local i = math.floor(hour) + 1
	local t = hour - math.floor(hour)
	local p1, p2 = series[i], series[i + 1]
	if p1 == nil then return nil end
	if p2 == nil or t == 0 then return p1 end
	local p0 = series[i - 1] or p1
	local p3 = series[i + 2] or p2
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
		+ (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
end

-- Color for a value: good, poor or normal. higherIsBetter decides
-- which side of the limits is good.
function SW.Rate(value, good, poor, higherIsBetter, colors)
	if value == nil then return colors.normal end
	if higherIsBetter then
		if value > good then return colors.good end
		if value < poor then return colors.poor end
	else
		if value < good then return colors.good end
		if value > poor then return colors.poor end
	end
	return colors.normal
end

-- ---------------------------------------------------------------------
--  Moon
-- ---------------------------------------------------------------------

local SYNODIC_MONTH = 29.530588853
local KNOWN_NEW_MOON = 947182440 -- 2000-01-06 18:14 UTC, Unix time

-- Phase as 0-1 (0 = new, 0.5 = full) for a Unix time.
function SW.MoonPhase(unixTime)
	local days = (unixTime - KNOWN_NEW_MOON) / 86400
	return (days / SYNODIC_MONTH) % 1
end

local MOON_NAMES = { 'NEW', 'WAXING CRESCENT', 'FIRST QUARTER', 'WAXING GIBBOUS',
	'FULL', 'WANING GIBBOUS', 'LAST QUARTER', 'WANING CRESCENT' }

-- Icon number 0-7 (matches Images\Moon0.png - Moon7.png) and name.
function SW.MoonIcon(phase)
	local i = math.floor(phase * 8 + 0.5) % 8
	return i, MOON_NAMES[i + 1]
end

-- ---------------------------------------------------------------------
--  Formatting
-- ---------------------------------------------------------------------

local COMPASS = { 'N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE',
	'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW' }

function SW.Compass(deg)
	if deg == nil then return '' end
	return COMPASS[math.floor(((deg % 360) + 11.25) / 22.5) % 16 + 1]
end

-- Eight-point compass (N, NE, E ...), for tight spaces.
local COMPASS8 = { 'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW' }

function SW.Compass8(deg)
	if deg == nil then return '' end
	return COMPASS8[math.floor(((deg % 360) + 22.5) / 45) % 8 + 1]
end

-- Arrows are Rainmeter character references, so this file needs no
-- Unicode. Index 1 = up (north), then clockwise in 45-degree steps.
local ARROWS = { '[\\x2191]', '[\\x2197]', '[\\x2192]', '[\\x2198]',
	'[\\x2193]', '[\\x2199]', '[\\x2190]', '[\\x2196]' }

-- Arrow pointing the way the water or wind travels ("from" + 180).
function SW.Arrow(fromDeg)
	if fromDeg == nil then return '' end
	local travel = (fromDeg + 180) % 360
	return ARROWS[math.floor((travel + 22.5) / 45) % 8 + 1]
end

SW.UP     = '[\\x2191]'
SW.DOWN   = '[\\x2193]'
SW.DEGREE = '[\\x00B0]'
SW.DASH   = '[\\x2014]'

function SW.Fixed(value, decimals)
	if value == nil then return SW.DASH end
	return string.format('%.' .. (decimals or 0) .. 'f', value)
end

-- "2026-11-25T06:31" -> "6:31"
function SW.ClockText(isoTime)
	local h, m = string.match(isoTime or '', 'T(%d%d):(%d%d)')
	if not h then return SW.DASH end
	h = tonumber(h) % 12
	if h == 0 then h = 12 end
	return h .. ':' .. m
end

-- ---------------------------------------------------------------------
--  Data feeds and cache
--  Each download is saved in @Resources\Cache\<name>.json with a header
--  line (time, date, address). On a refresh, a block reuses the saved
--  copy while it is fresh and its address still matches (same spot,
--  same units), so menu clicks and settings edits cost no requests.
--
--  A feed is a table:
--    name     cache file name          measure  WebParser measure name
--    Url()    builds the address       Parse(json)  uses the data
--    maxAge   seconds before re-download
--    daily    true if the data is indexed from midnight today, so a
--             copy from another day is never reused
-- ---------------------------------------------------------------------

local CACHE_TAG = 'SURFWATCH-CACHE'
local RETRY_SECONDS = 300

local function CachePath(name)
	return SKIN:GetVariable('@') .. 'Cache\\' .. name .. '.json'
end

local function CacheWrite(name, url, json)
	local file = io.open(CachePath(name), 'wb')
	if not file then return end
	file:write(CACHE_TAG, '|', os.time(), '|', SW.Today(), '|', url, '\n', json)
	file:close()
end

-- Returns json, saved time, saved date; nil if missing or for another address.
local function CacheRead(name, url)
	local file = io.open(CachePath(name), 'rb')
	if not file then return nil end
	local header = file:read('*l') or ''
	local json = file:read('*a')
	file:close()
	local tag, saved, date, savedUrl = string.match(header, '^([^|]*)|(%d+)|([%d%-]+)|(.*)$')
	if tag ~= CACHE_TAG then return nil end
	if not saved or savedUrl ~= url or not json or json == '' then return nil end
	return json, tonumber(saved), date
end

-- ---------------------------------------------------------------------
--  Coastline (Data\Coast.txt): land polygons in thousandths of a degree,
--  stored in 5-degree tiles with an index line first.
-- ---------------------------------------------------------------------

local COAST_TILE = 5

-- Land polygons in the tiles covering a box (degrees). Each polygon has
-- pts ({x, y} in thousandths of a degree), its tile's bounds, and its
-- own bounding box (bx1, by1, bx2, by2).
function SW.LoadCoast(lonMin, lonMax, latMin, latMax)
	local file = io.open(SKIN:GetVariable('@') .. 'Data\\Coast.txt', 'rb')
	if not file then return {} end
	local header = file:read('*l') or ''
	local base = #header + 1
	local index = {}
	for i, j, offset, length in string.gmatch(header, '(%d+),(%d+),(%d+),(%d+)') do
		index[i .. ',' .. j] = { tonumber(offset), tonumber(length) }
	end

	local polygons = {}
	for ti = math.floor((lonMin + 180) / COAST_TILE), math.floor((lonMax + 180) / COAST_TILE) do
		for tj = math.floor((latMin + 90) / COAST_TILE), math.floor((latMax + 90) / COAST_TILE) do
			local entry = index[ti .. ',' .. tj]
			if entry then
				file:seek('set', base + entry[1])
				local block = file:read(entry[2]) or ''
				local xmin, ymin = (ti * COAST_TILE - 180) * 1000, (tj * COAST_TILE - 90) * 1000
				for line in string.gmatch(block, 'F([^\n]*)') do
					local pts, x, y, k = {}, 0, 0, 0
					local bx1, by1, bx2, by2 = math.huge, math.huge, -math.huge, -math.huge
					local first = true
					for a, b in string.gmatch(line, '(%-?%d+) (%-?%d+)') do
						if first then x, y, first = tonumber(a), tonumber(b), false
						else x, y = x + tonumber(a), y + tonumber(b) end
						k = k + 1
						pts[k] = { x, y }
						bx1, by1 = math.min(bx1, x), math.min(by1, y)
						bx2, by2 = math.max(bx2, x), math.max(by2, y)
					end
					table.insert(polygons, { pts = pts, xmin = xmin, ymin = ymin,
						xmax = xmin + COAST_TILE * 1000, ymax = ymin + COAST_TILE * 1000,
						bx1 = bx1, by1 = by1, bx2 = bx2, by2 = by2 })
				end
			end
		end
	end
	file:close()
	return polygons
end

-- True if a point (degrees) is on land.
function SW.IsLand(polygons, lat, lon)
	local x, y = lon * 1000, lat * 1000
	for _, poly in ipairs(polygons) do
		if x >= poly.bx1 and x <= poly.bx2 and y >= poly.by1 and y <= poly.by2 then
			local inside, pts = false, poly.pts
			local j = #pts
			for i = 1, #pts do
				local xi, yi, xj, yj = pts[i][1], pts[i][2], pts[j][1], pts[j][2]
				if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then
					inside = not inside
				end
				j = i
			end
			if inside then return true end
		end
	end
	return false
end

-- Distance in km between two points (degrees).
function SW.Distance(lat1, lon1, lat2, lon2)
	local r = math.pi / 180
	local a = math.sin((lat2 - lat1) * r / 2) ^ 2
		+ math.cos(lat1 * r) * math.cos(lat2 * r) * math.sin((lon2 - lon1) * r / 2) ^ 2
	return 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
end

-- Which way a beach faces (degrees), from the coastline: rings of points
-- around the beach are tested for land or water, and the beach faces the
-- middle of the open water. nil when there is no coast nearby (all water
-- or all land), e.g. coordinates far inland or out at sea.
local FACING_RINGS = { 0.5, 1, 2, 3 } -- km
function SW.FacingFromCoast(lat, lon)
	local reach = 3.5 / 111
	local polygons = SW.LoadCoast(lon - reach / math.cos(lat * math.pi / 180), lon + reach / math.cos(lat * math.pi / 180),
		lat - reach, lat + reach)
	local east, north, water, total = 0, 0, 0, 0
	for _, km in ipairs(FACING_RINGS) do
		for deg = 0, 355, 5 do
			local a = deg * math.pi / 180
			local pLat = lat + km * math.cos(a) / 111
			local pLon = lon + km * math.sin(a) / (111 * math.cos(lat * math.pi / 180))
			total = total + 1
			if not SW.IsLand(polygons, pLat, pLon) then
				water = water + 1
				east, north = east + math.sin(a), north + math.cos(a)
			end
		end
	end
	if water == 0 or water == total or (east == 0 and north == 0) then return nil end
	return math.floor(math.atan2(east, north) * 180 / math.pi + 360.5) % 360
end

-- ---------------------------------------------------------------------
--  Beach clock: forecasts come in the location's own local time, so
--  "now", "today" and the daily refresh follow that clock, not the
--  computer's. The offset comes from the downloaded forecast
--  (utc_offset_seconds); until it is known, the computer's clock is used.
-- ---------------------------------------------------------------------

SW.utcOffset = nil

-- Current date and time at the location, as os.date('*t') fields.
function SW.BeachNow()
	if SW.utcOffset then return os.date('!*t', os.time() + SW.utcOffset) end
	return os.date('*t')
end

-- Today's date at the location, YYYY-MM-DD.
function SW.Today()
	local t = SW.BeachNow()
	return string.format('%04d-%02d-%02d', t.year, t.month, t.day)
end

-- Picks up the location's UTC offset from a forecast, if it has one.
local function LearnOffset(json)
	local offset = json and tonumber(string.match(json, '"utc_offset_seconds"%s*:%s*(%-?%d+)'))
	if offset then SW.utcOffset = offset end
end

-- Address of a feed's saved copy, or nil if there is none.
function SW.CachedUrl(name)
	local file = io.open(CachePath(name), 'rb')
	if not file then return nil end
	local header = file:read('*l') or ''
	file:close()
	local tag, url = string.match(header, '^([^|]*)|%d+|[%d%-]+|(.*)$')
	if tag ~= CACHE_TAG then return nil end
	return url
end

-- Starts a download. Measures start disabled, so the first fetch enables
-- the measure; later ones ask it to update.
function SW.Fetch(feed)
	feed.pending = true
	feed.url = feed.Url()
	SKIN:Bang('!SetOption', feed.measure, 'URL', feed.url)
	SKIN:Bang('!EnableMeasure', feed.measure)
	SKIN:Bang('!CommandMeasure', feed.measure, 'Update')
end

-- On load: use the saved copy if it fits, otherwise download.
function SW.FeedStart(feed)
	feed.url = feed.Url()
	local json, saved, date = CacheRead(feed.name, feed.url)
	LearnOffset(json)
	if json and (not feed.daily or date == SW.Today()) then
		feed.fetchedAt, feed.date = saved, date
		feed.Parse(json)
		if os.time() - saved < feed.maxAge then return end
	end
	SW.Fetch(feed)
end

-- Download finished: save it and use it.
function SW.FeedDone(feed, json)
	feed.pending = false
	if SW.ApiError(json) then return SW.FeedFailed(feed) end
	LearnOffset(json)
	CacheWrite(feed.name, feed.url, json)
	feed.fetchedAt, feed.date, feed.retryAt = os.time(), SW.Today(), nil
	feed.Parse(json)
end

-- Download failed: keep what we have and try again in a few minutes.
function SW.FeedFailed(feed)
	feed.pending = false
	feed.retryAt = os.time() + RETRY_SECONDS
end

-- Called every update: download again when the data is old or from
-- another day.
function SW.FeedTick(feed)
	if feed.pending then return end
	local now = os.time()
	if feed.retryAt and now < feed.retryAt then return end
	local due = not feed.fetchedAt or now - feed.fetchedAt >= feed.maxAge
		or (feed.daily and feed.date ~= SW.Today())
	if due then SW.Fetch(feed) end
end

-- ---------------------------------------------------------------------
--  Rainmeter helpers
-- ---------------------------------------------------------------------

function SW.SetText(meter, text)
	SKIN:Bang('!SetOption', meter, 'Text', text)
end

function SW.SetColor(meter, color)
	SKIN:Bang('!SetOption', meter, 'FontColor', color)
end

-- Surf block layout from Settings.inc and Surf.ini, matching the .ini
-- position formulas (see build_surf_ini.py). All values are in pixels
-- before scaling, measured from the panel's inner edge.
function SW.Layout()
	local function Num(name) return tonumber(SKIN:GetVariable(name)) or 0 end
	local summary = Num('SurfSummary') == 1
	local josh = Num('SurfJosh') == 1
	local L = {
		days = math.max(1, math.min(5, math.floor(Num('SurfDays')))),
		summary = summary,
		josh = josh,
		-- Summary view has its own, shorter row layout (see Surf.ini).
		dayH = summary and Num('SumDayH') or Num('DayH'),
		curveY = Num('CurveY'),
		-- Bottom of a day's last row (whichever row is lowest: in the full
		-- view, the tide labels can sit just under the curve).
		lastRowY = summary and (math.max(Num('SumTempY'), Num('SumTideY')) + Num('RowH'))
			or math.max(Num('TempY') + 2 * Num('RowH'), Num('CurveY') + Num('CurveH') + 6 + Num('RowH')),
	}
	local dayY = Num('DayY')
	-- Josh Mode: no NOW row and only a row of shakas under the times.
	if josh then
		L.dayH = Num('JoshDayH')
		L.lastRowY = Num('JoshShakaY') + Num('ShakaSize')
		dayY = dayY - Num('JoshLift')
	end
	function L.DayTop(d) return dayY + d * L.dayH end
	-- Where the map starts: where the next day would.
	L.mapY = L.DayTop(L.days)
	-- Bottom of the table when there is no map.
	L.tableBottom = L.DayTop(L.days - 1) + L.lastRowY + Num('BottomGap')
	return L
end

-- Unix time of local noon, today + offset days.
function SW.Noon(offset)
	local t = SW.BeachNow()
	return os.time({ year = t.year, month = t.month, day = t.day, hour = 12 }) + (offset or 0) * 86400
end

return SW
