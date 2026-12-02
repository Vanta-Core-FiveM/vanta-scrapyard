-- vanta-scrapyard client: the blip, the list board (a Vanta UI panel) and the scrapping prompt. The server
-- checks the car and decides; this side only asks, plays the timer and shows the list.

local listOpen = false

CreateThread(function()
    for _, loc in pairs(Config.Locations) do
        local blip = AddBlipForCoord(loc.main.x, loc.main.y, loc.main.z)
        SetBlipSprite(blip, 380)
        SetBlipDisplay(blip, 4)
        SetBlipScale(blip, 0.7)
        SetBlipAsShortRange(blip, true)
        SetBlipColour(blip, 9)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(Lang:t('text.scrapyard'))
        EndTextCommandSetBlipName(blip)
    end
end)

-- ── The list board ─────────────────────────────────────────────────────────

local function openList()
    if listOpen then return end
    local list = Core.Functions.TriggerCallback('vanta-scrapyard:server:List')
    if not list then return end
    if #list == 0 then return Util.Notify(Lang:t('error.demolish_vehicle'), 'error') end
    listOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'list', title = Lang:t('email.sender'), subtitle = Lang:t('text.list_subtitle'), vehicles = list })
end

RegisterNUICallback('close', function(_, cb)
    cb({})
    listOpen = false
    SetNuiFocus(false, false)
end)

RegisterNUICallback('vantaAccent', function(_, cb)
    cb({ accent = exports['vanta-core']:GetUIAccent() })
end)

-- ── Scrapping ──────────────────────────────────────────────────────────────

local function scrap()
    if Util.Busy() then return end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then return Util.Notify(Lang:t('error.not_in_vehicle'), 'error') end
    if GetPedInVehicleSeat(veh, -1) ~= ped then return Util.Notify(Lang:t('error.not_driver'), 'error') end
    local duration = Core.Functions.TriggerCallback('vanta-scrapyard:server:Start')
    if not duration then return end
    Util.Progress({ label = Lang:t('text.demolish_vehicle'), duration = duration, disableMovement = true }, function()
        TriggerServerEvent('vanta-scrapyard:server:Finish') -- the server deletes the car and pays
    end, function()
        TriggerServerEvent('vanta-scrapyard:server:Cancel')
        Util.Notify(Lang:t('error.canceled'), 'error')
    end)
end

CreateThread(function()
    Spots.Ready()
    for i, loc in pairs(Config.Locations) do
        Spots.Add('vsy_list_' .. i, loc.list.coords, {
            label = Lang:t('text.email_list_target'), icon = 'fas fa-list',
            length = loc.list.length, width = loc.list.width, heading = loc.list.heading, distance = 2.5,
            canInteract = function() return not IsPedInAnyVehicle(PlayerPedId(), false) end,
            action = openList,
        })
        Spots.Add('vsy_deliver_' .. i, loc.deliver.coords, {
            label = Lang:t('text.disassemble_vehicle_target'), prompt = true,
            distance = math.max(loc.deliver.length, loc.deliver.width) / 2 + 1.0,
            canInteract = function() return IsPedInAnyVehicle(PlayerPedId(), false) end,
            action = scrap,
        })
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if listOpen then SetNuiFocus(false, false) end
    Spots.RemoveAll()
end)
