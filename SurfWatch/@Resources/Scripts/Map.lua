-- =====================================================================
--  SURFWATCH - Wave map script (bottom of the Surf block)
--  Builds a grid of points around the spot, downloads current wave
--  height and direction for all of them in one Open-Meteo request,
--  and draws the result as colored cells with swell arrows, under a
--  solid coastline from Natural Earth (Data\Coast.txt).
--  Also sizes the block's background panel, since the map decides
--  the block's full height.
-- =====================================================================

local SW, layout
local grid, gridFeed        -- { cols, rows, cellW, cellH, points = { {lat, lon, col, row} } }
local lastShapes = 1
local coastShapes = {} -- land and shoreline shapes, built once
local coastPaths = {}  -- path options they refer to: { name, definition }

-- The color scale stretches to fit the heights on the map: the smallest
-- height gets the first color, the largest the last.
local range = nil -- { low, high } in the user's unit, set when data arrives
local LEGEND_LABELS = 5

-- Color stops along the scale (0 = smallest, 1 = largest): { t, r, g, b }.
local RAMP = {
	{ 0,     15,  40,  80 },
	{ 0.125, 20,  80, 140 },
	{ 0.25,  30, 140, 170 },
	{ 0.375, 120, 200, 200 },
	{ 0.5,   235, 235, 225 },
	{ 0.667, 250, 126,   0 },
	{ 1,     235,  50,  50 },
}
local CELL_ALPHA = 210

local function Var(name) return SKIN:GetVariable(name) end
local function Num(name) return tonumber(SKIN:GetVariable(name)) or 0 end
local function F(n) return string.format('%.1f', n) end
local function Metric() return Var('LengthUnit') == 'metric' end

-- ---------------------------------------------------------------------
--  Grid
-- ---------------------------------------------------------------------

local function BuildGrid()
	local lat0, lon0 = Num('Latitude'), Num('Longitude')
	local step = math.max(Num('MapStep'), 0.05)
	local span = math.max(Num('MapSpan'), step * 4)
	local scale = Num('Scale')
	-- The map spans the five data columns.
	local width = Num('ColStep') * 5 * scale

	local cols = math.floor(span / step + 0.5)
	if cols % 2 == 0 then cols = cols + 1 end -- odd, so the spot sits in the middle column
	local cellW = width / cols
	-- A cell spans the same degrees both ways; north-south it is longer
	-- on the ground by 1 / cos(latitude).
	local cellH = cellW / math.max(math.cos(math.rad(lat0)), 0.2)
	local rows = math.floor(width * Num('MapAspect') / cellH)
	if rows % 2 == 0 then rows = rows - 1 end
	rows = math.max(rows, 3)

	local points, at = {}, {}
	for r = 1, rows do
		at[r] = {}
		local lat = lat0 + ((rows + 1) / 2 - r) * step -- row 1 is north
		for c = 1, cols do
			local lon = lon0 + (c - (cols + 1) / 2) * step
			local p = { lat = lat, lon = lon, col = c, row = r }
			table.insert(points, p)
			at[r][c] = p
		end
	end
	return { cols = cols, rows = rows, cellW = cellW, cellH = cellH, step = step, points = points, at = at }
end

local function GridUrl()
	local lats, lons = {}, {}
	for i, p in ipairs(grid.points) do
		lats[i] = string.format('%.3f', p.lat)
		lons[i] = string.format('%.3f', p.lon)
	end
	return 'https://marine-api.open-meteo.com/v1/marine?latitude=' .. table.concat(lats, ',')
		.. '&longitude=' .. table.concat(lons, ',')
		.. '&current=wave_height,wave_direction&length_unit=' .. Var('LengthUnit')
		.. '&cell_selection=sea&timezone=auto'
end


-- ---------------------------------------------------------------------
--  Coastline (Natural Earth land, pre-cut into 5-degree tiles)
--  File format: see the header of Data\Coast.txt's build script; in
--  short, line 1 indexes the tiles, and each "F" line is a land polygon
--  as degrees x 1000, the first point absolute and the rest as deltas.
-- ---------------------------------------------------------------------


-- Map position (pixels) of a longitude / latitude, matching the grid.
local function ToX(lon) return ((lon - Num('Longitude')) / grid.step + grid.cols / 2) * grid.cellW end
local function ToY(lat) return (grid.rows / 2 - (lat - Num('Latitude')) / grid.step) * grid.cellH end

