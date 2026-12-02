Config = {}

-- vanta-target for the list board by default; [E] prompts when target is off (setr UseTarget false) or missing.
-- Scrapping is always an [E] prompt, since you do it from the driver's seat (target doesn't work in cars).
Config.UseTarget = GetConvar('UseTarget', 'true') ~= 'false' and GetResourceState('vanta-target') ~= 'missing'

-- deliver: where cars are scrapped (a box); list: the board with the wanted list
Config.Locations = {
    [1] = {
        main = vector3(2397.42, 3089.44, 49.92),
        deliver = { coords = vector3(2351.5, 3132.96, 48.2), length = 6.0, width = 4.0, heading = 270.0 },
        list = { coords = vector3(2403.51, 3127.95, 48.15), length = 6.0, width = 4.0, heading = 270.0 },
    },
}

Config.VehicleCount = 40             -- how many models are wanted at once (picked by the server)
Config.ListRefreshMinutes = 60       -- a new list this often
Config.AllowOwned = false            -- true: players' own cars (player_vehicles) can be scrapped too
Config.ScrapTime = { 28000, 37000 }  -- ms (picked by the server)
Config.ScrapCooldown = 60            -- seconds between two cars for the same player
Config.SendText = true               -- the board also texts the list to your phone (vanta-phone)

-- Materials paid per car: `Rolls` times a random item from `Items`, `Amount` of it each time,
-- plus `Bonus` with its chance.
Config.Rewards = {
    Rolls = { 2, 4 },
    Items = { 'metalscrap', 'plastic', 'copper', 'iron', 'aluminum', 'steel', 'glass' },
    Amount = { 25, 45 },
    Bonus = { item = 'rubber', chance = 12.5, amount = { 10, 20 } },
}

Config.Vehicles = {
    'ninef', 'ninef2', 'banshee', 'alpha', 'baller', 'bison', 'huntley', 'f620', 'asea', 'pigalle',
    'bullet', 'turismor', 'zentorno', 'dominator', 'blade', 'chino', 'sabregt', 'bati', 'carbonrs', 'akuma',
    'thrust', 'exemplar', 'felon', 'sentinel', 'blista', 'fusilade', 'jackal', 'blista2', 'rocoto', 'seminole',
    'landstalker', 'picador', 'prairie', 'bobcatxl', 'gauntlet', 'virgo', 'fq2', 'jester', 'rhapsody', 'feltzer2',
    'buffalo', 'buffalo2', 'stretch', 'ratloader2', 'ruiner', 'rebel', 'slamvan', 'zion', 'zion2', 'tampa',
    'sultan', 'asbo', 'panto', 'oracle', 'oracle2', 'sentinel2', 'baller2', 'schafter2', 'schwarzer', 'cavalcade',
    'cavalcade2', 'comet2', 'serrano', 'tailgater', 'sandking', 'sandking2', 'cognoscenti', 'stanier', 'washington',
}
