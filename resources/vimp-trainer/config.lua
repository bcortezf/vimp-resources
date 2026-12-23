-- vimp-trainer's data, read by the client and the server. Edit it to add vehicles and places; `restart
-- vimp-trainer` in the server window sends the new version to everyone.
Config = {}

-- The key that opens and closes the menu, by FiveM's key names (RegisterKeyMapping). F1 is free in VI:MP and
-- larp: F2, F3, F4, F5 to F11, Enter, T and the game's own keys are taken.
Config.Key = 'F1'

-- Controller (Xbox or PlayStation pad): RB + d-pad down opens and closes the menu (each player can pick another chord
-- or another key in the menu's Settings), the d-pad moves and changes values, A selects, B goes back, B on the first page closes, X forgets a saved place. Needs a
-- VI:MP whose vimp.asi has GetGamepadButtons; with an older one only the keyboard works. false: keyboard only.
Config.Gamepad = true

-- Menu language sent to the NUI (`en` or `es`). English strings stay in the code as fallback.
Config.Locale = 'en'

-- When true, trainer toggles (not noclip) are saved on this PC and restored on join.
Config.RememberOptions = true

-- Super jump and in-vehicle jump strength (index into this table).
Config.JumpProfiles = {
	{ name = 'Low', forward = 4.0, up = 10.0, vehicleUp = 6.0 },
	{ name = 'Normal', forward = 8.0, up = 16.0, vehicleUp = 9.0 },
	{ name = 'High', forward = 12.0, up = 24.0, vehicleUp = 14.0 },
}

-- The server's own picks, shown above the game's full list (data/vehicles.lua, by class). GTA VI names models
-- by 64-bit keys, not by GTA V names: a car's key shows in the trainer ("Vehicles > This vehicle's model") or
-- in ViceHook's console (GET_ENTITY_MODEL).
Config.Vehicles = {
	{
		name = 'Tested in VI:MP',
		models = {
			{ name = 'Montagne', model = 0xAB8A9425D879B1C4 },
			{ name = 'Arcturus', model = 0x6CA96923A869BA29 },
			{ name = 'Cruiser (bicycle)', model = 0xC90B5928E300DA7F },
			{ name = 'Boat trailer', model = 0xC6046E50D9AAB079 },
		},
	},
}
-- false hides the game's full vehicle list, leaving only the picks above.
Config.AllVehicles = true

-- Places for everyone. Each player can save their own in the menu as well (kept on their PC).
Config.Places = {
	{ name = 'Default spawn', x = -2283.9, y = -5936.5, z = 2.9 },
	-- indoors: the player arrives on foot; a vehicle stays where it was.
	{ name = "Jason's house", x = -2349.9, y = -5530.5, z = 7.0, indoors = true },
}

-- Weather types, by the game's own names.
Config.Weathers = {
	{ name = 'Sunny', id = 'sunny' },
	{ name = 'Clear', id = 'am_clear' },
	{ name = 'High pressure', id = 'highpressure' },
	{ name = 'Mixed clouds', id = 'am_mixed' },
	{ name = 'Fog', id = 'fog' },
	{ name = 'Heavy fog', id = 'am_fog' },
	{ name = 'Heavy rain', id = 'am_heavyrain' },
	{ name = 'Thunderstorm', id = 'am_thunder_storm' },
	{ name = 'Lightning', id = 'am_thunder_lightning_au' },
	{ name = 'Tropical storm', id = 'am_tropical_storm' },
	{ name = 'Hurricane', id = 'hurricane' },
}

-- Rounds that come with a weapon given one by one (Weapons > a class).
Config.WeaponAmmo = 120

-- Weapon sets: the game's cheat loadouts (GTA VI has no GIVE_WEAPON_TO_PED with GTA V's weapon names).
Config.Loadouts = {
	{ name = 'Basic', id = 'LOADOUT_CHEAT_BASIC_WEAPONS' },
	{ name = 'Gunslinger', id = 'LOADOUT_CHEAT_GUNSLINGER_WEAPONS' },
	{ name = 'Heavy', id = 'LOADOUT_CHEAT_HEAVY_WEAPONS' },
	{ name = 'Stealth', id = 'LOADOUT_CHEAT_STEALTH_WEAPONS' },
}

-- Rain and wind on their own, for the World page. `false` gives them back to the weather.
Config.Rains = {
	{ name = "The weather's own", value = false },
	{ name = 'None', value = 0.0 },
	{ name = 'Light', value = 0.25 },
	{ name = 'Steady', value = 0.5 },
	{ name = 'Heavy', value = 1.0 },
}
Config.Winds = {
	{ name = "The weather's own", value = false },
	{ name = 'Still', value = 0.0 },
	{ name = 'Breeze (3 m/s)', value = 3.0 },
	{ name = 'Windy (8 m/s)', value = 8.0 },
	{ name = 'Gale (12 m/s)', value = 12.0 },
}
