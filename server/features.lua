-- ============================================================================
-- llama_job_winery – nové funkce 1.3.0 (rozvoz, štítky, boss menu, sezóna)
-- Načítá se po server/main.lua a využívá helpery na LamaWineryServer
-- ============================================================================

local DeliveryOrders = {} -- [orderId] = order

local function getDeliveryCfg()
    return Config.Delivery or {}
end

local function getCrateItemName()
    return getDeliveryCfg().CrateItem or 'wine_crate'
end

local function getPlayerIdentifier(xPlayer)
    return xPlayer.getIdentifier and xPlayer.getIdentifier() or nil
end

local function findOrderCrateSlot(source, orderId)
    local crateItem = getCrateItemName()
    local slots = exports.ox_inventory:GetSlotsWithItem(source, crateItem) or {}
    for _, s in ipairs(slots) do
        if s.metadata and s.metadata.order_id == orderId then
            return s
        end
    end
    return nil
end

local function removeOrderCrate(source, orderId)
    local crateItem = getCrateItemName()
    local slot = findOrderCrateSlot(source, orderId)
    if not slot then return false end
    return exports.ox_inventory:RemoveItem(source, crateItem, 1, nil, slot.slot) and true or false
end

local function findActiveOrderForIdentifier(identifier)
    if not identifier then return nil end
    for _, order in pairs(DeliveryOrders) do
        if order.owner == identifier then return order end
    end
    return nil
end

local function isWineryJob(xPlayer)
    return LamaWineryServer.IsWineryJob and LamaWineryServer.IsWineryJob(xPlayer) or false
end

-- Sezónní a počasový bonus pro HUD a výpočet
lib.callback.register('lama_winery:getHarvestInfo', function()
    if LamaWineryServer.GetHarvestInfo then
        return LamaWineryServer.GetHarvestInfo()
    end
    return nil
end)

