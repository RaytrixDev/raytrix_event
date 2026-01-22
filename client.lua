local eventActive = false
local timerActive = false
local timerValue = 0
local lastTimerUpdate = 0
local pvpRestricted = false
local eventVehicles = {}
local deathHandled = false
local preventDeathScreen = false
local originalPosition = nil
local hasBeenRevived = false

local uiOpen = false
local lastEventLocation = nil
local eventExists = false

local function SetUi(open, payload)
    uiOpen = open
    SetNuiFocus(open, open)
    -- Do NOT keep game input while NUI is focused
    SetNuiFocusKeepInput(false)
    if open then
        SendNUIMessage({ action = 'open', payload = payload or {} })
    else
        SendNUIMessage({ action = 'close' })
    end
end

-- While the UI is open, block GTA controls so mouse/keys only affect the menu.
Citizen.CreateThread(function()
    while true do
        if uiOpen then
            DisableAllControlActions(0)
            -- Allow push-to-talk if you use it
            EnableControlAction(0, 249, true)
            Citizen.Wait(0)
        else
            Citizen.Wait(250)
        end
    end
end)

local function DrawText(text)
    SetTextFont(4)
    SetTextProportional(0)
    SetTextScale(0.5, 0.5)
    SetTextColour(255, 255, 255, 255)
    SetTextDropShadow(0, 0, 0, 0, 255)
    SetTextEdge(1, 0, 0, 0, 255)
    SetTextDropShadow()
    SetTextOutline()
    SetTextCentre(true)
    
    BeginTextCommandDisplayText("STRING")
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.5, 0.93)
end

local function Notify(msg)
    local prefix = (Config and Config.NotifyPrefix) or "~b~Event~s~"
    TriggerEvent('esx:showNotification', prefix .. ": " .. msg)
end

local function FormatTime(seconds)
    if seconds < 0 then seconds = 0 end
    local mins = math.floor(seconds / 60)
    local secs = seconds % 60
    return string.format("%02d:%02d", mins, secs)
end

local function DisableDeathCam()
    if exports["DeathCam"] then
        pcall(function()
            exports["DeathCam"]:DisableDeathCam()
        end)
    end
    
    RenderScriptCams(false, false, 0, true, true)
    SetCamActive(false)
    
    SetFollowPedCamViewMode(1)
    
    ClearTimecycleModifier()
    ClearExtraTimecycleModifier()
    
    RenderScriptCams(false, false, 0, true, true)
end

local function RevivePlayer()
    local ped = PlayerPedId()
    
    RemoveAllPedWeapons(ped, true)
    
    TriggerEvent('esx_ambulancejob:revive')
    
    Citizen.Wait(1000) 
    SetEntityCoords(ped, Config.ReviveLocation.x, Config.ReviveLocation.y, Config.ReviveLocation.z, false, false, false, false)
    
    deathHandled = false
    
    Notify('Je bent gereanimeerd en naar een veilige locatie gebracht.')
end

