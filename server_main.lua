-- Startup Banner
CreateThread(function()
    Wait(100) -- Korte wait voor console
    print('^2============================================^0')
    print('^3[Raytrix Event Manager]^0 ^2Multi-Framework Event System^0')
    
    local frameworkText = Framework.Type and Framework.Type ~= 'unknown' and Framework.Type:upper() or 'Standalone'
    local inventoryText = Framework.Inventory or 'default'
    
    print('^7Framework: ^5' .. frameworkText .. '^0 ^7| Inventory: ^5' .. inventoryText .. '^0')
    print('^7Developed by ^5Nouri & Raytrix^0')
    print('^2============================================^0')
end)

local eventActive = false
local eventClosed = false
local participants = {}
local timerStartTime = 0
local countdownDuration = 0
local pvpEnabledSent = false
local totalParticipantsEver = 0

local currentSettings = nil
local settingsLoaded = false

local RESOURCE_NAME = GetCurrentResourceName()
local SETTINGS_FILE = 'settings.json'

local function loadSettingsFromDisk() end
local function saveSettingsToDisk(_) end

local function hasPermission(source)
    return Framework.HasPermission(source)
end

local function notify(source, msg)
    Framework.Notify(source, msg)
end

local function sendChatEmbed(title, message)
    local template = '<div class="bubble-message" style="padding: 0.6vw !important; margin: 0.5vw; background-color: rgba(17, 24, 35, 0.78); border: 1px solid rgba(255,255,255,0.08); border-radius: 6px;"><b style="color: #66d9ff;">{0}:</b> {1}</div>'
    TriggerClientEvent('chat:addMessage', -1, {
        template = template,
        args = { tostring(title or 'EVENT'), tostring(message or '') },
    })
end

local function sendDiscordLog(title, description, color)
    if not Config or not Config.DiscordWebhook or Config.DiscordWebhook == '' or Config.DiscordWebhook == 'YOUR_WEBHOOK_HERE' then
        return
    end

    local embed = {
        {
            title = title,
            description = description,
            color = color or 65280,
            footer = { text = 'Event Script • ' .. os.date('%d/%m/%Y %H:%M:%S') },
        },
    }

    PerformHttpRequest(
        Config.DiscordWebhook,
        function(err, text, headers) end,
        'POST',
        json.encode({ embeds = embed }),
        { ['Content-Type'] = 'application/json' }
    )
end

local function getDefaultSettings()
    if Config and Config.DefaultSettings then
        return Config.DefaultSettings
    end

    return {
        location = { x = 4440.992676, y = -4463.190430, z = 3.322970 },
        countdownSeconds = 300,
        -- Tijdelijke items/weapon die spelers krijgen tijdens deelname.
        -- Deze worden verwijderd wanneer iemand dood gaat of als het event stopt.
        loadout = {
            weapon = { name = 'WEAPON_PISTOL', ammo = 120 },
            item = { name = 'ammopistol', count = 10 },
        },
        vehicles = {
            enabled = true,
            model = 'rumpo3',
            rows = 2,
            perRow = 10,
            row1 = { x = 4421.7632, y = -4526.8140, z = 4.1836, w = 286.3167 },
            row2 = { x = 4417.1001, y = -4510.9824, z = 4.1939, w = 284.0024 },
            finish = { x = 4313.1592, y = -4557.5205, z = 4.1834, w = 289.0614 },
        },
    }
end

local function ensureSettings()
    if not settingsLoaded then
        loadSettingsFromDisk()
    end
    if currentSettings then return end
    currentSettings = getDefaultSettings()
end

local function getRemainingTime()
    if not eventActive or timerStartTime == 0 then
        return 0
    end

    local elapsed = os.time() - timerStartTime
    local remaining = (countdownDuration or 0) - elapsed
    return (remaining > 0 and remaining) or 0
end