-- ============================================================================
-- ROZVOZOVÉ ZAKÁZKY
-- ============================================================================
lib.callback.register('lama_winery:createDeliveryOrder', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    local deliveryCfg = getDeliveryCfg()
    if deliveryCfg.Enabled == false then
        return false, 'Rozvozové zakázky jsou vypnuté.'
    end
    if deliveryCfg.RequireJob and not isWineryJob(xPlayer) then
        return false, 'K rozvozu potřebuješ job vinaře.'
    end

    local points = Config.DeliveryPoints or {}
    if #points == 0 then
        return false, 'Nejsou nastavené žádné body doručení.'
    end

    local identifier = getPlayerIdentifier(xPlayer)
    if findActiveOrderForIdentifier(identifier) then
        return false, 'Už máš aktivní rozvozovou zakázku.'
    end

    local minBottles = math.max(1, tonumber(deliveryCfg.MinBottles) or 2)
    local maxBottles = math.max(minBottles, tonumber(deliveryCfg.MaxBottles) or 6)
    local bottles = math.random(minBottles, maxBottles)
    local bonusMult = tonumber(deliveryCfg.BonusMultiplier) or 1.25
    local reward = math.floor(((tonumber(deliveryCfg.RewardBase) or 250) + (tonumber(deliveryCfg.RewardPerBottle) or 60) * bottles) * bonusMult)

    local pointIndex = math.random(1, #points)
    local point = points[pointIndex]
    local timeLimit = math.max(30, tonumber(deliveryCfg.TimeLimitSeconds) or 600)

    local orderId = ('%d-%d'):format(os.time(), math.random(1000, 9999))
    while DeliveryOrders[orderId] do
        orderId = ('%d-%d'):format(os.time(), math.random(1000, 9999))
    end

    local crateItem = getCrateItemName()
    local metadata = {
        order_id = orderId,
        bottles = bottles,
        reward = reward,
        point = pointIndex,
        label = ('Zakázka #%s (%d lahví)'):format(orderId, bottles),
        description = ('Rozvozová zakázka: %d lahví | Odměna: $%d | Doruč do %d min.'):format(bottles, reward, math.floor(timeLimit / 60))
    }

    if not exports.ox_inventory:AddItem(source, crateItem, 1, metadata) then
        return false, 'Nemáš dostatek místa v inventáři pro bednu.'
    end

    local now = os.time()
    local order = {
        id = orderId,
        owner = identifier,
        ownerName = xPlayer.getName(),
        pointIndex = pointIndex,
        x = point.x,
        y = point.y,
        z = point.z,
        bottles = bottles,
        reward = reward,
        createdAt = now,
        expiresAt = now + timeLimit,
        loaded = false
    }
    DeliveryOrders[orderId] = order

    return {
        id = orderId,
        x = point.x,
        y = point.y,
        z = point.z,
        bottles = bottles,
        reward = reward,
        timeLimit = timeLimit
    }
end)

lib.callback.register('lama_winery:loadDeliveryCrate', function(source, orderId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    orderId = tostring(orderId or '')
    local order = DeliveryOrders[orderId]
    if not order or order.owner ~= getPlayerIdentifier(xPlayer) then
        return false, 'Tato zakázka neexistuje.'
    end
    if os.time() > order.expiresAt then
        removeOrderCrate(source, orderId)
        DeliveryOrders[orderId] = nil
        return false, 'Zakázka vypršela.'
    end
    if order.loaded then
        return true, 'Bedna už je naložená.'
    end
    if not findOrderCrateSlot(source, orderId) then
        return false, 'Nemáš u sebe bednu této zakázky.'
    end

    order.loaded = true
    return true, 'Bedna byla naložena do vozidla. Doruč ji na bod na mapě.'
end)

lib.callback.register('lama_winery:completeDelivery', function(source, orderId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    orderId = tostring(orderId or '')
    local order = DeliveryOrders[orderId]
    if not order or order.owner ~= getPlayerIdentifier(xPlayer) then
        return false, 'Tato zakázka neexistuje.'
    end
    if os.time() > order.expiresAt then
        removeOrderCrate(source, orderId)
        DeliveryOrders[orderId] = nil
        return false, 'Zakázka vypršela.'
    end

    local deliveryCfg = getDeliveryCfg()
    if deliveryCfg.RequireLoadCrate ~= false and not order.loaded then
        return false, 'Nejdřív nalož bednu do vozidla.'
    end

    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false, 'Hráč nenalezen.' end
    if deliveryCfg.RequireExitVehicle ~= false and GetVehiclePedIsIn(ped, false) ~= 0 then
        return false, 'Nejdřív vystup z vozidla.'
    end

    local pedCoords = GetEntityCoords(ped)
    local dist = #(pedCoords - vec3(order.x, order.y, order.z))
    local maxDist = (tonumber(deliveryCfg.DeliverDistance) or 5.0) + 0.75
    if dist > maxDist then
        return false, 'Nejsi na místě doručení.'
    end

    if not removeOrderCrate(source, orderId) then
        return false, 'Nemáš u sebe bednu této zakázky.'
    end
    DeliveryOrders[orderId] = nil

    local total = order.reward
    local societyCut = 0
    if Config.Society and Config.Society.Enabled and (tonumber(Config.Society.SocietyCutPercent) or 0) > 0 then
        societyCut = math.floor(total * (Config.Society.SocietyCutPercent / 100))
        TriggerEvent('esx_addonaccount:getSharedAccount', Config.Society.AccountName, function(account)
            if account then
                account.addMoney(societyCut)
            end
        end)
    end

    local playerCut = math.max(0, total - societyCut)
    xPlayer.addMoney(playerCut)

    if LamaWineryServer.RecordSale then
        LamaWineryServer.RecordSale(xPlayer.getIdentifier(), xPlayer.getName(), 'delivery', nil, nil, order.bottles, playerCut, societyCut)
    end

    if LamaWineryServer.SendWebhook then
        LamaWineryServer.SendWebhook(
            'Sales',
            'Doručena rozvozová zakázka',
            ('**%s** doručil zakázku #%s (%d lahví) za **$%d** (firma: $%d).'):format(
                xPlayer.getName(), orderId, order.bottles, playerCut, societyCut
            ),
            3447003
        )
    end

    return true, ('Zakázka doručena! Dostal jsi $%d (firma: $%d).'):format(playerCut, societyCut)
end)

lib.callback.register('lama_winery:cancelDeliveryOrder', function(source, orderId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    orderId = tostring(orderId or '')
    local order = DeliveryOrders[orderId]
    if not order or order.owner ~= getPlayerIdentifier(xPlayer) then
        return false, 'Tato zakázka neexistuje.'
    end

    local expired = os.time() > order.expiresAt
    removeOrderCrate(source, orderId)
    DeliveryOrders[orderId] = nil

    if expired then
        return true, 'Zakázka vypršela a bedna byla vrácena.'
    end
    return true, 'Zakázka byla zrušena a bedna vrácena.'
end)

-- ============================================================================
-- VLASTNÍ ŠTÍTEK LAHVE
-- ============================================================================
local function findLabelableSlot(source, slot)
    local labelCfg = Config.Label or {}
    for itemName in pairs(labelCfg.Items or {}) do
        local itemSlots = exports.ox_inventory:GetSlotsWithItem(source, itemName) or {}
        for _, s in ipairs(itemSlots) do
            if tonumber(s.slot) == tonumber(slot) then
                return s, itemName
            end
        end
    end
    return nil, nil
end

lib.callback.register('lama_winery:getLabelableBottles', function(source)
    local labelCfg = Config.Label or {}
    if labelCfg.Enabled == false then return {} end

    local out = {}
    for itemName in pairs(labelCfg.Items or {}) do
        local itemSlots = exports.ox_inventory:GetSlotsWithItem(source, itemName) or {}
        for _, s in ipairs(itemSlots) do
            local meta = s.metadata or {}
            local def = Config.ItemsDefinition and Config.ItemsDefinition[itemName]
            out[#out + 1] = {
                slot = s.slot,
                item = itemName,
                label = def and def.label or itemName,
                custom_label = meta.custom_label,
                quality = tonumber(meta.quality) or 0,
                vintage = meta.vintage,
                count = tonumber(s.count) or 1
            }
        end
    end
    return out
end)

lib.callback.register('lama_winery:setBottleLabel', function(source, slot, label)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return false, 'Hráč nenalezen.' end

    local labelCfg = Config.Label or {}
    if labelCfg.Enabled == false then
        return false, 'Štítky lahví jsou vypnuté.'
    end

    slot = tonumber(slot)
    if not slot then return false, 'Neplatný slot.' end

    label = type(label) == 'string' and label or ''
    label = label:gsub('^%s+', ''):gsub('%s+$', '')

    local bottleSlot = findLabelableSlot(source, slot)
    if not bottleSlot then
        return false, 'Lahev nebyla nalezena.'
    end

    if label ~= '' then
        local maxLen = tonumber(labelCfg.MaxLength) or 40
        local len = #label
        if utf8 and utf8.len then
            local okLen, utfLen = pcall(utf8.len, label)
            if okLen and utfLen then len = utfLen end
        end
        if len > maxLen then
            return false, ('Štítek může mít nejvýše %d znaků.'):format(maxLen)
        end
        local forbidden = labelCfg.ForbiddenPattern or '[%c<>{}|\\%[%]]'
        if label:find(forbidden) then
            return false, 'Štítek obsahuje nepovolené znaky.'
        end
    end

    local metadata = bottleSlot.metadata or {}
    local newMeta = {}
    for k, v in pairs(metadata) do
        newMeta[k] = v
    end

    if label ~= '' then
        newMeta.custom_label = label
        newMeta.label = label
    else
        newMeta.custom_label = nil
        newMeta.label = nil
    end

    exports.ox_inventory:SetMetadata(source, slot, newMeta)

    if label ~= '' then
        return true, ('Lahev dostala štítek "%s".'):format(label)
    end
    return true, 'Štítek byl z lahve odstraněn.'
end)

-- ============================================================================
-- BOSS MENU FIRMY
-- ============================================================================
lib.callback.register('lama_winery:getBossData', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not LamaWineryServer.CanUseBoss or not LamaWineryServer.CanUseBoss(xPlayer) then
        return false, 'Nemáš oprávnění k boss menu.'
    end

    local stats = { salesCount = 0, playerTotal = 0, societyTotal = 0, itemsSold = 0 }
    local okStats, statsRows = pcall(MySQL.query.await,
        'SELECT COUNT(*) AS sales_count, COALESCE(SUM(player_earned), 0) AS player_total, COALESCE(SUM(society_earned), 0) AS society_total, COALESCE(SUM(amount), 0) AS items_sold FROM lama_winery_sales'
    )
    if okStats and statsRows and statsRows[1] then
        local r = statsRows[1]
        stats.salesCount = tonumber(r.sales_count) or 0
        stats.playerTotal = tonumber(r.player_total) or 0
        stats.societyTotal = tonumber(r.society_total) or 0
        stats.itemsSold = tonumber(r.items_sold) or 0
    end

    local gradeLabels = {}
    local okGrades, gradeRows = pcall(MySQL.query.await,
        'SELECT grade, label FROM job_grades WHERE job_name = ? ORDER BY grade ASC', { 'winery' }
    )
    if okGrades and type(gradeRows) == 'table' then
        for _, g in ipairs(gradeRows) do
            gradeLabels[tonumber(g.grade)] = g.label
        end
    end

    local members = {}
    local okMembers, memberRows = pcall(MySQL.query.await,
        'SELECT identifier, firstname, lastname, job_grade FROM users WHERE job = ? ORDER BY job_grade DESC', { 'winery' }
    )
    if not okMembers or type(memberRows) ~= 'table' then
        okMembers, memberRows = pcall(MySQL.query.await,
            'SELECT identifier, job_grade FROM users WHERE job = ? ORDER BY job_grade DESC', { 'winery' }
        )
    end
    if okMembers and type(memberRows) == 'table' then
        for _, m in ipairs(memberRows) do
            local grade = tonumber(m.job_grade) or 0
            local rawName = ''
            if m.firstname or m.lastname then
                rawName = ('%s %s'):format(m.firstname or '', m.lastname or '')
            end
            rawName = rawName:gsub('^%s+', ''):gsub('%s+$', '')
            local name = rawName ~= '' and rawName or m.identifier
            members[#members + 1] = {
                identifier = m.identifier,
                name = name,
                grade = grade,
                gradeLabel = gradeLabels[grade] or tostring(grade)
            }
        end
    end

    local reservations = {}
    local okAging, agingRows = pcall(MySQL.query.await,
        'SELECT * FROM lama_winery_aging WHERE collected = 0 ORDER BY started_at ASC'
    )
    if okAging and type(agingRows) == 'table' then
        local now = os.time()
        for _, r in ipairs(agingRows) do
            local place = LamaWineryServer.FindPlace and LamaWineryServer.FindPlace(r.place_id, 'station') or nil
            local stCfg = place and Config.StationTypes[place.subtype] or nil
            local stage, elapsed = nil, 0
            if LamaWineryServer.ComputeAgingStage then
                stage, elapsed = LamaWineryServer.ComputeAgingStage(r.started_at, now)
            end
            elapsed = elapsed or 0
            local def = Config.ItemsDefinition and Config.ItemsDefinition[r.output_item]
            reservations[#reservations + 1] = {
                id = tonumber(r.id),
                placeId = tonumber(r.place_id),
                placeLabel = place and place.label or ('#%s'):format(tostring(r.place_id)),
                placeType = stCfg and stCfg.label or 'Stanice',
                ownerName = r.owner_name,
                itemLabel = def and def.label or r.output_item,
                amount = tonumber(r.amount) or 1,
                variety = r.variety,
                quality = tonumber(r.quality) or 0,
                elapsed = elapsed,
                stageLabel = stage and stage.label or 'Mladé'
            }
        end
    end

    return {
        stats = stats,
        members = members,
        reservations = reservations,
        societyAccount = (Config.Society and Config.Society.AccountName) or 'society_winery'
    }
end)
