-- Schmoovin Man game logic tests. Run with any Lua:
--   lua tests/schmoovin_spec.lua <addon folder, usually .> [seeds] [minutes] [seconds per zone]

local root = arg and arg[1] or "."
local seedCount = tonumber(arg and arg[2]) or 20
local minutes = tonumber(arg and arg[3]) or 10

local ns = {}
for _, file in ipairs({ "Data/Tuning.lua", "Data/Assets.lua", "Data/Zones.lua", "Data/OrcRun.lua", "Game/Random.lua", "Game/Rules.lua", "Game/Patterns.lua", "Game/Runner.lua", "Game/World.lua", "Social/Codec.lua" }) do
	local chunk = assert(loadfile(root .. "/" .. file))
	chunk("SchmoovinMan", ns)
end
local Tuning, Rules, Patterns, World, Codec = ns.Tuning, ns.Rules, ns.Patterns, ns.World, ns.Codec
-- Optional 4th argument: seconds per zone, to test the other zone length choices.
if arg and tonumber(arg[4]) then
	Tuning.zoneLength = tonumber(arg[4])
end

local failures, total = 0, 0
local function check(name, condition, detail)
	total = total + 1
	if not condition then
		failures = failures + 1
		print("FAIL " .. name .. (detail and (": " .. tostring(detail)) or ""))
	end
end
local function near(a, b, tolerance)
	return math.abs(a - b) <= (tolerance or 1e-6)
end
local function copy(source)
	local result = {}
	for key, value in pairs(source) do
		result[key] = type(value) == "table" and copy(value) or value
	end
	return result
end

-- Scoring -----------------------------------------------------------------------