RegisterNetEvent('event:spawnVehicles')
AddEventHandler('event:spawnVehicles', function(vehicleCfg)
    if not eventActive then return end
    
    for _, vehicle in ipairs(eventVehicles) do
        if DoesEntityExist(vehicle) then
            DeleteVehicle(vehicle)
        end
    end
    eventVehicles = {}
    
    if vehicleCfg and vehicleCfg.enabled == false then
        return
    end

    local row1 = (vehicleCfg and vehicleCfg.row1) or { x = 4421.7632, y = -4526.8140, z = 4.1836, w = 286.3167 }
    local row2 = (vehicleCfg and vehicleCfg.row2) or { x = 4417.1001, y = -4510.9824, z = 4.1939, w = 284.0024 }
    local fin = (vehicleCfg and (vehicleCfg.finish or vehicleCfg.endPos)) or { x = 4313.1592, y = -4557.5205, z = 4.1834, w = 289.0614 }

    local row1Pos = vector4(row1.x, row1.y, row1.z, row1.w)
    local row2Pos = vector4(row2.x, row2.y, row2.z, row2.w)
    local endPos = vector4(fin.x, fin.y, fin.z, fin.w)
    
    local perRow = (vehicleCfg and vehicleCfg.perRow) or (Config.DefaultSettings and Config.DefaultSettings.vehicles and Config.DefaultSettings.vehicles.perRow) or 10
    local vehicleCount = math.min(tonumber(perRow) or 10, 20)
    local totalDistance = #(vector3(row1Pos.x, row1Pos.y, row1Pos.z) - vector3(endPos.x, endPos.y, endPos.z))
    local spacing = totalDistance / (vehicleCount - 1)
    
    local directionRow1 = vector3(endPos.x - row1Pos.x, endPos.y - row1Pos.y, endPos.z - row1Pos.z)
    local directionRow2 = vector3(endPos.x - row2Pos.x, endPos.y - row2Pos.y, endPos.z - row2Pos.z)
    
    directionRow1 = directionRow1 / #directionRow1
    directionRow2 = directionRow2 / #directionRow2
    
    local vehicleModel = (vehicleCfg and vehicleCfg.model) or (Config.DefaultSettings and Config.DefaultSettings.vehicles and Config.DefaultSettings.vehicles.model) or "rumpo3"
    RequestModel(GetHashKey(vehicleModel))
    
    local timeout = 0
    while not HasModelLoaded(GetHashKey(vehicleModel)) and timeout < 50 do
        Citizen.Wait(100)
        timeout = timeout + 1
    end
    
    if not HasModelLoaded(GetHashKey(vehicleModel)) then
        Notify('Kon voertuigmodel niet laden.')
        return
    end
    
    for i = 0, vehicleCount - 1 do
        local pos = vector3(
            row1Pos.x + (directionRow1.x * spacing * i),
            row1Pos.y + (directionRow1.y * spacing * i),
            row1Pos.z + (directionRow1.z * spacing * i)
        )
        
        local vehicle = CreateVehicle(GetHashKey(vehicleModel), pos.x, pos.y, pos.z, row1Pos.w, true, false)
        SetEntityAsMissionEntity(vehicle, true, true)
        SetVehicleOnGroundProperly(vehicle)
        SetVehicleDoorsLocked(vehicle, 0)
        SetVehicleDirtLevel(vehicle, 0.0)
        SetVehicleFuelLevel(vehicle, 100.0)
        
        table.insert(eventVehicles, vehicle)
    end
    
    for i = 0, vehicleCount - 1 do
        local pos = vector3(
            row2Pos.x + (directionRow2.x * spacing * i),
            row2Pos.y + (directionRow2.y * spacing * i),
            row2Pos.z + (directionRow2.z * spacing * i)
        )
        
        local vehicle = CreateVehicle(GetHashKey(vehicleModel), pos.x, pos.y, pos.z, row2Pos.w, true, false)
        SetEntityAsMissionEntity(vehicle, true, true)
        SetVehicleOnGroundProperly(vehicle)
        SetVehicleDoorsLocked(vehicle, 0)
        SetVehicleDirtLevel(vehicle, 0.0)
        SetVehicleFuelLevel(vehicle, 100.0)
        
        table.insert(eventVehicles, vehicle)
    end
    
    Notify('Voertuigen zijn gespawnd voor het event.')
    SetModelAsNoLongerNeeded(GetHashKey(vehicleModel))
end)

RegisterNetEvent('event:teleportToEvent')
AddEventHandler('event:teleportToEvent', function(isAdmin, location)
    local ped = PlayerPedId()
    
    originalPosition = GetEntityCoords(ped)
    
    local defaultLoc = (Config.DefaultSettings and Config.DefaultSettings.location) or { x = 0.0, y = 0.0, z = 0.0 }
    local loc = location or lastEventLocation or defaultLoc
    lastEventLocation = loc
    SetEntityCoords(ped, loc.x, loc.y, loc.z, false, false, false, false)
    SetEntityHeading(ped, 0.0)
    
    eventActive = true
    deathHandled = false
    preventDeathScreen = true
    hasBeenRevived = false
    
    if isAdmin then
        Notify('Je bent naar de event locatie verplaatst.')
    end
    
    TriggerServerEvent('event:requestTimerSync', true) 
end)

