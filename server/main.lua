LamaWineryServer = LamaWineryServer or {}
LamaWineryServer.Places = {}          -- [index] = row
LamaWineryServer.BushCooldowns = {}   -- [placeId] = readyAtUnixTimestamp
LamaWineryServer.StationStates = {}   -- [placeId] = { dirt = 0..100, broken = false }

local function getPlayerJobInfo(xPlayer)
    if not xPlayer or not xPlayer.job then return 'unemployed', 0 end
    local grade = 0
    if type(xPlayer.job.grade) == 'table' then
        grade = tonumber(xPlayer.job.grade.level) or 0
    else
        grade = tonumber(xPlayer.job.grade) or 0
    end
    return xPlayer.job.name, grade
end

local function isWineryJob(xPlayer)
    local jobName, grade = getPlayerJobInfo(xPlayer)
    local minGrade = Config.WineryJobs[jobName]
    return minGrade ~= nil and grade >= minGrade
end

LamaWineryServer.IsWineryJob = isWineryJob

local function isAdminGroup(xPlayer)
    if not xPlayer then return false end
    local group = xPlayer.getGroup and xPlayer.getGroup() or 'user'
    for _, allowed in ipairs(Config.PlacerAdminGroups or {}) do
        if group == allowed then return true end
    end
    if Config.Boss and Config.Boss.AdminGroups then
        for _, allowed in ipairs(Config.Boss.AdminGroups) do
            if group == allowed then return true end
        end
    end
    return false
end

function LamaWineryServer.CanUseBoss(xPlayer)
    if not xPlayer then return false end
    if not Config.Boss or Config.Boss.Enabled == false then return false end
    if isAdminGroup(xPlayer) then return true end
    local jobName, grade = getPlayerJobInfo(xPlayer)
    if Config.WineryJobs[jobName] == nil then return false end
    return grade >= (tonumber(Config.Boss.MinGrade) or 0)
end

local function formatBonusPercent(mult)
    local pct = math.floor(((tonumber(mult) or 1.0) - 1.0) * 100 + 0.5)
    if pct > 0 then return ('+%d %%'):format(pct) end
    if pct < 0 then return ('%d %%'):format(pct) end
    return '0 %'
end

