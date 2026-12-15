LamaWinery = LamaWinery or {}
LamaWinery.Places = {}
LamaWinery.SpawnedProps = {}
LamaWinery.TargetZones = {}
LamaWinery.BushCooldowns = {}
LamaWinery.StationStates = {}
LamaWinery.CanPlace = false
LamaWinery.IsWinery = false
LamaWinery.CanBoss = false

local hudVisible = false

function LamaWinery.HideInfoHud()
    if hudVisible then
        hudVisible = false
        SendNUIMessage({ action = 'hide' })
    end
end

function LamaWinery.ShowInfoHud(payload)
    hudVisible = true
    SendNUIMessage({
        action = 'show',
        kind = payload.kind,
        id = payload.id,
        title = payload.title,
        subtitle = payload.subtitle,
        x = payload.x,
        y = payload.y,
        rows = payload.rows
    })
end

function LamaWinery.HasWineryJob()
    local pd = ESX.GetPlayerData()
    if not pd or not pd.job then return false end
    local jobName = pd.job.name
    local grade = (type(pd.job.grade) == 'table' and pd.job.grade.level) or pd.job.grade or 0
    local minGrade = Config.WineryJobs[jobName]
    return minGrade ~= nil and grade >= minGrade
end

local function clearWorldPlaces()
    LamaWinery.HideInfoHud()

    for placeId, zoneName in pairs(LamaWinery.TargetZones) do
        pcall(function()
            exports.ox_target:removeZone(zoneName)
        end)
        LamaWinery.TargetZones[placeId] = nil
    end

    for placeId, obj in pairs(LamaWinery.SpawnedProps) do
        if DoesEntityExist(obj) then
            DeleteEntity(obj)
        end
        LamaWinery.SpawnedProps[placeId] = nil
    end
end

local function spawnCustomProp(modelName, coords)
    if not modelName or modelName == '' then return nil end
    local hash = joaat(modelName)
    if not IsModelValid(hash) then
        if Config.Debug then
            print(('[lama_winery] Neplatný model propu: %s'):format(tostring(modelName)))
        end
        return nil
    end

    lib.requestModel(hash, 6000)
    local obj = CreateObject(hash, coords.x, coords.y, coords.z, false, false, false)
    if not DoesEntityExist(obj) then
        SetModelAsNoLongerNeeded(hash)
        return nil
    end

    SetEntityRotation(obj, coords.rx or 0.0, coords.ry or 0.0, coords.rz or 0.0, 2, true)
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    SetModelAsNoLongerNeeded(hash)
    return obj
end

local function resolveModelForPlace(place)
    if place.place_type == 'station' then
        local stCfg = Config.StationTypes[place.subtype]
        return stCfg and stCfg.prop or place.model
    end

    if place.place_type == 'bush' then
        if place.placement_mode == 'target_only' then
            return nil
        end
        if place.model and place.model ~= '' then
            return place.model
        end
        local bushCfg = Config.BushTypes[place.subtype]
        return bushCfg and bushCfg.defaultProp or nil
    end

    return place.model
end