RegisterNetEvent('event:teleportBack')
AddEventHandler('event:teleportBack', function(position)
    local ped = PlayerPedId()
    
    if position then
        SetEntityCoords(ped, position.x, position.y, position.z, false, false, false, false)
        Notify('Je bent teruggezet naar je originele locatie.')
    elseif originalPosition then
        SetEntityCoords(ped, originalPosition.x, originalPosition.y, originalPosition.z, false, false, false, false)
        Notify('Je bent teruggezet naar je originele locatie.')
    else
        Notify('Kon je originele locatie niet vinden.')
    end
    
    eventActive = false
    preventDeathScreen = false
    deathHandled = false
    
    RemoveAllPedWeapons(ped, true)
end)

RegisterNetEvent('event:startTimer')
AddEventHandler('event:startTimer', function(duration)
    timerValue = duration
    timerActive = true
    pvpRestricted = true
    lastTimerUpdate = GetGameTimer()
 
    end)

RegisterNetEvent('event:syncTimer')
AddEventHandler('event:syncTimer', function(remainingTime, forceUpdate)
    if not remainingTime then return end
    
    local oldValue = timerValue
    
    if forceUpdate then
        timerValue = remainingTime
        timerActive = remainingTime > 0
        pvpRestricted = remainingTime > 0
        lastTimerUpdate = GetGameTimer()
        
        -- keep quiet; avoid spamming notifications
    elseif math.abs(timerValue - remainingTime) > 3 then
        timerValue = remainingTime
        timerActive = remainingTime > 0
        pvpRestricted = remainingTime > 0
        lastTimerUpdate = GetGameTimer()

        -- keep quiet; avoid spamming notifications
    end
    
    if timerValue <= 0 and oldValue > 0 then
        timerActive = false
        pvpRestricted = false
        TriggerEvent('event:pvpEnabled')
    end
end)

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(5000)  
        
        if eventActive and timerActive then
            local currentTime = GetGameTimer()
            local timeSinceUpdate = currentTime - lastTimerUpdate
            
            if timeSinceUpdate > 30000 or timerValue <= 30 or timerValue % 60 == 0 then
                TriggerServerEvent('event:requestTimerSync', timerValue <= 30)
                lastTimerUpdate = currentTime
            end
        end
    end
end)

Citizen.CreateThread(function()
    while true do
        if eventActive and timerActive and timerValue > 0 then
            DrawText("Event start in: " .. FormatTime(timerValue))
            Citizen.Wait(0)
        else
            Citizen.Wait(250)
        end
    end
end)

RegisterNetEvent('event:syncEventStatus')
AddEventHandler('event:syncEventStatus', function(isActive, remainingTime, location)
    eventExists = isActive == true

    if location then
        lastEventLocation = location
    end

    -- Only players that actually joined (eventActive=true) should see the timer.
    if not eventActive then
        return
    end

    local remaining = tonumber(remainingTime) or 0
    if eventExists and remaining > 0 then
        timerValue = remaining
        timerActive = true
        pvpRestricted = true
        preventDeathScreen = true
    elseif eventExists and remaining <= 0 then
        timerValue = 0
        timerActive = false
        pvpRestricted = false
        preventDeathScreen = true
    else
        timerValue = 0
        timerActive = false
        pvpRestricted = false
        preventDeathScreen = false
    end
end)

-- Admin UI open
RegisterNetEvent('event:admin:openUi')
AddEventHandler('event:admin:openUi', function(payload)
    SetUi(true, payload)
end)

RegisterNetEvent('event:admin:setState')
AddEventHandler('event:admin:setState', function(payload)
    if uiOpen then
        SendNUIMessage({ action = 'state', payload = payload })
    end
end)

RegisterNUICallback('close', function(_, cb)
    SetUi(false)
    cb({ ok = true })
end)

RegisterNUICallback('getState', function(_, cb)
    TriggerServerEvent('event:admin:getState')
    cb({ ok = true })
end)

RegisterNUICallback('saveSettings', function(data, cb)
    TriggerServerEvent('event:admin:saveSettings', data and data.settings or data)
    cb({ ok = true })
end)

RegisterNUICallback('startEvent', function(data, cb)
    TriggerServerEvent('event:admin:start', data and data.settings or data)
    cb({ ok = true })
end)

