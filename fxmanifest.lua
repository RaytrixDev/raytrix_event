
-- fxmanifest.lua
fx_version 'cerulean'
game 'gta5'

author 'Nouri & Raytrix'
description 'Multi-Framework Event Systeem (ESX, QBCore, ox_inventory)'
version '2.0.0'

-- Configuratie
shared_script 'config.lua'

-- Framework bridge (laadt eerst)
shared_script 'bridge.lua'

-- Client en server scripts
client_script 'client.lua'
server_script 'server_main.lua'

ui_page 'html/index.html'

files {
	'html/index.html',
	'html/style.css',
	'html/script.js'
}

-- Zorg voor correcte volgorde
lua54 'yes'
