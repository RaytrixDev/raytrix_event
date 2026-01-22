--[[
    Framework Bridge System
    Automatische detectie van ESX, QBCore, ox_inventory en andere frameworks
]]

Framework = {}
Framework.Type = "unknown"
Framework.Object = nil
Framework.Inventory = "default"

-- Detecteer framework (direct bij laden voor server-side)
if IsDuplicityVersion() then
    -- Detecteer ESX
    if GetResourceState('es_extended') == 'started' then
        local success, obj = pcall(function()
            return exports['es_extended']:getSharedObject()
        end)
        if success and obj then
            Framework.Type = "esx"
            Framework.Object = obj
        end
    end
    
    -- Detecteer QBCore
    if Framework.Type == "unknown" and GetResourceState('qb-core') == 'started' then
        local success, obj = pcall(function()
            return exports['qb-core']:GetCoreObject()
        end)
        if success and obj then
            Framework.Type = "qbcore"
            Framework.Object = obj
        end
    end
    
    -- Detecteer inventory systeem
    if GetResourceState('ox_inventory') == 'started' then
        Framework.Inventory = "ox"
    elseif GetResourceState('qb-inventory') == 'started' then
        Framework.Inventory = "qb"
    elseif GetResourceState('qs-inventory') == 'started' then
        Framework.Inventory = "qs"
    else
        Framework.Inventory = "default"
    end
end

-- Framework functies (Server-side)
if IsDuplicityVersion() then
    
    -- Get player object
    function Framework.GetPlayer(source)
        if Framework.Type == "esx" then
            return Framework.Object.GetPlayerFromId(source)
        elseif Framework.Type == "qbcore" then
            return Framework.Object.Functions.GetPlayer(source)
        end
        return nil
    end
    
    -- Check permission
    function Framework.HasPermission(source)
        local player = Framework.GetPlayer(source)
        if not player then return false end
        
        if Framework.Type == "esx" then
            local group = player.getGroup()
            return (Config and Config.AllowedGroups and Config.AllowedGroups[group] == true) or false
        elseif Framework.Type == "qbcore" then
            local permission = player.PlayerData.job.name
            -- QBCore permission check
            if Config and Config.AllowedJobs then
                return Config.AllowedJobs[permission] or false
            end
            -- Fallback: check for admin permission
            return QBCore.Functions.HasPermission(source, "admin") or false
        end
        
        return false
    end
    
    -- Send notification
    function Framework.Notify(source, message, type)
        local player = Framework.GetPlayer(source)
        if not player then return end
        
        type = type or "info"
        local prefix = (Config and Config.NotifyPrefix) or "Event"
        
        if Framework.Type == "esx" then
            player.showNotification(prefix .. ": " .. message)
        elseif Framework.Type == "qbcore" then
            TriggerClientEvent('QBCore:Notify', source, message, type)
        else
            TriggerClientEvent('chat:addMessage', source, {
                color = {255, 255, 255},
                multiline = true,
                args = {prefix, message}
            })
        end
    end
    
    -- Add weapon
    function Framework.AddWeapon(source, weaponName, ammo)
        local player = Framework.GetPlayer(source)
        if not player then return false end
        
        if Framework.Inventory == "ox" then
            exports.ox_inventory:AddItem(source, weaponName, 1, {ammo = ammo or 0})
        elseif Framework.Type == "esx" then
            player.addWeapon(weaponName, ammo or 0)
        elseif Framework.Type == "qbcore" then
            player.Functions.AddItem(weaponName, 1, false, {ammo = ammo or 0})
        end
        
        return true
    end
    
    -- Remove weapon
    function Framework.RemoveWeapon(source, weaponName)
        local player = Framework.GetPlayer(source)
        if not player then return false end
        
        if Framework.Inventory == "ox" then
            exports.ox_inventory:RemoveItem(source, weaponName, 1)
        elseif Framework.Type == "esx" then
            player.removeWeapon(weaponName)
        elseif Framework.Type == "qbcore" then
            player.Functions.RemoveItem(weaponName, 1)
        end
        
        return true
    end
    
    -- Add item
    function Framework.AddItem(source, itemName, count)
        local player = Framework.GetPlayer(source)
        if not player then return false end
        
        if Framework.Inventory == "ox" then
            exports.ox_inventory:AddItem(source, itemName, count or 1)
        elseif Framework.Type == "esx" then
            player.addInventoryItem(itemName, count or 1)
        elseif Framework.Type == "qbcore" then
            player.Functions.AddItem(itemName, count or 1)
        end
        
        return true
    end
    
    -- Remove item
    function Framework.RemoveItem(source, itemName, count)
        local player = Framework.GetPlayer(source)
        if not player then return false end
        
        if Framework.Inventory == "ox" then
            exports.ox_inventory:RemoveItem(source, itemName, count or 1)
        elseif Framework.Type == "esx" then
            player.removeInventoryItem(itemName, count or 1)
        elseif Framework.Type == "qbcore" then
            player.Functions.RemoveItem(itemName, count or 1)
        end
        
        return true
    end
    
    -- Get item count
    function Framework.GetItemCount(source, itemName)
        local player = Framework.GetPlayer(source)
        if not player then return 0 end
        
        if Framework.Inventory == "ox" then
            local item = exports.ox_inventory:GetItem(source, itemName, nil, true)
            return item or 0
        elseif Framework.Type == "esx" then
            local item = player.getInventoryItem(itemName)
            return item and item.count or 0
        elseif Framework.Type == "qbcore" then
            local item = player.Functions.GetItemByName(itemName)
            return item and item.amount or 0
        end
        
        return 0
    end
    
    -- Check if weapon exists
    function Framework.WeaponExists(weaponName)
        if Framework.Type == "esx" then
            return Framework.Object.GetWeaponLabel and Framework.Object.GetWeaponLabel(weaponName) ~= nil
        elseif Framework.Type == "qbcore" then
            return Framework.Object.Shared.Weapons and Framework.Object.Shared.Weapons[weaponName] ~= nil
        end
        return true -- Fallback: assume it exists
    end
    
    -- Check if item exists
    function Framework.ItemExists(itemName)
        if Framework.Type == "esx" then
            return Framework.Object.Items and Framework.Object.Items[itemName] ~= nil
        elseif Framework.Type == "qbcore" then
            return Framework.Object.Shared.Items and Framework.Object.Shared.Items[itemName] ~= nil
        end
        return true -- Fallback: assume it exists
    end
    
    -- Get player name
    function Framework.GetPlayerName(source)
        local player = Framework.GetPlayer(source)
        if not player then return "Unknown" end
        
        if Framework.Type == "esx" then
            return player.getName()
        elseif Framework.Type == "qbcore" then
            return player.PlayerData.charinfo.firstname .. " " .. player.PlayerData.charinfo.lastname
        end
        
        return GetPlayerName(source)
    end
    
    -- Get player identifier
    function Framework.GetIdentifier(source)
        local player = Framework.GetPlayer(source)
        if not player then return nil end
        
        if Framework.Type == "esx" then
            return player.identifier
        elseif Framework.Type == "qbcore" then
            return player.PlayerData.citizenid
        end
        
        return nil
    end

end