RegisterNUICallback('stopEvent', function(_, cb)
    TriggerServerEvent('event:admin:stop')
    cb({ ok = true })
end)

RegisterNUICallback('useMyCoords', function(_, cb)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    cb({ ok = true, coords = { x = coords.x, y = coords.y, z = coords.z } })
end)

RegisterNUICallback('useMyHeading', function(_, cb)
    local ped = PlayerPedId()
    local heading = GetEntityHeading(ped)
    cb({ ok = true, heading = heading })
end)

RegisterNUICallback('useMyCoords4', function(_, cb)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    cb({ ok = true, coords = { x = coords.x, y = coords.y, z = coords.z, w = heading } })
end)

RegisterNetEvent('event:stopEvent')
AddEventHandler('event:stopEvent', function()
    eventActive = false
    timerActive = false
    pvpRestricted = false
    preventDeathScreen = false
    
    for _, vehicle in ipairs(eventVehicles) do
        if DoesEntityExist(vehicle) then
            DeleteVehicle(vehicle)
        end
    end
    eventVehicles = {}
    
    Notify('Event gestopt.')
end)

RegisterNetEvent('event:pvpEnabled')
AddEventHandler('event:pvpEnabled', function()
    Notify('PvP is nu ingeschakeld. Veel succes!')
end)

RegisterNetEvent('event:clearLoadout')
AddEventHandler('event:clearLoadout', function()
    local ped = PlayerPedId()
    RemoveAllPedWeapons(ped, true)
    Notify('Je loadout is verwijderd.')
end)

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(500)
        
        local ped = PlayerPedId()
        if eventActive and IsEntityDead(ped) and not deathHandled then
            deathHandled = true
            
            TriggerServerEvent('event:playerDied')
            
            eventActive = false
            hasBeenRevived = true
            
            Notify('Je bent uitgeschakeld en uit het event verwijderd.')
        end
    end
end)

RegisterNetEvent('esx_ambulancejob:revive')
AddEventHandler('esx_ambulancejob:revive', function()
    if hasBeenRevived then
        Citizen.Wait(2000) 
        
        local ped = PlayerPedId()
        RemoveAllPedWeapons(ped, true)
        
        local reviveLocation = Config.ReviveLocation or vector3(158.589417, -995.216980, 28.353773)
        SetEntityCoords(ped, reviveLocation.x, reviveLocation.y, reviveLocation.z, false, false, false, false)
        
        TriggerServerEvent('event:playerRevived')
        
        preventDeathScreen = false
        deathHandled = false
        hasBeenRevived = false
        
        Notify('Je bent gereanimeerd en naar een veilige locatie gebracht.')
    end
end)

Citizen.CreateThread(function()
    while true do
        if pvpRestricted and eventActive then
            DisablePlayerFiring(PlayerId(), true)
            DisableControlAction(0, 24, true) 
            DisableControlAction(0, 25, true) 
            DisableControlAction(0, 47, true) 
            DisableControlAction(0, 58, true)
            
            if IsDisabledControlJustPressed(0, 24) or IsDisabledControlJustPressed(0, 47) then
                Notify('Schieten is uitgeschakeld tot de countdown klaar is.')
            end
            
            Citizen.Wait(0)
        else
            Citizen.Wait(250)
        end
    end
end)

Citizen.CreateThread(function()
    local lastSecond = GetGameTimer()
    
    while true do
        Citizen.Wait(100)  
        
        if eventActive and timerActive and timerValue > 0 then
            local currentTime = GetGameTimer()
            local deltaTime = currentTime - lastSecond
            
            if deltaTime >= 1000 then
                local secondsPassed = math.floor(deltaTime / 1000)
                timerValue = timerValue - secondsPassed
                lastSecond = currentTime
                
                if timerValue % 10 == 0 then
                end
                
                if timerValue <= 0 then
                    timerActive = false
                    pvpRestricted = false
                    if eventActive then
                        TriggerEvent('event:pvpEnabled')
                    end
                end
            end
        else
            lastSecond = GetGameTimer()  
            Citizen.Wait(500)  
        end
    end
end)