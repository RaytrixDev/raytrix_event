Config = {}

-- Notification prefix
Config.NotifyPrefix = "Event"

-- ESX Allowed Groups (voor ESX framework)
Config.AllowedGroups = {
    ["headstaff"] = true,
    ["management"] = true,
    ["beheer"] = true,
    ["admin"] = true,
    ["superadmin"] = true
}

-- QBCore Allowed Jobs (voor QBCore framework)
Config.AllowedJobs = {
    ["admin"] = true,
    ["management"] = true
}

-- Where players are placed after being revived/removed from the event.
Config.ReviveLocation = vec3(158.589417, -995.216980, 28.353773)

Config.DiscordWebhook = "https://discord.com/api/webhooks/1398311094870610010/WG6Sltp1nbFkJdrpwQvXtaNFEGx8CvCNXwacalJhKNHlLvggGFnD22vUohcBOzRP-KuL"

-- Optional defaults shown in the UI (can be changed in-game)
Config.DefaultSettings = {
    location = { x = 4440.992676, y = -4463.190430, z = 3.322970 },
    countdownSeconds = 300,
    -- Tijdelijke deelname items (worden verwijderd bij event stop/death)
    loadout = {
        weapon = { name = "WEAPON_PISTOL", ammo = 120 },
        item = { name = "ammopistol", count = 10 },
    },
    vehicles = {
        enabled = true,
        model = "rumpo3",
        rows = 2,
        perRow = 10,
        row1 = { x = 4421.7632, y = -4526.8140, z = 4.1836, w = 286.3167 },
        row2 = { x = 4417.1001, y = -4510.9824, z = 4.1939, w = 284.0024 },
        finish = { x = 4313.1592, y = -4557.5205, z = 4.1834, w = 289.0614 },
    },
}

-- Event instellingen
-- Tijd in seconden
Config.TimerDuration = 900

-- Locaties
-- (Default coords passen bij de Cayo Perico event area uit client.lua)
Config.EventLocation = vector3(4421.7632, -4526.8140, 4.1836)

-- Waar spelers na death/leave veilig terugkomen
Config.ReviveLocation = vector3(158.589417, -995.216980, 28.353773)

-- Vehicles
Config.VehiclesPerRow = 8
Config.VehicleModel = "rumpo3"
