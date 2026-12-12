fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'vimp-trainer'
description 'VI:MP trainer: vehicles, teleport, health, weapons, and the server-wide time and weather'
version '1.4.0'

shared_script 'config.lua'
client_scripts {
	'data/vehicles.lua',
	'data/looks.lua',
	'data/weapons.lua',
	'data/locations.lua',
	'data/weathers.lua',
	'data/scenarios.lua',
	'client.lua',
}
server_script 'server.lua'

ui_page 'html/index.html'
files {
	'html/index.html',
	'html/style.css',
	'html/app.js',
	'html/fonts/*.ttf',
}