-- Reads the land polygons for the tiles the map covers.
local function LoadCoast()
	local half = grid.step / 2
	return SW.LoadCoast(
		Num('Longitude') - grid.cols / 2 * grid.step - half,
		Num('Longitude') + grid.cols / 2 * grid.step + half,
		Num('Latitude') - grid.rows / 2 * grid.step - half,
		Num('Latitude') + grid.rows / 2 * grid.step + half)
end

-- Clips a polygon (list of {x, y} pixels) to the map rectangle.
local function ClipPolygon(pts, w, h)
	local function Pass(list, inside, cross)
		local out = {}
		for i = 1, #list do
			local cur, prev = list[i], list[i == 1 and #list or i - 1]
			if inside(cur) then
				if not inside(prev) then table.insert(out, cross(prev, cur)) end
				table.insert(out, cur)
			elseif inside(prev) then
				table.insert(out, cross(prev, cur))
			end
		end
		return out
	end
	local function AtX(x) return function(p, q) return { x, p[2] + (q[2] - p[2]) * (x - p[1]) / (q[1] - p[1]) } end end
	local function AtY(y) return function(p, q) return { p[1] + (q[1] - p[1]) * (y - p[2]) / (q[2] - p[2]), y } end end
	pts = Pass(pts, function(p) return p[1] >= 0 end, AtX(0))
	pts = Pass(pts, function(p) return p[1] <= w end, AtX(w))
	pts = Pass(pts, function(p) return p[2] >= 0 end, AtY(0))
	pts = Pass(pts, function(p) return p[2] <= h end, AtY(h))
	return pts
end

-- Clips one segment to the map rectangle (Liang-Barsky); nil if outside.
local function ClipSegment(p, q, w, h)
	local t0, t1 = 0, 1
	local dx, dy = q[1] - p[1], q[2] - p[2]
	for _, c in ipairs({ { -dx, p[1] }, { dx, w - p[1] }, { -dy, p[2] }, { dy, h - p[2] } }) do
		local pp, qq = c[1], c[2]
		if pp == 0 then
			if qq < 0 then return nil end
		else
			local t = qq / pp
			if pp < 0 then
				if t > t1 then return nil end
				t0 = math.max(t0, t)
			else
				if t < t0 then return nil end
				t1 = math.min(t1, t)
			end
		end
	end
	return { p[1] + t0 * dx, p[2] + t0 * dy }, { p[1] + t1 * dx, p[2] + t1 * dy }
end

-- Drops points closer than about a pixel to the last kept one.
local function Thin(pts)
	local out, last = {}, nil
	for _, p in ipairs(pts) do
		if not last or math.abs(p[1] - last[1]) + math.abs(p[2] - last[2]) >= 0.8 then
			table.insert(out, p)
			last = p
		end
	end
	return out
end

local function PathText(pts, close)
	local parts = {}
	for i, p in ipairs(pts) do parts[i] = F(p[1]) .. ',' .. F(p[2]) end
	return table.concat(parts, ' | LineTo ') .. (close and ' | ClosePath 1' or '')
end

-- Builds the land fills and shoreline strokes once; DrawMap adds them
-- on top of the wave colors.
local function BuildCoast()
	local w, h = grid.cols * grid.cellW, grid.rows * grid.cellH
	local scale = Num('Scale')
	local land = Var('MapLandColor')
	local line = ' | Fill Color 0,0,0,0 | Stroke Color ' .. Var('MapCoastColor') .. ' | StrokeWidth ' .. F(scale)
	local fills, strokes = {}, {}

	for _, poly in ipairs(LoadCoast()) do
		local screen = {}
		for i, p in ipairs(poly.pts) do screen[i] = { ToX(p[1] / 1000), ToY(p[2] / 1000) } end

		local fill = Thin(ClipPolygon(screen, w, h))
		if #fill >= 3 then table.insert(fills, fill) end

		-- Shoreline: every edge except those on the tile border, which
		-- only exist because the polygon was cut into tiles.
		local run = {}
		local n = #poly.pts
		for i = 1, n do
			local a, b = poly.pts[i], poly.pts[i % n + 1]
			local border = (a[1] == b[1] and (a[1] == poly.xmin or a[1] == poly.xmax))
				or (a[2] == b[2] and (a[2] == poly.ymin or a[2] == poly.ymax))
			local p1, p2
			if not border then p1, p2 = ClipSegment(screen[i], screen[i % n + 1], w, h) end
			if p1 then
				if #run == 0 then run = { p1 } end
				table.insert(run, p2)
			end
			if (not p1 or i == n) and #run >= 2 then
				table.insert(strokes, Thin(run))
				run = {}
			elseif not p1 then
				run = {}
			end
		end
	end

	for i, pts in ipairs(fills) do
		table.insert(coastPaths, { 'Land' .. i, PathText(pts, true) })
		-- A thin stroke in the land color closes hairline seams where land
		-- pieces from neighboring tiles meet.
		table.insert(coastShapes, 'Path Land' .. i .. ' | Fill Color ' .. land .. ' | Stroke Color ' .. land
			.. ' | StrokeWidth ' .. F(1.2 * scale))
	end
	for i, pts in ipairs(strokes) do
		if #pts >= 2 then
			table.insert(coastPaths, { 'Coast' .. i, PathText(pts, false) })
			table.insert(coastShapes, 'Path Coast' .. i .. line)
		end
	end
	for _, path in ipairs(coastPaths) do
		SKIN:Bang('!SetOption', 'MeterGrid', path[1], path[2])
	end
end

-- ---------------------------------------------------------------------
--  Life cycle
-- ---------------------------------------------------------------------

local function Pad() return Num('PanelPadding') * Num('Scale') end

-- Rounded, semi-transparent panel behind the whole block.
local function DrawPanel(contentBottom)
	local alpha = Num('PanelAlpha')
	if alpha <= 0 then return end
	local scale = Num('Scale')
	local w = Num('Width') * scale + 2 * Pad()
	local h = contentBottom + Pad()
	SKIN:Bang('!SetOption', 'MeterPanel', 'Shape', 'Rectangle 0,0,' .. F(w) .. ',' .. F(h) .. ','
		.. F(Num('PanelRadius') * scale) .. ' | Fill Color ' .. Var('PanelColor') .. ',' .. alpha .. ' | StrokeWidth 0')
	SKIN:Bang('!UpdateMeter', 'MeterPanel')
	SKIN:Bang('!Redraw')
end

function Initialize()
	SW = dofile(Var('@') .. 'Scripts\\Common.lua')
	layout = SW.Layout()
	if Num('SurfMap') ~= 1 or layout.josh then
		-- No map: hide its meters (parked at the top-left so they never
		-- size the window), never download, panel ends under the table.
		SKIN:Bang('!HideMeterGroup', 'Map')
		SKIN:Bang('!SetOptionGroup', 'Map', 'X', '0')
		SKIN:Bang('!SetOptionGroup', 'Map', 'Y', '0')
		SKIN:Bang('!UpdateMeterGroup', 'Map')
		DrawPanel(Pad() + layout.tableBottom * Num('Scale'))
		return
	end
	grid = BuildGrid()
	-- The map starts where the next day would, under the last day shown.
	local scale = Num('Scale')
	-- The map sits in a rounded mask (same radius as the panel) with a
	-- soft shadow behind it; the map itself is drawn inside the mask.
	local mx, my = Pad() + (Num('Col1X') - Num('ColStep') / 2) * scale, Pad() + layout.mapY * scale
	local mw, mh = grid.cols * grid.cellW, grid.rows * grid.cellH
	local r = Num('PanelRadius') * scale
	local box = 'Rectangle 0,0,' .. F(mw) .. ',' .. F(mh) .. ',' .. F(r)
	for _, m in ipairs({ 'MeterMapMask', 'MeterMapShadow' }) do
		SKIN:Bang('!SetOption', m, 'X', F(mx))
		SKIN:Bang('!SetOption', m, 'Y', F(my))
	end
	SKIN:Bang('!SetOption', 'MeterMapMask', 'Shape', box .. ' | Fill Color 255,255,255,255 | StrokeWidth 0')
	local alpha = Num('ShadowAlpha')
	for i, step in ipairs({ 1, 2, 3, 4 }) do
		local off = F(step * scale)
		SKIN:Bang('!SetOption', 'MeterMapShadow', i == 1 and 'Shape' or 'Shape' .. i, box
			.. ' | Fill Color 0,0,0,' .. math.floor(alpha * (0.45 - step * 0.08)) .. ' | StrokeWidth 0 | Offset ' .. off .. ',' .. off)
	end
	SKIN:Bang('!SetOption', 'MeterGrid', 'X', '0')
	SKIN:Bang('!SetOption', 'MeterGrid', 'Y', '0')
	SKIN:Bang('!SetOption', 'MeterMapInfo', 'Y', F(Pad() + (layout.mapY + 100) * scale))
	SKIN:Bang('!SetOption', 'MeterGrid', 'Shape', 'Rectangle 0,0,' .. F(grid.cols * grid.cellW) .. ','
		.. F(grid.rows * grid.cellH) .. ' | Fill Color 0,0,0,1 | StrokeWidth 0')
	BuildCoast()
	DrawLegend()

	-- Map data: a saved copy is reused while fresh (see Common.lua).
	gridFeed = { name = 'map', measure = 'MeasureGrid', Url = GridUrl, Parse = ParseGrid,
		maxAge = math.max(Num('MapRefreshMinutes'), 60) * 60 }
	SW.FeedStart(gridFeed)
end

function Update()
	if gridFeed then SW.FeedTick(gridFeed) end
	return ''
end

-- ---------------------------------------------------------------------
--  Colors
-- ---------------------------------------------------------------------

-- Color for a position t along the scale (0-1), between stops.
local function ScaleColor(t)
	t = math.max(0, math.min(1, t))
	for i = 2, #RAMP do
		local a, b = RAMP[i - 1], RAMP[i]
		if t <= b[1] then
			t = (t - a[1]) / (b[1] - a[1])
			local function Mix(k) return math.floor(a[k] + (b[k] - a[k]) * t + 0.5) end
			return Mix(2) .. ',' .. Mix(3) .. ',' .. Mix(4)
		end
	end
	local last = RAMP[#RAMP]
	return last[2] .. ',' .. last[3] .. ',' .. last[4]
end

-- Color for a wave height, stretched over the heights on the map.
local function HeightColor(h)
	if not range then return ScaleColor(0) end
	return ScaleColor((h - range[1]) / (range[2] - range[1]))
end

-- Sets the scale from the smallest and largest heights on the map,
-- at least 1 ft (0.3 m) apart so a calm map is not all one extreme.
local function SetRange()
	local low, high
	for _, p in ipairs(grid.points) do
		if p.height then
			low = math.min(low or p.height, p.height)
			high = math.max(high or p.height, p.height)
		end
	end
	if not low then range = nil return end
	local minSpan = Metric() and 0.3 or 1
	if high - low < minSpan then
		local mid = (high + low) / 2
		low, high = math.max(0, mid - minSpan / 2), math.max(0, mid - minSpan / 2) + minSpan
	end
	range = { low, high }
end

-- ---------------------------------------------------------------------
--  Data
-- ---------------------------------------------------------------------

-- Shows a status line over the map area (loading or an error).
local function Info(text)
	SW.SetText('MeterMapInfo', text)
	SKIN:Bang('!ShowMeter', 'MeterMapInfo')
	SKIN:Bang('!UpdateMeter', 'MeterMapInfo')
	SKIN:Bang('!Redraw')
end

-- Reads one map download (fresh or saved) and draws it.
function ParseGrid(json)
	local i = 0
	for current in string.gmatch(json, '"current"%s*:%s*(%b{})') do
		i = i + 1
		local p = grid.points[i]
		if not p then break end
		p.height = tonumber(string.match(current, '"wave_height"%s*:%s*([%-%d%.]+)'))
		p.dir = tonumber(string.match(current, '"wave_direction"%s*:%s*([%-%d%.]+)'))
	end
	if i ~= #grid.points then
		return Info('MAP DATA INCOMPLETE (' .. i .. ' OF ' .. #grid.points .. ' POINTS)')
	end

	FillGaps()
	SetRange()
	DrawMap()
	DrawLegend()
	SKIN:Bang('!HideMeter', 'MeterMapInfo')
	local updated = os.date('%I:%M %p', gridFeed and gridFeed.fetchedAt or os.time()):gsub('^0', '')
	SKIN:Bang('!SetOption', 'MeterGrid', 'ToolTipText', 'Wave height as of ' .. updated
		.. '. Arrows: direction the swell travels.')
	SKIN:Bang('!UpdateMeter', 'MeterGrid')
	SKIN:Bang('!Redraw')
end

-- Download callbacks (from MeasureGrid in Data\MarineGrid.inc).
function OnGrid()
	local json = SKIN:GetMeasure('MeasureGrid'):GetStringValue()
	SW.FeedDone(gridFeed, json)
	local reason = SW.ApiError(json)
	if reason and not gridFeed.fetchedAt then Info('MAP DATA ERROR: ' .. string.upper(reason)) end
end

function OnGridError()
	SW.FeedFailed(gridFeed)
	if not gridFeed.fetchedAt then Info('MAP NOT AVAILABLE - WILL RETRY') end
end

-- ---------------------------------------------------------------------
--  Drawing
-- ---------------------------------------------------------------------

-- Gives points without wave data (on or near land) a display value
-- from their neighbors, a few rings deep, so the colors reach under the
-- coastline instead of stopping short of it. Arrows and the color
-- range still use only real data.
function FillGaps()
	for _, p in ipairs(grid.points) do p.value = p.height end
	for pass = 1, 3 do
		local filled = {}
		for _, p in ipairs(grid.points) do
			if not p.value then
				local sum, count = 0, 0
				for dr = -1, 1 do
					for dc = -1, 1 do
						local row = grid.at[p.row + dr]
						local q = row and row[p.col + dc]
						if q and q.value then sum, count = sum + q.value, count + 1 end
					end
				end
				if count > 0 then filled[p] = sum / count end
			end
		end
		for p, v in pairs(filled) do p.value = v end
	end
end

-- Wave height at a fractional grid position (point k's center = k),
-- blended from the four surrounding points. A spot counts as sea when
-- at least half of its blending weight comes from sea points, which
-- gives the coastline diagonal steps instead of whole-cell blocks.
-- Returns nil over land.
function Sample(fx, fy)
	local c0, r0 = math.floor(fx), math.floor(fy)
	local tx, ty = fx - c0, fy - r0
	local sum, seaWeight, total = 0, 0, 0
	for _, k in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local row = grid.at[r0 + k[2]]
		local p = row and row[c0 + k[1]]
		if p then
			local wgt = (k[1] == 1 and tx or 1 - tx) * (k[2] == 1 and ty or 1 - ty)
			total = total + wgt
			if p.value then sum, seaWeight = sum + p.value * wgt, seaWeight + wgt end
		end
	end
	if total <= 0 or seaWeight < total * 0.5 then return nil end
	return sum / seaWeight
end

function DrawMap()
	local shapes = {}
	local scale = Num('Scale')
	local w, h = grid.cellW, grid.cellH

	-- Cells, split into n x n sub-cells blended between neighboring
	-- points. Every point gets the nearest sea value; the land drawn on
	-- top hides whatever falls ashore.
	local n = math.max(1, math.floor(Num('MapSmooth')))
	local sw, sh = w / n, h / n
	local mapW, mapH = grid.cols * w, grid.rows * h
	for _, p in ipairs(grid.points) do
		for i = 1, n do
			for j = 1, n do
				local fx = p.col - 0.5 + (i - 0.5) / n -- position in point units
				local fy = p.row - 0.5 + (j - 0.5) / n
				local v = Sample(fx, fy)
				if v then
					local x, y = (fx - 0.5 / n - 0.5) * w, (fy - 0.5 / n - 0.5) * h
					-- Overlap by half a pixel so no seams show, but never past
					-- the map's edge.
					local cw = math.min(sw + 0.5, mapW - x)
					local ch = math.min(sh + 0.5, mapH - y)
					table.insert(shapes, 'Rectangle ' .. F(x) .. ',' .. F(y) .. ',' .. F(cw) .. ',' .. F(ch)
						.. ' | Fill Color ' .. HeightColor(v) .. ',' .. CELL_ALPHA .. ' | StrokeWidth 0')
				end
			end
		end
	end

	-- Swell arrows on every other cell, pointing the way the waves travel.
	local len = math.min(w, h) * 0.7
	local head = math.max(3 * scale, len * 0.3)
	local stroke = ' | Stroke Color 255,255,255,190 | StrokeWidth ' .. F(1.2 * scale)
	for _, p in ipairs(grid.points) do
		if p.height and p.dir and p.col % 2 == 1 and p.row % 2 == 1 then
			local cx, cy = (p.col - 0.5) * w, (p.row - 0.5) * h
			local travel = math.rad((p.dir + 180) % 360)
			local dx, dy = math.sin(travel), -math.cos(travel)
			local x1, y1 = cx - dx * len / 2, cy - dy * len / 2
			local x2, y2 = cx + dx * len / 2, cy + dy * len / 2
			table.insert(shapes, 'Line ' .. F(x1) .. ',' .. F(y1) .. ',' .. F(x2) .. ',' .. F(y2) .. stroke)
			for _, side in ipairs({ 2.6, -2.6 }) do -- arrowhead: two short strokes at about 150 degrees
				local a = travel + side
				local hx, hy = x2 + math.sin(a) * head, y2 - math.cos(a) * head
				table.insert(shapes, 'Line ' .. F(x2) .. ',' .. F(y2) .. ',' .. F(hx) .. ',' .. F(hy) .. stroke)
			end
		end
	end

	-- Land and shoreline on top of the colors and arrows.
	for _, shape in ipairs(coastShapes) do table.insert(shapes, shape) end

	-- Spot marker at the beach (Latitude / Longitude, the map's center):
	-- a white ring with a dark edge, so it shows on any color, around an
	-- orange dot. Only drawn when it falls on the map, so it can never
	-- stretch the block's window.
	local sx, sy = ToX(Num('Longitude')), ToY(Num('Latitude'))
	local mapW, mapH = grid.cols * w, grid.rows * h
	if sx >= 0 and sx <= mapW and sy >= 0 and sy <= mapH then
		table.insert(shapes, 'Ellipse ' .. F(sx) .. ',' .. F(sy) .. ',' .. F(8 * scale)
			.. ' | Fill Color 0,0,0,0 | Stroke Color 0,0,0,170 | StrokeWidth ' .. F(4 * scale))
		table.insert(shapes, 'Ellipse ' .. F(sx) .. ',' .. F(sy) .. ',' .. F(8 * scale)
			.. ' | Fill Color 0,0,0,0 | Stroke Color 255,255,255 | StrokeWidth ' .. F(2 * scale))
		table.insert(shapes, 'Ellipse ' .. F(sx) .. ',' .. F(sy) .. ',' .. F(3.5 * scale)
			.. ' | Fill Color ' .. Var('ColorAccent') .. ' | Stroke Color 0,0,0,170 | StrokeWidth ' .. F(scale))
	end

	-- Shape 1 is the frame; ours start at Shape2. Clear any left over
	-- from a previous, longer drawing.
	for i, shape in ipairs(shapes) do
		SKIN:Bang('!SetOption', 'MeterGrid', 'Shape' .. (i + 1), shape)
	end
	for i = #shapes + 2, lastShapes do
		SKIN:Bang('!SetOption', 'MeterGrid', 'Shape' .. i, 'Rectangle 0,0,0,0 | Fill Color 0,0,0,0 | StrokeWidth 0')
	end
	lastShapes = math.max(lastShapes, #shapes + 1)

	SKIN:Bang('!UpdateMeter', 'MeterGrid')
	SKIN:Bang('!Redraw')
end

-- Color bar with labels, centered under the map.
function DrawLegend()
	local scale = Num('Scale')
	local mapBottom = Pad() + layout.mapY * scale + grid.rows * grid.cellH
	local barW, barH = 220 * scale, 6 * scale
	local center = Pad() + (Num('Col1X') + Num('ColStep') * 2) * scale -- middle of the data columns
	local x0 = center - barW / 2
	local y0 = mapBottom + 10 * scale
	local unit = Metric() and 'm' or 'ft'

	SKIN:Bang('!SetOption', 'MeterLegend', 'X', F(x0))
	SKIN:Bang('!SetOption', 'MeterLegend', 'Y', F(y0))
	local steps = 22
	for i = 1, steps do
		SKIN:Bang('!SetOption', 'MeterLegend', 'Shape' .. (i + 1), 'Rectangle ' .. F((i - 1) * barW / steps) .. ',0,'
			.. F(barW / steps + 0.5) .. ',' .. F(barH) .. ' | Fill Color ' .. ScaleColor((i - 0.5) / steps) .. ','
			.. CELL_ALPHA .. ' | StrokeWidth 0')
	end

	-- Labels: evenly spaced heights from the smallest to the largest on
	-- the map (blank until data arrives).
	for i = 1, LEGEND_LABELS do
		local meter = 'MeterLegendLabel' .. i
		local t = (i - 1) / (LEGEND_LABELS - 1)
		local text = ''
		if range then
			text = string.format('%.1f', range[1] + (range[2] - range[1]) * t)
			if i == LEGEND_LABELS then text = text .. ' ' .. unit end
		end
		SW.SetText(meter, text)
		SKIN:Bang('!SetOption', meter, 'X', F(x0 + barW * t))
		SKIN:Bang('!SetOption', meter, 'Y', F(y0 + barH + 3 * scale))
	end
	SKIN:Bang('!UpdateMeter', '*')
	SKIN:Bang('!Redraw')

	-- Panel ends below the legend labels.
	DrawPanel(y0 + barH + 3 * scale + Num('SizeSmall') * scale * 1.6)
end