local function sanitizeSettings(settings)
    ensureSettings()

    if type(settings) ~= 'table' then
        return false, 'Ongeldige instellingen.'
    end

    -- Merge with current settings so partial updates (vehicles/loadout/event tab) keep remaining fields.
    settings.location = settings.location or currentSettings.location

    -- Backwards compat: oude UI gebruikt settings.rewards voor loadout.
    local currentLoadout = currentSettings.loadout or currentSettings.rewards or {}
    settings.loadout = settings.loadout or settings.rewards or currentLoadout

    local loc = settings.location
    if type(loc) ~= 'table' or type(loc.x) ~= 'number' or type(loc.y) ~= 'number' or type(loc.z) ~= 'number' then
        return false, 'Locatie is ongeldig.'
    end

    local countdown = settings.countdownSeconds
    if countdown == nil then
        countdown = currentSettings.countdownSeconds
    end
    countdown = tonumber(countdown)
    if countdown == nil or countdown < 0 then
        return false, 'Timer is ongeldig.'
    end
    settings.countdownSeconds = math.floor(countdown)

    local weaponIn = (settings.loadout and settings.loadout.weapon) or {}
    local itemIn = (settings.loadout and settings.loadout.item) or {}

    local currentWeapon = (currentLoadout.weapon) or { name = 'WEAPON_PISTOL', ammo = 120 }
    local currentItem = (currentLoadout.item) or { name = 'ammopistol', count = 10 }

    local weapon = {}
    local item = {}

    weapon.name = tostring(weaponIn.name or currentWeapon.name or '')
    weapon.ammo = math.floor(tonumber(weaponIn.ammo) or tonumber(currentWeapon.ammo) or 120)
    if weapon.ammo < 0 then weapon.ammo = 0 end

    item.name = tostring(itemIn.name or currentItem.name or '')
    item.count = math.floor(tonumber(itemIn.count) or tonumber(currentItem.count) or 0)
    if item.count < 0 then item.count = 0 end

    if weapon.name == '' or not Framework.WeaponExists(weapon.name) then
        return false, 'Ongeldig wapen. Voorbeeld: WEAPON_PISTOL.'
    end

    if item.name ~= '' and not Framework.ItemExists(item.name) then
        return false, 'Ongeldig item: ' .. item.name
    end

    settings.loadout.weapon = weapon
    settings.loadout.item = item


    local currentVehicles = currentSettings.vehicles or {}
    local vehiclesIn = settings.vehicles or {}

    local vehicles = {}
    if vehiclesIn.enabled == nil then
        vehicles.enabled = currentVehicles.enabled == true
    else
        vehicles.enabled = vehiclesIn.enabled == true
    end
    vehicles.model = tostring(vehiclesIn.model or currentVehicles.model or 'rumpo3')
    vehicles.rows = math.floor(tonumber(vehiclesIn.rows) or tonumber(currentVehicles.rows) or 2)
    vehicles.perRow = math.floor(tonumber(vehiclesIn.perRow) or tonumber(currentVehicles.perRow) or 10)

    if vehicles.rows < 0 then vehicles.rows = 0 end
    if vehicles.rows > 4 then vehicles.rows = 4 end
    if vehicles.perRow < 0 then vehicles.perRow = 0 end
    if vehicles.perRow > 20 then vehicles.perRow = 20 end

    local function v4(v)
        if type(v) ~= 'table' then return nil end
        if type(v.x) ~= 'number' or type(v.y) ~= 'number' or type(v.z) ~= 'number' or type(v.w) ~= 'number' then return nil end
        return v
    end

    vehicles.row1 = v4(vehiclesIn.row1) or v4(currentVehicles.row1) or currentSettings.vehicles.row1
    vehicles.row2 = v4(vehiclesIn.row2) or v4(currentVehicles.row2) or currentSettings.vehicles.row2
    vehicles.finish = v4(vehiclesIn.finish) or v4(vehiclesIn.endPos) or v4(currentVehicles.finish) or v4(currentVehicles.endPos) or currentSettings.vehicles.finish

    settings.vehicles = vehicles

    return true, settings
end