-- Aktuální sezónní a počasový bonus ke sklizni (počítá server, klient ho nemůže podvrhnout)
local function getHarvestInfo()
    local seasonCfg = Config.Season or {}
    local harvestCfg = Config.Harvest or {}
    local info = {
        seasonKey = nil,
        seasonLabel = 'Bez sezóny',
        seasonMultiplier = 1.0,
        weatherKey = nil,
        weatherLabel = nil,
        weatherMultiplier = 1.0,
        multiplier = 1.0,
        qualityChance = 0,
        text = 'Bez bonusu'
    }

    if seasonCfg.Enabled ~= false then
        local month = tonumber(os.date('*t').month) or 1
        local seasonKey = nil
        for key, months in pairs(seasonCfg.Months or {}) do
            for _, m in ipairs(months) do
                if tonumber(m) == month then
                    seasonKey = key
                    break
                end
            end
            if seasonKey then break end
        end
        if seasonKey then
            local bonus = (harvestCfg.SeasonBonus or {})[seasonKey] or {}
            info.seasonKey = seasonKey
            info.seasonLabel = (seasonCfg.Labels or {})[seasonKey] or seasonKey
            info.seasonMultiplier = tonumber(bonus.multiplier) or 1.0
            info.qualityChance = tonumber(bonus.qualityChance) or 0
        end
    end

    if seasonCfg.UseGlobalWeather then
        local weather = GlobalState.weather
        if type(weather) == 'string' and weather ~= '' then
            local key = weather:upper()
            local wb = (harvestCfg.WeatherBonus or {})[key]
            if wb then
                info.weatherKey = key
                info.weatherLabel = wb.label or key
                info.weatherMultiplier = tonumber(wb.multiplier) or 1.0
            end
        end
    end

    info.multiplier = info.seasonMultiplier * info.weatherMultiplier
    local parts = {}
    if info.seasonKey then
        parts[#parts + 1] = ('%s %s'):format(info.seasonLabel, formatBonusPercent(info.seasonMultiplier))
    end
    if info.weatherLabel and info.weatherMultiplier ~= 1.0 then
        parts[#parts + 1] = ('%s %s'):format(info.weatherLabel, formatBonusPercent(info.weatherMultiplier))
    end
    if #parts > 0 then
        info.text = table.concat(parts, ' | ')
    end
    return info
end

LamaWineryServer.GetHarvestInfo = getHarvestInfo

local function buildPriceInfoString(quality, vintage, stageMult, stageLabel)
    local parts = {}
    if Config.Price and Config.Price.QualityEnabled ~= false then
        parts[#parts + 1] = ('kvalita ×%.2f'):format(Config.GetQualityPriceMultiplier(quality))
    end
    if stageMult and stageMult ~= 1.0 then
        parts[#parts + 1] = ('%s ×%.2f'):format(stageLabel or 'zrání', stageMult)
    end
    local vintageBonus = Config.GetVintagePriceBonus(vintage)
    if vintageBonus > 0 then
        parts[#parts + 1] = ('ročník +%d %%'):format(math.floor(vintageBonus * 100 + 0.5))
    end
    if #parts == 0 then return '' end
    return 'Cena: ' .. table.concat(parts, ', ')
end

local function getSlotUnitPrice(baseUnitPrice, baseMultiplier, slot)
    local meta = (slot and slot.metadata) or {}
    local qualityMult = Config.GetQualityPriceMultiplier(meta.quality)
    local vintageBonus = Config.GetVintagePriceBonus(meta.vintage)
    local stageMult = 1.0
    local stageKey = meta.aging_stage
    if stageKey then
        for _, st in ipairs(Config.Aging.Stages) do
            if st.label == stageKey or st.key == stageKey then
                stageMult = st.priceMultiplier or 1.0
                break
            end
        end
    end
    local unitPrice = baseUnitPrice * baseMultiplier * stageMult * qualityMult * (1.0 + vintageBonus)
    return unitPrice, qualityMult, stageMult, vintageBonus
end

local function recordSale(identifier, playerName, saleType, itemName, customLabel, amount, playerEarned, societyEarned)
    local ok, err = pcall(MySQL.insert.await,
        'INSERT INTO lama_winery_sales (identifier, player_name, sale_type, item_name, custom_label, amount, player_earned, society_earned) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { identifier, playerName, saleType, itemName, customLabel, amount, playerEarned, societyEarned }
    )
    if not ok then
        print(('[llama_winery] Nepodařilo se zapsat prodej do statistiky: %s'):format(tostring(err)))
    end
end

LamaWineryServer.RecordSale = recordSale

function LamaWineryServer.CanUsePlacer(xPlayer)
    if not xPlayer then return false end

    local src = xPlayer.source
    local cmdName = Config.PlacerCommand or 'wineplacer'
    if src and IsPlayerAceAllowed(src, ('command.%s'):format(cmdName)) then
        return true
    end

    local group = xPlayer.getGroup and xPlayer.getGroup() or 'user'
    for _, allowed in ipairs(Config.PlacerAdminGroups or {}) do
        if group == allowed then
            return true
        end
    end

    if Config.PlacerAllowWineryBoss then
        local jobName, grade = getPlayerJobInfo(xPlayer)
        if Config.WineryJobs[jobName] ~= nil and grade >= (Config.PlacerBossMinGrade or 0) then
            return true
        end
    end

    return false
end

local function isAllowedBushProp(modelName)
    for _, item in ipairs(Config.BushProps or {}) do
        if item.model == modelName then
            return true
        end
    end
    return false
end

local function getOrInitStationState(placeId)
    placeId = tonumber(placeId)
    if not LamaWineryServer.StationStates[placeId] then
        LamaWineryServer.StationStates[placeId] = {
            dirt = 0,
            broken = false
        }
    end
    return LamaWineryServer.StationStates[placeId]
end

-- Uloží stav stanice do DB (záznam pro place_id nemusí existovat – řeší ON DUPLICATE KEY UPDATE)
local function saveStationState(placeId, st)
    placeId = tonumber(placeId)
    if not placeId or not st then return end
    local dirt = math.max(0, math.min(100, math.floor(tonumber(st.dirt) or 0)))
    local broken = st.broken and 1 or 0
    MySQL.query.await(
        'INSERT INTO lama_winery_station_state (place_id, dirt, broken) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE dirt = ?, broken = ?',
        { placeId, dirt, broken, dirt, broken }
    )
end

local function getStationStatusInfo(placeId)
    local st = getOrInitStationState(placeId)
    local threshold = (Config.StationWear and Config.StationWear.DirtyThreshold) or 50
    if st.broken then
        return {
            statusKey = 'broken',
            statusLabel = 'Zničený',
            dirt = st.dirt,
            broken = true,
            isDirty = false
        }
    elseif st.dirt >= threshold then
        return {
            statusKey = 'dirty',
            statusLabel = 'Špinavý',
            dirt = st.dirt,
            broken = false,
            isDirty = true
        }
    else
        return {
            statusKey = 'clean',
            statusLabel = 'Čistý',
            dirt = st.dirt,
            broken = false,
            isDirty = false
        }
    end
end

local function applyStationWearOnUse(placeId)
    if not Config.StationWear or Config.StationWear.Enabled == false then
        return getStationStatusInfo(placeId)
    end

    local st = getOrInitStationState(placeId)
    if st.broken then
        return getStationStatusInfo(placeId)
    end

    local wasDirty = st.dirt >= (Config.StationWear.DirtyThreshold or 50)
    local addedDirt = Config.StationWear.DirtPerUse or 25
    st.dirt = math.min(100, (st.dirt or 0) + addedDirt)

    -- Pokud už byl špinavý nebo dosáhl 100 % špíny, může se zničit
    if st.dirt >= 100 or (wasDirty and math.random(1, 100) <= (Config.StationWear.BreakChanceWhenDirty or 20)) then
        st.broken = true
    end

    saveStationState(placeId, st)

    local info = getStationStatusInfo(placeId)
    TriggerClientEvent('lama_winery:stationStateUpdated', -1, tonumber(placeId), info)
    return info
end

local function syncPlayerPermissions(playerId)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then return end
    TriggerClientEvent('lama_winery:syncPermissions', playerId, {
        canPlace = LamaWineryServer.CanUsePlacer(xPlayer),
        isWinery = isWineryJob(xPlayer),
        canBoss = LamaWineryServer.CanUseBoss(xPlayer)
    })
end

AddEventHandler('esx:playerLoaded', function(playerId)
    SetTimeout(800, function()
        syncPlayerPermissions(playerId)
    end)
end)

AddEventHandler('esx:setGroup', function(playerId)
    SetTimeout(250, function()
        syncPlayerPermissions(playerId)
    end)
end)

AddEventHandler('esx:setJob', function(playerId)
    SetTimeout(250, function()
        syncPlayerPermissions(playerId)
    end)
end)

local function decodeCoords(raw)
    if type(raw) == 'table' then return raw end
    if type(raw) == 'string' then
        local ok, decoded = pcall(json.decode, raw)
        if ok and type(decoded) == 'table' then return decoded end
    end
    return { x = 0.0, y = 0.0, z = 0.0, rx = 0.0, ry = 0.0, rz = 0.0 }
end

local function getMaxInteractDistance()
    return tonumber(Config.MaxInteractDistance) or 4.0
end

local function findPlace(placeId, placeType)
    placeId = tonumber(placeId)
    if not placeId then return nil end
    for _, p in ipairs(LamaWineryServer.Places) do
        if p.id == placeId then
            if placeType and p.place_type ~= placeType then return nil end
            return p
        end
    end
    return nil
end

LamaWineryServer.FindPlace = findPlace

local function isPlayerNearPlace(source, place, maxDist)
    if not place or not place.coords then return false end
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end
    local pedCoords = GetEntityCoords(ped)
    local dist = #(pedCoords - vec3(place.coords.x, place.coords.y, place.coords.z))
    return dist <= (maxDist or getMaxInteractDistance())
end

local function loadAllPlaces()
    local rows = MySQL.query.await('SELECT * FROM lama_winery_places ORDER BY id ASC') or {}
    local stateRows = MySQL.query.await('SELECT place_id, dirt, broken FROM lama_winery_station_state') or {}
    local savedStates = {}
    for _, s in ipairs(stateRows) do
        savedStates[tonumber(s.place_id)] = {
            dirt = math.max(0, math.min(100, tonumber(s.dirt) or 0)),
            broken = tonumber(s.broken) == 1
        }
    end

    local list = {}
    local states = {}
    for _, r in ipairs(rows) do
        r.id = tonumber(r.id)
        r.placement_mode = r.placement_mode or 'spawn_prop'
        if r.place_type == 'station' and Config.StationTypes[r.subtype] then
            r.model = Config.StationTypes[r.subtype].prop
            r.placement_mode = 'spawn_prop'
            states[r.id] = savedStates[r.id] or { dirt = 0, broken = false }
        elseif r.place_type == 'bush' and r.placement_mode == 'target_only' then
            r.model = nil
        end
        r.job_required = (tonumber(r.job_required) == 1)
        r.min_grade = tonumber(r.min_grade) or 0
        r.coords = decodeCoords(r.coords)
        list[#list + 1] = r
    end
    LamaWineryServer.Places = list
    LamaWineryServer.StationStates = states
end

local function logStartup(msg)
    print(('[llama_winery] %s'):format(msg))
end

-- Kontrola při startu resource: předměty v ox_inventory, job winery a účet society_winery
local function runStartupChecks()
    local okItems, items = pcall(function()
        return exports.ox_inventory:Items()
    end)
    if okItems and type(items) == 'table' then
        local missing = {}
        local total = 0
        for name in pairs(Config.ItemsDefinition or {}) do
            total = total + 1
            if not items[name] then
                missing[#missing + 1] = name
            end
        end
        if #missing > 0 then
            table.sort(missing)
            logStartup(('Chybí %d z %d předmětů v ox_inventory: %s'):format(#missing, total, table.concat(missing, ', ')))
            logStartup('Doplň je do ox_inventory/data/items.lua podle souboru items_install.lua.')
        else
            logStartup(('Kontrola předmětů OK: všech %d předmětů je v ox_inventory.'):format(total))
        end
    else
        logStartup('Varování: nepodařilo se načíst předměty z ox_inventory (exports.ox_inventory:Items()).')
    end

    local okJob, jobRow = pcall(MySQL.scalar.await, 'SELECT name FROM jobs WHERE name = ?', { 'winery' })
    if not okJob then
        logStartup("Nepodařilo se ověřit job 'winery' (tabulka jobs neexistuje?). Spusť sql/lama_winery.sql.")
    elseif not jobRow then
        logStartup("Chybí job 'winery' v tabulce jobs. Spusť sql/lama_winery.sql.")
    end

    if Config.Society and Config.Society.Enabled then
        local accountName = Config.Society.AccountName or 'society_winery'
        local okAcc, accRow = pcall(MySQL.scalar.await, 'SELECT name FROM addon_account WHERE name = ?', { accountName })
        if not okAcc then
            logStartup(("Nepodařilo se ověřit účet '%s' (tabulka addon_account neexistuje?). Spusť sql/lama_winery.sql."):format(accountName))
        elseif not accRow then
            logStartup(("Chybí firemní účet '%s' v tabulce addon_account. Spusť sql/lama_winery.sql."):format(accountName))
        end
    end
end

MySQL.ready(function()
    loadAllPlaces()
    runStartupChecks()
end)

lib.callback.register('lama_winery:getInitialData', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    local statusMap = {}
    for _, p in ipairs(LamaWineryServer.Places) do
        if p.place_type == 'station' then
            statusMap[p.id] = getStationStatusInfo(p.id)
        end
    end

    return {
        places = LamaWineryServer.Places,
        bushCooldowns = LamaWineryServer.BushCooldowns,
        stationStates = statusMap,
        canPlace = LamaWineryServer.CanUsePlacer(xPlayer),
        isWinery = isWineryJob(xPlayer),
        canBoss = LamaWineryServer.CanUseBoss(xPlayer),
        harvest = getHarvestInfo(),
        serverTime = os.time()
    }
end)

lib.callback.register('lama_winery:getServerTime', function()
    return os.time()
end)

lib.callback.register('lama_winery:cleanStation', function(source, placeId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    placeId = tonumber(placeId)
    local place = findPlace(placeId, 'station')
    if not place then return false, 'Stanice neexistuje.' end
    if not isPlayerNearPlace(source, place) then return false, 'Jsi příliš daleko.' end

    local st = getOrInitStationState(placeId)
    if st.broken then
        return false, 'Stanice je zničená — nejprve ji musíš opravit.'
    end

    st.dirt = 0
    saveStationState(placeId, st)
    local info = getStationStatusInfo(placeId)
    TriggerClientEvent('lama_winery:stationStateUpdated', -1, placeId, info)

    if Config.StationWear and (Config.StationWear.CleanRewardMoney or 0) > 0 then
        xPlayer.addMoney(Config.StationWear.CleanRewardMoney)
    end

    return true, 'Stanice byla důkladně vyčištěna.'
end)

lib.callback.register('lama_winery:repairStation', function(source, placeId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    placeId = tonumber(placeId)
    local place = findPlace(placeId, 'station')
    if not place then return false, 'Stanice neexistuje.' end
    if not isPlayerNearPlace(source, place) then return false, 'Jsi příliš daleko.' end

    local st = getOrInitStationState(placeId)
    if not st.broken then
        return false, 'Tato stanice není zničená.'
    end

    local reqItem = Config.StationWear and Config.StationWear.RepairRequiredItem
    if reqItem and reqItem ~= '' then
        if (exports.ox_inventory:GetItemCount(source, reqItem) or 0) < 1 then
            local def = Config.ItemsDefinition[reqItem]
            return false, ('K opravě potřebuješ %s.'):format(def and def.label or reqItem)
        end
        exports.ox_inventory:RemoveItem(source, reqItem, 1)
    else
        local cost = (Config.StationWear and Config.StationWear.RepairCost) or 350
        if cost > 0 then
            if xPlayer.getMoney() < cost then
                return false, ('Na opravu potřebuješ $%d v hotovosti.'):format(cost)
            end
            xPlayer.removeMoney(cost)
        end
    end

    st.broken = false
    st.dirt = 0
    saveStationState(placeId, st)
    local info = getStationStatusInfo(placeId)
    TriggerClientEvent('lama_winery:stationStateUpdated', -1, placeId, info)

    return true, 'Stanice byla opravena a je opět plně funkční.'
end)

-- ============================================================================
-- AIM PLACEMENT: ULOŽENÍ A SMAZÁNÍ MÍST (KEŘE / STANICE)
-- ============================================================================
lib.callback.register('lama_winery:createPlace', function(source, data)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not LamaWineryServer.CanUsePlacer(xPlayer) then
        return false, 'Nemáš oprávnění umisťovat prvky vinařství.'
    end

    if type(data) ~= 'table' or type(data.coords) ~= 'table' then
        return false, 'Neplatná data umístění.'
    end

    local placeType = data.placeType
    local subtype = data.subtype
    local label = tostring(data.label or '')
    local placementMode = 'spawn_prop'
    local model = nil

    if placeType == 'bush' then
        local bushCfg = Config.BushTypes[subtype]
        if not bushCfg then return false, 'Neplatný typ keře.' end
        if label == '' then label = bushCfg.label end

        placementMode = (data.placementMode == 'target_only') and 'target_only' or 'spawn_prop'
        if placementMode == 'spawn_prop' then
            local requestedModel = tostring(data.model or ''):gsub('%s+', '')
            if requestedModel == '' then
                requestedModel = bushCfg.defaultProp
            end
            if not isAllowedBushProp(requestedModel) then
                return false, 'Vybraný prop keře není povolen v konfiguraci.'
            end
            model = requestedModel
        else
            model = nil
        end
    elseif placeType == 'station' then
        local stCfg = Config.StationTypes[subtype]
        if not stCfg then return false, 'Neplatný typ stanice.' end
        if label == '' then label = stCfg.label end
        placementMode = 'spawn_prop'
        model = stCfg.prop
    else
        return false, 'Neplatný typ objektu.'
    end

    local coordsTbl = {
        x = tonumber(data.coords.x) or 0.0,
        y = tonumber(data.coords.y) or 0.0,
        z = tonumber(data.coords.z) or 0.0,
        rx = tonumber(data.coords.rx) or 0.0,
        ry = tonumber(data.coords.ry) or 0.0,
        rz = tonumber(data.coords.rz) or 0.0
    }

    local jobRequired = data.jobRequired == true and 1 or 0
    local minGrade = tonumber(data.minGrade) or 0
    local identifier = xPlayer.getIdentifier()

    local insertId = MySQL.insert.await(
        'INSERT INTO lama_winery_places (place_type, subtype, placement_mode, label, model, coords, job_required, min_grade, created_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { placeType, subtype, placementMode, label, model, json.encode(coordsTbl), jobRequired, minGrade, identifier }
    )

    if not insertId then
        return false, 'Nepodařilo se uložit objekt do databáze.'
    end

    local newRow = {
        id = tonumber(insertId),
        place_type = placeType,
        subtype = subtype,
        placement_mode = placementMode,
        label = label,
        model = model,
        coords = coordsTbl,
        job_required = (jobRequired == 1),
        min_grade = minGrade,
        created_by = identifier
    }

    if placeType == 'station' then
        LamaWineryServer.StationStates[newRow.id] = { dirt = 0, broken = false }
    end

    LamaWineryServer.Places[#LamaWineryServer.Places + 1] = newRow
    TriggerClientEvent('lama_winery:placeAdded', -1, newRow)

    LamaWineryServer.SendWebhook(
        'Placer',
        'Nový prvek vinařství',
        ('Hráč **%s** (%s) umístil **%s** (`%s`, režim `%s`, prop `%s`) v ID #%d.'):format(
            xPlayer.getName(), identifier, label, subtype, placementMode, tostring(model or 'none'), newRow.id
        ),
        3066993
    )

    return true, ('Uloženo jako #%d (%s).'):format(newRow.id, label), newRow
end)

lib.callback.register('lama_winery:deletePlace', function(source, placeId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not LamaWineryServer.CanUsePlacer(xPlayer) then
        return false, 'Nemáš oprávnění mazat prvky vinařství.'
    end

    placeId = tonumber(placeId)
    if not placeId then return false, 'Neplatné ID.' end

    local idx = nil
    for i, p in ipairs(LamaWineryServer.Places) do
        if p.id == placeId then
            idx = i
            break
        end
    end

    if not idx then
        return false, 'Prvek nebyl nalezen.'
    end

    MySQL.query.await('DELETE FROM lama_winery_places WHERE id = ?', { placeId })
    MySQL.query.await('DELETE FROM lama_winery_station_state WHERE place_id = ?', { placeId })
    table.remove(LamaWineryServer.Places, idx)
    LamaWineryServer.BushCooldowns[placeId] = nil
    LamaWineryServer.StationStates[placeId] = nil
    TriggerClientEvent('lama_winery:placeRemoved', -1, placeId)

    LamaWineryServer.SendWebhook(
        'Placer',
        'Smazán prvek vinařství',
        ('Hráč **%s** smazal prvek ID #%d.'):format(xPlayer.getName(), placeId),
        15158332
    )

    return true, ('Prvek #%d byl odstraněn.'):format(placeId)
end)

-- ============================================================================
-- SBĚR BOBULÍ / HROZNŮ
-- ============================================================================
lib.callback.register('lama_winery:harvestBush', function(source, placeId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    placeId = tonumber(placeId)
    local place = nil
    for _, p in ipairs(LamaWineryServer.Places) do
        if p.id == placeId and p.place_type == 'bush' then
            place = p
            break
        end
    end
    if not place then return false, 'Keř neexistuje.' end

    local bushCfg = Config.BushTypes[place.subtype]
    if not bushCfg then return false, 'Neplatná odrůda keře.' end

    if not isPlayerNearPlace(source, place) then
        return false, 'Jsi příliš daleko.'
    end

    local now = os.time()
    local readyAt = LamaWineryServer.BushCooldowns[place.id] or 0
    if now < readyAt then
        return false, ('Keř ještě nedozrál. Zkus to za %d s.'):format(readyAt - now)
    end

    if place.job_required and not isWineryJob(xPlayer) then
        return false, 'Tento keř vyžaduje job vinaře.'
    end

    local newReadyAt = now + (bushCfg.cooldown or 180)
    LamaWineryServer.BushCooldowns[place.id] = newReadyAt

    local harvestInfo = getHarvestInfo()
    local hasShears = (exports.ox_inventory:GetItemCount(source, 'pruning_shears') or 0) > 0
    local baseAmount = math.random(bushCfg.baseMin, bushCfg.baseMax)
    if hasShears then
        baseAmount = baseAmount + math.random(bushCfg.shearsBonusMin or 1, bushCfg.shearsBonusMax or 2)
    end
    local amount = math.max(1, math.floor(baseAmount * harvestInfo.multiplier + 0.5))

    local qMin, qMax = bushCfg.qualityRange[1], bushCfg.qualityRange[2]
    local quality = math.random(qMin, qMax)
    if harvestInfo.qualityChance > 0 and math.random(1, 100) <= harvestInfo.qualityChance then
        local highMin = math.floor((qMin + qMax) / 2)
        quality = math.max(quality, math.random(highMin, qMax))
    end

    local metadata = {
        variety = bushCfg.variety,
        quality = quality,
        harvested_by = xPlayer.getName(),
        description = ('Odrůda: %s | Kvalita: %d%% | Sklidil: %s'):format(bushCfg.variety, quality, xPlayer.getName())
    }

    local added = exports.ox_inventory:AddItem(source, bushCfg.item, amount, metadata)
    if not added then
        LamaWineryServer.BushCooldowns[place.id] = readyAt
        return false, 'Nemáš dostatek místa v inventáři.'
    end

    TriggerClientEvent('lama_winery:bushCooldownUpdated', -1, place.id, newReadyAt)

    local extraText = {}
    if bushCfg.extraDrops then
        for _, drop in ipairs(bushCfg.extraDrops) do
            if math.random(1, 100) <= drop.chance then
                local extraAmt = math.random(drop.min, drop.max)
                if exports.ox_inventory:AddItem(source, drop.item, extraAmt) then
                    local def = Config.ItemsDefinition[drop.item]
                    extraText[#extraText + 1] = ('%dx %s'):format(extraAmt, def and def.label or drop.item)
                end
            end
        end
    end

    local msg = ('Sklidil jsi %dx %s (kvalita %d%%).'):format(amount, bushCfg.itemLabel, quality)
    if #extraText > 0 then
        msg = msg .. (' Navíc: %s.'):format(table.concat(extraText, ', '))
    end

    return true, msg
end)

-- ============================================================================
-- ZPRACOVÁNÍ DLE RECEPTURY + VLIV ŠPINAVÉ STANICE NA KVALITU
-- ============================================================================
local function findRecipe(recipeId)
    for _, r in ipairs(Config.Recipes) do
        if r.id == recipeId then return r end
    end
    return nil
end

lib.callback.register('lama_winery:craftRecipe', function(source, placeId, recipeId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    placeId = tonumber(placeId)
    local recipe = findRecipe(recipeId)
    if not recipe then return false, 'Receptura neexistuje.' end

    local place = findPlace(placeId, 'station')
    if not place then return false, 'Stanice neexistuje.' end
    if not isPlayerNearPlace(source, place) then return false, 'Jsi příliš daleko.' end

    if Config.Society.RequireJobForProduction and not isWineryJob(xPlayer) then
        return false, 'K výrobě potřebuješ job vinaře.'
    end

    -- Výsledek skillchecku rozhoduje server, klient jeho výsledek neposílá
    local skillSuccess = true
    if recipe.skillcheck then
        local skillCfg = Config.CraftSkillcheck or {}
        if skillCfg.Enabled ~= false then
            local chance = math.max(0, math.min(100, tonumber(skillCfg.SuccessChance) or 75))
            skillSuccess = math.random(1, 100) <= chance
        end
    end

    local statusBefore = getStationStatusInfo(placeId)
    if statusBefore.broken then
        return false, 'Tato stanice je zničená — nejprve ji musíš opravit.'
    end

    for _, inp in ipairs(recipe.inputs) do
        local count = exports.ox_inventory:GetItemCount(source, inp.item) or 0
        if count < inp.amount then
            local def = Config.ItemsDefinition[inp.item]
            return false, ('Chybí ti %dx %s.'):format(inp.amount, def and def.label or inp.item)
        end
    end

    for _, inp in ipairs(recipe.inputs) do
        local removed = exports.ox_inventory:RemoveItem(source, inp.item, inp.amount)
        if not removed then
            return false, 'Nepodařilo se odebrat suroviny.'
        end
    end

    local statusAfter = applyStationWearOnUse(placeId)
    local extraFail = statusBefore.isDirty and (math.random(1, 100) <= (Config.StationWear.DirtyExtraFailChance or 15))

    if ((recipe.skillcheck and skillSuccess == false) or extraFail) and recipe.failOutput then
        exports.ox_inventory:AddItem(source, recipe.failOutput.item, recipe.failOutput.amount)
        local extraMsg = statusAfter.broken and ' Stanice se navíc při práci zničila!' or ''
        return true, ('Při zpracování se něco nepovedlo — vznikl vinný ocet.%s'):format(extraMsg)
    end

    local outItem = recipe.output.item
    local outAmount = recipe.output.amount or 1
    local variety = recipe.output.variety or 'Směs'
    local quality = math.random(75, 100)
    if statusBefore.isDirty then
        quality = math.max(15, quality - (Config.StationWear.DirtyQualityPenalty or 22))
    end
    local vintage = os.date('%Y')

    local description = ('Ročník %s | Odrůda: %s | Kvalita: %d%% | Stanice: %s | Vinař: %s'):format(
        vintage, variety, quality, statusBefore.statusLabel, xPlayer.getName()
    )
    local priceInfo = buildPriceInfoString(quality, vintage)
    if priceInfo ~= '' then
        description = description .. ' | ' .. priceInfo
    end

    local metadata = {
        variety = variety,
        quality = quality,
        vintage = vintage,
        winemaker = xPlayer.getName(),
        station_condition = statusBefore.statusLabel,
        description = description
    }

    local ok = exports.ox_inventory:AddItem(source, outItem, outAmount, metadata)
    if not ok then
        return false, 'Nemáš místo v inventáři na hotový produkt.'
    end

    local outDef = Config.ItemsDefinition[outItem]
    LamaWineryServer.SendWebhook(
        'Production',
        'Výroba ve vinařství',
        ('**%s** vyrobil %dx **%s** (kvalita %d%%, stanice `%s`).'):format(
            xPlayer.getName(), outAmount, outDef and outDef.label or outItem, quality, statusBefore.statusLabel
        ),
        10181046
    )

    local suffix = ''
    if statusAfter.broken then
        suffix = ' Stanice se při práci zničila!'
    elseif statusBefore.isDirty then
        suffix = (' (špinavá stanice snížila kvalitu na %d%%)'):format(quality)
    end

    return true, ('Vyrobil jsi %dx %s.%s'):format(outAmount, outDef and outDef.label or outItem, suffix)
end)

-- ============================================================================
-- ZRÁNÍ VE SUDU (SERVEROVÝ ČAS + SDÍLENÝ STAV PRO NUI)
-- ============================================================================
local function computeAgingStage(startedAt, now)
    local elapsed = math.max(0, now - (tonumber(startedAt) or now))
    local chosen = Config.Aging.Stages[1]
    for _, st in ipairs(Config.Aging.Stages) do
        if elapsed >= (st.minSeconds or 0) then
            chosen = st
        end
    end
    local spoiled = false
    if Config.Aging.SpoilAfterSeconds and Config.Aging.SpoilAfterSeconds > 0 and elapsed >= Config.Aging.SpoilAfterSeconds then
        spoiled = true
    end
    return chosen, elapsed, spoiled
end

LamaWineryServer.ComputeAgingStage = computeAgingStage

local function buildPlaceAgingSummary(placeId, now)
    placeId = tonumber(placeId)
    local maxSlots = (Config.StationTypes.aging and Config.StationTypes.aging.maxSlots) or 4
    local rows = MySQL.query.await(
        'SELECT * FROM lama_winery_aging WHERE place_id = ? AND collected = 0 ORDER BY id ASC',
        { placeId }
    ) or {}

    local bestStage = nil
    for _, r in ipairs(rows) do
        local st = computeAgingStage(r.started_at, now)
        if not bestStage or (st.minSeconds or 0) > (bestStage.minSeconds or 0) then
            bestStage = st.label
        end
    end

    return {
        used = #rows,
        max = maxSlots,
        stage = bestStage or (#rows > 0 and 'Mladé' or 'Žádná várka')
    }
end

lib.callback.register('lama_winery:getStationHudInfo', function(source, placeId)
    placeId = tonumber(placeId)
    local place = findPlace(placeId, 'station')
    if not place then return false, 'Stanice neexistuje.' end
    if not isPlayerNearPlace(source, place) then return false, 'Jsi příliš daleko.' end

    local now = os.time()
    local summary = buildPlaceAgingSummary(placeId, now)
    local statusInfo = getStationStatusInfo(placeId)
    summary.statusKey = statusInfo.statusKey
    summary.statusLabel = statusInfo.statusLabel
    summary.dirt = statusInfo.dirt
    return summary
end)

lib.callback.register('lama_winery:getAgingBatches', function(source, placeId)
    placeId = tonumber(placeId)
    local place = findPlace(placeId, 'station')
    if not place then return false, 'Stanice neexistuje.' end
    if not isPlayerNearPlace(source, place) then return false, 'Jsi příliš daleko.' end

    local now = os.time()
    local rows = MySQL.query.await(
        'SELECT * FROM lama_winery_aging WHERE place_id = ? AND collected = 0 ORDER BY id ASC',
        { placeId }
    ) or {}

    local out = {}
    for _, r in ipairs(rows) do
        local stage, elapsed, spoiled = computeAgingStage(r.started_at, now)
        out[#out + 1] = {
            id = tonumber(r.id),
            owner_name = r.owner_name,
            output_item = r.output_item,
            amount = tonumber(r.amount) or 1,
            variety = r.variety,
            quality = tonumber(r.quality) or 80,
            elapsed = elapsed,
            stageKey = stage.key,
            stageLabel = stage.label,
            priceMultiplier = stage.priceMultiplier or 1.0,
            spoiled = spoiled
        }
    end
    return out, now
end)

lib.callback.register('lama_winery:depositAgingBatch', function(source, placeId, recipeId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    placeId = tonumber(placeId)
    local place = findPlace(placeId, 'station')
    if not place then return false, 'Stanice neexistuje.' end
    if not isPlayerNearPlace(source, place) then return false, 'Jsi příliš daleko.' end

    local statusBefore = getStationStatusInfo(placeId)
    if statusBefore.broken then
        return false, 'Zrací sud je zničený — nejprve ho musíš opravit.'
    end

    local recipe = findRecipe(recipeId)
    if not recipe or recipe.station ~= 'aging' then
        return false, 'Neplatná receptura pro zrání.'
    end

    local currentRows = MySQL.query.await(
        'SELECT id FROM lama_winery_aging WHERE place_id = ? AND collected = 0',
        { placeId }
    ) or {}

    local maxSlots = (Config.StationTypes.aging and Config.StationTypes.aging.maxSlots) or 4
    if #currentRows >= maxSlots then
        return false, ('Sud je plný (%d/%d várek).'):format(#currentRows, maxSlots)
    end

    for _, inp in ipairs(recipe.inputs) do
        if (exports.ox_inventory:GetItemCount(source, inp.item) or 0) < inp.amount then
            local def = Config.ItemsDefinition[inp.item]
            return false, ('Chybí ti %dx %s.'):format(inp.amount, def and def.label or inp.item)
        end
    end

    for _, inp in ipairs(recipe.inputs) do
        exports.ox_inventory:RemoveItem(source, inp.item, inp.amount)
    end

    local statusAfter = applyStationWearOnUse(placeId)
    local now = os.time()
    local identifier = xPlayer.getIdentifier()
    local playerName = xPlayer.getName()
    local quality = math.random(80, 96)
    if statusBefore.isDirty then
        quality = math.max(15, quality - (Config.StationWear.DirtyQualityPenalty or 22))
    end

    MySQL.insert.await(
        'INSERT INTO lama_winery_aging (place_id, owner_identifier, owner_name, recipe_id, input_item, output_item, amount, variety, quality, started_at, collected) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)',
        {
            placeId,
            identifier,
            playerName,
            recipe.id,
            recipe.inputs[1].item,
            recipe.output.item,
            recipe.output.amount or 2,
            recipe.output.variety or 'Archivní výběr',
            quality,
            now
        }
    )

    TriggerClientEvent('lama_winery:agingUpdated', -1, placeId, buildPlaceAgingSummary(placeId, now))

    LamaWineryServer.SendWebhook(
        'Aging',
        'Vloženo ke zrání',
        ('**%s** vložil várku **%s** (%dx, kvalita %d%%) do sudu #%d.'):format(playerName, recipe.output.item, recipe.output.amount or 2, quality, placeId),
        15844367
    )

    local msg = 'Várka byla uložena do sudu ke zrání.'
    if statusAfter.broken then
        msg = msg .. ' Sud se při vkládání zničil!'
    elseif statusBefore.isDirty then
        msg = msg .. ' Sud byl špinavý, kvalita várky je nižší.'
    end

    return true, msg
end)

lib.callback.register('lama_winery:collectAgingBatch', function(source, batchId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    batchId = tonumber(batchId)
    local row = MySQL.single.await(
        'SELECT * FROM lama_winery_aging WHERE id = ? AND collected = 0',
        { batchId }
    )
    if not row then
        return false, 'Tato várka už byla vyzvednuta nebo neexistuje.'
    end

    local place = findPlace(row.place_id, 'station')
    if not place then
        return false, 'Stanice neexistuje.'
    end
    if not isPlayerNearPlace(source, place) then
        return false, 'Jsi příliš daleko.'
    end

    if row.owner_identifier ~= xPlayer.getIdentifier() and not isWineryJob(xPlayer) then
        return false, 'Tato várka není tvoje.'
    end

    local now = os.time()
    local stage, elapsed, spoiled = computeAgingStage(row.started_at, now)
    local finalQuality = math.min(100, (tonumber(row.quality) or 80) + (stage.qualityBonus or 0))
    local minutes = math.floor(elapsed / 60)

    if spoiled then
        MySQL.update.await('UPDATE lama_winery_aging SET collected = 1 WHERE id = ?', { batchId })
        exports.ox_inventory:AddItem(source, 'wine_vinegar', math.max(1, math.floor((tonumber(row.amount) or 1) / 2)))
        TriggerClientEvent('lama_winery:agingUpdated', -1, tonumber(row.place_id), buildPlaceAgingSummary(tonumber(row.place_id), now))
        return true, 'Várka ležela příliš dlouho a zkvasila v ocet.'
    end

    local vintage = os.date('%Y')
    local description = ('Stupeň: %s (%d min) | Odrůda: %s | Kvalita: %d%% | Vinař: %s'):format(
        stage.label, minutes, row.variety, finalQuality, row.owner_name
    )
    local priceInfo = buildPriceInfoString(finalQuality, vintage, stage.priceMultiplier or 1.0, 'zrání')
    if priceInfo ~= '' then
        description = description .. ' | ' .. priceInfo
    end

    local metadata = {
        variety = row.variety,
        aging_stage = stage.label,
        aging_minutes = minutes,
        quality = finalQuality,
        vintage = vintage,
        winemaker = row.owner_name,
        description = description
    }

    local added = exports.ox_inventory:AddItem(source, row.output_item, tonumber(row.amount) or 1, metadata)
    if not added then
        return false, 'Nemáš dostatek místa v inventáři.'
    end

    MySQL.update.await('UPDATE lama_winery_aging SET collected = 1 WHERE id = ?', { batchId })
    TriggerClientEvent('lama_winery:agingUpdated', -1, tonumber(row.place_id), buildPlaceAgingSummary(tonumber(row.place_id), now))

    local def = Config.ItemsDefinition[row.output_item]
    return true, ('Vyzvedl jsi %dx %s (stupeň: %s).'):format(tonumber(row.amount) or 1, def and def.label or row.output_item, stage.label)
end)

-- ============================================================================
-- NÁKUP SUROVIN A PRODEJ / ROZVOZ ZAKÁZEK
-- ============================================================================
lib.callback.register('lama_winery:buySupply', function(source, itemName, amount)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 or amount > 50 then
        return false, 'Neplatné množství.'
    end

    local shopItem = nil
    for _, it in ipairs(Config.VendorNPC.ShopItems) do
        if it.name == itemName then
            shopItem = it
            break
        end
    end
    if not shopItem then return false, 'Položka není v nabídce.' end

    local totalPrice = shopItem.price * amount
    if xPlayer.getMoney() < totalPrice then
        return false, ('Nemáš dostatek hotovosti ($%d).'):format(totalPrice)
    end

    if not exports.ox_inventory:CanCarryItem(source, itemName, amount) then
        return false, 'Neuneseš tolik kusů.'
    end

    xPlayer.removeMoney(totalPrice)
    exports.ox_inventory:AddItem(source, itemName, amount)
    return true, ('Zakoupil jsi %dx %s za $%d.'):format(amount, shopItem.label, totalPrice)
end)

lib.callback.register('lama_winery:sellWine', function(source, itemName, amount)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    amount = math.floor(tonumber(amount) or 0)
    local baseUnitPrice = Config.SellableItems[itemName]
    if not baseUnitPrice or amount <= 0 then
        return false, 'Tento item nelze tímto způsobem prodat.'
    end

    local slots = exports.ox_inventory:GetSlotsWithItem(source, itemName) or {}
    local totalAvailable = 0
    for _, s in ipairs(slots) do
        totalAvailable = totalAvailable + (tonumber(s.count) or 0)
    end

    if totalAvailable < amount then
        return false, 'Nemáš dostatek kusů v inventáři.'
    end

    -- Rychlý výkup bez bonusu za rozvoz; hráč s jobem vinaře má +10 %
    local multiplier = 1.0
    if isWineryJob(xPlayer) then
        multiplier = multiplier + 0.10
    end

    table.sort(slots, function(a, b)
        return (tonumber(a.slot) or 0) < (tonumber(b.slot) or 0)
    end)

    local remaining = amount
    local totalRemoved = 0
    local totalEarned = 0
    local sumQualityMult, sumStageMult, sumVintageBonus = 0, 0, 0
    local customLabels = {}
    local seenLabels = {}

    for _, s in ipairs(slots) do
        if remaining <= 0 then break end
        local take = math.min(remaining, tonumber(s.count) or 0)
        if take > 0 and s.slot then
            -- Odebere přesně tento slot, aby cena odpovídala skutečně odebraným kusům
            if exports.ox_inventory:RemoveItem(source, itemName, take, nil, s.slot) then
                local unitPrice, qualityMult, stageMult, vintageBonus = getSlotUnitPrice(baseUnitPrice, multiplier, s)
                totalEarned = totalEarned + math.floor(unitPrice * take)
                totalRemoved = totalRemoved + take
                remaining = remaining - take
                sumQualityMult = sumQualityMult + qualityMult * take
                sumStageMult = sumStageMult + stageMult * take
                sumVintageBonus = sumVintageBonus + vintageBonus * take
                local meta = s.metadata or {}
                local lbl = meta.custom_label
                if type(lbl) == 'string' and lbl ~= '' and not seenLabels[lbl] then
                    seenLabels[lbl] = true
                    customLabels[#customLabels + 1] = lbl
                end
            end
        end
    end

    if totalRemoved <= 0 then
        return false, 'Nepodařilo se odebrat položky.'
    end

    local avgQualityMult = sumQualityMult / totalRemoved
    local avgStageMult = sumStageMult / totalRemoved
    local avgVintageBonus = sumVintageBonus / totalRemoved
    local breakdownParts = {}
    if Config.Price and Config.Price.QualityEnabled ~= false then
        breakdownParts[#breakdownParts + 1] = ('kvalita ×%.2f'):format(avgQualityMult)
    end
    if avgStageMult ~= 1.0 then
        breakdownParts[#breakdownParts + 1] = ('zrání ×%.2f'):format(avgStageMult)
    end
    if avgVintageBonus > 0.0001 then
        breakdownParts[#breakdownParts + 1] = ('ročník +%.0f %%'):format(avgVintageBonus * 100)
    end
    if multiplier > 1.0 then
        breakdownParts[#breakdownParts + 1] = ('job +%d %%'):format(math.floor((multiplier - 1.0) * 100 + 0.5))
    end
    local breakdown = #breakdownParts > 0 and table.concat(breakdownParts, ', ') or 'základní cena'
    local labelsText = #customLabels > 0 and table.concat(customLabels, ', ') or nil

    local societyCut = 0
    if Config.Society.Enabled and Config.Society.SocietyCutPercent > 0 then
        societyCut = math.floor(totalEarned * (Config.Society.SocietyCutPercent / 100))
        TriggerEvent('esx_addonaccount:getSharedAccount', Config.Society.AccountName, function(account)
            if account then
                account.addMoney(societyCut)
            end
        end)
    end

    local playerCut = math.max(0, totalEarned - societyCut)
    xPlayer.addMoney(playerCut)

    recordSale(xPlayer.getIdentifier(), xPlayer.getName(), 'sale', itemName, labelsText, totalRemoved, playerCut, societyCut)

    local def = Config.ItemsDefinition[itemName]
    local labelText = labelsText and (' | štítek: %s'):format(labelsText) or ''
    LamaWineryServer.SendWebhook(
        'Sales',
        'Výkup vína',
        ('**%s** prodal %dx **%s** za **$%d** (firma: $%d | %s%s).'):format(
            xPlayer.getName(), totalRemoved, def and def.label or itemName, playerCut, societyCut, breakdown, labelText
        ),
        3447003
    )

    return true, ('Prodal jsi %dx %s za $%d (%s).%s'):format(
        totalRemoved, def and def.label or itemName, playerCut, breakdown,
        labelsText and (' Štítek: %s.'):format(labelsText) or ''
    )
end)