check("coin value", Rules.TokenValue(Tuning, "coin", false) == 10)
check("gem value", Rules.TokenValue(Tuning, "gem", false) == 50)
check("gold rush doubles", Rules.TokenValue(Tuning, "coin", true) == 20)
check("time rate zone 1", Rules.TimeRate(Tuning, 1) == 10)
check("time rate zone 4", Rules.TimeRate(Tuning, 4) == 16)
check("score floors", Rules.Score(120, 33.9) == 153)
check("slow start scores x0.75", Rules.Score(100, 0, 0, 0, 0.75) == 75)
check("fast start scores x1.25", Rules.Score(100, 1, 0, 0, 1.25) == 126)
check("three starting speeds, Normal at 11", #Tuning.startSpeeds == 3 and Tuning.startSpeeds[2].speed == 11 and Tuning.startSpeeds[2].multiplier == 1)

-- Speed curve -------------------------------------------------------------------

local L = Tuning.zoneLength
check("starts at base", near(Rules.Speed(Tuning, 0), Tuning.baseSpeed))
local previous = Rules.Speed(Tuning, 0)
local rising, capped = true, true
for step = 1, 20 * L * 10 do
	local t = step / 10
	local speed = Rules.Speed(Tuning, t)
	if speed < previous - 1e-9 then
		rising = false
	end
	if speed > Tuning.maxSpeed + 1e-9 then
		capped = false
	end
	previous = speed
end
check("speed never drops", rising)
check("speed respects cap", capped)
for zone = 1, 5 do
	local boundary = zone * L
	local before = Rules.Speed(Tuning, boundary - 0.01)
	local after = Rules.Speed(Tuning, boundary + Tuning.bumpTime)
	local rampOnly = Tuning.rampPerSecond * (Tuning.bumpTime + 0.01)
	check("not capped by zone " .. (zone + 1), after < Tuning.maxSpeed, after)
	check("bump on entering zone " .. (zone + 1), near(after - before, Tuning.zoneBump + rampOnly, 1e-3), after - before)
	local early = Rules.Speed(Tuning, (zone - 1) * L + Tuning.bumpTime + 1)
	local late = Rules.Speed(Tuning, zone * L - 1)
	check("ramps within zone " .. zone, late > early)
end
check("tempo shrinks", Rules.Tempo(Tuning, 5) < Rules.Tempo(Tuning, 1))
check("tempo floor", Rules.Tempo(Tuning, 100) == Tuning.tempoMin)
check("gap floor", Rules.Gap(Tuning, 100) == Tuning.gapMin)

-- Weighted picks ----------------------------------------------------------------

do
	local Weighted = ns.Random.Weighted
	local items = { { name = "a", w = 1 }, { name = "b", w = 0 }, { name = "c", w = 3 } }
	local function weightOf(item)
		return item.w
	end
	check("weighted: low roll", Weighted(items, weightOf, 0).name == "a")
	check("weighted: zero weight skipped", Weighted(items, weightOf, 0.25).name == "c")
	check("weighted: high roll", Weighted(items, weightOf, 0.999).name == "c")
	check("weighted: nothing weighted", Weighted(items, function() return 0 end, 0.5) == nil)
	-- Tauren joggers come up about one in six.
	local tauren, steps = 0, 1000
	for step = 0, steps - 1 do
		local list = Weighted(ns.Assets.joggers, function(item) return item.weight or 1 end, step / steps)
		if list.race == "tauren" then
			tauren = tauren + 1
		end
	end
	check("weighted: tauren joggers about one in six", near(tauren / steps, 1 / 6, 0.01), tauren / steps)
end

-- Patterns ----------------------------------------------------------------------

for _, pattern in ipairs(Patterns.LIST) do
	for _, duck in ipairs({ true, false }) do
		for _, mirrored in ipairs({ false, true }) do
			for _, tempo in ipairs({ 1, Tuning.tempoMin }) do
				local items = Patterns.Expand(pattern, tempo, mirrored, duck)
				local ok, at = Patterns.Feasible(items, Tuning)
				local name = ("pattern %s duck=%s mirror=%s tempo=%.2f"):format(pattern.name, tostring(duck), tostring(mirrored), tempo)
				if duck or not pattern.needsDuck then
					check(name, ok, at)
				else
					-- Marked as needing ducking: confirm it really can't be done without.
					check(name .. " is correctly marked needsDuck", not ok)
				end
			end
		end
	end
	for _, row in ipairs(pattern.rows) do
		check("pattern " .. pattern.name .. " row width", #row[2] == 3)
	end
end
do
	local rng = ns.Random.New(99)
	local picked, wide = false, 0
	for _ = 1, 5000 do
		local pattern = Patterns.Pick(rng, 10, false)
		if pattern.needsDuck then
			picked = true
		end
	end
	check("duck-only patterns never picked with ducking off", not picked)
	for _ = 1, 5000 do
		local pattern = Patterns.Pick(rng, 10, true)
		if pattern.needsDuck then
			wide = wide + 1
		end
	end
	check("duck-only patterns do appear with ducking on", wide > 0, wide)
end
local noDuck = Patterns.Expand({ rows = { { 0, ".H." } } }, 1, false, false)
check("high bar becomes block with ducking off", noDuck[1].code == "B")

-- Zone order --------------------------------------------------------------------

do
	local world = World.New(7, Tuning)
	check("first zone is Mulgore", world:ZoneKey(1) == "mulgore")
	local seen, repeats = {}, false
	local poolSize = #World.DEFAULT_ZONES
	for index = 2, poolSize do
		local key = world:ZoneKey(index)
		if seen[key] or key == "mulgore" then
			repeats = true
		end
		seen[key] = true
	end
	check("first round visits every other zone once", not repeats)
	for _, key in ipairs(World.DEFAULT_ZONES) do
		check("zone data for " .. key, ns.ZonesByKey and ns.ZonesByKey[key] ~= nil)
	end
	local neighbourRepeat = false
	for index = 2, 80 do
		if world:ZoneKey(index) == world:ZoneKey(index - 1) then
			neighbourRepeat = true
		end
	end
	check("never the same zone twice in a row", not neighbourRepeat)
	local other = World.New(7, Tuning)
	check("same seed gives same order", other:ZoneKey(5) == world:ZoneKey(5))
end

-- Runner ------------------------------------------------------------------------

do
	local runner = ns.Runner.New(Tuning)
	runner:Input("jump")
	local peak, airtime = 0, 0
	for _ = 1, 240 do
		runner:Update(Tuning.step)
		if runner.z > 0 then
			airtime = airtime + Tuning.step
		end
		peak = math.max(peak, runner.z)
	end
	check("jump clears low obstacles", peak > Rules.SHAPES.low.top + 0.5, peak)
	check("jump lands", runner.z == 0 and runner.state == "run")
	check("jump airtime about 0.7s", near(airtime, 2 * Tuning.jumpSpeed / Tuning.gravity, 0.03), airtime)
	runner:Input("left")
	runner:Input("left")
	check("lane stops at edge", runner.lane == 1)
	runner:Input("duck")
	check("duck lowers runner", runner:Height() == Tuning.duckHeight)
	check("duck fits under high bar", Tuning.duckHeight < Rules.SHAPES.high.bottom)
end

-- Spawn timelines are fair ------------------------------------------------------

local function RunTimeline(seed, tuning, seconds, mode)
	local world = World.New(seed, tuning, { recordTimeline = true, mode = mode })
	while world.time < seconds do
		world.safeLeft = 1e9
		world:Step(0.1)
		world:DrainEvents()
	end
	return world.timeline
end

for seed = 1, seedCount do
	for _, duck in ipairs({ true, false }) do
		local tuning = copy(Tuning)
		tuning.duckEnabled = duck
		local timeline = RunTimeline(seed, tuning, minutes * 60)
		table.sort(timeline, function(a, b)
			return a.t < b.t
		end)
		local ok, at = Patterns.Feasible(timeline, tuning)
		check(("timeline seed %d duck=%s"):format(seed, tostring(duck)), ok, at)
	end
end

-- A planning bot survives -------------------------------------------------------

local ROLE_CODE = { low = "L", high = "H", block = "B", wall = "B", charger = "B", tauren = "B", pitedge = "B", vent = "B" }

-- Lane of the planned path at the first row still ahead. `rows`, if given,
-- is filled with the lane the path is in at each row, by its time.
local function NextLane(states, startState, now, rows)
	local path = {}
	local state = states[1]
	while state and state ~= startState do
		table.insert(path, 1, state)
		if rows then
			rows[state.t] = state.at or state.lane
		end
		state = state.parent
	end
	for _, step in ipairs(path) do
		-- A row is only behind us once it has fully passed the runner. (In a
		-- crosswind a jump lands a lane over: `at` is the lane to be in for it.)
		if step.t > now - 0.1 then
			return step.at or step.lane
		end
	end
	return path[#path] and path[#path].lane
end

local function SortByTime(items)
	table.sort(items, function(a, b)
		return a.t < b.t
	end)
end

local function PlayBot(seed, tuning, seconds, mode, zones)
	local world = World.New(seed, tuning, { mode = mode, zones = zones })
	local runner = world.runner
	local lastJump, lastDuck = -1000, -1000
	local target = runner.lane
	local planTimer = 0
	-- The lane the plan is in at each row ahead, by its time.
	local planRows = {}
	while world.time < seconds and not world.over do
		planTimer = planTimer - tuning.step
		-- In a crosswind, a jump under way is left to the wind until what was
		-- jumped is behind: steering sooner would swing across that row. The
		-- plan is made afresh the moment it is.
		local held = runner.blow ~= nil and runner.z > 0 and lastJump > world.time - 0.1
		if held then
			planTimer = 0
		elseif planTimer <= 0 and not runner.flying then
			planTimer = 0.02
			local items = {}
			local spear
			-- An orc run's Tauren overlaps you for a moment either side of drawing
			-- level: its lane is blocked for all of that.
			local window = world.mode == "orc" and world:TaurenWindow() + 0.05
			for _, entity in ipairs(world.entities) do
				if entity.role == "tauren" then
					for _, t in ipairs({ entity.arrive - window, entity.arrive + window }) do
						if t > world.time - 0.1 then
							items[#items + 1] = { t = t, lane = entity.lane, code = "B" }
						end
					end
				end
				local code = ROLE_CODE[entity.role]
				-- A jump or duck already under way counts as done in this lane, and
				-- as a block in the others (too late to jump there).
				if (code == "L" or code == "H") and entity.arrive < world.time + 0.1 then
					code = entity.lane ~= runner.lane and "B" or nil
				end
				if code and not entity.smashed and entity.arrive > world.time - 0.1 then
					items[#items + 1] = { t = entity.arrive, lane = entity.lane, code = code, wind = code == "L" and entity.wind or nil }
				end
				if entity.role == "spear" and entity.arrive > world.time + 0.05 and (not spear or entity.arrive < spear.arrive) then
					spear = entity
				end
			end
			SortByTime(items)
			-- (In the air in a crosswind, the lane it's being carried to.)
			local start = { lane = runner:LandingLane(), t = world.time - Patterns.LIMITS.reaction, jump = lastJump, duck = lastDuck }
			-- Go for the next spear if a safe path takes it: plan as if the other
			-- lanes were blocked when it arrives.
			local planned = false
			if spear then
				local withSpear = {}
				for _, item in ipairs(items) do
					withSpear[#withSpear + 1] = item
				end
				for lane = 1, 3 do
					if lane ~= spear.lane then
						withSpear[#withSpear + 1] = { t = spear.arrive, lane = lane, code = "B" }
					end
				end
				SortByTime(withSpear)
				local ok, states = Patterns.Feasible(withSpear, tuning, { start })
				if ok then
					planRows = {}
					target = NextLane(states, start, world.time, planRows) or target
					planned = true
				end
			end
			if not planned then
				local ok, states = Patterns.Feasible(items, tuning, { start })
				if ok and #items > 0 then
					planRows = {}
					target = NextLane(states, start, world.time, planRows) or target
				end
			end
		end

		local heading = runner:LandingLane()
		if held then
			-- Nothing pressed.
		elseif heading < target then
			world:Input("right")
		elseif heading > target then
			world:Input("left")
		end

		for _, entity in ipairs(world.entities) do
			local untilArrive = entity.arrive - world.time
			local code = ROLE_CODE[entity.role]
			local shape = Rules.SHAPES[entity.role]
			-- Judge by position, not the chosen lane: a lane change takes time.
			local overlaps = shape and (entity.lane == runner.lane or math.abs(entity.x - runner.x) < shape.halfWidth + tuning.runnerHalfWidth + 0.3)
			if overlaps and not entity.smashed and untilArrive > 0 then
				-- In a crosswind, only something the plan jumps: a jump it didn't plan
				-- may blow it into a lane it means to keep out of.
				local windy = entity.wind and planRows[entity.arrive] ~= entity.lane
				if code == "L" and untilArrive <= 0.36 and runner.z == 0 and not runner.flying and not windy then
					world:Input("jump")
					lastJump = entity.arrive
				-- (Ducking again if the duck under way would end before this bar is
				-- past: a duck pressed again lasts duckTime from then.)
				elseif code == "H" and untilArrive <= 0.25 and (runner.state ~= "duck" or runner.duckLeft < untilArrive + 0.1) and not runner.flying then
					world:Input("duck")
					lastDuck = entity.arrive
				end
			end
		end
		world:Step(tuning.step)
		world:DrainEvents()
	end
	return world
end

local clock = os.clock()
for seed = 1, seedCount do
	for _, duck in ipairs({ true, false }) do
		local tuning = copy(Tuning)
		tuning.duckEnabled = duck
		-- No Thick Hide from Darnassus (tested on its own below): it would soak
		-- up a hit that ought to fail the run.
		tuning.twists = copy(Tuning.twists)
		tuning.twists.darnassus = nil
		local world = PlayBot(seed, tuning, minutes * 60)
		check(("bot survives seed %d duck=%s"):format(seed, tostring(duck)), not world.over,
			("crashed into %s at %.1fs in zone %d"):format(tostring(world.crashRole), world.time, world.zoneIndex))
		if seed == 1 and duck then
			check("bot collects tokens", world.tokens > 50, world.tokens)
			check("score includes time", world.score >= math.floor(world.timePoints), world.score)
			-- Zones follow the zone clock, which stops for bosses.
			check("zones advance", world.zoneIndex >= math.floor(world.course / Tuning.zoneLength), world.zoneIndex)
			check("bot earns jump and duck points", world.movePoints > 0 and world.jumps > 0, world.movePoints)
			if minutes >= 3 then
				check("bot meets bosses", world.bossesDriven + world.bossesSurvived > 0, world.bossesDriven + world.bossesSurvived)
				check("bot drives off a boss by taking spears", world.bossesDriven > 0 and world.spearHits >= Tuning.boss.spears, world.spearHits)
				check("score includes boss points", world.score >= math.floor(world.timePoints + world.bossPoints), world.score)
			end
		end
	end
end

-- World behaviour ---------------------------------------------------------------

do
	local world = World.New(3, Tuning)
	world:Step(0.05)
	world:DrainEvents()
	world.entities = {}
	world.cursor = 1e9
	world:AddEntity("block", world.runner.lane, world.time + 0.5, 0)
	world.shield = true
	for _ = 1, 120 do
		world:Step(Tuning.step)
	end
	local events = world:DrainEvents()
	local broke = false
	for _, event in ipairs(events) do
		if event.type == "shieldBreak" then
			broke = true
		end
	end
	check("shield absorbs a hit", broke and not world.over and not world.shield)

	world:AddEntity("block", world.runner.lane, world.time + 0.5, 0)
	for _ = 1, 120 do
		world:Step(Tuning.step)
	end
	check("unshielded hit ends the run", world.over and world.crashRole == "block")
end

do
	local world = World.New(4, Tuning)
	world.cursor = 1e9
	world:AddEntity("windRider", world.runner.lane, world.time + 0.3, 0.9)
	for _ = 1, 120 do
		world:Step(Tuning.step)
	end
	check("wind rider makes the runner fly", world.runner.flying and world.powerups.windRider ~= nil)
	world:AddEntity("block", world.runner.lane, world.time + 0.5, 0)
	for _ = 1, 120 do
		world:Step(Tuning.step)
	end
	check("flying passes over obstacles", not world.over and world.runner.z > 4)
	local sky = 0
	for _, entity in ipairs(world.entities) do
		if entity.role == "coin" and entity.z > 5 then
			sky = sky + 1
		end
	end
	check("sky tokens spawn while flying", sky > 0, sky)
end

do
	local world = World.New(5, Tuning)
	world.cursor = 1e9
	world.powerups.goldRush = 5
	world:AddEntity("coin", world.runner.lane, world.time + 0.2, 0.9)
	for _ = 1, 60 do
		world:Step(Tuning.step)
	end
	check("gold rush coin worth 20", world.tokenPoints == 20 and world.tokens == 1, world.tokenPoints)
	world.powerups.magnet = 5
	local far = world.runner.lane == 1 and 3 or 1
	world:AddEntity("coin", far, world.time + 0.8, 0.9)
	for _ = 1, 150 do
		world:Step(Tuning.step)
	end
	check("magnet pulls coins from other lanes", world.tokens == 2, world.tokens)
end

do
	local world = World.New(6, Tuning)
	local zoneEvent
	while world.time < Tuning.zoneLength + 0.1 do
		world.safeLeft = 1e9
		world:Step(0.05)
		for _, event in ipairs(world:DrainEvents()) do
			if event.type == "zone" then
				zoneEvent = event
			end
		end
	end
	check("zone event fires", zoneEvent and zoneEvent.index == 2 and zoneEvent.key ~= "mulgore")
end

-- Jump and duck points ------------------------------------------------------------

local function MoveWorld(seed)
	local world = World.New(seed, Tuning)
	world.cursor = 1e9
	world:Step(0.05)
	world:DrainEvents()
	world.entities = {}
	return world
end

local function RunFor(world, seconds, action, at)
	local acted = false
	local target = world.time + seconds
	while world.time < target do
		if action and not acted and world.time >= at then
			world:Input(action)
			acted = true
		end
		world:Step(Tuning.step)
	end
end

do
	local world = MoveWorld(21)
	local arrive = world.time + 1.0
	world:AddEntity("low", world.runner.lane, arrive, 0)
	RunFor(world, 1.6, "jump", arrive - 0.35)
	check("jumping a low obstacle scores 2", world.movePoints == 2 and world.jumps == 1 and not world.over, world.movePoints)
	local cleared = false
	for _, event in ipairs(world:DrainEvents()) do
		if event.type == "cleared" and event.move == "jump" and event.points == 2 then
			cleared = true
		end
	end
	check("jump fires a cleared event", cleared)
	check("score includes jump points", world.score == math.floor(world.tokenPoints + world.timePoints + world.movePoints), world.score)
end

do
	local world = MoveWorld(22)
	local arrive = world.time + 1.0
	world:AddEntity("high", world.runner.lane, arrive, 0)
	RunFor(world, 1.6, "duck", arrive - 0.25)
	check("ducking a high bar scores 3", world.movePoints == 3 and world.ducks == 1 and not world.over, world.movePoints)
end

do
	local world = MoveWorld(23)
	local arrive = world.time + 1.0
	local other = world.runner.lane == 1 and 3 or 1
	world:AddEntity("low", other, arrive, 0)
	RunFor(world, 1.6, "jump", arrive - 0.35)
	check("jumping beside an obstacle scores nothing", world.movePoints == 0, world.movePoints)
end

do
	local world = MoveWorld(24)
	local arrive = world.time + 1.0
	world:AddEntity("low", world.runner.lane, arrive, 0)
	world.safeLeft = 5
	RunFor(world, 1.6)
	check("walking through while invulnerable scores nothing", world.movePoints == 0 and not world.over, world.movePoints)
end

do
	local world = MoveWorld(25)
	local arrive = world.time + 1.0
	world:AddEntity("block", world.runner.lane, arrive, 0)
	world.shield = true
	RunFor(world, 1.6, "jump", arrive - 0.35)
	check("blocks give no move points", world.movePoints == 0, world.movePoints)
end

-- Alliance joggers ----------------------------------------------------------------

do
	-- Running into one knocks them over for points, and never ends the run.
	local world = MoveWorld(31)
	local arrive = world.time + 1.0
	world:AddEntity("alliance", world.runner.lane, arrive, 0)
	RunFor(world, 2.0)
	local knocked = false
	for _, event in ipairs(world:DrainEvents()) do
		knocked = knocked or (event.type == "knock" and event.points == Tuning.points.knock)
	end
	check("knocking an Alliance jogger scores " .. Tuning.points.knock, knocked and world.knocks == 1 and world.movePoints == Tuning.points.knock, world.movePoints)
	check("knocking an Alliance jogger doesn't end the run", not world.over)

	-- Jumping over one, or being in another lane, leaves them be.
	world = MoveWorld(32)
	arrive = world.time + 1.0
	world:AddEntity("alliance", world.runner.lane, arrive, 0)
	-- They close at a share of your speed, so time the jump on their real distance.
	local jumped = false
	while world.time < arrive + 1.5 and not world.over do
		local entity = world.entities[1]
		if not jumped and entity and entity.y < 2.2 then
			world:Input("jump")
			jumped = true
		end
		world:Step(Tuning.step)
	end
	check("jumping over an Alliance jogger leaves them be", world.knocks == 0 and not world.over, world.knocks)
	world = MoveWorld(33)
	world:AddEntity("alliance", world.runner.lane == 1 and 3 or 1, world.time + 1.0, 0)
	RunFor(world, 2.0)
	check("an Alliance jogger in another lane isn't knocked", world.knocks == 0)
end

do
	-- They spawn, and never in a lane where they'd jog through a hazard.
	local spawns = {}
	local realAdd = World.AddEntity
	World.AddEntity = function(self, role, lane, arrive, z)
		local entity = realAdd(self, role, lane, arrive, z)
		if role == "alliance" then
			spawns[#spawns + 1] = { lane = lane, arrive = arrive, spawned = self.time }
		end
		return entity
	end
	local world = World.New(41, copy(Tuning), { recordTimeline = true })
	-- No bot here, so keep the runner untouchable: a crash would stop the clock.
	while world.time < 300 and not world.over do
		world.safeLeft = 1
		world:Step(Tuning.step)
		world:DrainEvents()
	end
	World.AddEntity = realAdd
	check("Alliance joggers spawn", #spawns > 10, #spawns)
	local share = Tuning.alliance.speedShare
	local solid = { L = true, H = true, B = true, W = true, C = true, A = true }
	local clashes = 0
	for _, spawn in ipairs(spawns) do
		local from = spawn.arrive - share * (spawn.arrive - spawn.spawned)
		for _, item in ipairs(world.timeline) do
			if solid[item.code] and item.lane == spawn.lane and item.t >= from and item.t <= spawn.arrive + 0.3 then
				clashes = clashes + 1
			end
		end
	end
	check("Alliance joggers never jog through a hazard", clashes == 0, clashes)
end

-- Bosses ----------------------------------------------------------------------------

do
	check("3 spears in zone 3", Rules.SpearsNeeded(Tuning, 3) == 3)
	check("3 spears in zone 4", Rules.SpearsNeeded(Tuning, 4) == 3)
	check("one more spear every 2 zones", Rules.SpearsNeeded(Tuning, 5) == 4 and Rules.SpearsNeeded(Tuning, 6) == 4 and Rules.SpearsNeeded(Tuning, 7) == 5, Rules.SpearsNeeded(Tuning, 7))
	check("score adds boss points", Rules.Score(10, 20, 3, 500) == 533)
	local speed = 20
	check("a far throw waits in the boss's hand", Rules.ThrowPhase(Tuning, 60, speed) == "waiting")
	local phase, progress = Rules.ThrowPhase(Tuning, 30, speed)
	check("a mid throw is flying", phase == "flying" and progress > 0 and progress < 1, phase)
	check("a near throw has landed", Rules.ThrowPhase(Tuning, 5, speed) == "landed")
	local landsEarly = true
	for speed = Tuning.baseSpeed, Tuning.maxSpeed do
		-- 0.9 s away: on the road already, and thrown from no nearer than 1.5 s.
		-- (Past farSpeed the boss stands further off, so this still holds.)
		local far = Rules.Far(Tuning, speed)
		if Rules.ThrowPhase(Tuning, speed * 0.9, speed, nil, far) ~= "landed" or Rules.ThrowPhase(Tuning, speed * 1.5, speed, nil, far) == "landed" then
			landsEarly = false
		end
	end
	check("a throw lands at least 0.9 s before reaching you, at every speed", landsEarly)
end

-- Zones that have a boss, from the zone data, and zones that take a boss's
-- turn: those, and the Horde capitals, where a leader comes instead.
local function HasBoss(key)
	return ns.ZonesByKey[key].boss ~= nil
end
local function TakesBoss(key)
	return HasBoss(key) or Tuning.escorts[key] ~= nil
end

check("no boss in Thunder Bluff, Orgrimmar or Undercity", not HasBoss("thunderbluff") and not HasBoss("orgrimmar") and not HasBoss("undercity"))
check("a leader in place of a boss in Thunder Bluff, Orgrimmar and Undercity",
	Tuning.escorts.thunderbluff and Tuning.escorts.orgrimmar and Tuning.escorts.undercity)

-- Plays an untouchable run without a bot, logging fights and Wind Rider flights.
local function BossRun(seed, seconds)
	local world = World.New(seed, copy(Tuning))
	local fights, flights, spears = {}, {}, {}
	while world.time < seconds do
		world.safeLeft = 1
		world:Step(0.05)
		for _, event in ipairs(world:DrainEvents()) do
			if event.type == "bossStart" then
				fights[#fights + 1] = { zone = world.zoneIndex, key = world.zoneKey, start = world.time, course = world.course, needed = event.needed, spears = 0 }
			elseif event.type == "escortStart" then
				-- A leader takes a boss's turn.
				fights[#fights + 1] = { zone = world.zoneIndex, key = world.zoneKey, start = world.time, course = world.course, escort = true, spears = 0 }
			elseif event.type == "bossEnd" then
				local fight = fights[#fights]
				fight.ends, fight.endCourse, fight.result, fight.points = world.time, world.course, event.result, event.points
			elseif event.type == "powerup" and event.role == "windRider" then
				flights[#flights + 1] = world.time
			elseif event.type == "zone" and fights[#fights] and not fights[#fights].ends then
				fights[#fights].zoneChanged = true
			end
		end
		for _, entity in ipairs(world.entities) do
			if entity.role == "spear" and not entity.counted then
				entity.counted = true
				spears[#spears + 1] = entity.arrive
			end
		end
	end
	-- Spears spawn ahead, so they're counted against the fight they arrive in.
	for _, fight in ipairs(fights) do
		for _, at in ipairs(spears) do
			if at >= fight.start and at <= (fight.ends or math.huge) then
				fight.spears = fight.spears + 1
			end
		end
	end
	return world, fights, flights
end

do
	local scheduleOk, gapOk, bosslessOk, pauseOk, supplyOk, flightOk = true, true, true, true, true, true
	local scheduleDetail, supplyDetail
	local met = 0
	for seed = 1, math.max(4, math.min(seedCount, 8)) do
		local world, fights, flights = BossRun(seed, 420)
		met = met + #fights
		-- The first boss (or leader) is in zone 3 to 6, or later only when every
		-- zone from 6 up to it takes none (a boss due there is passed on).
		local first = fights[1]
		if not first or first.zone < 3 then
			scheduleOk = false
		else
			for zone = 6, first.zone - 1 do
				if TakesBoss(world:ZoneKey(zone)) then
					scheduleOk = false
					scheduleDetail = ("seed %d: first boss in zone %d"):format(seed, first.zone)
				end
			end
		end
		for index, fight in ipairs(fights) do
			-- A boss only where there is one, a leader only in a capital.
			if fight.escort then
				bosslessOk = bosslessOk and not HasBoss(fight.key) and Tuning.escorts[fight.key] ~= nil
			else
				bosslessOk = bosslessOk and HasBoss(fight.key)
			end
			-- 3 to 6 zones after the last, or later only when the zones from 6
			-- on up to it have no boss.
			if index > 1 then
				local previous = fights[index - 1].zone
				local ok = fight.zone - previous >= 3
				for zone = previous + 6, fight.zone - 1 do
					if TakesBoss(world:ZoneKey(zone)) then
						ok = false
					end
				end
				if not ok then
					gapOk = false
					scheduleDetail = ("seed %d: bosses in zones %d and %d"):format(seed, previous, fight.zone)
				end
			end
			if fight.ends then
				-- The zone clock stood still, and the zone didn't change.
				if math.abs(fight.endCourse - fight.course) > 0.05 or fight.zoneChanged then
					pauseOk = false
				end
				if fight.spears < fight.needed then
					supplyOk = false
					supplyDetail = ("seed %d zone %d: %d spears for %d"):format(seed, fight.zone, fight.spears, fight.needed)
				end
			end
			-- No Wind Rider flight still on when a boss turns up.
			for _, at in ipairs(flights) do
				if not fight.escort and at < fight.start and at + Tuning.durations.windRider > fight.start - 0.5 then
					flightOk = false
				end
			end
		end
	end
	check("bosses turn up", met > 0, met)
	check("first boss in zone 3 to 6, or the next zone with a boss", scheduleOk, scheduleDetail)
	check("next boss 3 to 6 zones later, or the next zone with a boss", gapOk, scheduleDetail)
	check("bosses only in zones that have one", bosslessOk)
	check("zone clock stops during a fight", pauseOk)
	check("every fight offers enough spears", supplyOk, supplyDetail)
	check("no Wind Rider flight runs into a boss", flightOk)
end

-- A fight on demand: the next boss is made due now, in the current zone.
local function FightWorld(seed)
	local world = World.New(seed, copy(Tuning))
	world:Step(0.05)
	world:DrainEvents()
	world.entities = {}
	world.cursor = 1e9
	-- Due at once: the zone that has a boss is this one, already under way.
	world.zoneKey = "westfall"
	world.zoneOrder[world.zoneIndex] = "westfall"
	world.bossZone = world.zoneIndex
	world.paused = world.paused - (world:BossStart() - world.time)
	return world
end

local function Events(world, kind)
	local found = {}
	for _, event in ipairs(world:DrainEvents()) do
		if event.type == kind then
			found[#found + 1] = event
		end
	end
	return found
end

do
	-- Taking the spears drives the boss off, for 50 each and 500 at the end.
	local world = FightWorld(51)
	world:Step(Tuning.step * 2)
	local started = Events(world, "bossStart")
	check("boss turns up when due", #started == 1 and world.boss and world.boss.name == "Edwin VanCleef", #started)
	local needed = world.boss.needed
	world.safeLeft = 1e9
	for _ = 1, needed do
		world:AddEntity("spear", world.runner.lane, world.time + 0.2, 0.9)
		for _ = 1, 60 do
			world:Step(Tuning.step)
		end
	end
	check("spears hit the boss", world.spearHits == needed, world.spearHits)
	check("enough spears drive the boss off", world.boss.state == "driven" and world.bossesDriven == 1)
	check("driving off scores " .. Tuning.points.bossDriven .. " plus " .. Tuning.points.spear .. " a spear",
		world.bossPoints == Tuning.points.bossDriven + needed * Tuning.points.spear, world.bossPoints)
	local course = world.course
	for _ = 1, 120 do
		world:Step(Tuning.step)
	end
	check("zone clock runs again after the boss leaves", world.course > course + 0.5)
	check("next boss 3 or more zones on", world.bossZone and world.bossZone >= world.boss.zone + 3, world.bossZone)

	-- Spears after the fight do nothing.
	world:AddEntity("spear", world.runner.lane, world.time + 0.2, 0.9)
	for _ = 1, 60 do
		world:Step(Tuning.step)
	end
	check("a spear with no boss out scores nothing", world.spearHits == needed)
end

do
	-- Lasting until the boss gives up is worth 150.
	local world = FightWorld(52)
	world.safeLeft = 1e9
	local seconds = 0
	while seconds < Tuning.boss.limit + 1 do
		world.safeLeft = 1e9
		world:Step(0.05)
		seconds = seconds + 0.05
	end
	check("the boss gives up after " .. Tuning.boss.limit .. " seconds", world.boss.state == "survived" and world.bossesSurvived == 1, world.boss.state)
	check("lasting it out scores " .. Tuning.points.bossSurvived, world.bossPoints == Tuning.points.bossSurvived, world.bossPoints)
end

do
	-- The boss takes the throws still in its hand with it, and the spears.
	local world = FightWorld(53)
	world.cursor = world.time + 0.5
	world.safeLeft = 1e9
	for _ = 1, 120 do
		world.safeLeft = 1e9
		world:Step(Tuning.step)
	end
	local waiting = 0
	for _, entity in ipairs(world.entities) do
		if entity.thrown and entity.phase == "waiting" then
			waiting = waiting + 1
		end
	end
	check("the boss throws hazards", waiting > 0, waiting)
	world.boss.hits = world.boss.needed - 1
	world:AddEntity("spear", world.runner.lane, world.time + 0.2, 0.9)
	for _ = 1, 60 do
		world.safeLeft = 1e9
		world:Step(Tuning.step)
	end
	local left, spears = 0, 0
	for _, entity in ipairs(world.entities) do
		if entity.thrown and entity.phase == "waiting" then
			left = left + 1
		elseif entity.role == "spear" then
			spears = spears + 1
		end
	end
	check("unthrown hazards leave with the boss", world.boss.state == "driven" and left == 0, left)
	check("spears leave with the boss", spears == 0, spears)
end

do
	-- A Stampede running out mid-fight slows you, which moves where throws
	-- leave and land; a hazard already down stays down, one in the air stays up.
	local world = FightWorld(54)
	world.cursor = world.time + 0.5
	world.powerups.stampede = 30
	local backwards = false
	local seen = {}
	for step = 1, 2400 do
		world.safeLeft = 1e9
		if step == 600 then
			world.powerups.stampede = 0.01
		end
		world:Step(Tuning.step)
		for _, entity in ipairs(world.entities) do
			if entity.thrown then
				local order = ({ waiting = 1, flying = 2, landed = 3 })[entity.phase]
				if seen[entity] and order < seen[entity] then
					backwards = true
				end
				seen[entity] = order
			end
		end
	end
	check("a throw never goes back to the boss's hand or back into the air", not backwards)
end

do
	-- The deciding spear and a crash in the same step: the spear still counts.
	local world = FightWorld(55)
	world:Step(Tuning.step * 2)
	world:DrainEvents()
	world.boss.hits = world.boss.needed
	world.bossBeaten = true
	world.safeLeft, world.shield, world.powerups = 0, false, {}
	world:AddEntity("block", world.runner.lane, world.time + Tuning.step, 0)
	world:Step(Tuning.step * 1.5)
	check("a deciding spear counts even with a crash in the same step",
		world.over and world.boss.state == "driven" and world.bossPoints >= Tuning.points.bossDriven,
		tostring(world.over) .. " " .. world.boss.state)
end

-- Orc runs ----------------------------------------------------------------------

local OrcRun = ns.OrcRun
check("name fingerprint is fixed", OrcRun.NameKey("Test") == "7c9e6865", OrcRun.NameKey("Test"))
check("name fingerprint ignores case", OrcRun.NameKey("TEST") == OrcRun.NameKey("test"))
check("name fingerprints differ", OrcRun.NameKey("Testa") ~= OrcRun.NameKey("Testb"))
check("name fingerprint skips the surname separator", OrcRun.NameKey("Grunk Smasher") == OrcRun.NameKey("Grunk-Smasher")
	and OrcRun.NameKey("Grunk Smasher") == OrcRun.NameKey("grunksmasher"))
check("one target listed", (function()
	local targets = 0
	for _ in pairs(OrcRun.targets) do targets = targets + 1 end
	return targets == 1
end)())
do
	local targets = OrcRun.targets
	OrcRun.targets = { [OrcRun.NameKey("Grunk Smasher")] = true, [OrcRun.NameKey("Testy")] = true }
	check("target by full name", OrcRun.RoleFor("Grunk Smasher", "Grunk") == "target")
	check("target by first name", OrcRun.RoleFor("Testy Mctest", "Testy") == "target")
	check("anyone else has no role", OrcRun.RoleFor("Someone", "Someone") == nil)
	check("no name has no role", OrcRun.RoleFor(nil, nil) == nil)
	OrcRun.targets = targets
end
-- Odds: about 1 in 5 for the target until they've had one, every run when
-- forced, never for anyone else. Once unlocked, the character's own 1 in N,
-- or none when switched off.
do
	local rng = ns.Random.New(99)
	local rolls = 20000
	local cases = {
		target = { "target" },
		none = { nil },
		forced = { nil, true },
		every12 = { nil, false, { unlocked = true, every = 12 } },
		every2 = { "target", false, { unlocked = true, every = 2 } },
		off = { "target", false, { unlocked = true, on = false, every = 2 } },
		-- A record not yet unlocked keeps the role's odds.
		locked = { "target", false, { every = 2 } },
	}
	local counts = {}
	for _ = 1, rolls do
		for key, case in pairs(cases) do
			if OrcRun.Roll(case[1], case[2], rng:Next(), case[3]) then
				counts[key] = (counts[key] or 0) + 1
			end
		end
	end
	local function share(key) return (counts[key] or 0) / rolls end
	check("target gets about 1 run in 5", near(share("target"), 1 / 5, 0.012), share("target"))
	check("nobody else gets one", share("none") == 0, share("none"))
	check("forced is every run", share("forced") == 1, share("forced"))
	check("unlocked: 1 in 12 as set", near(share("every12"), 1 / 12, 0.008), share("every12"))
	check("unlocked: 1 in 2 as set", near(share("every2"), 1 / 2, 0.015), share("every2"))
	check("switched off: none", share("off") == 0, share("off"))
	check("not unlocked: the role's odds", near(share("locked"), 1 / 5, 0.012), share("locked"))
	check("1 in N kept from 2 to 20", OrcRun.Every({ every = 1 }) == 2 and OrcRun.Every({ every = 99 }) == 20
		and OrcRun.Every({ every = 7.6 }) == 7 and OrcRun.Every(nil) == 5 and OrcRun.Every({ every = "x" }) == 5)
	check("1 in N steps and wraps", OrcRun.StepEvery({ every = 5 }, 1) == 6 and OrcRun.StepEvery({ every = 20 }, 1) == 2
		and OrcRun.StepEvery({ every = 2 }, -1) == 20)
end

-- An untouchable orc run: what's on the road, speeds, Tauren movement, dodges.
do
	local world = World.New(11, Tuning, { mode = "orc" })
	local roles, seen = {}, {}
	local startBehind, rising, orcSteady, taurenRising = true, true, true, true
	local lastTauren = world.taurenSpeed
	while world.time < 150 do
		world.safeLeft = 1e9
		world:Step(0.05)
		world:DrainEvents()
		if not near(world.speed, Rules.Speed(Tuning, 0)) then
			orcSteady = false
		end
		if world.taurenSpeed < lastTauren - 1e-9 then
			taurenRising = false
		end
		lastTauren = world.taurenSpeed
		for _, entity in ipairs(world.entities) do
			roles[entity.role] = true
			if entity.role == "tauren" then
				if not seen[entity.id] then
					startBehind = startBehind and entity.y < 0 and entity.y >= -Tuning.orcRun.spawnBehind - 1e-6
				elseif entity.y < seen[entity.id] - 1e-9 then
					rising = false
				end
				seen[entity.id] = entity.y
			end
		end
	end
	local others = {}
	for role in pairs(roles) do
		if role ~= "tauren" and role ~= "coin" and role ~= "gem" then
			others[#others + 1] = role
		end
	end
	check("orc run: only Tauren and tokens on the road", #others == 0 and roles.tauren and roles.coin, table.concat(others, ", "))
	check("orc run: no bosses", world.boss == nil and world.bossZone == nil)
	check("orc run: Tauren start behind you", startBehind)
	check("orc run: Tauren only move up the road", rising)
	check("orc run: you keep the zone-1 speed", orcSteady)
	check("orc run: Tauren speed up", taurenRising and world.taurenSpeed > Rules.TaurenSpeed(Tuning, 0) + 10, world.taurenSpeed)
	check("orc run: zones advance", world.zoneIndex >= 6, world.zoneIndex)
	check("orc run: each Tauren past is a dodge", world.dodges > 50 and world.movePoints == world.dodges * Tuning.points.dodge, world.dodges)
end

-- One Tauren in another lane goes by for points; one in your lane tramples you.
do
	local world = World.New(12, Tuning, { mode = "orc" })
	world:Step(0.05)
	world.cursor, world.coinNext = 1e9, 1e9
	world.entities = {}
	world:DrainEvents()
	local other = world.runner.lane == 1 and 3 or 1
	world:AddEntity("tauren", other, world.time + 1, 0)
	for _ = 1, 240 do
		world:Step(Tuning.step)
	end
	local dodged = 0
	for _, event in ipairs(world:DrainEvents()) do
		if event.type == "dodge" then
			dodged = dodged + 1
		end
	end
	check("orc run: a Tauren in another lane is dodged once", not world.over and dodged == 1 and world.dodges == 1, dodged)
	world:AddEntity("tauren", world.runner.lane, world.time + 1, 0)
	for _ = 1, 240 do
		world:Step(Tuning.step)
	end
	check("orc run: a Tauren in your lane tramples you", world.over and world.crashRole == "tauren" and world.dodges == 1)
end

-- Slow and fast starts: the run starts at that speed, scores with its
-- multiplier, stays fair, and the planning bot gets through, orc runs too.
for _, choice in ipairs(Tuning.startSpeeds) do
	if choice.multiplier ~= 1 then
		local tuning = copy(Tuning)
		tuning.baseSpeed, tuning.scoreMultiplier = choice.speed, choice.multiplier
		local world = World.New(5, tuning)
		world:Step(0.05)
		check(("%s start begins at %d yd/s"):format(choice.name, choice.speed), near(world.speed, choice.speed + tuning.rampPerSecond * world.time, 0.01), world.speed)
		local timeline = RunTimeline(5, tuning, minutes * 60)
		table.sort(timeline, function(a, b)
			return a.t < b.t
		end)
		check(("%s start timeline"):format(choice.name), (Patterns.Feasible(timeline, tuning)))
		for _, mode in ipairs({ false, "orc" }) do
			local played = PlayBot(5, copy(tuning), minutes * 60, mode or nil)
			local label = ("bot survives a %s start%s"):format(choice.name, mode and " orc run" or "")
			check(label, not played.over, ("crashed into %s at %.1fs"):format(tostring(played.crashRole), played.time))
			local raw = played.tokenPoints + played.timePoints + played.movePoints + played.bossPoints
			check(label .. ": score multiplied", played.score == math.floor(raw * choice.multiplier), played.score)
		end
	end
end

-- Every orc run leaves a way through, and a planning bot gets through it.
for seed = 1, math.min(seedCount, 10) do
	local timeline = RunTimeline(seed, copy(Tuning), minutes * 60, "orc")
	table.sort(timeline, function(a, b)
		return a.t < b.t
	end)
	local ok, at = Patterns.Feasible(timeline, Tuning)
	check(("orc timeline seed %d"):format(seed), ok, at)
	local world = PlayBot(seed, copy(Tuning), minutes * 60, "orc")
	check(("bot survives orc run seed %d"):format(seed), not world.over,
		("trampled at %.1fs in zone %d"):format(world.time, world.zoneIndex))
	if seed == 1 then
		check("orc bot collects tokens and dodges", world.tokens > 20 and world.dodges > 100, ("%d tokens, %d dodges"):format(world.tokens, world.dodges))
	end
end

-- Guild messages ----------------------------------------------------------------

do
	local best = { score = 18905, tenths = 2421, tokens = 171, zones = 6, when = 1793900000 }
	local kind, decoded = Codec.Decode(Codec.EncodeBest(best))
	check("best round-trips", kind == "best" and decoded.score == 18905 and decoded.tenths == 2421 and decoded.when == 1793900000)
	check("request decodes", Codec.Decode(Codec.EncodeRequest()) == "request")
	check("rejects junk", Codec.Decode("hello") == nil)
	check("rejects negative", Codec.Decode("B|-5|10|1|1|1793900000") == nil)
	check("rejects missing field", Codec.Decode("B|5|10|1|1793900000") == nil)
	check("rejects decimals", Codec.Decode("B|5.5|10|1|1|1793900000") == nil)
	check("rejects huge score", Codec.Decode("B|999999999|10|1|1|1793900000") == nil)
	check("rejects extra field", Codec.Decode("B|5|10|1|1|1793900000|9") == nil)
	check("rejects non-string", Codec.Decode(nil) == nil)
	check("prefix fits 16 chars", #Codec.PREFIX <= 16)
	check("message fits 255 chars", #Codec.EncodeBest({ score = 100000000, tenths = 3600000, tokens = 1000000, zones = 100000, when = 9999999999 }) <= 255)
end

-- Zone models, event lists and Alliance joggers' lanes -------------------------------

do
	local world = World.New(7, copy(Tuning), { bosses = false })
	local later = world:AddEntity("low", 2, Tuning.zoneLength + 2, 0)
	local sooner = world:AddEntity("low", 2, 1, 0)
	check("an entity keeps the zone it arrives in", later.zoneKey == world:ZoneKey(2) and sooner.zoneKey == world:ZoneKey(1))
	world:DrainEvents()
	world:Emit({ type = "test" })
	local first = world:DrainEvents()
	check("drained events come back once", #first == 1 and first[1].type == "test" and #world:DrainEvents() == 0)

	-- A charger starts further off than the road's hazards, so its lane is
	-- never offered to an Alliance jogger, however soon it's due.
	local tuning = copy(Tuning)
	tuning.alliance = { chance = 1, minZone = 1, speedShare = 0.45 }
	local busy = World.New(3, tuning, { bosses = false })
	busy.speed = 20
	busy:AddEntity("charger", 1, 2.7, 0)
	busy:AddEntity("charger", 2, 2.7, 0)
	for _ = 1, 20 do
		busy:SpawnAlliance({}, 0, 6, 1)
	end
	local joggers, clear = 0, true
	for _, entity in ipairs(busy.entities) do
		if entity.role == "alliance" then
			joggers = joggers + 1
			clear = clear and entity.lane == 3
		end
	end
	check("Alliance joggers keep out of a charger's lane", joggers == 20 and clear, joggers)
end

-- Combos, gaps and zone twists -----------------------------------------------------

do
	local M = Rules.ComboMultiplier
	check("combo multiplier steps up every five moves, to three times",
		M(Tuning, 1) == 1 and M(Tuning, 5) == 1 and M(Tuning, 6) == 1.5 and M(Tuning, 11) == 2 and M(Tuning, 500) == 3)
	local world = World.New(5, copy(Tuning), { bosses = false })
	for _ = 1, 6 do
		world:ComboPoints(2)
	end
	check("a move deep in a combo pays more", world:ComboPoints(2) == 3 and world.combo == 7)
	check("a combo's timer is full just after a move", world:ComboLeft() == 1)
	world.movesAhead = true
	world.time = world.time + Tuning.combo.timeout / 2
	check("and half gone halfway to running down", near(world:ComboLeft(), 0.5, 1e-6), world:ComboLeft())
	world.time = world.time - Tuning.combo.timeout / 2
	check("a combo starts to run down after five seconds", Tuning.combo.timeout == 5)
	world.runner.flying = true
	world.time = world.time + Tuning.combo.timeout + 1
	world:UpdateCombo(Tuning.combo.timeout + 1)
	check("a Wind Rider flight doesn't end a combo", world.combo == 7)
	world.runner.flying = false
	world.movesAhead = false
	world.time = world.time + Tuning.combo.timeout + 1
	world:UpdateCombo(Tuning.combo.timeout + 1)
	check("a stretch with nothing to do doesn't end a combo", world.combo == 7)
	-- Left too long, it runs down by two every two seconds rather than ending.
	world.movesAhead = true
	world.time = world.time + Tuning.combo.timeout + 1
	world:UpdateCombo(0.01)
	local first = world.combo
	world.time = world.time + 0.5
	world:UpdateCombo(0.01)
	local held = world.combo
	world.time = world.time + Tuning.combo.decayEvery
	world:UpdateCombo(0.01)
	check("a combo left too long runs down in steps", first == 5 and held == 5 and world.combo == 3 and world.bestCombo == 7,
		("%d, %d, %d"):format(first, held, world.combo))
	check("a combo's timer stays empty while it runs down", world.combo > 0 and world:ComboLeft() == 0)
	for _ = 1, 3 do
		world.time = world.time + Tuning.combo.decayEvery
		world:UpdateCombo(0.01)
	end
	check("and ends once it has run right down", world.combo == 0)

	-- Pits: a ramp throws you over, to land past the far edge; a lane with
	-- no ramp drops you in; and every pit has a ramp.
	local function PitWorld(lane)
		local pitWorld = World.New(4, copy(Tuning), { bosses = false })
		pitWorld.cursor = 1e9
		local ramp = pitWorld:AddEntity("ramp", 2, 0.5, 0)
		ramp.leave = 2.0
		pitWorld:AddEntity("pitedge", 1, 0.5, 0)
		pitWorld:AddEntity("pitedge", 3, 0.5, 0)
		if lane ~= 2 then
			pitWorld:Input(lane < 2 and "left" or "right")
		end
		return pitWorld
	end
	local over = PitWorld(2)
	while over.time < 1.2 do
		over:Step(Tuning.step)
	end
	local high = over.runner.z
	over:Input("right")
	check("a ramp throws you over the pit", over.runner.launch ~= nil and high > 1.5 and not over.over and over.jumps == 1 and over.combo == 1, high)
	while over.time < 2.0 do
		over:Step(Tuning.step)
	end
	check("still in the air at the pit's far edge, though over a lane with no ramp", over.runner.launch ~= nil and not over.over)
	while over.time < 2.4 do
		over:Step(Tuning.step)
	end
	check("and sets you down past it", over.runner.launch == nil and over.runner.z == 0 and not over.over)
	local fell = PitWorld(1)
	while fell.time < 1.0 and not fell.over do
		fell:Step(Tuning.step)
	end
	check("a lane with no ramp drops you in the pit", fell.over and fell.crashRole == "pitedge")
	local ramped = true
	for _, pattern in ipairs(Patterns.LIST) do
		if pattern.pit and not (#pattern.rows == 1 and pattern.rows[1][2]:find("R") and not pattern.rows[1][2]:find("%.")) then
			ramped = false
		end
	end
	check("every pit has a ramp, and an edge or ramp in every lane", ramped)
	local edge, ramp = Rules.SHAPES.pitedge, Rules.SHAPES.ramp
	check("a ramp and the pit's edge beside it leave no spot between them and don't overlap",
		math.abs(edge.halfWidth + ramp.halfWidth + 2 * Tuning.runnerHalfWidth - (Tuning.lanes[2] - Tuning.lanes[1])) < 1e-9)
	check("a vent is stepped round", Rules.REQUIREMENT.vent == "avoid")

	-- Each twist is fair by its numbers, whatever the seeds above happened to meet.
	local reaction = Patterns.LIMITS.reaction
	local moveCost = Tuning.laneChangeTime + reaction
	local ice = Tuning.twists.winterspring
	check("ice spaces rows out enough for its slower lane changes", ice.spacing >= (ice.laneChange + reaction) / moveCost)
	local vents = Tuning.twists.burningsteppes
	check("a lava vent leaves time to step out of its lane and then to cross the road",
		Tuning.gapMin / 2 >= moveCost and Tuning.gapMin / 2 + vents.ventExtra >= 2 * moveCost)
	local wind = Tuning.twists.thousandneedles
	local windy = World.New(3, copy(Tuning), { bosses = false, zones = { "thousandneedles", "mulgore" } })
	windy.time = 0.5
	local first, firstLeft = windy:Wind()
	windy.time = wind.blowEvery + 0.5
	local second = windy:Wind()
	windy:ApplyTwist()
	check("the crosswind blows one way, then turns round, and the runner feels it",
		first == 1 and near(firstLeft, wind.blowEvery - 0.5, 1e-9) and second == -1 and windy.runner.wind == -1)
	check("no wind elsewhere", World.New(3, copy(Tuning), { bosses = false }):Wind() == nil)

	-- In the air the crosswind carries you one lane over.
	local lanes = Tuning.lanes
	local laneWidth = lanes[2] - lanes[1]
	-- An empty road in Thousand Needles at run time `at`, the runner in `lane`.
	local function Windy(at, lane)
		local world = World.New(3, copy(Tuning), { bosses = false, zones = { "thousandneedles", "mulgore" } })
		world.cursor = 1e9
		world.time = at
		world:Step(Tuning.step)
		local runner = world.runner
		runner.lane, runner.laneX, runner.x = lane, lanes[lane], lanes[lane]
		return world, runner
	end
	-- Steps until the runner is back on the ground and settled; returns how
	-- far out it got, and where it was at the top of the jump.
	local function Land(world, during)
		local runner = world.runner
		local least, most, top = runner.x, runner.x, nil
		for step = 1, 400 do
			if during then
				during(step)
			end
			local rising = runner.vz > 0
			world:Step(Tuning.step)
			if rising and runner.vz <= 0 and not top then
				top = runner.x
			end
			least, most = math.min(least, runner.x), math.max(most, runner.x)
			if step > 5 and runner.z == 0 and not runner.inAir and runner.offset == 0 and runner.laneX == lanes[runner.lane] then
				break
			end
		end
		return least, most, top
	end
	do
		local world, runner = Windy(1, 2)
		world:Input("jump")
		local least, most, top = Land(world)
		check("a jump in a wind blowing right lands one lane to the right", runner.lane == 3 and near(runner.x, lanes[3]), runner.lane)
		check("it's still over what it jumped at the top of the jump", top and top - lanes[2] < 0.3 * laneWidth and top > lanes[2], top)
		check("and never leaves the road", least >= lanes[1] and most <= lanes[3] + 1e-9)
	end
	do
		local world, runner = Windy(wind.blowEvery + 1, 2)
		world:Input("jump")
		Land(world)
		check("a jump in a wind blowing left lands one lane to the left", runner.lane == 1 and near(runner.x, lanes[1]), runner.lane)
	end
	do
		local world, runner = Windy(1, 3)
		world:Input("jump")
		local _, most = Land(world)
		check("at the road's edge the wind has nowhere to carry you", runner.lane == 3 and near(most, lanes[3]), most)
	end
	do
		local world, runner = Windy(1, 2)
		world:Input("jump")
		Land(world, function(step)
			if step == 10 then
				world:Input("left")
			end
		end)
		check("changing lane against the wind in the air brings you down where you were", runner.lane == 2 and near(runner.x, lanes[2]), runner.lane)
	end
	do
		local world, runner = Windy(1, 2)
		world:Input("jump")
		Land(world, function(step)
			if step == 10 then
				world:Input("duck")
			end
		end)
		check("a jump cut short doesn't get half way, and comes back to its lane", runner.lane == 2 and near(runner.x, lanes[2]), runner.lane)
	end
	do
		-- Taking off 0.2 s before the wind turns: carried the old way all the way.
		local world, runner = Windy(wind.blowEvery - 0.2, 2)
		world:Input("jump")
		Land(world)
		check("the wind that carries a jump is the one it took off in", world:Wind() == -1 and runner.lane == 3, runner.lane)
	end
	do
		local world, runner = Windy(1, 1)
		runner:Launch(1.6, Tuning.pit.height)
		local _, most = Land(world)
		check("a ramp's throw is carried one lane, and no further", runner.lane == 2 and near(most, lanes[2]), most)
	end
	do
		local world, runner = Windy(1, 2)
		runner:SetFlying(true)
		for _ = 1, 120 do
			world:Step(Tuning.step)
		end
		check("on a Wind Rider the wind doesn't carry you", runner.lane == 2 and runner.x == lanes[2] and runner.z > 4)
		runner:SetFlying(false)
		Land(world)
		check("but it does on the drop afterwards", runner.lane == 3, runner.lane)
	end
	check("the wind carries you a whole lane over an ordinary jump, a quarter of it by the top",
		near(Rules.Blown(Tuning, Rules.BlowTime(Tuning)), laneWidth) and near(Rules.Blown(Tuning, Rules.BlowTime(Tuning) / 2), laneWidth / 4)
			and near(Rules.Blown(Tuning, 5), laneWidth))
	local function Named(name)
		for _, pattern in ipairs(Patterns.LIST) do
			if pattern.name == name then
				return pattern
			end
		end
	end
	do
		-- A ramp's coins lie along the blown flight, from the moment the ramp is
		-- touched: riding it passes right through each one and takes them all,
		-- even at the Slow starting speed, where the ramp is touched earliest.
		local pit = Named("pitOneRamp")
		local pick = Patterns.Pick
		Patterns.Pick = function()
			return pit, false
		end
		local slow = copy(Tuning)
		slow.baseSpeed = Tuning.startSpeeds[1].speed
		local world = World.New(3, slow, { bosses = false, zones = { "thousandneedles", "thousandneedles" } })
		world:Step(slow.step)
		Patterns.Pick = pick
		world.cursor = 1e9
		-- The first pit only.
		local ramp
		for _, entity in ipairs(world.entities) do
			if entity.role == "ramp" and (not ramp or entity.arrive < ramp.arrive) then
				ramp = entity
			end
		end
		local kept, coins = {}, {}
		for _, entity in ipairs(world.entities) do
			if entity.arrive <= ramp.leave then
				kept[#kept + 1] = entity
				if entity.role == "coin" then
					coins[#coins + 1] = entity
				end
			end
		end
		world.entities = kept
		local runner = world.runner
		runner.lane, runner.laneX, runner.x = ramp.lane, lanes[ramp.lane], lanes[ramp.lane]
		-- How far to the side of each coin the runner is as it arrives.
		local off, passed = 0, {}
		while not world.over and world.time < ramp.leave + 1 do
			world:Step(slow.step)
			for _, coin in ipairs(coins) do
				if not passed[coin] and world.time >= coin.arrive then
					passed[coin] = true
					off = math.max(off, math.abs(coin.x - runner.x))
				end
			end
		end
		check("a ramp's coins lie along the blown flight, and riding it takes them all",
			#coins > 2 and world.tokens == #coins and off < 0.25 and not world.over and runner.lane == ramp.lane + 1,
			("%d of %d coins, %.2f yards off, lane %d"):format(world.tokens, #coins, off, runner.lane))
	end
	do
		-- Logs right across, due just as the wind turns: only used if they can
		-- be put off until it has settled and still be over in the room given.
		local world = World.New(3, copy(Tuning), { bosses = false, zones = { "thousandneedles", "mulgore" } })
		local logs = Named("logJump")
		local duration = Patterns.Duration(logs, 1)
		local function None()
			return nil
		end
		world.cursor = wind.blowEvery
		check("a chunk isn't put off for the wind past the room it has",
			world:PickForWind(1, 1, logs, false, None, nil, duration + 0.5) == nil and world.cursor == wind.blowEvery, world.cursor)
		check("with room for it, it's put off until the wind has settled",
			world:PickForWind(1, 1, logs, false, None, nil, duration + 0.7) == logs and near(world.cursor, wind.blowEvery + 0.7), world.cursor)
		world.cursor = wind.blowEvery
		check("nor is a ramp laid just after the wind turns", not world:WindFits({ { t = 0, lane = 1, code = "R" } }, world.cursor, 1)
			and world:WindFits({ { t = 0, lane = 1, code = "R" } }, world.cursor + wind.blowQuiet, 1))
	end

	-- The fairness check knows a jump in the wind lands a lane over.
	do
		local function Way(codes, direction)
			local items = {}
			for lane = 1, 3 do
				local code = codes:sub(lane, lane)
				if code ~= "." then
					items[#items + 1] = { t = 5, lane = lane, code = code, wind = code == "L" and direction or nil }
				end
			end
			return Patterns.Feasible(items, Tuning)
		end
		local ok, states = Way("LBB", -1)
		check("a jump at the road's edge, blown outward, lands where it was", ok and #states == 1 and states[1].lane == 1 and states[1].at == 1)
		check("a jump blown into a block is no way through", not Way("LBB", 1))
		ok, states = Way("LLB", 1)
		check("a jump blown over another thing to jump lands in its lane", ok and #states == 1 and states[1].lane == 2 and states[1].at == 1)
		check("a jump with a block either side is no way through in any wind", not Way("BLB", 1) and not Way("BLB", -1))
		ok, states = Way("BLB", nil)
		check("without wind it still is", ok and states[1].lane == 2)
		-- With no time to get to another lane, from lane 1:
		local function From(direction)
			local items = {
				{ t = 5, lane = 1, code = "L", wind = direction },
				{ t = 5, lane = 2, code = "H" },
			}
			return (Patterns.Feasible(items, Tuning, { { lane = 1, t = 4.9, jump = -1000, duck = -1000 } }))
		end
		check("a jump blown under a high bar is no way through", not From(1) and From(-1))
		-- For a moment after a blown jump it's still over the lane it left.
		local function Then(after, direction)
			local items = {
				{ t = 5, lane = 1, code = "L", wind = direction },
				{ t = 5 + after, lane = 1, code = "B" },
			}
			return (Patterns.Feasible(items, Tuning, { { lane = 1, t = 4.9, jump = -1000, duck = -1000 } }))
		end
		check("a block in the lane just jumped from, too soon after, is no way through in the wind", not Then(0.3, 1) and Then(0.3, nil))
		check("but it is once the wind has carried the jump clear", Then(Patterns.LIMITS.blowClear, 1))
		-- Two jumps that come down in the same lane, one blown there and one
		-- not: the one that wasn't blown is kept, as it isn't over the lane
		-- the other left.
		local both = {
			{ t = 5, lane = 2, code = "L", wind = 1 },
			{ t = 5, lane = 3, code = "L", wind = 1 },
			{ t = 5.3, lane = 2, code = "B" },
		}
		check("of two jumps that land in one lane, the one not blown there is kept",
			(Patterns.Feasible(both, Tuning, { { lane = 2, t = 4.9, jump = -1000, duck = -1000 }, { lane = 3, t = 4.9, jump = -1000, duck = -1000 } })))
		-- How long that can be: a jump taken at the last moment (just high
		-- enough as the log reaches it) is carried clear of whatever stands in
		-- its lane this long after the log's row, at the slowest speed.
		local low = Rules.SHAPES.low
		local rise = (Tuning.jumpSpeed - math.sqrt(Tuning.jumpSpeed ^ 2 - 2 * Tuning.gravity * low.top)) / Tuning.gravity
		local need = 0
		for role, shape in pairs(Rules.SHAPES) do
			if Rules.OBSTACLE[role] and role ~= "low" then
				local clear = Rules.BlowTime(Tuning) * math.sqrt((shape.halfWidth + Tuning.runnerHalfWidth) / laneWidth)
				need = math.max(need, clear - rise + (shape.halfDepth - low.halfDepth) / Tuning.startSpeeds[1].speed)
			end
		end
		check("a blown jump's own lane is checked for as long as it can still be over it", Patterns.LIMITS.blowClear >= need, need)
	end

	-- Thousand Needles, run after run of it: nothing to jump arrives just after
	-- the wind turns, every chunk can be passed blown about, and it isn't all
	-- coins: there's still plenty to jump.
	for seed = 1, 3 do
		local world = World.New(seed, copy(Tuning), { bosses = seed == 3, recordTimeline = true, zones = { "thousandneedles", "thousandneedles" } })
		while world.time < 240 do
			world.safeLeft = 1e9
			world:Step(0.1)
			world:DrainEvents()
		end
		local jumps, early, unmarked = 0, 0, 0
		for _, record in ipairs(world.timeline) do
			if record.code == "R" and record.t % wind.blowEvery < wind.blowQuiet - 1e-9 then
				early = early + 1
			end
			if Patterns.REQUIREMENT[record.code] == "jump" then
				jumps = jumps + 1
				if record.t % wind.blowEvery < wind.blowQuiet - 1e-9 then
					early = early + 1
				end
				if record.wind ~= (math.floor(record.t / wind.blowEvery) % 2 == 0 and 1 or -1) then
					unmarked = unmarked + 1
				end
			end
		end
		table.sort(world.timeline, function(a, b)
			return a.t < b.t
		end)
		check(("crosswind seed %d: nothing to jump, and no ramp, arrives just after a turn"):format(seed), early == 0, early)
		check(("crosswind seed %d: each thing to jump knows its wind"):format(seed), unmarked == 0, unmarked)
		check(("crosswind seed %d: still plenty to jump"):format(seed), jumps > 40, jumps)
		check(("crosswind seed %d: every chunk can be passed"):format(seed), (Patterns.Feasible(world.timeline, Tuning)))
	end
	check("no jump is laid for a wind you might not take off in",
		wind.blowQuiet >= 0.586 + (Rules.SHAPES.low.halfDepth + Tuning.runnerHalfDepth) / Tuning.maxSpeed)
	-- Lava vents turn up, each with clear road either side: time to step out
	-- of its lane before it, and to cross the whole road after it.
	local vented = World.New(11, copy(Tuning), { bosses = false, recordTimeline = true, zones = { "mulgore", "burningsteppes" } })
	local ventAt = {}
	while vented.time < 120 do
		vented.safeLeft = 1e9
		vented:Step(0.1)
		vented:DrainEvents()
		for _, entity in ipairs(vented.entities) do
			if entity.role == "vent" then
				ventAt[entity.id] = entity.arrive
			end
		end
	end
	local vents, roomy = 0, true
	for _, at in pairs(ventAt) do
		vents = vents + 1
		for _, item in ipairs(vented.timeline) do
			local away = item.t - at
			if Patterns.REQUIREMENT[item.code] and math.abs(away) > 1e-9 and away > -moveCost + 1e-9 and away < 2 * moveCost - 1e-9 then
				roomy = false
			end
		end
	end
	check("lava vents turn up in Burning Steppes with clear road either side", vents > 5 and roomy, vents)
	check("spears on ice keep longer margins", select(3, World.New(2, copy(Tuning), { zones = { "winterspring", "mulgore" } }):Spacing(1)) == ice.spacing)

	local icy = World.New(9, copy(Tuning), { bosses = false, zones = { "winterspring", "mulgore" } })
	icy:Step(0.1)
	check("ice slows lane changes in its zone", icy.runner.laneChangeTime == ice.laneChange and icy:Twist() == icy.tuning.twists.winterspring)

	-- The skid: arriving in a lane on the ice, the runner slides past its
	-- middle and comes back.
	local plain = World.New(9, copy(Tuning), { bosses = false, zones = { "mulgore", "mulgore" } })
	plain:Step(0.1)
	check("ice makes lane changes skid in its zone, and only there",
		icy.runner.skid == ice.skid and icy.runner.skidBack == ice.skidBack and plain.runner.skid == nil)
	local lanes = Tuning.lanes
	local laneWidth = lanes[2] - lanes[1]
	local h = Tuning.step
	local rate = laneWidth / ice.laneChange
	local out = 2 * ice.skid / rate
	-- Its curve: out to its length, no faster than the lane change that led
	-- to it, and back.
	local most = 0
	for step = 0, math.floor((out + ice.skidBack) / h) do
		most = math.max(most, Rules.Skid(ice.skid, rate, ice.skidBack, step * h) or 0)
	end
	check("a skid goes out to its length and no further, then comes back",
		Rules.Skid(ice.skid, rate, ice.skidBack, 0) == 0 and near(Rules.Skid(ice.skid, rate, ice.skidBack, out), ice.skid, 1e-9)
			and most <= ice.skid + 1e-9 and Rules.Skid(ice.skid, rate, ice.skidBack, out + ice.skidBack + 1e-9) == nil, most)
	check("a skid starts no faster than the lane change before it", Rules.Skid(ice.skid, rate, ice.skidBack, h) <= rate * h + 1e-9)
	-- At its furthest it's still in reach of everything in its own lane, out
	-- of reach of everything in the next, and on the road: it changes how a
	-- lane change looks, not what's hit or picked up.
	local at = lanes[2] + ice.skid
	local same = Rules.Touches(lanes[2], 0, 0.5, at, 0, Tuning.runnerHeight) and not Rules.Touches(lanes[3], 0, 0.5, at, 0, Tuning.runnerHeight)
	for role, shape in pairs(Rules.SHAPES) do
		local reach = shape.halfWidth + Tuning.runnerHalfWidth
		same = same and ice.skid < reach and lanes[3] - at >= reach
		if Rules.OBSTACLE[role] then
			same = same and Rules.HitsObstacle(Tuning, role, lanes[2], 0, at, 0, Tuning.runnerHeight)
				and not Rules.HitsObstacle(Tuning, role, lanes[3], 0, at, 0, Tuning.runnerHeight)
		end
	end
	check("a skid reaches nothing in the next lane and leaves nothing in its own", same)
	check("a skid from an outside lane stays on the road", lanes[#lanes] + ice.skid + Tuning.runnerHalfWidth <= laneWidth * 1.5)

	local function Icy(skid)
		local runner = ns.Runner.New(Tuning)
		runner.laneChangeTime = ice.laneChange
		if skid then
			runner.skid, runner.skidBack = ice.skid, ice.skidBack
		end
		return runner
	end
	-- One lane change on the ground.
	local runner = Icy(true)
	runner:Input("right")
	local arrived, furthestAt, settled
	local furthest = 0
	for step = 1, 240 do
		runner:Update(h)
		local past = runner.x - lanes[3]
		if not arrived and past >= -1e-9 then
			arrived = step * h
		end
		if past > furthest then
			furthest, furthestAt = past, step * h
		end
		if arrived and not settled and past == 0 and runner.slide == 0 and step * h > arrived + h then
			settled = step * h
		end
	end
	check("on ice a lane change reaches the lane as soon as ever, then skids past it",
		arrived and furthestAt and near(arrived, ice.laneChange, h) and near(furthest, ice.skid, 0.01) and near(furthestAt, ice.laneChange + out, 2 * h),
		("%.3f s, %.3f yd at %.3f s"):format(arrived or -1, furthest, furthestAt or -1))
	check("and comes back to the middle of the lane",
		settled and near(settled, ice.laneChange + out + ice.skidBack, 3 * h) and runner.x == lanes[3] and runner.slideAt == nil, settled)
	-- One that ends in the air doesn't skid, nor one off the ice.
	local function Past(runner, jump)
		if jump then
			runner:Input("jump")
			runner:Update(h)
		end
		runner:Input("right")
		local past = 0
		for _ = 1, 240 do
			runner:Update(h)
			past = math.max(past, runner.x - lanes[3])
		end
		return past
	end
	check("a lane change that ends in the air doesn't skid", Past(Icy(true), true) == 0)
	check("nor does one off the ice", Past(Icy(false)) == 0)

	-- Turned back at once, it's only a wobble: the skid is as much of the
	-- whole as the lane change ran of a lane.
	local turned = Icy(true)
	turned:Input("right")
	turned:Update(h)
	turned:Update(h)
	turned:Input("left")
	local wobble = 0
	for _ = 1, 240 do
		turned:Update(h)
		wobble = math.max(wobble, lanes[2] - turned.x)
	end
	check("a lane change turned back at once skids only as far as it ran",
		wobble > 0 and wobble < ice.skid * 3 * rate * h / laneWidth and turned.x == lanes[2] and turned.slide == 0, wobble)
	-- A twist that gives a skid and no time to come back in still works:
	-- it's over as soon as it's out.
	local bare = Icy(false)
	bare.skid = ice.skid
	check("a skid with no time to come back in comes straight back",
		Rules.Skid(ice.skid, rate, nil, out + h) == nil and Past(bare) > 0 and bare.x == lanes[3] and bare.slide == 0)
	-- The runner's sideways speed, which its lean and the spray are drawn by.
	local mover = Icy(true)
	mover:Input("right")
	mover:Update(h)
	mover:Update(h)
	local moving = mover.vx
	for _ = 1, 240 do
		mover:Update(h)
	end
	check("the runner knows its sideways speed", near(moving, rate, 1e-6) and mover.vx == 0, moving)

	-- In a real run: at the skid's furthest, a coin in your lane is still
	-- taken and a wall in the next lane still missed.
	local slid = World.New(9, copy(Tuning), { bosses = false, zones = { "winterspring", "winterspring" } })
	slid:Step(0.1)
	slid.entities = {}
	slid.cursor = 1e9
	slid.safeLeft = 0
	local slider = slid.runner
	slider.lane, slider.laneX, slider.x = 1, lanes[1], lanes[1]
	slid:Step(0.1)
	local peak = slid.time + ice.laneChange + out
	slid:AddEntity("coin", 2, peak, 0.9)
	slid:AddEntity("wall", 3, peak, 0)
	slid:Input("right")
	local reached = 0
	while slid.time < peak + 0.5 and not slid.over do
		slid:Step(h)
		reached = math.max(reached, slider.x - lanes[2])
	end
	check("skidding past a lane still takes its coin and misses the next lane's wall",
		not slid.over and slid.tokens == 1 and near(reached, ice.skid, 0.01), ("%d tokens, %.2f yd"):format(slid.tokens, reached))

	-- The same keys with and without the skid: the lane change itself is
	-- the same, and the two are only ever apart within the skid's length of
	-- the middle of one lane, where what's hit and picked up is the same.
	-- (The game's own generator, which gives the same numbers on Lua 5.1 and 5.3.)
	local keys = ns.Random.New(246353)
	local function Chance()
		return keys:Next()
	end
	local apart, off, differ = 0, 0, 0
	for _ = 1, 120 do
		local with, without = Icy(true), Icy(false)
		for _ = 1, 600 do
			local roll = Chance()
			local key = roll < 0.015 and "left" or roll < 0.03 and "right" or roll < 0.034 and "jump" or nil
			if key then
				with:Input(key)
				without:Input(key)
			end
			with:Update(h)
			without:Update(h)
			if with.laneX ~= without.laneX or with.lane ~= without.lane or with.z ~= without.z then
				differ = differ + 1
			end
			if with.x ~= without.x then
				apart = apart + 1
				local from = math.huge
				for _, x in ipairs(lanes) do
					from = math.min(from, math.max(math.abs(with.x - x), math.abs(without.x - x)))
				end
				off = math.max(off, from)
			end
		end
	end
	check("with the same keys, a skidding runner is only ever apart from a plain one near the middle of a lane",
		apart > 1000 and differ == 0 and off <= ice.skid + 1e-9, ("%d steps apart, %.3f yd off"):format(apart, off))
end

-- The other zones' twists --------------------------------------------------------

do
	local twists = Tuning.twists
	local named = true
	for _, key in ipairs(World.DEFAULT_ZONES) do
		if key ~= "mulgore" and not Tuning.escorts[key] and not (twists[key] and twists[key].name) then
			named = false
		end
	end
	check("every zone but Mulgore and the Horde capitals has a named twist", named and twists.mulgore == nil
		and not twists.thunderbluff and not twists.orgrimmar and not twists.undercity)
	local pits = true
	for _, zone in ipairs(ns.Zones) do
		local pit = zone.pit
		pits = pits and pit and type(pit.name) == "string" and #pit.floor == 3 and #pit.glow == 3
	end
	check("every zone has its own kind of pit", pits)
	check("Burning Steppes' pits are fire and Winterspring's ice",
		ns.ZonesByKey.burningsteppes.pit.name == "a pit of fire" and ns.ZonesByKey.winterspring.pit.name == "an icy crevasse")
	local arnak = ns.ZonesByKey.thousandneedles.boss.models
	check("Arnak Grimtotem has backups after his own look", #arnak >= 3)

	-- Runs a world through `seconds` untouchable, in Mulgore then `key` for
	-- good, and returns it with every entity it ever had, by id.
	-- With `bosses`, bosses (or leaders in their place) come as usual; the
	-- last leader seen comes back fourth.
	local function Visit(key, seconds, tuning, seed, bosses)
		local world = World.New(seed or 13, tuning or copy(Tuning), { bosses = bosses or false, recordTimeline = true, zones = { "mulgore", key } })
		local met, events, escort = {}, {}, nil
		while world.time < seconds do
			world.safeLeft = 1e9
			world:Step(0.1)
			for _, event in ipairs(world:DrainEvents()) do
				events[#events + 1] = { type = event.type, role = event.role }
			end
			for _, entity in ipairs(world.entities) do
				met[entity.id] = entity
			end
			escort = world.escort or escort
		end
		return world, met, events, escort
	end
	local function Count(met, test)
		local count = 0
		for _, entity in pairs(met) do
			if test(entity) then
				count = count + 1
			end
		end
		return count
	end
	local function Without(key)
		local tuning = copy(Tuning)
		tuning.twists = copy(Tuning.twists)
		tuning.twists[key] = nil
		return tuning
	end
	local function Has(pattern, code)
		for _, row in ipairs(pattern.rows) do
			if row[2]:find(code, 1, true) then
				return true
			end
		end
		return false
	end

	-- The Barrens: chargers a zone sooner, more of them, and two abreast.
	local rng = ns.Random.New(5)
	local early, pairs_, strays, plain, twisted = 0, 0, 0, 0, 0
	for _ = 1, 3000 do
		if Has(Patterns.Pick(rng, 2, true, nil, twists.barrens), "C") then
			early = early + 1
		end
		local usual = Patterns.Pick(rng, 5, true)
		if usual.twist or Has(Patterns.Pick(rng, 2, true), "C") then
			strays = strays + 1
		end
		if Has(usual, "C") then
			plain = plain + 1
		end
		local there = Patterns.Pick(rng, 5, true, nil, twists.barrens)
		if Has(there, "C") then
			twisted = twisted + 1
		end
		if there.name == "chargerPair" then
			pairs_ = pairs_ + 1
		end
	end
	check("the Barrens has chargers a zone sooner, and more of them, some abreast", early > 0 and twisted > plain * 1.5 and pairs_ > 0, ("%d, %d of %d"):format(early, twisted, plain))
	check("elsewhere chargers keep to their zones and never run abreast", strays == 0, strays)

	-- Un'Goro: the power-up pattern more often, and power-ups closer together.
	local usualUps, moreUps = 0, 0
	for _ = 1, 3000 do
		if Has(Patterns.Pick(rng, 5, true), "P") then
			usualUps = usualUps + 1
		end
		if Has(Patterns.Pick(rng, 5, true, nil, twists.ungoro), "P") then
			moreUps = moreUps + 1
		end
	end
	local function IsPowerup(entity)
		return Rules.POWERUP[entity.role] ~= nil
	end
	-- Counted over several runs: one run with short zones meets only a few,
	-- too few to tell apart (2 against 2 with Lua 5.1's numbers).
	local craterUps, plainUps = 0, 0
	for seed = 13, 17 do
		local _, crater = Visit("ungoro", 150, nil, seed)
		local _, craterPlain = Visit("ungoro", 150, Without("ungoro"), seed)
		craterUps = craterUps + Count(crater, IsPowerup)
		plainUps = plainUps + Count(craterPlain, IsPowerup)
	end
	check("Un'Goro has more power-ups", moreUps > usualUps * 1.5 and craterUps > plainUps,
		("%d against %d"):format(craterUps, plainUps))

	-- Westfall: more gems.
	local function IsGem(entity)
		return entity.role == "gem"
	end
	local _, loot = Visit("westfall", 150)
	local _, lootPlain = Visit("westfall", 150, Without("westfall"))
	check("Westfall has more gems", Count(loot, IsGem) > Count(lootPlain, IsGem) + 3, ("%d against %d"):format(Count(loot, IsGem), Count(lootPlain, IsGem)))

	-- Moonglade: floaty jumps, with rows spaced out to match.
	local moon = twists.moonglade
	local airtime = 2 * moon.jumpSpeed / moon.gravity
	check("moonlight spaces rows out enough for its longer jumps", moon.spacing >= (airtime + 0.05) / Patterns.LIMITS.jumpThenJump, airtime)
	local glade = World.New(9, copy(Tuning), { bosses = false, zones = { "moonglade", "mulgore" } })
	glade.cursor = 1e9
	glade:Step(0.05)
	glade:Input("jump")
	local hang, peak = 0, 0
	for _ = 1, 240 do
		glade:Step(Tuning.step)
		if glade.runner.z > 0 then
			hang = hang + Tuning.step
		end
		peak = math.max(peak, glade.runner.z)
	end
	check("a jump by moonlight hangs longer and goes higher", near(hang, airtime, 0.03) and peak > Tuning.jumpSpeed ^ 2 / (2 * Tuning.gravity), hang)
	check("and stays under a Wind Rider's height", peak < Tuning.flyHeight)

	-- Stormwind: more Alliance joggers.
	local function IsAlliance(entity)
		return entity.role == "alliance"
	end
	local _, city = Visit("stormwind", 150)
	local _, cityPlain = Visit("stormwind", 150, Without("stormwind"))
	check("Stormwind has more Alliance joggers", Count(city, IsAlliance) > Count(cityPlain, IsAlliance) * 1.5,
		("%d against %d"):format(Count(city, IsAlliance), Count(cityPlain, IsAlliance)))

	-- Darnassus: Thick Hide on the way in.
	local blessed, _, blessings = Visit("darnassus", Tuning.zoneLength + 0.5)
	local given = false
	for index, event in ipairs(blessings) do
		if event.type == "powerup" and event.role == "shield" and blessings[index - 1] and blessings[index - 1].type == "zone" then
			given = true
		end
	end
	check("Darnassus gives Thick Hide on the way in", blessed.shield and given)

	-- Ironforge: vents, as steam.
	local _, forge = Visit("ironforge", 150)
	check("Ironforge has steam vents", twists.ironforge.steam and Count(forge, function(entity) return entity.role == "vent" end) > 5)
	check("a steam vent leaves the same clear road as a lava vent", twists.ironforge.ventExtra >= twists.burningsteppes.ventExtra)

	-- Ashenvale: wisps along a way through, never where you can't go.
	local vale, wisps = Visit("ashenvale", 150)
	local caught, blockedWisps = 0, 0
	local avoid = { B = true, W = true, C = true, X = true }
	for _, entity in pairs(wisps) do
		if entity.role == "wisp" then
			caught = caught + 1
			for _, item in ipairs(vale.timeline) do
				if avoid[item.code] and item.lane == entity.lane and math.abs(item.t - entity.arrive) < 0.3 then
					blockedWisps = blockedWisps + 1
				end
			end
		end
	end
	check("Ashenvale has wisps, none of them in a blocked spot", caught > 30 and blockedWisps == 0, ("%d wisps, %d blocked"):format(caught, blockedWisps))
	local wispWorld = MoveWorld(51)
	wispWorld:AddEntity("wisp", wispWorld.runner.lane, wispWorld.time + 0.5, 0.9)
	RunFor(wispWorld, 1.0)
	check("a wisp is worth a point", wispWorld.tokenPoints == Tuning.points.wisp and wispWorld.tokens == 1, wispWorld.tokenPoints)

	-- The Horde capitals: a leader in place of a boss, and their gifts.
	local moveCost = Tuning.laneChangeTime + Patterns.LIMITS.reaction
	for _, key in ipairs({ "thunderbluff", "orgrimmar", "undercity" }) do
		local data = Tuning.escorts[key]
		local famous = false
		for _, list in ipairs(ns.Assets.joggers) do
			famous = famous or list.name == data.name
		end
		local _, plain = Visit(key, 150)
		local town, gifts = Visit(key, 400, nil, nil, true)
		local kinds, count, roomy, landed = {}, 0, true, true
		for _, entity in pairs(gifts) do
			if entity.gift then
				count = count + 1
				kinds[entity.role] = true
				landed = landed and entity.thrown and entity.throwMax < Tuning.escort.distance
				for _, item in ipairs(town.timeline) do
					local away = item.t - entity.arrive
					if Patterns.REQUIREMENT[item.code] and away > -moveCost + 1e-9 and away < 2 * moveCost - 1e-9 then
						roomy = false
					end
				end
			end
		end
		check(key .. " has a leader who is one of the famous faces", famous, data.name)
		check(key .. "'s leader throws gifts in turn, with clear road around each",
			-- (In short zones a leader may only have time for their first gift.)
			count > 2 and (kinds.coin or Tuning.zoneLength < 20) and kinds[data.gifts[1]] and roomy and landed,
			("%d pieces, coins %s, %s %s, roomy %s, landed %s"):format(count, tostring(kinds.coin), data.gifts[1], tostring(kinds[data.gifts[1]]), tostring(roomy), tostring(landed)))
		check(key .. " has no leader or gifts without a boss due", Count(plain, function(entity) return entity.gift end) == 0)
	end
	local soon = true
	for speed = Tuning.baseSpeed, Tuning.maxSpeed do
		local from = Tuning.escort.distance - 2
		-- (Past farSpeed the escort runs further ahead, as a boss stands further off.)
		local far = Rules.Far(Tuning, speed)
		if Rules.ThrowPhase(Tuning, speed * 0.4, speed, from, far) ~= "landed" or Rules.ThrowPhase(Tuning, from * far + 1, speed, from, far) ~= "waiting" then
			soon = false
		end
	end
	check("a gift is thrown from no further than the escort and lands 0.4 s or more ahead of you", soon)
	local _, _, _, escort = Visit("orgrimmar", 400, nil, nil, true)
	check("a leader keeps count of the gifts thrown and caught",
		escort and escort.name == "Thrall" and escort.thrown > 0 and escort.caught <= escort.thrown,
		escort and ("%d of %d"):format(escort.caught, escort.thrown))
	-- A leader turns up when a boss would, and goes when the zone ends.
	local leaving = World.New(13, copy(Tuning), { zones = { "mulgore", "orgrimmar", "westfall" } })
	local arrived, startLeft, zone
	while leaving.time < 900 and not (zone and leaving.zoneIndex > zone) do
		leaving.safeLeft = 1e9
		leaving:Step(0.1)
		for _, event in ipairs(leaving:DrainEvents()) do
			if event.type == "escortStart" and not zone then
				arrived, startLeft, zone = leaving.course - (leaving.zoneIndex - 1) * Tuning.zoneLength, leaving:EscortLeft(), leaving.zoneIndex
			end
		end
	end
	check("a leader turns up when a boss would, and goes when the zone ends",
		zone and math.abs(arrived - Tuning.boss.delay) < 0.2 and math.abs(startLeft - (Tuning.zoneLength - Tuning.boss.delay)) < 0.2 and leaving.escort == nil,
		zone and ("zone %d, at %.1f s, %.1f s left"):format(zone, arrived, startLeft))
	local unescorted = Visit("westfall", 40)
	check("no escort where there's none", unescorted.escort == nil)
	local lines = ns.Assets.quips.escort
	local schmoove = true
	for _, key in ipairs({ "thunderbluff", "orgrimmar", "undercity" }) do
		local own = lines[Tuning.escorts[key].name]
		schmoove = schmoove and own and #own > 0
		for _, line in ipairs(own or {}) do
			schmoove = schmoove and line:lower():find("schmoo") ~= nil
		end
	end
	for _, list in ipairs({ lines.general, lines.caught }) do
		for _, line in ipairs(list) do
			schmoove = schmoove and line:lower():find("schmoo") ~= nil
		end
	end
	check("every escort has lines of their own, and every line schmooves", schmoove)
	local giftWorld = MoveWorld(52)
	local gift = giftWorld:AddEntity("coin", giftWorld.runner.lane, giftWorld.time + 4, 0.9)
	gift.thrown, gift.gift, gift.phase, gift.throwMax = true, true, "waiting", Tuning.escort.distance - 2
	RunFor(giftWorld, 1.0)
	local inHand = giftWorld.entities[1] and giftWorld.entities[1].phase
	RunFor(giftWorld, 3.5)
	check("a gift waits, flies, lands and can then be taken", inHand == "waiting" and giftWorld.tokens == 1, tostring(inHand))
	-- A line of coins is one gift: thrown once, caught once.
	local lineWorld = MoveWorld(53)
	lineWorld.escort = { name = "Thrall", key = "orgrimmar", zone = lineWorld.zoneIndex, start = lineWorld.time, thrown = 0, caught = 0 }
	lineWorld.giftZone = nil
	lineWorld:SpawnGift({ gifts = { "coins" }, giftEvery = 6 }, lineWorld.zoneIndex, lineWorld.time + 4)
	for _, entity in ipairs(lineWorld.entities) do
		entity.lane, entity.x = lineWorld.runner.lane, Tuning.lanes[lineWorld.runner.lane]
	end
	local gifted = false
	local stop = lineWorld.time + 5
	while lineWorld.time < stop do
		lineWorld:Step(Tuning.step)
		for _, event in ipairs(lineWorld:DrainEvents()) do
			gifted = gifted or (event.type == "collect" and event.gift == true)
		end
	end
	check("a line of coins counts as one gift, thrown and caught once", lineWorld.escort.thrown == 1 and lineWorld.escort.caught == 1 and lineWorld.tokens == Tuning.escort.coins and gifted,
		("%d of %d, %d tokens"):format(lineWorld.escort.caught, lineWorld.escort.thrown, lineWorld.tokens))

	-- A bot gets through the zones whose twists change what's on the road.
	for _, key in ipairs({ "barrens", "moonglade", "ironforge", "thunderbluff" }) do
		local world = PlayBot(17, copy(Tuning), 110, nil, { "mulgore", key })
		check("bot survives " .. key, not world.over, ("crashed into %s at %.1fs in zone %d"):format(tostring(world.crashRole), world.time, world.zoneIndex))
	end
	-- And through Thousand Needles, zone after zone of it, blown a lane over
	-- by the crosswind on every jump, with its boss throwing into the wind too.
	for seed = 21, 23 do
		local world = PlayBot(seed, copy(Tuning), 150, nil, { "thousandneedles", "thousandneedles" })
		check(("bot survives the crosswind, seed %d"):format(seed), not world.over,
			("crashed into %s at %.1fs in zone %d"):format(tostring(world.crashRole), world.time, world.zoneIndex))
		if seed == 21 then
			check("the bot jumps in the crosswind, and meets its boss", world.jumps > 5 and world.bossesDriven + world.bossesSurvived > 0,
				("%d jumps, %d bosses"):format(world.jumps, world.bossesDriven + world.bossesSurvived))
		end
	end
end

-- Late zones: a higher top speed, layouts that unlock from zone 6 to 12, easy
-- layouts turning rare, and stragglers in the gaps.
do
	local top = Tuning.maxSpeed
	local boss = Tuning.boss
	check("the speed is still rising in zone 13", Rules.Speed(Tuning, 12 * L + Tuning.bumpTime) < top, Rules.Speed(Tuning, 12 * L + Tuning.bumpTime))
	check("and is capped in the end", Rules.Speed(Tuning, 40 * L) == top)
	check("an orc run's Tauren top out where they always did",
		Tuning.orcRun.maxSpeed == 38 and Rules.TaurenSpeed(Tuning, 40 * L) == Tuning.orcRun.maxSpeed + Tuning.orcRun.taurenLead, Rules.TaurenSpeed(Tuning, 40 * L))

	-- Past farSpeed a boss stands further off, in step with your speed, so a
	-- throw leaves its hand and lands as long before it reaches you.
	check("a boss stands no further off up to farSpeed, then in step with your speed",
		top > boss.farSpeed and Rules.Far(Tuning, Tuning.baseSpeed) == 1 and Rules.Far(Tuning, boss.farSpeed) == 1 and near(Rules.Far(Tuning, top), top / boss.farSpeed))
	local function Warning(speed)
		local far = Rules.Far(Tuning, speed)
		local thrown, landed
		for step = 300, 0, -1 do
			local t = step / 100
			local phase = Rules.ThrowPhase(Tuning, speed * t, speed, nil, far)
			thrown = thrown or (phase ~= "waiting" and t)
			landed = landed or (phase == "landed" and t)
		end
		return thrown, landed
	end
	local thrownAt, landedAt = Warning(boss.farSpeed)
	local thrownTop, landedTop = Warning(top)
	check("at the top speed a throw leaves and lands as long before it reaches you as at farSpeed",
		near(thrownTop, thrownAt, 0.011) and near(landedTop, landedAt, 0.011) and landedTop >= 0.9,
		("%.2f and %.2f s, not %.2f and %.2f"):format(thrownTop, landedTop, thrownAt, landedAt))
	local topTuning = copy(Tuning)
	topTuning.baseSpeed, topTuning.tempoStart, topTuning.gapStart = top, Tuning.tempoMin, Tuning.gapMin
	do
		local world = World.New(3, copy(topTuning), { bosses = false, zones = { "mulgore", "mulgore" } })
		world:Step(Tuning.step)
		world.cursor = 1e9
		local hazard = world:AddEntity("block", 2, world.time + 1.3, 0)
		hazard.thrown, hazard.phase = true, "waiting"
		world.safeLeft = 1e9
		world:Step(Tuning.step)
		check("in a run at the top speed, a throw 1.3 s away has left the boss's hand",
			world.speed == top and hazard.phase == "flying" and hazard.y > boss.throwMax, hazard.phase)
	end

	-- Layouts.
	local function Find(name)
		for _, pattern in ipairs(Patterns.LIST) do
			if pattern.name == name then
				return pattern
			end
		end
	end
	local unlocks, plain = {}, {}
	for _, pattern in ipairs(Patterns.LIST) do
		unlocks[pattern.minZone] = true
		if not pattern.needsDuck then
			plain[pattern.minZone] = true
		end
	end
	local every, everyPlain = true, true
	for _, zone in ipairs({ 6, 7, 8, 9, 10, 12 }) do
		every = every and unlocks[zone] == true
		everyPlain = everyPlain and plain[zone] == true
	end
	check("new layouts unlock in each of zones 6 to 10, and in zone 12", every)
	check("for a player with ducking off too", everyPlain)
	local easy = Find("coinLine")
	check("an easy layout is a third as likely from the zone it turns rare in",
		easy.rareFrom and near(Patterns.Weight(easy, nil, easy.rareFrom - 1), easy.weight) and near(Patterns.Weight(easy, nil, easy.rareFrom), easy.weight / 3))
	check("the power-up layout never turns rare", Find("powerup").rareFrom == nil)
	local function EasyShare(zone)
		local rng = ns.Random.New(77)
		local picks = 0
		for _ = 1, 4000 do
			if Patterns.Pick(rng, zone, true).rareFrom then
				picks = picks + 1
			end
		end
		return picks / 4000
	end
	local early, lateShare = EasyShare(6), EasyShare(14)
	check("so the late zones are mostly the harder layouts", lateShare < early / 2 and lateShare < 0.2, ("%.2f of picks in zone 6, %.2f in zone 14"):format(early, lateShare))

	-- A boss's throw of the tightest layouts may leave no spot for a spear.
	-- Once a throw has left out spears it should have had, the next are only
	-- layouts that leave one, so a late fight still offers enough.
	do
		local world = World.New(1, copy(Tuning), {})
		world.spearStretch = 1
		local function Room(name)
			return world:SpearRoom(Find(name), Tuning.tempoMin, Tuning.gapMin, 1)
		end
		check("the tightest layouts leave no spot for a spear and easier ones do",
			not Room("pillars") and not Room("staircase") and Room("blockWeave") and Room("highBar"))
		-- Fights from zone 12 on, in short zones so there are several.
		local short = copy(Tuning)
		short.zoneLength = 15
		local fights, lacking = 0, {}
		for seed = 1, 2 do
			local fought = World.New(seed, copy(short), {})
			local spears, current = {}, nil
			local realAdd = fought.AddEntity
			fought.AddEntity = function(self, role, ...)
				if role == "spear" and current then
					current.spears = current.spears + 1
				end
				return realAdd(self, role, ...)
			end
			while fought.time < 420 do
				fought.safeLeft = 1e9
				fought:Step(0.1)
				for _, event in ipairs(fought:DrainEvents()) do
					if event.type == "bossStart" then
						current = { zone = fought.boss.zone, needed = event.needed, spears = 0 }
					elseif event.type == "bossEnd" and current then
						if current.zone >= 12 then
							fights = fights + 1
							if current.spears < current.needed then
								lacking[#lacking + 1] = ("seed %d zone %d: %d for %d"):format(seed, current.zone, current.spears, current.needed)
							end
						end
						current = nil
					end
				end
			end
		end
		check("every fight from zone 12 on offers enough spears", fights >= 3 and #lacking == 0,
			("%d fights; %s"):format(fights, table.concat(lacking, ", ")))
	end
	-- An Alliance jogger that finds no clear lane after a chunk waits for the
	-- next gap, so they come as often among the tightest layouts.
	do
		local tuning = copy(Tuning)
		tuning.alliance = { chance = 1, minZone = 1, speedShare = 0.45 }
		local world = World.New(5, tuning, { bosses = false })
		world.entities = {}
		local function Joggers()
			local count = 0
			for _, entity in ipairs(world.entities) do
				count = count + (entity.role == "alliance" and 1 or 0)
			end
			return count
		end
		local wall = { { t = 1.8, lane = 1, code = "B" }, { t = 1.8, lane = 2, code = "B" }, { t = 1.8, lane = 3, code = "B" } }
		world:SpawnAlliance(wall, world.time, world.time + 2, 1)
		local held = Joggers() == 0 and world.allianceWaiting
		world.tuning.alliance.chance = 0
		world:SpawnAlliance({}, world.time, world.time + 5, 1)
		check("an Alliance jogger with no clear lane waits for the next gap, whatever its chance", held and Joggers() == 1 and not world.allianceWaiting)
	end

	-- The bot plays each layout on its own, at the top speed and the tightest
	-- spacing, one way round and then the other.
	do
		local pick = Patterns.Pick
		local stuck = {}
		for _, pattern in ipairs(Patterns.LIST) do
			if Patterns.HasHazard(pattern) then
				local flip = false
				Patterns.Pick = function()
					flip = not flip
					return pattern, flip
				end
				local played = PlayBot(7, copy(topTuning), 8, nil, { "mulgore", "mulgore" })
				if played.over then
					stuck[#stuck + 1] = ("%s (%s at %.1fs)"):format(pattern.name, tostring(played.crashRole), played.time)
				end
			end
		end
		Patterns.Pick = pick
		check("the bot gets through every layout at the top speed and the tightest spacing, either way round", #stuck == 0, table.concat(stuck, ", "))
	end
	-- And whole runs that start there: every zone's twist and the bosses.
	for seed = 1, 2 do
		local tuning = copy(topTuning)
		tuning.twists.darnassus = nil
		local played = PlayBot(seed, tuning, 100)
		check(("bot survives a run at the top speed from the start, seed %d"):format(seed), not played.over,
			("crashed into %s at %.1fs in zone %d"):format(tostring(played.crashRole), played.time, played.zoneIndex))
	end

	-- Stragglers.
	local straggler = Tuning.straggler
	check("no stragglers before their zone, then more each zone up to a cap",
		Rules.StragglerChance(Tuning, straggler.from - 1) == 0 and near(Rules.StragglerChance(Tuning, straggler.from), straggler.chance)
			and Rules.StragglerChance(Tuning, straggler.from + 1) > straggler.chance and Rules.StragglerChance(Tuning, 100) == straggler.max)
	-- By the numbers: half the shortest gap before one is time to step out of
	-- its lane, and what follows is time to cross the road, or to come down
	-- from a jump over it and jump again.
	local reaction = Patterns.LIMITS.reaction
	local function Roomy(spacing, laneChange, jump)
		local move = laneChange + reaction
		return Tuning.gapMin / 2 * spacing >= move and (Tuning.gapMin / 2 + straggler.extra) * spacing >= math.max(2 * move, jump + 0.05)
	end
	check("a straggler leaves time to step out of its lane, and then to cross the road or jump again",
		Roomy(1, Tuning.laneChangeTime, 2 * Tuning.jumpSpeed / Tuning.gravity))
	for key, twist in pairs(Tuning.twists) do
		if twist.spacing then
			check(key .. ": and with that zone's lane changes and jumps",
				Roomy(twist.spacing, twist.laneChange or Tuning.laneChangeTime, 2 * (twist.jumpSpeed or Tuning.jumpSpeed) / (twist.gravity or Tuning.gravity)))
		end
	end
	-- Everything that asks something of you in an untouchable run, and its pits.
	local function Road(seed, tuning, seconds, zones)
		local world = World.New(seed, tuning, { bosses = false, zones = zones, recordTimeline = true })
		local seen, hazards, pits = {}, {}, {}
		while world.time < seconds do
			world.safeLeft = 1e9
			world:Step(0.1)
			world:DrainEvents()
			for _, entity in ipairs(world.entities) do
				if not seen[entity.id] then
					seen[entity.id] = true
					if Rules.OBSTACLE[entity.role] then
						hazards[#hazards + 1] = { arrive = entity.arrive, role = entity.role, straggler = entity.straggler }
					elseif entity.role == "pit" then
						pits[#pits + 1] = { arrive = entity.arrive, leave = entity.leave }
					end
				end
			end
		end
		return world, hazards, pits
	end
	local function Count(list, test)
		local count = 0
		for _, item in ipairs(list) do
			if test(item) then
				count = count + 1
			end
		end
		return count
	end
	local function IsStraggler(hazard)
		return hazard.straggler
	end
	-- In an ordinary run: none before their zone, some after.
	do
		local _, hazards = Road(5, copy(Tuning), 13 * L)
		local soon = Count(hazards, function(hazard)
			return hazard.straggler and Rules.ZoneIndex(Tuning, hazard.arrive) < straggler.from
		end)
		check("stragglers turn up from their zone on, and never sooner", soon == 0 and Count(hazards, IsStraggler) > 3,
			("%d too soon, %d in all"):format(soon, Count(hazards, IsStraggler)))
	end
	-- With one after every chunk that can have one, from the start.
	local eager = copy(Tuning)
	eager.straggler = { from = 1, chance = 1, perZone = 0, max = 1, extra = straggler.extra }
	for _, duck in ipairs({ true, false }) do
		local tuning = copy(eager)
		tuning.duckEnabled = duck
		local world, hazards, pits = Road(11, tuning, 120, { "mulgore", "mulgore" })
		local label = duck and "" or " (ducking off)"
		local crowded, afterPit = 0, 0
		for _, hazard in ipairs(hazards) do
			if hazard.straggler then
				local gap = Rules.Gap(Tuning, Rules.ZoneIndex(Tuning, hazard.arrive))
				for _, other in ipairs(hazards) do
					if other ~= hazard and other.arrive > hazard.arrive - gap / 2 + 1e-6 and other.arrive < hazard.arrive + gap / 2 + straggler.extra - 1e-6 then
						crowded = crowded + 1
					end
				end
				for _, pit in ipairs(pits) do
					if hazard.arrive > pit.arrive and hazard.arrive < pit.leave + 1 then
						afterPit = afterPit + 1
					end
				end
			end
		end
		local count = Count(hazards, IsStraggler)
		check("a straggler has half a gap of clear road before it and its extra after" .. label, count > 20 and crowded == 0, ("%d stragglers, %d crowded"):format(count, crowded))
		check("no straggler follows a pit" .. label, #pits > 0 and afterPit == 0, ("%d pits, %d followed"):format(#pits, afterPit))
		local bars = Count(hazards, function(hazard) return hazard.straggler and hazard.role == "high" end)
		local lows = Count(hazards, function(hazard) return hazard.straggler and hazard.role == "low" end)
		local blocks = Count(hazards, function(hazard) return hazard.straggler and hazard.role == "block" end)
		check("a straggler is something to jump, duck or step round" .. label, lows > 0 and blocks > 0 and (bars > 0) == duck and lows + blocks + bars == count,
			("%d to jump, %d to duck, %d to step round"):format(lows, bars, blocks))
		SortByTime(world.timeline)
		local ok, at = Patterns.Feasible(world.timeline, tuning)
		check("a road with a straggler after every chunk can be passed" .. label, ok, at)
	end
	do
		local _, hazards = Road(11, copy(eager), 90, { "thousandneedles", "thousandneedles" })
		check("there are no stragglers in a crosswind", #hazards > 10 and Count(hazards, IsStraggler) == 0, Count(hazards, IsStraggler))
	end
	-- And the bot gets past them at the top speed, on ice and in moonlight too.
	local hot = copy(topTuning)
	hot.straggler = eager.straggler
	for _, key in ipairs({ "mulgore", "winterspring", "moonglade" }) do
		local played = PlayBot(9, copy(hot), 40, nil, { key, key })
		check(("bot gets past a straggler after every chunk in %s, at the top speed"):format(key), not played.over,
			("crashed into %s at %.1fs in zone %d"):format(tostring(played.crashRole), played.time, played.zoneIndex))
	end
end

print(("%d of %d checks passed (%d seeds, %d minutes each, bot time %.1fs)"):format(total - failures, total, seedCount, minutes, os.clock() - clock))
if failures > 0 then
	os.exit(1)
end