loadSettingsFromDisk = function()
    settingsLoaded = true

    local raw = LoadResourceFile(RESOURCE_NAME, SETTINGS_FILE)
    if not raw or raw == '' then
        return
    end

    local ok, decoded = pcall(function()
        return json.decode(raw)
    end)
    if not ok or type(decoded) ~= 'table' then
        print(('[eventscript] Failed to decode %s; using defaults.'):format(SETTINGS_FILE))
        return
    end

    -- Seed defaults so sanitize can merge/validate properly.
    currentSettings = getDefaultSettings()
    local valid, sanitized = sanitizeSettings(decoded)
    if valid then
        currentSettings = sanitized
        print(('[eventscript] Loaded settings from %s'):format(SETTINGS_FILE))
    else
        print(('[eventscript] Invalid persisted settings in %s (%s); using defaults.'):format(SETTINGS_FILE, tostring(sanitized)))
        currentSettings = getDefaultSettings()
    end
end

saveSettingsToDisk = function(settings)
    if type(settings) ~= 'table' then return end
    local ok, encoded = pcall(function()
        return json.encode(settings)
    end)
    if not ok or not encoded then
        print('[eventscript] Failed to encode settings for saving.')
        return
    end

    local ok2, err = pcall(function()
        SaveResourceFile(RESOURCE_NAME, SETTINGS_FILE, encoded, -1)
    end)
    if not ok2 then
        print(('[eventscript] Failed to write %s: %s'):format(SETTINGS_FILE, tostring(err)))
    end
end

AddEventHandler('onResourceStart', function(res)
    if res ~= RESOURCE_NAME then return end
    ensureSettings()
end)

local function countAliveNonAdmin()
    local count = 0
    for _, data in pairs(participants) do
        if data.alive and not data.isAdmin then
            count = count + 1
        end
    end
    return count
end

