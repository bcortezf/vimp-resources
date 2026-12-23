-- vimp-trainer, client side: the menu (html/) and what its items do in this game.
--
-- The page sends every choice to the 'action' callback as { id = ..., value = ... }; the answer carries a
-- line for the page to show and the state it draws (toggles, saved places, the world).

local open = false
local rights = { player = true, world = false, goTo = false }
local opts = {
	god = false, noclip = false, infAmmo = false, vehGod = false,
	noRagdoll = false, stamina = false, fastRun = false, superJump = false, neverWanted = false, policeIgnore = false,
	vehAutoRepair = false, seatbelt = false, showCoords = false, showSpeed = false,
	runRate = 3,   -- index into RUN_RATES
	power = 1,     -- index into POWERS (1: the vehicle's own)
	jumpProfile = 2, -- index into JUMP_PROFILES
	openKey = 1,     -- index into OPEN_KEYS
	padCombo = Config.Gamepad == false and 0 or 1, -- index into PAD_COMBOS (0: no controller chord)
}
-- The keys the menu can open with (Settings), the first being Config.Key. name: the page's KeyboardEvent.key; vk: for
-- RegisterRawKeymap. F2 to F11, Insert, Delete and ` are taken by VI:MP, larp, ViceHook or the menu itself.
local OPEN_KEYS = { { name = Config.Key or 'F1' } }
for _, k in ipairs({ { name = 'F1', vk = 0x70 }, { name = 'Home', vk = 0x24 }, { name = 'End', vk = 0x23 },
	{ name = 'PageUp', vk = 0x21 }, { name = 'PageDown', vk = 0x22 }, { name = 'Pause', vk = 0x13 } }) do
	if k.name ~= OPEN_KEYS[1].name then OPEN_KEYS[#OPEN_KEYS + 1] = k end
end
-- Menyoo's controller chords (XINPUT_GAMEPAD_* bits): hold the first button, then press the second, so a press the
-- other way round stays the game's; LB + RB works in either order.
local PAD_COMBOS = {
	{ name = 'RB + D-pad down', hold = 0x200, press = 0x2 },
	{ name = 'LB + RB', hold = 0x100, press = 0x200, either = true },
	{ name = 'LB + D-pad down', hold = 0x100, press = 0x2 },
	{ name = 'LB + D-pad right', hold = 0x100, press = 0x8 },
	{ name = 'RB + D-pad right', hold = 0x200, press = 0x8 },
	{ name = 'LB + Back', hold = 0x100, press = 0x20 },
	{ name = 'RB + Back', hold = 0x200, press = 0x20 },
	{ name = 'RB + D-pad left', hold = 0x200, press = 0x4 },
}
local RUN_RATES = { 1.25, 1.5, 2.0, 2.5, 3.0 }
local POWERS = { 1.0, 2.0, 5.0, 10.0, 25.0, 50.0 }
local JUMP_PROFILES = Config.JumpProfiles or {
	{ name = 'Low', forward = 4.0, up = 10.0, vehicleUp = 6.0 },
	{ name = 'Normal', forward = 8.0, up = 16.0, vehicleUp = 9.0 },
	{ name = 'High', forward = 12.0, up = 24.0, vehicleUp = 14.0 },
}
local driveActive = false
local players = {}         -- the other players, as the server listed them when the menu opened: { id, name }
local lastPlace = nil      -- where the player stood before the last teleport (Teleport > Back)
local savedMaxWanted = -1  -- the game's highest wanted level, kept while "Never wanted" is on
local lastCar = 0          -- the vehicle the trainer made last (deleted when it makes another)
local busy = false         -- a vehicle is being made
local world = nil          -- the server's world, as GlobalState says it

-- ---- helpers --------------------------------------------------------------------------------------
local function me() return PlayerPedId() end

local function myVehicle()
	local v = GetVehiclePedIsIn(me(), false)
	if v ~= 0 and DoesEntityExist(v) then return v end
	return 0
end

-- What moves when the player moves: the vehicle when driving.
local function mover()
	local v = myVehicle()
	return v ~= 0 and v or me()
end

local function hex(m) return ('0x%016X'):format(m) end

local function notify(text, kind)
	SendNUIMessage({ type = 'toast', text = text, kind = kind or 'info' })
end

-- Places the player saved, kept on this PC: "name|x|y|z" lines.
local function loadPlaces()
	local out = {}
	for line in (GetResourceKvpString('places') or ''):gmatch('[^\n]+') do
		local name, x, y, z = line:match('^(.-)|(%S+)|(%S+)|(%S+)$')
		if name and tonumber(x) then out[#out + 1] = { name = name, x = tonumber(x), y = tonumber(y), z = tonumber(z) } end
	end
	return out
end

local PERSIST_KEYS = {
	'god', 'infAmmo', 'vehGod', 'noRagdoll', 'stamina', 'fastRun', 'superJump', 'neverWanted', 'policeIgnore',
	'vehAutoRepair', 'seatbelt', 'showCoords', 'showSpeed', 'runRate', 'power', 'jumpProfile',
	'openKey', 'padCombo',
}

local function persistOpts()
	if Config.RememberOptions == false then return end
	local t = {}
	for _, k in ipairs(PERSIST_KEYS) do t[k] = opts[k] end
	SetResourceKvp('opts_v2', json.encode(t))
end

local function loadPersistedOpts()
	if Config.RememberOptions == false then return end
	local raw = GetResourceKvpString('opts_v2')
	if not raw then return end
	local o = json.decode(raw)
	if type(o) ~= 'table' then return end
	for _, k in ipairs(PERSIST_KEYS) do
		if o[k] ~= nil then opts[k] = o[k] end
	end
	if opts.runRate < 1 or opts.runRate > #RUN_RATES then opts.runRate = 3 end
	if opts.power < 1 or opts.power > #POWERS then opts.power = 1 end
	if opts.jumpProfile < 1 or opts.jumpProfile > #JUMP_PROFILES then opts.jumpProfile = 2 end
	if type(opts.openKey) ~= 'number' or opts.openKey < 1 or opts.openKey > #OPEN_KEYS then opts.openKey = 1 end
	if type(opts.padCombo) ~= 'number' or opts.padCombo < 0 or opts.padCombo > #PAD_COMBOS then opts.padCombo = 1 end
end

local function savePlaces(list)
	local lines = {}
	for _, p in ipairs(list) do
		lines[#lines + 1] = ('%s|%.2f|%.2f|%.2f'):format(p.name:gsub('[|\n]', ' '), p.x, p.y, p.z)
	end
	SetResourceKvp('places', table.concat(lines, '\n'))
end

-- Every vehicle the menu lists: the server's picks, then the game's own classes.
local allVehicles = {}
for _, c in ipairs(Config.Vehicles or {}) do allVehicles[#allVehicles + 1] = c end
if Config.AllVehicles ~= false then
	for _, c in ipairs(VehicleData or {}) do allVehicles[#allVehicles + 1] = c end
end

-- The long lists, sent to the page once: they do not change while the resource runs.
local function static()
	local cats = {}
	for ci, c in ipairs(allVehicles) do
		local models = {}
		for _, m in ipairs(c.models) do models[#models + 1] = { name = m.name, key = hex(m.model) } end
		cats[ci] = { name = c.name, models = models }
	end
	local looks = {}
	for i, s in ipairs(LookData or {}) do
		local o = {}
		for k, opt in ipairs(s.options) do o[k] = opt.name end
		looks[i] = { name = s.name, options = o }
	end
	local weapons = {}
	for i, c in ipairs(WeaponData or {}) do
		local w = {}
		for k, it in ipairs(c.weapons) do w[k] = it.name end
		weapons[i] = { name = c.name, weapons = w }
	end
	local L = LocationData or { regions = {}, categories = {}, places = {} }
	local scen = { groups = {}, list = {} }
	if ScenarioData and ScenarioData.anims then
		scen.groups = ScenarioData.groups or {}
		for _, a in ipairs(ScenarioData.anims) do
			scen.list[#scen.list + 1] = {
				name = a.name,
				hash = ('0x%08X'):format(a.hash),
				group = a.group or 1,
			}
		end
	end
	local weathers = {}
	if WeatherData then
		for i, w in ipairs(WeatherData) do
			weathers[i] = { name = w.name, id = w.id }
		end
	end
	return {
		vehicles = cats, looks = looks, weapons = weapons, regions = L.regions, categories = L.categories,
		locations = L.places, scenarios = scen, weathers = weathers,
	}
end

local function weatherList()
	if WeatherData and #WeatherData > 0 then return WeatherData end
	return Config.Weathers
end

local function state()
	local names = function(list)
		local r = {}
		for i, it in ipairs(list) do r[i] = it.name end
		return r
	end
	local v = myVehicle()
	local at = GetEntityCoords(me(), false)
	return {
		pos = { x = at.x, y = at.y },
		opts = opts,
		rights = rights,
		world = world or false,
		places = Config.Places,
		myPlaces = loadPlaces(),
		weathers = names(Config.Weathers),
		weatherIds = (function()
			local r = {}
			for i, w in ipairs(Config.Weathers) do r[i] = w.id end
			return r
		end)(),
		weatherExt = names(weatherList()),
		weatherExtIds = (function()
			local r = {}
			for i, w in ipairs(weatherList()) do r[i] = w.id end
			return r
		end)(),
		loadouts = names(Config.Loadouts),
		players = players,
		runRates = RUN_RATES,
		powers = POWERS,
		canUndo = lastPlace ~= nil,
		rains = Config.Rains,
		winds = Config.Winds,
		inVehicle = v ~= 0,
		vehicleModel = v ~= 0 and hex(GetEntityModel(v)) or false,
		key = OPEN_KEYS[opts.openKey].name,
		openKeys = (function()
			local r = {}
			for i, k in ipairs(OPEN_KEYS) do r[i] = k.name end
			return r
		end)(),
		padCombos = (function()
			local r = {}
			for i, c in ipairs(PAD_COMBOS) do r[i] = c.name end
			return r
		end)(),
		gamepad = Config.Gamepad ~= false and GetGamepadButtons ~= nil,
		locale = Config.Locale or 'en',
		jumpProfiles = (function()
			local r = {}
			for i, p in ipairs(JUMP_PROFILES) do r[i] = p.name end
			return r
		end)(),
		driveActive = driveActive,
	}
end

-- ---- teleport -------------------------------------------------------------------------------------
local function placeAt(x, y, z)
	SetEntityCoords(mover(), vector3(x, y, z), false, false, false, false, -1.0)
end

-- Called before every teleport the player asks for: Teleport > Back returns here.
local function remember()
	local at = GetEntityCoords(mover(), false)
	lastPlace = { x = at.x, y = at.y, z = at.z }
end

-- A push up (and forward) for a ped or a vehicle; the direction comes from where it faces.
local function launch(e, forward, up)
	local f = GetEntityForwardVector(e)
	SetEntityVelocity(e, vector3(f.x * forward, f.y * forward, up))
end

-- To x, y on the ground: up high first, then down once the ground there has loaded (up to 5 s).
local function teleportGround(x, y, zHint)
	placeAt(x, y, 800.0)
	local untilT = GetGameTimer() + 5000
	while GetGameTimer() < untilT do
		RequestCollisionAtCoord(vector3(x, y, 800.0))
		local found, z = GetGroundZFor_3dCoord(x, y, 1000.0)
		if found then
			placeAt(x, y, z + 1.0)
			return true
		end
		placeAt(x, y, 800.0)
		Wait(50)
	end
	if zHint and zHint > 1.0 then placeAt(x, y, zHint + 1.0) end
	return false
end

-- ---- vehicles -------------------------------------------------------------------------------------
local function spawnCar(model, label)
	if busy then return false, 'Still making the last one' end
	busy = true
	local ped = me()
	local pos, heading
	local old = lastCar ~= 0 and DoesEntityExist(lastCar) and lastCar or 0
	local current = myVehicle()
	if current ~= 0 and current == old then
		-- In the trainer's last one: the new one takes its place.
		pos, heading = GetEntityCoords(current, false), GetEntityHeading(current)
	else
		-- On foot: 4 m ahead. In another vehicle: 5 m to its right.
		local e = current ~= 0 and current or ped
		local at = GetEntityCoords(e, false)
		heading = GetEntityHeading(e)  -- radians in this build
		if current ~= 0 then
			pos = vector3(at.x + math.cos(heading) * 5.0, at.y + math.sin(heading) * 5.0, at.z)
		else
			pos = vector3(at.x - math.sin(heading) * 4.0, at.y + math.cos(heading) * 4.0, at.z)
		end
	end
	if old ~= 0 then
		DeleteEntity(old)
		lastCar = 0
	end
	local v = CreateVehicle(model, pos.x, pos.y, pos.z, heading, true, false)
	busy = false
	if v == 0 then return false, 'The game would not make ' .. label end
	lastCar = v
	SetPedIntoVehicle(me(), v, -1)
	SetVehicleEngineOn(v, true, true, false)
	return true, label .. ' is yours'
end

local function repairCar(v)
	SetVehicleFixed(v)
	SetVehicleEngineHealth(v, 1000.0)
	SetVehicleBodyHealth(v, 1000.0)
	SetVehiclePetrolTankHealth(v, 1000.0)
	SetVehicleDirtLevel(v, 0.0)
	for t = 0, 7 do SetVehicleTyreFixed(v, t) end
end

-- ---- the world ------------------------------------------------------------------------------------
local appliedWeather = nil
local appliedRain, appliedWind = false, false
local function applyWorld(force)
	if not world then return end
	local h, m = GetClockHours(), GetClockMinutes()
	local diff = math.abs((h * 60 + m) - (world.hour * 60 + world.minute))
	if diff > 720 then diff = 1440 - diff end
	if force or world.frozen or diff >= 2 then
		SetClockTime(world.hour, world.minute, 0, false)
	end
	PauseClock(world.frozen and true or false, false)
	-- The game's own scripts change the weather now and then: said again every time.
	if world.weather then
		SetWeatherType(world.weather, true, false, true, 0.0, false, false)
		appliedWeather = world.weather
	elseif appliedWeather then
		appliedWeather = nil
		ClearWeatherTypePersist()
		ClearOverrideWeather()
	end
	-- Rain and wind on their own (0..1 and m/s): held while the server sets them, given back to the game after.
	if tonumber(world.rain) then
		SetRain(world.rain + 0.0)
		appliedRain = true
	elseif appliedRain then
		appliedRain = false
		SetRain(-1.0)
	end
	if tonumber(world.wind) then
		SetWindSpeed(world.wind + 0.0)
		appliedWind = true
	elseif appliedWind then
		appliedWind = false
		SetWindSpeed(-1.0)
	end
end

AddStateBagChangeHandler('vimpTrainerWorld', 'global', function(_, _, value)
	world = type(value) == 'table' and value or nil
	applyWorld(true)
	if open then SendNUIMessage({ type = 'state', state = state() }) end
end)

CreateThread(function()
	world = type(GlobalState.vimpTrainerWorld) == 'table' and GlobalState.vimpTrainerWorld or nil
	applyWorld(true)
	while true do
		Wait(1000)
		applyWorld(false)
	end
end)

-- ---- held features: set again while on (the game's scripts set them back) ------------------------
CreateThread(function()
	while true do
		Wait(500)
		local p = me()
		if opts.god then
			SetEntityInvincible(p, true)
			SetEntityCanBeDamaged(p, false)
		end
		if opts.infAmmo then SetPedInfiniteAmmoClip(p, true) end
		if opts.noRagdoll then SetPedCanRagdoll(p, false) end
		if opts.stamina then RestorePedStamina(p, 100.0) end
		if opts.neverWanted then SetMaxWantedLevel(0) end
		if opts.policeIgnore then SetPoliceIgnorePlayer(p, true) end
		if opts.seatbelt then SetPedCanBeKnockedOffVehicle(p, 1) end
		local v = myVehicle()
		if v ~= 0 then
			if opts.vehGod then
				SetEntityInvincible(v, true)
				SetVehicleCanBeVisiblyDamaged(v, false)
				SetVehicleTyresCanBurst(v, false)
			end
			if opts.vehAutoRepair then repairCar(v) end
		end
	end
end)

-- What has to be said every frame; the thread sleeps while none of it is on.
local jumpBoosted = false
CreateThread(function()
	while true do
		if opts.fastRun or opts.superJump or opts.neverWanted or opts.power > 1 then
			local p = me()
			if opts.fastRun and not opts.noclip then SetPedMoveRateOverride(p, RUN_RATES[opts.runRate] or 2.0) end
			if opts.superJump and not opts.noclip then
				local jumping = IsPedJumping(p)
				if jumping and not jumpBoosted then
					local pr = JUMP_PROFILES[opts.jumpProfile] or JUMP_PROFILES[2]
					launch(p, pr.forward or 8.0, pr.up or 16.0)
				end
				jumpBoosted = jumping
			end
			if opts.neverWanted then
				ClearPlayerWantedLevel(p)
				SetDisablePlayerWantedLevel(p, true)
			end
			if opts.power > 1 then
				local v = myVehicle()
				if v ~= 0 then SetVehicleCheatPowerIncrease(v, POWERS[opts.power] or 1.0) end
			end
			Wait(0)
		else
			Wait(250)
		end
	end
end)

-- The position and the speed on screen, drawn by the page (also while the menu is closed).
CreateThread(function()
	local shown = false
	while true do
		if opts.showCoords or opts.showSpeed then
			local e = mover()
			local m = { type = 'hud' }
			if opts.showCoords then
				local at = GetEntityCoords(e, false)
				m.pos = ('%.1f, %.1f, %.1f'):format(at.x, at.y, at.z)
			end
			if opts.showSpeed then m.speed = math.floor(GetEntitySpeed(e) * 3.6 + 0.5) end
			SendNUIMessage(m)
			shown = true
			Wait(150)
		else
			if shown then
				shown = false
				SendNUIMessage({ type = 'hud' })
			end
			Wait(500)
		end
	end
end)

-- Noclip owns one entity for the duration of a flight. Never thaw a replacement
-- ped or another driver's car when the player changes seats or respawns.
local flight, held = nil, {}
local bindings = { W = 0x57, A = 0x41, S = 0x53, D = 0x44, SPACE = 0x20, CTRL = 0x11, SHIFT = 0x10 }
for name, vk in pairs(bindings) do
	RegisterRawKeymap('vimp_trainer_' .. name, function() held[vk] = true end, function() held[vk] = false end, vk)
end

local function key(vk, dt)
	if not GetVimpMovementInput then return held[vk] and dt or 0 end
	local down, ms = GetVimpMovementInput(vk)
	if down then return dt end
	return math.min(ms or 0, 100) * 0.001
end

local function stopFlight(reason)
	local f = flight
	flight, opts.noclip, held = nil, false, {}
	if not f then return end
	if DoesEntityExist(f.entity) then
		SetEntityCollision(f.entity, true, true, false)
		FreezeEntityPosition(f.entity, false)
		if f.entity == f.ped then SetPedMoveRateOverride(f.ped, 1.0) end
	end
	if reason then
		notify(reason)
		if open then SendNUIMessage({ type = 'state', state = state() }) end
	end
end

local function setNoclip(on)
	if not on then stopFlight(); return true, 'Noclip off' end
	if flight then return true, 'Noclip on' end
	local ped, e = me(), mover()
	if ped == 0 or not DoesEntityExist(e) or IsEntityDead(ped) then return false, 'Wait until you spawn' end
	if e ~= ped and GetPedInVehicleSeat(e, -1) ~= ped then return false, 'Only the driver can fly' end
	if IsEntityFrozen(e) or GetEntityCollisionDisabled(e) then return false, 'Already frozen or collision disabled' end
	if driveActive then return false, 'Stop auto-drive first' end
	flight = { ped = ped, entity = e, waitForPad = true }
	opts.noclip = true
	FreezeEntityPosition(e, true)
	SetEntityCollision(e, false, false, false)
	return true, 'Noclip on. Close the menu to fly.'
end

-- Blocking the whole keyboard also hides held keys from GetVimpMovementInput.
-- VI:MP's named DisableControlAction only handles pause. Use its typed GTA VI
-- native for locomotion, leaving look and pause alone. No GTA V control indices.
local controls = {
	'INPUT_MOVE_LR', 'INPUT_MOVE_UD', 'INPUT_MOVE_UP_ONLY', 'INPUT_MOVE_DOWN_ONLY',
	'INPUT_MOVE_LEFT_ONLY', 'INPUT_MOVE_RIGHT_ONLY', 'INPUT_SPRINT', 'INPUT_JUMP',
	'INPUT_DUCK', 'INPUT_COVER', 'INPUT_ENTER', 'INPUT_VEH_EXIT', 'INPUT_VEH_MOVE_LR',
	'INPUT_MELEE_ATTACK_LIGHT', 'INPUT_MELEE_ATTACK_HEAVY', 'INPUT_VEH_HORN',
	'INPUT_VEH_MOVE_UD', 'INPUT_VEH_ACCELERATE', 'INPUT_VEH_BRAKE', 'INPUT_VEH_HANDBRAKE',
}
local PAD_BOOST = 0x0040 -- XINPUT_GAMEPAD_LEFT_THUMB (L3). RB belongs to the menu chord.
local function padMotion(f)
	local b = Config.Gamepad ~= false and GetGamepadButtons and GetGamepadButtons()
	local x, y
	if b and GetGamepadAxes then
		x, y = GetGamepadAxes()
	elseif b then
		-- Older clients only expose the game's mapped axes. Up is negative.
		local prefix = f.entity == f.ped and 'INPUT_MOVE_' or 'INPUT_VEH_MOVE_'
		local axis = GetControlUnboundNormal or GetControlNormal
		x, y = axis(0, prefix .. 'LR'), -axis(0, prefix .. 'UD')
	end
	if not x then
		f.waitForPad = true
		return 0, 0, 0, false
	end
	local r = math.sqrt(x*x + y*y)
	if f.waitForPad then
		-- Do not turn the menu's select/back press into vertical movement.
		if r <= 0.18 and b & (0x3000 | PAD_BOOST) == 0 then f.waitForPad = false end
		return 0, 0, 0, false
	end
	if r > 0.18 then
		local scale = math.min(1, (r - 0.18) / 0.82) / r
		x, y = x * scale, y * scale
	else
		x, y = 0, 0
	end
	local up = (b & 0x1000 ~= 0 and 1 or 0) - (b & 0x2000 ~= 0 and 1 or 0)
	return x, y, up, b & PAD_BOOST ~= 0
end

local function fly(f)
	local e = f.entity
	if not rights.player or me() ~= f.ped or not DoesEntityExist(e) or IsEntityDead(f.ped)
		or mover() ~= e or (e ~= f.ped and GetPedInVehicleSeat(e, -1) ~= f.ped) then
		return stopFlight('Noclip stopped')
	end
	local x, y, z, boost = padMotion(f)
	for _, control in ipairs(controls) do Citizen.InvokeNative(0xF863094301664992, 0, control, true) end
	if e == f.ped then SetPedMoveRateOverride(e, 0.0) end
	SetEntityVelocity(e, 0.0, 0.0, 0.0)
	if open or IsNuiFocused() or IsPauseMenuActive() then
		f.waitForPad = true
		return
	end
	local dt = math.min(GetFrameTime(), 0.05)
	if dt <= 0 then return end
	-- Distances in seconds of travel. A tap between polls has its own duration.
	local side = key(bindings.D, dt) - key(bindings.A, dt)
	local fore = key(bindings.W, dt) - key(bindings.S, dt)
	local up = key(bindings.SPACE, dt) - key(bindings.CTRL, dt)
	local limit = math.max(dt, math.abs(side), math.abs(fore), math.abs(up))
	side, fore, up = side + x*dt, fore + y*dt, up + z*dt
	if side == 0 and fore == 0 and up == 0 then return end
	-- Gameplay camera Euler angles are radians. Strafe stays level at any pitch.
	local rot = GetGameplayCamRot(2)
	local s, c = math.sin(rot.z), math.cos(rot.z)
	local horizontal = fore * math.cos(rot.x)
	local dx, dy, dz = side*c - horizontal*s, side*s + horizontal*c, up + fore*math.sin(rot.x)
	local length = math.sqrt(dx*dx + dy*dy + dz*dz)
	if not (length > 0 and length < math.huge) then return end
	local speed = (boost or key(bindings.SHIFT, dt) > 0) and 60.0 or 15.0
	local k = speed * math.min(1, limit / length)
	local p = GetEntityCoords(e, false)
	-- The regular coordinate setter can add the model's radius on each frame.
	SetEntityCoordsNoOffset(e, p.x + dx*k, p.y + dy*k, p.z + dz*k, false, false, false, -1.0)
end

CreateThread(function()
	while true do
		if flight then
			local ok, err = pcall(fly, flight)
			if not ok then
				stopFlight('Noclip stopped after an error')
				print('Noclip: ' .. tostring(err))
			end
		end
		Wait(flight and 0 or 100)
	end
end)
AddEventHandler('onClientResourceStop', function(res)
	if res == GetCurrentResourceName() then stopFlight() end
end)

-- ---- the actions ----------------------------------------------------------------------------------
local actions = {}

actions.heal = function()
	local p = me()
	SetEntityHealth(p, GetEntityMaxHealth(p, false), 0, false, false)
	for i = 0, 5 do  -- the six vitals each ped has (health, stamina...)
		local max = ViGetPedVitalMax(p, i)
		if max and max > 0 then ViSetPedVital(p, max, i) end
	end
	return true, 'Healed'
end
actions.god = function(on)
	opts.god = on and true or false
	if not opts.god then
		SetEntityInvincible(me(), false)
		SetEntityCanBeDamaged(me(), true)
	end
	return true, opts.god and 'God mode on' or 'God mode off'
end
actions.noclip = function(on)
	return setNoclip(on == true)
end
actions.wanted = function()
	ClearPlayerWantedLevel(me())
	return true, 'Wanted level cleared'
end
actions.setWanted = function(level)
	level = math.floor(tonumber(level) or -1)
	if level < 0 or level > 5 then return false, 'Wanted levels go from 0 to 5' end
	if opts.neverWanted and level > 0 then return false, 'Never wanted is on' end
	ClearPlayerWantedLevel(me())
	if level > 0 then ViRaisePlayerWantedLevel(me(), level) end
	return true, 'Wanted level ' .. level
end
actions.neverWanted = function(on)
	opts.neverWanted = on and true or false
	local p = me()
	if opts.neverWanted then
		savedMaxWanted = GetMaxWantedLevel()
		SetMaxWantedLevel(0)
		ClearPlayerWantedLevel(p)
	else
		SetDisablePlayerWantedLevel(p, false)
		SetMaxWantedLevel(savedMaxWanted > 0 and savedMaxWanted or 5)
	end
	return true, opts.neverWanted and 'Never wanted on' or 'Never wanted off'
end
actions.policeIgnore = function(on)
	opts.policeIgnore = on and true or false
	if not opts.policeIgnore then SetPoliceIgnorePlayer(me(), false) end
	return true, opts.policeIgnore and 'The police ignore you' or 'The police see you again'
end
actions.noRagdoll = function(on)
	opts.noRagdoll = on and true or false
	SetPedCanRagdoll(me(), not opts.noRagdoll)
	return true, opts.noRagdoll and 'No ragdoll on' or 'No ragdoll off'
end
actions.stamina = function(on)
	opts.stamina = on and true or false
	return true, opts.stamina and 'Unlimited stamina on' or 'Unlimited stamina off'
end
actions.fastRun = function(on)
	opts.fastRun = on and true or false
	if not opts.fastRun then SetPedMoveRateOverride(me(), 1.0) end
	return true, opts.fastRun and ('Fast run on (x%.2f)'):format(RUN_RATES[opts.runRate]) or 'Fast run off'
end
actions.runRate = function(i)
	i = math.floor(tonumber(i) or 0)
	if not RUN_RATES[i] then return false, 'No such speed' end
	opts.runRate = i
	return true, nil
end
actions.superJump = function(on)
	opts.superJump = on and true or false
	return true, opts.superJump and 'Super jump on' or 'Super jump off'
end
actions.jumpProfile = function(i)
	i = math.floor(tonumber(i) or 0)
	if not JUMP_PROFILES[i] then return false, 'No such jump strength' end
	opts.jumpProfile = i
	return true, JUMP_PROFILES[i].name
end
actions.launch = function()
	if myVehicle() ~= 0 then return false, 'On foot only' end
	launch(me(), 0.0, 25.0)
	return true, nil
end

actions.spawn = function(v)
	local c = allVehicles[tonumber(v.cat) or 0]
	local m = c and c.models[tonumber(v.i) or 0]
	if not m then return false, 'No such vehicle' end
	return spawnCar(m.model, m.name)
end
actions.spawnKey = function(text)
	local s = tostring(text or ''):gsub('%s', '')
	local key = s:match('^0[xX](%x+)$')
	local model = key and #key <= 16 and tonumber(key, 16)
	if not model then return false, 'A model key looks like 0xAB8A9425D879B1C4' end
	return spawnCar(model, hex(model))
end
actions.repair = function()
	local v = myVehicle()
	if v == 0 then return false, 'Not in a vehicle' end
	repairCar(v)
	return true, 'Vehicle repaired'
end
actions.flip = function()
	local v = myVehicle()
	if v == 0 then return false, 'Not in a vehicle' end
	local r = GetEntityRotation(v, 2)
	SetEntityRotation(v, vector3(0.0, 0.0, r.z), 2, true)
	return true, 'Back on its wheels'
end
actions.vehGod = function(on)
	opts.vehGod = on and true or false
	local v = myVehicle()
	if v ~= 0 and not opts.vehGod then
		SetEntityInvincible(v, false)
		SetVehicleCanBeVisiblyDamaged(v, true)
		SetVehicleTyresCanBurst(v, true)
	end
	return true, opts.vehGod and 'Vehicle god mode on' or 'Vehicle god mode off'
end
actions.vehAutoRepair = function(on)
	opts.vehAutoRepair = on and true or false
	return true, opts.vehAutoRepair and 'Auto repair on' or 'Auto repair off'
end
actions.seatbelt = function(on)
	opts.seatbelt = on and true or false
	if not opts.seatbelt then SetPedCanBeKnockedOffVehicle(me(), 0) end
	return true, opts.seatbelt and 'Seatbelt on' or 'Seatbelt off'
end
actions.power = function(i)
	i = math.floor(tonumber(i) or 0)
	if not POWERS[i] then return false, 'No such power' end
	opts.power = i
	local v = myVehicle()
	if i == 1 and v ~= 0 then SetVehicleCheatPowerIncrease(v, 1.0) end
	return true, nil
end

-- One-off things for the vehicle the player is in: id -> what it does and what the page says.
local carActions = {
	boost = function(v) SetVehicleForwardSpeed(v, GetEntitySpeed(v) + 15.0, false) end,
	stop = function(v) SetVehicleForwardSpeed(v, 0.0, false) end,
	jump = function(v)
		local pr = JUMP_PROFILES[opts.jumpProfile] or JUMP_PROFILES[2]
		launch(v, GetEntitySpeed(v), pr.vehicleUp or 9.0)
	end,
	tyres = function(v)
		for t = 0, 7 do SetVehicleTyreFixed(v, t) end
		return 'Tyres fixed'
	end,
	doorsOpen = function(v) for d = 0, 5 do SetVehicleDoorOpen(v, d, false, false) end end,
	doorsShut = function(v) SetVehicleDoorsShut(v, false) end,
	lock = function(v)
		SetVehicleDoorsLocked(v, 2)
		return 'Doors locked'
	end,
	unlock = function(v)
		SetVehicleDoorsLocked(v, 1)
		return 'Doors unlocked'
	end,
	lightsOn = function(v) SetVehicleLights(v, 3) end,
	lightsAuto = function(v) SetVehicleLights(v, 0) end,
	engineOn = function(v) SetVehicleEngineOn(v, true, true, false) end,
	engineOff = function(v) SetVehicleEngineOn(v, false, true, false) end,
}
actions.car = function(what)
	local f = carActions[what]
	if not f then return false, 'Unknown action' end
	local v = myVehicle()
	if v == 0 then return false, 'Not in a vehicle' end
	return true, f(v)
end
actions.driveWp = function()
	if not IsWaypointActive() then return false, 'Set a waypoint on the map first' end
	local v = myVehicle()
	if v == 0 then return false, 'Not in a vehicle' end
	local w = GetWaypointCoords()
	local ped = me()
	-- Driving style 786603: obey lights; stop within ~8 m of the waypoint.
	TaskVehicleDriveToCoord(ped, v, vector3(w.x, w.y, w.z), 22.0, 786603, GetEntityModel(v), 1, 8.0)
	driveActive = true
	return true, 'Driving to the waypoint (Driving > Stop auto-drive to cancel)'
end
actions.driveWander = function()
	local v = myVehicle()
	if v == 0 then return false, 'Not in a vehicle' end
	TaskVehicleDriveWander(me(), v, 18.0, 786603, false)
	driveActive = true
	return true, 'Cruising (Driving > Stop auto-drive to cancel)'
end
actions.driveStop = function()
	ClearPedTasks(me(), false, false)
	driveActive = false
	return true, 'Auto-drive stopped'
end
actions.scenario = function(v)
	if not ScenarioData or not ScenarioData.anims then return false, 'No scenario list (regenerate data/)' end
	local a = ScenarioData.anims[tonumber(v and v.i) or 0]
	if not a then return false, 'No such animation' end
	local p = me()
	if myVehicle() ~= 0 then return false, 'Get out of the vehicle first' end
	ClearPedTasksImmediately(p, false, false)
	TaskStartScenarioInPlaceHash(p, a.hash, -1, true, false, 0, false)
	return true, a.name
end
actions.scenarioStop = function()
	ClearPedTasksImmediately(me(), false, false)
	return true, 'Animation stopped'
end
-- A look for the vehicle: one recipe per part slot (paint, tint, neon, wheels, rims); a new one replaces the
-- slot's last. The game has no way to read them back or take them off.
actions.look = function(v)
	local slot = LookData and LookData[tonumber(v and v.slot) or 0]
	local opt = slot and slot.options[tonumber(v.option) or 0]
	if not opt then return false, 'No such look' end
	local car = myVehicle()
	if car == 0 then return false, 'Get in a vehicle first' end
	N_0xf8d9720ab9633c40(car, opt.id)
	return true, slot.name .. ': ' .. opt.name
end
actions.deleteCar = function()
	if lastCar == 0 or not DoesEntityExist(lastCar) then
		lastCar = 0
		return false, 'The trainer has no vehicle out'
	end
	DeleteEntity(lastCar)
	lastCar = 0
	return true, 'Vehicle deleted'
end

actions.waypoint = function()
	if not IsWaypointActive() then return false, 'No waypoint on the map' end
	local w = GetWaypointCoords()
	remember()
	local ok = teleportGround(w.x, w.y, w.z)
	return true, ok and 'At the waypoint' or 'At the waypoint (the ground did not load: placed at its height)'
end
actions.place = function(i)
	local p = Config.Places[tonumber(i) or 0]
	if not p then return false, 'No such place' end
	remember()
	if p.indoors and myVehicle() ~= 0 then
		-- A car does not fit through the door: out of it first, then there on foot.
		local ped = me()
		ClearPedTasksImmediately(ped, false, false)
		SetEntityCoords(ped, vector3(p.x, p.y, p.z), false, false, false, false, -1.0)
		return true, p.name .. ' (on foot)'
	end
	placeAt(p.x, p.y, p.z)
	return true, p.name
end
actions.myPlace = function(i)
	local p = loadPlaces()[tonumber(i) or 0]
	if not p then return false, 'No such place' end
	remember()
	placeAt(p.x, p.y, p.z)
	return true, p.name
end
actions.forgetPlace = function(i)
	local list = loadPlaces()
	local p = table.remove(list, tonumber(i) or 0)
	if not p then return false, 'No such place' end
	savePlaces(list)
	return true, 'Forgot ' .. p.name
end
actions.savePlace = function(name)
	name = tostring(name or ''):gsub('^%s+', ''):gsub('%s+$', '')
	local list = loadPlaces()
	if name == '' then name = 'Place ' .. (#list + 1) end
	local at = GetEntityCoords(me(), false)
	list[#list + 1] = { name = name:sub(1, 40), x = at.x, y = at.y, z = at.z }
	savePlaces(list)
	return true, ('Saved %s (%.1f, %.1f, %.1f)'):format(name, at.x, at.y, at.z)
end
actions.coords = function(text)
	local nums = {}
	for n in tostring(text or ''):gmatch('-?%d+%.?%d*') do nums[#nums + 1] = tonumber(n) end
	if #nums < 2 then return false, 'Type x, y and, if you know it, z' end
	remember()
	if #nums >= 3 then
		placeAt(nums[1], nums[2], nums[3])
	else
		teleportGround(nums[1], nums[2], nil)
	end
	return true, ('At %.1f, %.1f'):format(nums[1], nums[2])
end

actions.location = function(i)
	local p = LocationData and LocationData.places[tonumber(i) or 0]
	if not p then return false, 'No such place' end
	remember()
	local ok = teleportGround(p[2], p[3], p[4] ~= 0.0 and p[4] or nil)
	return true, ok and p[1] or (p[1] .. ' (the ground did not load)')
end
actions.undo = function()
	if not lastPlace then return false, 'No teleport to take back' end
	local to = lastPlace
	remember()
	placeAt(to.x, to.y, to.z)
	return true, 'Back where you were'
end
actions.step = function(v)
	local fwd, up = tonumber(v and v.fwd) or 0.0, tonumber(v and v.up) or 0.0
	if math.abs(fwd) > 100.0 or math.abs(up) > 500.0 then return false, 'Too far' end
	remember()
	local e = mover()
	local to = GetOffsetFromEntityInWorldCoords(e, vector3(0.0, fwd + 0.0, up + 0.0))
	placeAt(to.x, to.y, to.z)
	return true, nil
end
actions.nearestCar = function()
	local ped = me()
	if myVehicle() ~= 0 then return false, 'Already in a vehicle' end
	local v = GetClosestVehicle(GetEntityCoords(ped, false), 50.0, 0, 70)
	if v == 0 or not DoesEntityExist(v) then return false, 'No vehicle within 50 m' end
	-- The wheel when nobody has it, else the first free seat: nobody is thrown out of their car.
	for seat = -1, 6 do
		if IsVehicleSeatFree(v, seat) then
			remember()
			SetPedIntoVehicle(ped, v, seat)
			return true, seat == -1 and 'At the wheel' or 'In as a passenger'
		end
	end
	return false, 'That vehicle is full'
end
-- To another player: the server knows where they are (they may be too far for this game to have a copy).
actions.gotoPlayer = function(id)
	id = math.floor(tonumber(id) or 0)
	if id <= 0 then return false, 'No such player' end
	TriggerServerEvent('vimp-trainer:goto', id)
	return true, nil
end
actions.refreshPlayers = function()
	TriggerServerEvent('vimp-trainer:hello')
	return true, nil
end

actions.hud = function(v)
	local what = type(v) == 'table' and v.what
	if what ~= 'showCoords' and what ~= 'showSpeed' then return false, 'Unknown action' end
	opts[what] = v.on and true or false
	return true, nil
end
actions.radioNext = function()
	SkipRadioForward()
	return true, 'Next track'
end
actions.camShake = function()
	StopGameplayCamShaking(true)
	return true, 'Camera shake stopped'
end
actions.screenFx = function()
	ClearTimecycleModifier()
	return true, 'Screen effects cleared'
end

actions.loadout = function(i)
	local l = Config.Loadouts[tonumber(i) or 0]
	if not l then return false, 'No such weapon set' end
	GiveWeaponCollectionToPed(me(), l.id, 'loadout')
	return true, l.name .. ' weapons given'
end
-- One weapon, or a whole class ({ cat = n } alone): VI:MP's GiveWeaponToPed (0.2.8 and later).
local function giveFn()
	local ok, f = pcall(function() return GiveWeaponToPed end)
	return ok and type(f) == 'function' and f or nil
end
actions.weapon = function(v)
	local c = WeaponData and WeaponData[tonumber(v and v.cat) or 0]
	if not c then return false, 'No such weapon' end
	local give = giveFn()
	if not give then return false, 'This VI:MP has no GiveWeaponToPed yet: update it, or use the weapon sets' end
	local list = v.i and { c.weapons[tonumber(v.i) or 0] } or c.weapons
	if #list == 0 then return false, 'No such weapon' end
	local given, why = 0, nil
	for _, w in ipairs(list) do
		local ok, reason = give(me(), w.item, Config.WeaponAmmo or 120)
		if ok then given = given + 1 else why = reason end
	end
	if given == 0 then return false, ('The game would not give it (%s)'):format(why or 'refused') end
	if #list == 1 then return true, list[1].name .. ' is in your weapon wheel' end
	return true, ('%d of %d %s given'):format(given, #list, c.name:lower())
end
actions.ammo = function()
	RefillAmmoInCurrentPedWeapon(me())
	return true, 'Ammo refilled'
end
actions.infAmmo = function(on)
	opts.infAmmo = on and true or false
	if not opts.infAmmo then SetPedInfiniteAmmoClip(me(), false) end
	return true, opts.infAmmo and 'Infinite ammo on' or 'Infinite ammo off'
end

-- The world goes through the server (it checks vimp.trainer.world and tells everyone).
actions.time = function(v)
	local h, m = math.floor(tonumber(v.hour) or -1), math.floor(tonumber(v.minute) or 0)
	if h < 0 or h > 23 then return false, 'Hours go from 0 to 23' end
	TriggerServerEvent('vimp-trainer:setWorld', { hour = h, minute = m })
	return true, nil
end
actions.freeze = function(on)
	TriggerServerEvent('vimp-trainer:setWorld', { frozen = on and true or false })
	return true, nil
end
actions.weather = function(i)
	local w = Config.Weathers[tonumber(i) or 0]
	if not w then return false, 'No such weather' end
	TriggerServerEvent('vimp-trainer:setWorld', { weather = w.id })
	return true, nil
end
actions.weatherExt = function(i)
	local w = weatherList()[tonumber(i) or 0]
	if not w then return false, 'No such weather' end
	TriggerServerEvent('vimp-trainer:setWorld', { weather = w.id })
	return true, nil
end
actions.weatherReset = function()
	TriggerServerEvent('vimp-trainer:setWorld', { weather = false })
	return true, nil
end

actions.rain = function(i)
	local r = Config.Rains[tonumber(i) or 0]
	if not r then return false, 'No such rain' end
	TriggerServerEvent('vimp-trainer:setWorld', { rain = r.value })
	return true, nil
end
actions.wind = function(i)
	local w = Config.Winds[tonumber(i) or 0]
	if not w then return false, 'No such wind' end
	TriggerServerEvent('vimp-trainer:setWorld', { wind = w.value })
	return true, nil
end

-- Settings: how the menu opens. Free for everyone, whatever the server allows.
actions.openKey = function(i)
	i = tonumber(i)
	if not i or not OPEN_KEYS[i] then return false, 'No such key' end
	opts.openKey = i
	return true, 'The menu opens with ' .. OPEN_KEYS[i].name
end
actions.padCombo = function(i)
	i = tonumber(i)
	if not i or (i ~= 0 and not PAD_COMBOS[i]) then return false, 'No such chord' end
	opts.padCombo = i
	return true, i == 0 and 'No controller chord: open the menu with the key' or ('The menu opens with ' .. PAD_COMBOS[i].name)
end
local settingActions = { openKey = true, padCombo = true }

local worldActions = { time = true, freeze = true, weather = true, weatherExt = true, weatherReset = true, rain = true, wind = true }

RegisterNUICallback('action', function(data, cb)
	local f = type(data) == 'table' and actions[data.id]
	if not f then return cb({ ok = false, text = 'Unknown action' }) end
	if settingActions[data.id] then
		-- nothing to check
	elseif worldActions[data.id] then
		if not rights.world then return cb({ ok = false, text = 'Changing the world needs vimp.trainer.world on this server' }) end
	elseif data.id == 'gotoPlayer' and not rights.goTo then
		return cb({ ok = false, text = 'This server does not let the trainer take you to other players' })
	elseif not rights.player then
		return cb({ ok = false, text = 'This server keeps the trainer for allowed players (vimp.trainer.player)' })
	end
	local ok, text = f(data.value)
	persistOpts()
	cb({ ok = ok, text = text, state = state() })
end)

-- ---- opening and closing --------------------------------------------------------------------------
local sentStatic = false
local function setOpen(on)
	open = on
	if flight then flight.waitForPad = true end
	if on then TriggerServerEvent('vimp-trainer:hello') end
	if on and not sentStatic then
		-- One message per list: the places alone are about 100 KB.
		sentStatic = true
		for k, v in pairs(static()) do SendNUIMessage({ type = 'data', data = { [k] = v } }) end
	end
	SendNUIMessage({ type = on and 'open' or 'close', state = state() })
	SetNuiFocus(on, on)
end

RegisterNUICallback('close', function(_, cb)
	setOpen(false)
	cb({})
end)

RegisterNetEvent('vimp-trainer:rights', function(r)
	rights = { player = r.player and true or false, world = r.world and true or false, goTo = r.goTo and true or false }
	if not rights.player then stopFlight() end
	players = {}
	for _, p in ipairs(type(r.players) == 'table' and r.players or {}) do
		if tonumber(p.id) then players[#players + 1] = { id = math.floor(tonumber(p.id)), name = tostring(p.name or p.id):sub(1, 40) } end
	end
	if open then SendNUIMessage({ type = 'state', state = state() }) end
end)

-- The server's answer to gotoPlayer: where that player is.
RegisterNetEvent('vimp-trainer:gotoAt', function(x, y, z, name)
	x, y, z = tonumber(x), tonumber(y), tonumber(z)
	if not x or not y or not z or not rights.goTo then return end
	remember()
	placeAt(x + 1.5, y, z + 0.5)
	if open then
		notify('With ' .. tostring(name or 'the player'))
		SendNUIMessage({ type = 'state', state = state() })
	end
end)

RegisterNetEvent('vimp-trainer:notify', function(text, kind)
	if open then notify(text, kind) end
end)

RegisterCommand('trainer', function() setOpen(not open) end, false)
-- The open key (Settings): Config.Key through the key mapping, the others as raw keys. While the menu is open the page
-- has the keyboard and closes on the same key (app.js, state().key).
RegisterCommand('trainer_key', function() if opts.openKey == 1 and not open then setOpen(true) end end, false)
RegisterKeyMapping('trainer_key', 'Open the VI:MP trainer', 'keyboard', OPEN_KEYS[1].name)
for i = 2, #OPEN_KEYS do
	RegisterRawKeymap('vimp_trainer_open' .. i, function() if opts.openKey == i and not open then setOpen(true) end end, function() end, OPEN_KEYS[i].vk)
end

-- Controller: the chord chosen in Settings (default RB + d-pad down, Menyoo's) opens and closes the menu; while it is open the pad's buttons reach
-- the page as the keys they stand for. Needs a VI:MP with GetGamepadButtons (ViceHook's pad state, never blocked): the game's own
-- pad controls are blocked while the page holds the keyboard, so IsControlPressed cannot see them.
if Config.Gamepad ~= false and GetGamepadButtons then
	local KEYS = { [0x1] = 'ArrowUp', [0x2] = 'ArrowDown', [0x4] = 'ArrowLeft', [0x8] = 'ArrowRight',
		[0x1000] = 'Enter', [0x2000] = 'Backspace', [0x4000] = 'Delete' }  -- not Start: the game would get it (pause menu)
	local DPAD = 0xF
	-- Require a centered stick on entry. A held flight direction must not
	-- select a row as the menu opens. Lock one direction until released.
	local function menuStick(previous)
		if not GetGamepadAxes then return 0 end
		local x, y = GetGamepadAxes()
		if not x then return nil end
		if math.max(math.abs(x), math.abs(y)) < 0.32 then return 0 end
		if previous == nil then return nil end
		if previous ~= 0 then return previous end
		if math.abs(y) >= 0.60 and math.abs(y) >= math.abs(x) then return y > 0 and 1 or 2 end
		if math.abs(x) >= 0.60 then return x < 0 and 4 or 8 end
		return 0
	end
	CreateThread(function()
		local last, dir, nextRepeat = 0, 0, 0
		local stick
		while true do
			Wait(0)
			local b = GetGamepadButtons() or 0
			local pressed, released = b & ~last, last & ~b
			last = b
			local c = PAD_COMBOS[opts.padCombo]
			if c and (open or (not IsNuiFocused() and not IsPauseMenuActive())) then
				local both, hit = c.hold | c.press, false
				if c.either then hit = pressed & both ~= 0 and b & both == both
				else hit = pressed & c.press ~= 0 and b & c.hold ~= 0 end
				if hit then
					setOpen(not open)
					pressed, dir = 0, 0  -- the chord's buttons are not moves in the menu
				end
			end
			if open then
				local now = GetGameTimer()
				-- Only physical buttons can trigger the open/close chord.
				local previous = stick or 0
				stick = menuStick(stick)
				local current = stick or 0
				pressed = (pressed & ~previous) | (current & ~previous & ~b)
				released = (released & ~current) | (previous & ~current & ~b)
				b = b | current
				for bit, key in pairs(KEYS) do
					if pressed & bit ~= 0 then SendNUIMessage({ type = 'pad', key = key }) end
					-- Keys that close the page do it on release (app.js closeOnUp), so the game never gets B held.
					if released & bit ~= 0 then SendNUIMessage({ type = 'pad', key = key, up = true }) end
				end
				-- A held d-pad direction repeats: 400 ms, then every 80 ms (1,414 places to scroll).
				if pressed & DPAD ~= 0 then dir, nextRepeat = pressed & DPAD, now + 400
				elseif b & dir == 0 then dir = 0
				elseif dir ~= 0 and now >= nextRepeat and (dir & 3 ~= 0 or current == 0) then
					nextRepeat = now + 80
					for bit, key in pairs(KEYS) do
						if dir & bit ~= 0 then SendNUIMessage({ type = 'pad', key = key }) end
					end
				end
			else
				stick, dir = nil, 0
			end
		end
	end)
end

CreateThread(function()
	loadPersistedOpts()
end)

AddEventHandler('onResourceStop', function(res)
	if res ~= GetCurrentResourceName() then return end
	if opts.noclip then setNoclip(false) end
	for _, id in ipairs({ 'god', 'infAmmo', 'vehGod', 'neverWanted', 'policeIgnore', 'noRagdoll', 'fastRun', 'seatbelt' }) do
		if opts[id] then actions[id](false) end
	end
	if opts.power > 1 then actions.power(1) end
	if driveActive then actions.driveStop() end
end)
