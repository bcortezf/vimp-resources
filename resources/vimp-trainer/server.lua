-- vimp-trainer, server side: the world everyone shares (time and weather), and who may change it.
--
-- Changing the world needs the ACE right vimp.trainer.world, for example in server.cfg:
--   add_ace group.admin vimp.trainer.world allow
--   add_principal identifier.license:<hash> group.admin
-- Player actions (vehicles, teleport, health, weapons) are free unless `setr vimp_trainer_ace 1`: then they
-- need vimp.trainer.player. Going to another player (Teleport > Players) is a player action that the server
-- answers, since only it knows where everyone is; `set vimp_trainer_goto 0` turns it off for everyone but those
-- with vimp.trainer.goto.
--
-- The world is kept in GlobalState.vimpTrainerWorld, which every player gets (also those who join later):
--   { hour, minute, frozen, weather, rain, wind }  (weather, rain, wind nil: the game's own)
-- While not frozen the server moves the clock on, one game minute every vimp_trainer_minute_ms (2000 ms, as
-- GTA's clock runs), and says the time again every 10 s so that every game agrees.

local MINUTE_MS = GetConvarInt('vimp_trainer_minute_ms', 2000)

local weathers = {}
for _, w in ipairs(Config.Weathers) do weathers[w.id] = true end

local function load()
	local w = GlobalState.vimpTrainerWorld
	if type(w) == 'table' and tonumber(w.hour) then
		return { hour = w.hour, minute = w.minute or 0, frozen = w.frozen and true or false, weather = w.weather,
			rain = tonumber(w.rain), wind = tonumber(w.wind) }
	end
	return nil  -- nobody set the world yet: every game keeps its own until someone does
end

local world = load()

local function publish()
	GlobalState:set('vimpTrainerWorld', world, true)
end

local function playerAllowed(src)
	if GetConvar('vimp_trainer_ace', '0') ~= '1' then return true end
	return IsPlayerAceAllowed(src, 'vimp.trainer.player')
end

local function worldAllowed(src)
	return IsPlayerAceAllowed(src, 'vimp.trainer.world')
end

local function gotoAllowed(src)
	if IsPlayerAceAllowed(src, 'vimp.trainer.goto') then return true end
	return GetConvar('vimp_trainer_goto', '1') ~= '0' and playerAllowed(src)
end

-- What a player may do and who else is here, asked when the menu opens.
RegisterNetEvent('vimp-trainer:hello', function()
	local src = source
	local others = {}
	for _, id in ipairs(GetPlayers()) do
		if tonumber(id) ~= tonumber(src) and #others < 128 then
			others[#others + 1] = { id = tonumber(id), name = GetPlayerName(id) or ('player ' .. id) }
		end
	end
	TriggerClientEvent('vimp-trainer:rights', src,
		{ player = playerAllowed(src), world = worldAllowed(src), goTo = gotoAllowed(src), players = others })
end)

-- A player asks to stand beside another: the answer is where that one is. Both are told.
RegisterNetEvent('vimp-trainer:goto', function(target)
	local src = source
	target = math.floor(tonumber(target) or 0)
	if target <= 0 or target == tonumber(src) then return end
	if not gotoAllowed(src) then
		TriggerClientEvent('vimp-trainer:notify', src, 'This server does not let the trainer take you to other players.', 'error')
		return
	end
	local name = GetPlayerName(target)
	local ped = name and GetPlayerPed(target)
	local at = ped and ped ~= 0 and DoesEntityExist(ped) and GetEntityCoords(ped)
	if not at then
		TriggerClientEvent('vimp-trainer:notify', src, 'That player is not here any more.', 'error')
		return
	end
	TriggerClientEvent('vimp-trainer:gotoAt', src, at.x, at.y, at.z, name)
	TriggerClientEvent('vimp-trainer:notify', target, (GetPlayerName(src) or ('player ' .. src)) .. ' came to you', 'info')
end)

-- A change to the world: { hour = 0..23, minute = 0..59 } and/or { frozen = bool } and/or
-- { weather = id | false } and/or { rain = 0..1 | false } and/or { wind = 0..30 m/s | false }. Checked, kept and
-- sent to everyone.
RegisterNetEvent('vimp-trainer:setWorld', function(change)
	local src = source
	if not worldAllowed(src) then
		TriggerClientEvent('vimp-trainer:notify', src, 'You may not change the world here (vimp.trainer.world).', 'error')
		return
	end
	if type(change) ~= 'table' then return end
	world = world or { hour = 12, minute = 0, frozen = false }
	local what = {}
	if change.hour ~= nil then
		local h = math.floor(tonumber(change.hour) or -1)
		local m = math.floor(tonumber(change.minute) or 0)
		if h < 0 or h > 23 or m < 0 or m > 59 then return end
		world.hour, world.minute = h, m
		what[#what + 1] = ('time %02d:%02d'):format(h, m)
	end
	if change.frozen ~= nil then
		world.frozen = change.frozen and true or false
		what[#what + 1] = world.frozen and 'time frozen' or 'time running'
	end
	if change.weather ~= nil then
		if change.weather == false then
			world.weather = nil
			what[#what + 1] = "the game's own weather"
		elseif weathers[change.weather] then
			world.weather = change.weather
			what[#what + 1] = 'weather ' .. change.weather
		else
			return
		end
	end
	for _, k in ipairs({ 'rain', 'wind' }) do
		local v, max = change[k], k == 'rain' and 1.0 or 30.0
		if v == false then
			world[k] = nil
			what[#what + 1] = ("the weather's own %s"):format(k)
		elseif v ~= nil then
			v = tonumber(v)
			if not v or v ~= v or v < 0.0 or v > max then return end
			world[k] = v + 0.0
			what[#what + 1] = ('%s %.2f'):format(k, v)
		end
	end
	if #what == 0 then return end
	publish()
	local line = ('%s set %s'):format(GetPlayerName(src) or ('player ' .. src), table.concat(what, ', '))
	print(line)
	TriggerClientEvent('vimp-trainer:notify', -1, line, 'world')
end)

-- The clock, while it runs; and the time said again now and then.
CreateThread(function()
	local sinceSaid = 0
	while true do
		Wait(MINUTE_MS)
		if world and not world.frozen then
			world.minute = world.minute + 1
			if world.minute >= 60 then
				world.minute = 0
				world.hour = (world.hour + 1) % 24
			end
			sinceSaid = sinceSaid + MINUTE_MS
			if sinceSaid >= 10000 then
				sinceSaid = 0
				publish()
			end
		end
	end
end)