function LamaWinery.RegisterPlace(place)
    if not place or not place.id or not place.coords then return end
    LamaWinery.Places[place.id] = place

    local modelName = resolveModelForPlace(place)
    if modelName then
        local propEntity = spawnCustomProp(modelName, place.coords)
        if propEntity then
            LamaWinery.SpawnedProps[place.id] = propEntity
        end
    end

    local zoneName = ('lama_winery_place_%d'):format(place.id)
    LamaWinery.TargetZones[place.id] = zoneName

    local options = {}

    if place.place_type == 'bush' then
        local bushCfg = Config.BushTypes[place.subtype]
        options[#options + 1] = {
            name = ('harvest_%d'):format(place.id),
            icon = 'fa-solid fa-seedling',
            label = ('Sklidit: %s'):format(bushCfg and bushCfg.itemLabel or place.label),
            distance = 2.4,
            onSelect = function()
                LamaWinery.HarvestBush(place)
            end
        }
    elseif place.place_type == 'station' then
        local stCfg = Config.StationTypes[place.subtype]
        options[#options + 1] = {
            name = ('use_station_%d'):format(place.id),
            icon = (stCfg and stCfg.icon) or 'fa-solid fa-wine-glass',
            label = (stCfg and stCfg.targetLabel) or place.label,
            distance = (stCfg and stCfg.distance) or 2.5,
            onSelect = function()
                LamaWinery.OpenStationMenu(place)
            end
        }
        options[#options + 1] = {
            name = ('clean_station_%d'):format(place.id),
            icon = 'fa-solid fa-broom',
            label = 'Vyčistit stanici',
            distance = 2.5,
            onSelect = function()
                LamaWinery.CleanStation(place)
            end
        }
        options[#options + 1] = {
            name = ('repair_station_%d'):format(place.id),
            icon = 'fa-solid fa-wrench',
            label = 'Opravit zničenou stanici',
            distance = 2.5,
            onSelect = function()
                LamaWinery.RepairStation(place)
            end
        }
        if place.subtype == 'bottle' and Config.Label and Config.Label.Enabled ~= false then
            options[#options + 1] = {
                name = ('label_station_%d'):format(place.id),
                icon = 'fa-solid fa-tag',
                label = 'Pojmenovat lahev (štítek)',
                distance = 2.5,
                onSelect = function()
                    LamaWinery.OpenBottleLabelMenu()
                end
            }
        end
    end

    if LamaWinery.CanPlace then
        options[#options + 1] = {
            name = ('del_place_%d'):format(place.id),
            icon = 'fa-solid fa-trash',
            label = ('Smazat objekt #%d (%s)'):format(place.id, place.label),
            distance = 3.0,
            onSelect = function()
                LamaWinery.DeletePlaceById(place.id)
            end
        }
    end

    exports.ox_target:addBoxZone({
        name = zoneName,
        coords = vec3(place.coords.x, place.coords.y, place.coords.z + 0.65),
        size = vec3(1.8, 1.8, 2.0),
        rotation = place.coords.rz or 0.0,
        debug = Config.Debug,
        options = options
    })
end

function LamaWinery.RemovePlace(placeId)
    placeId = tonumber(placeId)
    if not placeId then return end
    LamaWinery.Places[placeId] = nil
    LamaWinery.BushCooldowns[placeId] = nil
    LamaWinery.StationStates[placeId] = nil

    local zoneName = LamaWinery.TargetZones[placeId]
    if zoneName then
        pcall(function()
            exports.ox_target:removeZone(zoneName)
        end)
        LamaWinery.TargetZones[placeId] = nil
    end

    local obj = LamaWinery.SpawnedProps[placeId]
    if obj and DoesEntityExist(obj) then
        DeleteEntity(obj)
    end
    LamaWinery.SpawnedProps[placeId] = nil
end

function LamaWinery.RebuildAllPlaces()
    clearWorldPlaces()
    for _, place in pairs(LamaWinery.Places) do
        LamaWinery.RegisterPlace(place)
    end
end

-- ============================================================================
-- 3D NUI ŠTÍTEK NAD MODELEM VE SVĚTĚ (bez režimu u keře)
-- ============================================================================
local function getWorldAnchorAbovePlace(place)
    local hOffset = (Config.InfoHud and Config.InfoHud.WorldHeightOffset) or 1.25
    local prop = LamaWinery.SpawnedProps[place.id]
    if prop and DoesEntityExist(prop) then
        local minDim, maxDim = GetModelDimensions(GetEntityModel(prop))
        local height = (maxDim and maxDim.z or 1.0) + 0.35
        local pCoords = GetEntityCoords(prop)
        return vec3(pCoords.x, pCoords.y, pCoords.z + height)
    end
    return vec3(place.coords.x, place.coords.y, place.coords.z + hOffset)
end

local function formatRemaining(seconds)
    seconds = math.max(0, math.floor(seconds))
    local m = math.floor(seconds / 60)
    local s = seconds % 60
    if m > 0 then
        return ('%dm %ds'):format(m, s)
    end
    return ('%ds'):format(s)
end