local function getTopAliveNonAdmin(limit)
    local alive = {}
    for playerId, data in pairs(participants) do
        if data.alive and not data.isAdmin then
            table.insert(alive, { id = playerId, name = GetPlayerName(playerId) })
        end
    end

    table.sort(alive, function(a, b)
        return a.id < b.id
    end)

    if not limit or limit <= 0 then
        return alive
    end

    local result = {}
    for i = 1, math.min(limit, #alive) do
        result[i] = alive[i]
    end
    return result
end

local function removeLoadout(source)
    if not source or not currentSettings then return end

    local loadout = currentSettings.loadout or currentSettings.rewards
    if not loadout then return end

    local weapon = loadout.weapon
    local item = loadout.item

    if weapon and weapon.name and weapon.name ~= '' then
        Framework.RemoveWeapon(source, weapon.name)
    end

    if item and item.name and item.name ~= '' then
        local count = Framework.GetItemCount(source, item.name)
        if count > 0 then
            Framework.RemoveItem(source, item.name, count)
        end
    end
end

local function giveLoadout(source)
    if not source or not currentSettings then return end

    local loadout = currentSettings.loadout or currentSettings.rewards
    if not loadout then return end

    local weapon = loadout.weapon
    local item = loadout.item

    if weapon and weapon.name and weapon.name ~= '' then
        Framework.AddWeapon(source, weapon.name, weapon.ammo or 120)
    end

    if item and item.name and item.name ~= '' then
        Framework.AddItem(source, item.name, item.count or 0)
    end
end


local function startEvent(source, settings)
    if not hasPermission(source) then
        notify(source, 'Je hebt geen toegang tot de event-manager.')
        return
    end

    if eventActive then
        notify(source, 'Er is al een event actief.')
        return
    end

    local ok, sanitized = sanitizeSettings(settings)
    if not ok then
        notify(source, sanitized)
        return
    end

    currentSettings = sanitized

    eventActive = true
    eventClosed = false
    participants = {}
    timerStartTime = os.time()
    countdownDuration = currentSettings.countdownSeconds or 0
    pvpEnabledSent = (countdownDuration <= 0)
    totalParticipantsEver = 0

    local coords = GetEntityCoords(GetPlayerPed(source))
    participants[source] = {
        originalPosition = coords,
        alive = true,
        isAdmin = true,
    }

    giveLoadout(source)

    TriggerClientEvent('event:teleportToEvent', source, true, currentSettings.location)

    if currentSettings.vehicles and currentSettings.vehicles.enabled then
        TriggerClientEvent('event:spawnVehicles', -1, currentSettings.vehicles)
    end

    -- Only participants should see timer; broadcast only the global event status.
    TriggerClientEvent('event:syncEventStatus', -1, true, getRemainingTime(), currentSettings.location)

    -- If countdown is already over, only participants should get the PvP enabled message.
    if getRemainingTime() <= 0 then
        TriggerClientEvent('event:pvpEnabled', source)
    end

    sendChatEmbed('Event Manager', 'Een nieuw event is gestart! Gebruik /tpevent om mee te doen.')

    local playerName = Framework.GetPlayerName(source) or GetPlayerName(source) or 'Onbekend'
    local loadout = currentSettings.loadout or currentSettings.rewards
    local weaponName = (loadout and loadout.weapon and loadout.weapon.name) or 'Onbekend'
    sendDiscordLog(
        'Event gestart',
        '**' .. playerName .. '** heeft een event gestart.\nLoadout wapen: ' .. tostring(weaponName) .. (loadout and loadout.weapon and (' (' .. tostring(loadout.weapon.ammo) .. ' ammo)') or '') .. '\nLoadout item: ' .. (loadout and loadout.item and (loadout.item.name .. ' x' .. tostring(loadout.item.count)) or 'geen') .. '\nTimer: ' .. tostring(countdownDuration) .. 's',
        3066993
    )

    notify(source, 'Event gestart.')
end

local function stopEvent(source)
    if not hasPermission(source) then
        notify(source, 'Je hebt geen toegang om events te beheren.')
        return
    end

    if not eventActive then
        notify(source, 'Er is geen actief event om te stoppen.')
        return
    end

    local exit = (Config and Config.ReviveLocation) or vector3(158.589417, -995.216980, 28.353773)
    local exitPos = { x = exit.x, y = exit.y, z = exit.z }

    for playerId, data in pairs(participants) do
        removeLoadout(playerId)
        -- Everyone still alive in the event gets moved to the fixed exit coords.
        if data and data.alive then
            TriggerClientEvent('event:teleportBack', playerId, exitPos)
        end
    end

    eventActive = false
    eventClosed = false
    participants = {}
    timerStartTime = 0
    countdownDuration = 0
    pvpEnabledSent = false
    totalParticipantsEver = 0

    TriggerClientEvent('event:stopEvent', -1)
    sendChatEmbed('Event Manager', 'Het event is gestopt. Bedankt voor het meedoen!')

    local playerName = Framework.GetPlayerName(source) or GetPlayerName(source) or 'Onbekend'
    sendDiscordLog('Event gestopt', 'Het event is handmatig gestopt door **' .. playerName .. '**.', 15158332)

    notify(source, 'Event gestopt.')
end

-- Admin UI entry: /event (headstaff/management/beheer)
RegisterCommand('event', function(source)
    if not hasPermission(source) then
        notify(source, 'Je hebt geen toegang tot de event-manager.')
        return
    end

    ensureSettings()
    TriggerClientEvent('event:admin:openUi', source, {
        settings = currentSettings,
        state = {
            active = eventActive,
            closed = eventClosed,
            remaining = getRemainingTime(),
        }
    })
end, false)

-- Participants: /tpevent
RegisterCommand('tpevent', function(source)
    if not eventActive then
        notify(source, 'Er is momenteel geen actief event.')
        return
    end
    if eventClosed then
        notify(source, 'Het event is gesloten voor nieuwe deelnemers.')
        return
    end
    if participants[source] then
        notify(source, 'Je doet al mee aan het event.')
        return
    end

    ensureSettings()

    local coords = GetEntityCoords(GetPlayerPed(source))
    participants[source] = {
        originalPosition = coords,
        alive = true,
        isAdmin = false,
    }

    totalParticipantsEver = totalParticipantsEver + 1

    giveLoadout(source)

    TriggerClientEvent('event:teleportToEvent', source, false, currentSettings.location)
    local remaining = getRemainingTime()
    TriggerClientEvent('event:syncTimer', source, remaining, true)
    if remaining <= 0 then
        TriggerClientEvent('event:pvpEnabled', source)
    end

    notify(source, 'Je bent geteleporteerd naar het event.')
end, false)

RegisterCommand('leaderboard', function(source)
    if not eventActive then
        notify(source, 'Er is momenteel geen actief event.')
        return
    end

    local aliveCount = countAliveNonAdmin()
    local totalCount = 0
    for _, data in pairs(participants) do
        if not data.isAdmin then
            totalCount = totalCount + 1
        end
    end

    local aliveParticipants = getTopAliveNonAdmin(aliveCount)
    local message = 'Event status:\n'
        .. '- Totaal deelnemers: ' .. totalCount .. '\n'
        .. '- Nog in leven: ' .. aliveCount .. '\n'

    if aliveCount > 0 then
        message = message .. '\nNog in leven:'
        for i, player in ipairs(aliveParticipants) do
            message = message .. '\n' .. i .. '. ' .. (player.name or ('ID ' .. player.id))
        end
    end

    TriggerClientEvent('chat:addMessage', source, {
        template = '<div style="padding: 10px 12px; margin: 6px 8px; background: rgba(17, 24, 35, 0.86); border: 1px solid rgba(255,255,255,0.08); border-radius: 10px; color: #e8eef5;"><div style="font-weight: 800; font-size: 13px; color: rgba(67, 97, 238, 0.95);">{0}</div><div style="margin-top: 4px; font-size: 13px; white-space: pre-line;">{1}</div></div>',
        args = { 'Event Leaderboard', message },
    })
end, false)

RegisterCommand('closeevent', function(source)
    if not hasPermission(source) then
        notify(source, 'Je hebt geen toestemming om events te beheren.')
        return
    end
    if not eventActive then
        notify(source, 'Er is geen actief event om te sluiten.')
        return
    end

    eventClosed = true
    sendChatEmbed('Event Manager', 'Het event is nu gesloten voor nieuwe deelnemers.')
    notify(source, 'Event gesloten.')
end, false)

RegisterCommand('spawnvehicles', function(source)
    if not hasPermission(source) then
        notify(source, 'Je hebt geen toestemming om dit te doen.')
        return
    end
    if not eventActive then
        notify(source, 'Er is geen actief event.')
        return
    end

    ensureSettings()
    if currentSettings.vehicles and currentSettings.vehicles.enabled then
        TriggerClientEvent('event:spawnVehicles', -1, currentSettings.vehicles)
        notify(source, 'Voertuigen worden gespawnd.')
    else
        notify(source, 'Voertuigen staan uit in de event-instellingen.')
    end
end, false)

-- NUI admin events
RegisterNetEvent('event:admin:getState', function()
    local source = source

    if not hasPermission(source) then
        notify(source, 'Je hebt geen toegang tot de event-manager.')
        return
    end

    ensureSettings()
    TriggerClientEvent('event:admin:setState', source, {
        settings = currentSettings,
        state = {
            active = eventActive,
            closed = eventClosed,
            remaining = getRemainingTime(),
        }
    })
end)

RegisterNetEvent('event:admin:saveSettings', function(settings)
    local source = source

    if not hasPermission(source) then
        notify(source, 'Je hebt geen toegang tot de event-manager.')
        return
    end

    local ok, sanitized = sanitizeSettings(settings)
    if not ok then
        notify(source, sanitized)
        return
    end

    currentSettings = sanitized
    saveSettingsToDisk(currentSettings)
    notify(source, 'Event-instellingen opgeslagen.')

    -- If event is active, keep vehicles in sync automatically (spawn or remove).
    if eventActive and currentSettings.vehicles then
        TriggerClientEvent('event:spawnVehicles', -1, currentSettings.vehicles)
    end

    TriggerClientEvent('event:admin:setState', source, {
        settings = currentSettings,
        state = {
            active = eventActive,
            closed = eventClosed,
            remaining = getRemainingTime(),
        }
    })
end)

RegisterNetEvent('event:admin:start', function(settings)
    startEvent(source, settings)
end)

RegisterNetEvent('event:admin:stop', function()
    stopEvent(source)
end)

RegisterNetEvent('event:admin:spawnVehicles', function()
    local source = source

    if not hasPermission(source) then
        notify(source, 'Je hebt geen toegang tot de event-manager.')
        return
    end

    if not eventActive then
        notify(source, 'Er is geen actief event.')
        return
    end

    ensureSettings()
    if currentSettings.vehicles and currentSettings.vehicles.enabled then
        TriggerClientEvent('event:spawnVehicles', -1, currentSettings.vehicles)
        notify(source, 'Voertuigen gespawned.')
    else
        notify(source, 'Voertuigen staan uit in de event-instellingen.')
    end
end)

-- Participant lifecycle
RegisterServerEvent('event:playerDied')
AddEventHandler('event:playerDied', function()
    local source = source

    if not eventActive then return end
    if not participants[source] then return end

    participants[source].alive = false

    removeLoadout(source)
    -- Revive player (ESX specific - wordt alleen getriggerd als ESX actief is)
    if Framework.Type == "esx" then
        TriggerClientEvent('esx_ambulancejob:revive', source)
    elseif Framework.Type == "qbcore" then
        TriggerClientEvent('hospital:client:Revive', source)
    end

    local aliveCount = countAliveNonAdmin()

    if aliveCount == 3 and totalParticipantsEver > 5 then
        local topPlayers = getTopAliveNonAdmin(3)
        if #topPlayers > 0 then
            local playerNames = {}
            for _, player in ipairs(topPlayers) do
                table.insert(playerNames, player.name)
            end
            local message = 'Nog maar 3 spelers over in het event:\n- ' .. table.concat(playerNames, '\n- ')
            sendChatEmbed('Event Top 3', message)
            sendDiscordLog('Top 3 spelers', message, 16776960)
        end
    end

    if aliveCount == 1 then
        local winner = getTopAliveNonAdmin(1)[1]
        if winner then
            local winnerName = winner.name or 'Onbekend'
            local chatMessage = '^*' .. winnerName .. '^r heeft het event gewonnen!'
            local discordMessage = '**' .. winnerName .. '** heeft het event gewonnen!'
            sendChatEmbed('Event Winnaar', chatMessage)
            sendDiscordLog('Event Winnaar', discordMessage, 16766720)
        end
    end
end)

RegisterServerEvent('event:playerRevived')
AddEventHandler('event:playerRevived', function()
    local source = source
    if participants[source] then
        participants[source] = nil
    end
end)

AddEventHandler('playerDropped', function()
    local source = source
    if not eventActive then return end
    if not participants[source] then return end
    participants[source] = nil
end)

AddEventHandler('playerJoining', function()
    local source = source
    if eventActive then
        ensureSettings()
        TriggerClientEvent('event:syncEventStatus', source, true, getRemainingTime(), currentSettings.location)
    end
end)

RegisterServerEvent('event:requestTimerSync')
AddEventHandler('event:requestTimerSync', function(forceUpdate)
    local source = source
    if eventActive then
        TriggerClientEvent('event:syncTimer', source, getRemainingTime(), forceUpdate or false)
    end
end)

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(15000)

        if not eventActive or timerStartTime == 0 then
            Citizen.Wait(5000)
        else
            local remaining = getRemainingTime()

            if remaining > 0 then
                local forceUpdate = remaining <= 30 or remaining % 60 == 0
                for playerId, _ in pairs(participants) do
                    TriggerClientEvent('event:syncTimer', playerId, remaining, forceUpdate)
                end
            elseif not pvpEnabledSent then
                pvpEnabledSent = true
                for playerId, _ in pairs(participants) do
                    TriggerClientEvent('event:syncTimer', playerId, 0, true)
                    TriggerClientEvent('event:pvpEnabled', playerId)
                end
            end
        end
    end
end)