CreateThread(function()
    local cachedServerTime = 0
    local cachedPlaceId = nil
    local cachedExtra = nil
    local cachedHarvest = nil
    local lastDataRefresh = 0

    while true do
        if not Config.InfoHud or not Config.InfoHud.Enabled or LamaWinery.IsPlacing then
            LamaWinery.HideInfoHud()
            cachedPlaceId = nil
            Wait(250)
            goto continue
        end

        local pCoords = GetEntityCoords(cache.ped)
        local maxDist = Config.InfoHud.MaxDistance or 4.5
        local bestPlace = nil
        local bestDist = maxDist

        for _, place in pairs(LamaWinery.Places) do
            if place.coords then
                local basePt = vec3(place.coords.x, place.coords.y, place.coords.z + 0.5)
                local dist = #(pCoords - basePt)
                if dist <= bestDist then
                    bestDist = dist
                    bestPlace = place
                end
            end
        end

        if not bestPlace then
            LamaWinery.HideInfoHud()
            cachedPlaceId = nil
            Wait(150)
            goto continue
        end

        local nowMs = GetGameTimer()
        if cachedPlaceId ~= bestPlace.id or (nowMs - lastDataRefresh) >= ((Config.InfoHud and Config.InfoHud.DataRefreshInterval) or 500) then
            cachedPlaceId = bestPlace.id
            lastDataRefresh = nowMs
            cachedServerTime = lib.callback.await('lama_winery:getServerTime', false) or 0
            if bestPlace.place_type == 'bush' then
                cachedHarvest = lib.callback.await('lama_winery:getHarvestInfo', false)
            end
            if bestPlace.place_type == 'station' and bestPlace.subtype == 'aging' then
                cachedExtra = lib.callback.await('lama_winery:getStationHudInfo', false, bestPlace.id)
            else
                cachedExtra = nil
            end
        end

        local anchor = getWorldAnchorAbovePlace(bestPlace)
        local onScreen, sx, sy = GetScreenCoordFromWorldCoord(anchor.x, anchor.y, anchor.z)
        if not onScreen then
            LamaWinery.HideInfoHud()
            Wait(0)
            goto continue
        end

        if bestPlace.place_type == 'bush' then
            local bushCfg = Config.BushTypes[bestPlace.subtype] or {}
            local readyAt = LamaWinery.BushCooldowns[bestPlace.id] or 0
            local onCooldown = readyAt > cachedServerTime
            local qRange = bushCfg.qualityRange or { 70, 95 }

            -- U keře schválně neukazujeme režim
            LamaWinery.ShowInfoHud({
                kind = 'bush',
                id = bestPlace.id,
                title = bushCfg.variety or bestPlace.label,
                subtitle = '',
                x = sx,
                y = sy,
                rows = {
                    { label = 'Druh / Odrůda', value = bushCfg.variety or bestPlace.subtype },
                    { label = 'Kvalita', value = ('%d%% – %d%%'):format(qRange[1], qRange[2]) },
                    {
                        label = 'Sezóna',
                        value = cachedHarvest and cachedHarvest.text or 'Bez bonusu',
                        statusClass = (cachedHarvest and (tonumber(cachedHarvest.multiplier) or 1.0) >= 1.0) and 'status-ready' or 'status-dirty'
                    },
                    {
                        label = 'Stav',
                        value = onCooldown and ('Cooldown (%s)'):format(formatRemaining(readyAt - cachedServerTime)) or 'Připraven ke sklizni',
                        statusClass = onCooldown and 'status-cooldown' or 'status-ready'
                    }
                }
            })
        elseif bestPlace.place_type == 'station' then
            local stCfg = Config.StationTypes[bestPlace.subtype] or {}
            local stState = LamaWinery.StationStates[bestPlace.id] or { statusKey = 'clean', statusLabel = 'Čistý', dirt = 0 }
            local statusClass = 'status-ready'
            if stState.statusKey == 'broken' then
                statusClass = 'status-broken'
            elseif stState.statusKey == 'dirty' then
                statusClass = 'status-dirty'
            end

            local rows = {
                { label = 'Stav stanice', value = stState.statusLabel or 'Čistý', statusClass = statusClass },
                { label = 'Znečištění', value = ('%d%%'):format(stState.dirt or 0) }
            }

            if bestPlace.subtype == 'aging' and cachedExtra then
                rows[#rows + 1] = { label = 'Zrání', value = ('%d/%d (%s)'):format(cachedExtra.used or 0, cachedExtra.max or 4, cachedExtra.stage or '—') }
            end

            LamaWinery.ShowInfoHud({
                kind = 'station',
                id = bestPlace.id,
                title = stCfg.label or bestPlace.label,
                subtitle = '',
                x = sx,
                y = sy,
                rows = rows
            })
        end

        Wait(0)
        ::continue::
    end
end)

CreateThread(function()
    if Config.MainBlip and Config.MainBlip.Enabled then
        local blip = AddBlipForCoord(Config.MainBlip.Coords.x, Config.MainBlip.Coords.y, Config.MainBlip.Coords.z)
        SetBlipSprite(blip, Config.MainBlip.Sprite)
        SetBlipDisplay(blip, 4)
        SetBlipScale(blip, Config.MainBlip.Scale)
        SetBlipColour(blip, Config.MainBlip.Color)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(Config.MainBlip.Label)
        EndTextCommandSetBlipName(blip)
    end

    if Config.VendorNPC and Config.VendorNPC.Enabled then
        local npcCfg = Config.VendorNPC
        lib.requestModel(joaat(npcCfg.Model), 6000)
        local ped = CreatePed(4, joaat(npcCfg.Model), npcCfg.Coords.x, npcCfg.Coords.y, npcCfg.Coords.z - 1.0, npcCfg.Coords.w, false, true)
        FreezeEntityPosition(ped, true)
        SetEntityInvincible(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetModelAsNoLongerNeeded(joaat(npcCfg.Model))

        exports.ox_target:addLocalEntity(ped, {
            {
                name = 'winery_vendor_shop',
                icon = 'fa-solid fa-basket-shopping',
                label = 'Nakoupit suroviny / nůžky',
                onSelect = function()
                    LamaWinery.OpenShopMenu()
                end
            },
            {
                name = 'winery_vendor_sell',
                icon = 'fa-solid fa-coins',
                label = 'Prodat víno / produkty',
                onSelect = function()
                    LamaWinery.OpenSellMenu(false)
                end
            },
            {
                name = 'winery_vendor_delivery',
                icon = 'fa-solid fa-truck',
                label = 'Vyzvednout rozvozovou zakázku',
                onSelect = function()
                    LamaWinery.StartDeliveryOrder()
                end
            },
            {
                name = 'winery_vendor_cancel_delivery',
                icon = 'fa-solid fa-xmark',
                label = 'Zrušit rozvozovou zakázku',
                onSelect = function()
                    LamaWinery.CancelDeliveryOrder()
                end
            },
            {
                name = 'winery_vendor_boss',
                icon = 'fa-solid fa-briefcase',
                label = 'Boss menu vinařství',
                onSelect = function()
                    if not LamaWinery.CanBoss then
                        lib.notify({ title = 'Boss menu', description = 'Nemáš oprávnění k boss menu.', type = 'error' })
                        return
                    end
                    LamaWinery.OpenBossMenu()
                end
            }
        })
    end

    local data = lib.callback.await('lama_winery:getInitialData', false)
    if data then
        LamaWinery.CanPlace = data.canPlace == true
        LamaWinery.IsWinery = data.isWinery == true
        LamaWinery.CanBoss = data.canBoss == true
        LamaWinery.BushCooldowns = data.bushCooldowns or {}
        LamaWinery.StationStates = data.stationStates or {}
        LamaWinery.Places = {}
        for _, p in ipairs(data.places or {}) do
            LamaWinery.Places[p.id] = p
        end
        LamaWinery.RebuildAllPlaces()
    end
end)

RegisterNetEvent('lama_winery:syncPermissions', function(perms)
    if type(perms) ~= 'table' then return end
    local prevCanPlace = LamaWinery.CanPlace
    LamaWinery.CanPlace = perms.canPlace == true
    LamaWinery.IsWinery = perms.isWinery == true
    LamaWinery.CanBoss = perms.canBoss == true

    if prevCanPlace ~= LamaWinery.CanPlace then
        LamaWinery.RebuildAllPlaces()
    end
end)

RegisterNetEvent('lama_winery:bushCooldownUpdated', function(placeId, readyAt)
    LamaWinery.BushCooldowns[tonumber(placeId)] = tonumber(readyAt) or 0
end)

RegisterNetEvent('lama_winery:stationStateUpdated', function(placeId, info)
    LamaWinery.StationStates[tonumber(placeId)] = info
end)

RegisterNetEvent('lama_winery:placeAdded', function(place)
    LamaWinery.RegisterPlace(place)
end)

RegisterNetEvent('lama_winery:placeRemoved', function(placeId)
    LamaWinery.RemovePlace(placeId)
end)

AddEventHandler('onResourceStop', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    clearWorldPlaces()
end)
