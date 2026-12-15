LamaWinery = LamaWinery or {}
local activeOrder = nil
local orderBlip = nil
local orderCheckpoint = nil
local orderDeadlineMs = nil
local orderLastAttemptMs = 0
local orderTextShown = false

function LamaWinery.HarvestBush(place)
    local bushCfg = Config.BushTypes[place.subtype]
    if not bushCfg then return end

    local ok = lib.progressCircle({
        duration = bushCfg.harvestTime or 5000,
        label = ('Sklízím: %s'):format(bushCfg.itemLabel),
        position = 'bottom',
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = {
            dict = 'amb@prop_human_movie_bulb@idle_a',
            clip = 'idle_a'
        }
    })

    if not ok then
        lib.notify({ title = 'Vinařství', description = 'Sklizeň byla zrušena.', type = 'inform' })
        return
    end

    local success, msg = lib.callback.await('lama_winery:harvestBush', false, place.id)
    lib.notify({
        title = 'Vinařství',
        description = msg or (success and 'Hotovo.' or 'Chyba při sběru.'),
        type = success and 'success' or 'error'
    })
end

function LamaWinery.CleanStation(place)
    local duration = (Config.StationWear and Config.StationWear.CleanTime) or 5000
    local done = lib.progressCircle({
        duration = duration,
        label = ('Čistím: %s'):format(place.label),
        position = 'bottom',
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = {
            dict = 'timetable@maid@cleaning_surface@base',
            clip = 'base'
        }
    })
    if not done then return end

    local ok, msg = lib.callback.await('lama_winery:cleanStation', false, place.id)
    lib.notify({
        title = 'Vinařství',
        description = msg or '',
        type = ok and 'success' or 'error'
    })
end

function LamaWinery.RepairStation(place)
    local duration = (Config.StationWear and Config.StationWear.RepairTime) or 8000
    local done = lib.progressCircle({
        duration = duration,
        label = ('Opravuju: %s'):format(place.label),
        position = 'bottom',
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = {
            dict = 'mini@repair',
            clip = 'fixing_a_ped'
        }
    })
    if not done then return end

    local ok, msg = lib.callback.await('lama_winery:repairStation', false, place.id)
    lib.notify({
        title = 'Vinařství',
        description = msg or '',
        type = ok and 'success' or 'error'
    })
end

function LamaWinery.OpenStationMenu(place)
    local st = LamaWinery.StationStates[place.id]
    if st and st.broken then
        lib.notify({
            title = 'Vinařství',
            description = 'Tato stanice je zničená! Nejprve ji oprav přes ox_target.',
            type = 'error'
        })
        return
    end

    if place.subtype == 'aging' then
        LamaWinery.OpenAgingMenu(place)
        return
    end

    local options = {}
    for _, recipe in ipairs(Config.Recipes) do
        if recipe.station == place.subtype then
            local reqLines = {}
            for _, inp in ipairs(recipe.inputs) do
                local def = Config.ItemsDefinition[inp.item]
                reqLines[#reqLines + 1] = ('%dx %s'):format(inp.amount, def and def.label or inp.item)
            end

            options[#options + 1] = {
                title = recipe.label,
                description = ('Suroviny: %s | Čas: %.1fs'):format(table.concat(reqLines, ', '), (recipe.time or 5000) / 1000),
                icon = 'fa-solid fa-wine-bottle',
                onSelect = function()
                    LamaWinery.ExecuteRecipe(place, recipe)
                end
            }
        end
    end

    if #options == 0 then
        lib.notify({ title = 'Vinařství', description = 'Pro tuto stanici nejsou nastaveny žádné receptury.', type = 'inform' })
        return
    end

    lib.registerContext({
        id = ('winery_station_%d'):format(place.id),
        title = place.label,
        options = options
    })
    lib.showContext(('winery_station_%d'):format(place.id))
end

function LamaWinery.ExecuteRecipe(place, recipe)
    if recipe.skillcheck then
        -- Skillcheck je jen ukázka pro hráče; o úspěchu rozhoduje server
        lib.skillCheck({ 'easy', 'medium' }, { 'e' })
    end

    local done = lib.progressCircle({
        duration = recipe.time or 6000,
        label = recipe.label,
        position = 'bottom',
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = {
            dict = 'mini@repair',
            clip = 'fixing_a_ped'
        }
    })

    if not done then
        lib.notify({ title = 'Vinařství', description = 'Výroba byla přerušena.', type = 'inform' })
        return
    end

    local ok, msg = lib.callback.await('lama_winery:craftRecipe', false, place.id, recipe.id)
    lib.notify({
        title = 'Vinařství',
        description = msg or (ok and 'Dokončeno.' or 'Výroba se nezdařila.'),
        type = ok and 'success' or 'error'
    })
end

function LamaWinery.OpenAgingMenu(place)
    local batches = lib.callback.await('lama_winery:getAgingBatches', false, place.id)
    local options = {}

    for _, recipe in ipairs(Config.Recipes) do
        if recipe.station == 'aging' then
            local req = {}
            for _, inp in ipairs(recipe.inputs) do
                local def = Config.ItemsDefinition[inp.item]
                req[#req + 1] = ('%dx %s'):format(inp.amount, def and def.label or inp.item)
            end
            options[#options + 1] = {
                title = ('Vložit: %s'):format(recipe.label),
                description = ('Potřebuje: %s'):format(table.concat(req, ', ')),
                icon = 'fa-solid fa-plus',
                onSelect = function()
                    local ok, msg = lib.callback.await('lama_winery:depositAgingBatch', false, place.id, recipe.id)
                    lib.notify({ title = 'Zrání', description = msg or '', type = ok and 'success' or 'error' })
                    if ok then LamaWinery.OpenAgingMenu(place) end
                end
            }
        end
    end

    for _, b in ipairs(batches or {}) do
        local mins = math.floor((b.elapsed or 0) / 60)
        options[#options + 1] = {
            title = ('Várka #%d — %s (%dx)'):format(b.id, b.stageLabel, b.amount),
            description = ('Vinař: %s | Zraje: %d min | Cena: %.0f%%'):format(b.owner_name, mins, (b.priceMultiplier or 1.0) * 100),
            icon = 'fa-solid fa-hourglass',
            onSelect = function()
                local ok, msg = lib.callback.await('lama_winery:collectAgingBatch', false, b.id)
                lib.notify({ title = 'Zrání', description = msg or '', type = ok and 'success' or 'error' })
                if ok then LamaWinery.OpenAgingMenu(place) end
            end
        }
    end

    lib.registerContext({
        id = ('winery_aging_%d'):format(place.id),
        title = ('Zrací sud #%d'):format(place.id),
        options = options
    })
    lib.showContext(('winery_aging_%d'):format(place.id))
end

function LamaWinery.OpenShopMenu()
    local options = {}
    for _, it in ipairs(Config.VendorNPC.ShopItems) do
        options[#options + 1] = {
            title = ('%s — $%d'):format(it.label, it.price),
            description = 'Kliknutím vybereš množství',
            icon = 'fa-solid fa-cart-plus',
            onSelect = function()
                local input = lib.inputDialog(('Koupit: %s'):format(it.label), {
                    { type = 'number', label = 'Množství', default = 1, min = 1, max = 50 }
                })
                if not input or not input[1] then return end
                local ok, msg = lib.callback.await('lama_winery:buySupply', false, it.name, input[1])
                lib.notify({ title = 'Dodavatel', description = msg or '', type = ok and 'success' or 'error' })
            end
        }
    end

    lib.registerContext({
        id = 'winery_shop_menu',
        title = 'Nákup surovin',
        options = options
    })
    lib.showContext('winery_shop_menu')
end

local function clearDeliveryOrderVisuals()
    activeOrder = nil
    orderDeadlineMs = nil
    orderLastAttemptMs = 0
    if orderBlip and DoesBlipExist(orderBlip) then
        RemoveBlip(orderBlip)
    end
    orderBlip = nil
    if orderCheckpoint then
        pcall(DeleteCheckpoint, orderCheckpoint)
    end
    orderCheckpoint = nil
    if orderTextShown then
        orderTextShown = false
        lib.hideTextUI()
    end
end

function LamaWinery.OpenSellMenu()
    local options = {}
    local priceCfg = Config.Price or {}
    for itemName, basePrice in pairs(Config.SellableItems) do
        local def = Config.ItemsDefinition[itemName]
        local desc = ('Základ $%d / ks'):format(basePrice)
        if priceCfg.QualityEnabled ~= false then
            desc = desc .. (' | kvalita ×%.2f–%.2f'):format(priceCfg.QualityMultiplierMin or 0.4, priceCfg.QualityMultiplierMax or 1.2)
        end
        if (priceCfg.VintageBonusPerYear or 0) > 0 then
            desc = desc .. (' | starší ročník až +%d %%'):format(math.floor((priceCfg.VintageBonusMax or 0) * 100 + 0.5))
        end
        options[#options + 1] = {
            title = ('%s (základ $%d / ks)'):format(def and def.label or itemName, basePrice),
            description = desc,
            icon = 'fa-solid fa-dollar-sign',
            onSelect = function()
                local input = lib.inputDialog(('Prodat: %s'):format(def and def.label or itemName), {
                    { type = 'number', label = 'Množství', default = 1, min = 1, max = 100 }
                })
                if not input or not input[1] then return end
                local ok, msg = lib.callback.await('lama_winery:sellWine', false, itemName, input[1])
                lib.notify({ title = 'Výkup vína', description = msg or '', type = ok and 'success' or 'error' })
            end
        }
    end

    lib.registerContext({
        id = 'winery_sell_menu',
        title = 'Výkup produktů',
        options = options
    })
    lib.showContext('winery_sell_menu')
end

function LamaWinery.StartDeliveryOrder()
    local deliveryCfg = Config.Delivery or {}
    if deliveryCfg.Enabled == false then
        lib.notify({ title = 'Rozvoz', description = 'Rozvozové zakázky jsou vypnuté.', type = 'error' })
        return
    end
    if activeOrder then
        lib.notify({ title = 'Rozvoz', description = 'Už máš aktivní rozvozovou zakázku.', type = 'inform' })
        return
    end

    local order, err = lib.callback.await('lama_winery:createDeliveryOrder', false)
    if not order then
        lib.notify({ title = 'Rozvoz', description = err or 'Zakázku se nepodařilo vyzvednout.', type = 'error' })
        return
    end

    activeOrder = order
    orderDeadlineMs = GetGameTimer() + ((tonumber(order.timeLimit) or 600) * 1000)
    orderLastAttemptMs = 0

    orderBlip = AddBlipForCoord(order.x, order.y, order.z)
    SetBlipSprite(orderBlip, 478)
    SetBlipColour(orderBlip, 27)
    SetBlipRoute(orderBlip, true)
    SetBlipRouteColour(orderBlip, 27)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName('Rozvoz vína')
    EndTextCommandSetBlipName(orderBlip)

    orderCheckpoint = CreateCheckpoint(4, order.x, order.y, order.z + 1.0, order.x, order.y, order.z, 2.5, 255, 200, 80, 120, 0)

    lib.notify({
        title = 'Rozvoz',
        description = ('Zakázka #%s (%d lahví): nalož bednu do auta přes ox_target a doruč ji na bod na mapě. Limit: %d min.'):format(
            order.id, order.bottles or 0, math.floor((tonumber(order.timeLimit) or 600) / 60)
        ),
        type = 'success'
    })
end

function LamaWinery.CancelDeliveryOrder()
    if not activeOrder then
        lib.notify({ title = 'Rozvoz', description = 'Nemáš aktivní rozvozovou zakázku.', type = 'inform' })
        return
    end
    local orderId = activeOrder.id
    local ok, msg = lib.callback.await('lama_winery:cancelDeliveryOrder', false, orderId)
    clearDeliveryOrderVisuals()
    lib.notify({
        title = 'Rozvoz',
        description = msg or (ok and 'Zakázka byla zrušena.' or 'Zakázku se nepodařilo zrušit.'),
        type = ok and 'inform' or 'error'
    })
end

-- Naložení bedny do vozidla přes ox_target (globální target na vozidla)
CreateThread(function()
    if not Config.Delivery or Config.Delivery.Enabled == false then return end
    exports.ox_target:addGlobalVehicle({
        {
            name = 'lama_winery_load_crate',
            icon = 'fa-solid fa-box',
            label = 'Naložit bednu vína',
            distance = 3.0,
            canInteract = function(entity)
                return activeOrder ~= nil and not activeOrder.loaded and DoesEntityExist(entity)
            end,
            onSelect = function()
                if not activeOrder or activeOrder.loaded then return end
                local ok, msg = lib.callback.await('lama_winery:loadDeliveryCrate', false, activeOrder.id)
                if ok then
                    activeOrder.loaded = true
                    lib.notify({ title = 'Rozvoz', description = msg or 'Bedna byla naložena.', type = 'success' })
                else
                    lib.notify({ title = 'Rozvoz', description = msg or 'Bednu nejde naložit.', type = 'error' })
                end
            end
        }
    })
end)

-- Doručení zakázky: dojezd na bod, vystoupení z auta a serverové ověření
CreateThread(function()
    while true do
        Wait(500)
        if activeOrder then
            if orderDeadlineMs and GetGameTimer() > orderDeadlineMs then
                local orderId = activeOrder.id
                local ok, msg = lib.callback.await('lama_winery:cancelDeliveryOrder', false, orderId)
                clearDeliveryOrderVisuals()
                lib.notify({ title = 'Rozvoz', description = msg or 'Zakázka vypršela.', type = 'error' })
            elseif activeOrder.loaded then
                local deliveryCfg = Config.Delivery or {}
                local pCoords = GetEntityCoords(cache.ped)
                local dist = #(pCoords - vec3(activeOrder.x, activeOrder.y, activeOrder.z))
                local limit = (tonumber(deliveryCfg.DeliverDistance) or 5.0)
                local inVehicle = GetVehiclePedIsIn(cache.ped, false) ~= 0

                if dist <= limit then
                    if inVehicle and deliveryCfg.RequireExitVehicle ~= false then
                        if not orderTextShown then
                            orderTextShown = true
                            lib.showTextUI('Vystup z vozidla a vylož bednu vína')
                        end
                    elseif not inVehicle then
                        if orderTextShown then
                            orderTextShown = false
                            lib.hideTextUI()
                        end
                        local now = GetGameTimer()
                        if now - orderLastAttemptMs >= 2500 then
                            orderLastAttemptMs = now
                            local ok, msg = lib.callback.await('lama_winery:completeDelivery', false, activeOrder.id)
                            if ok then
                                clearDeliveryOrderVisuals()
                                lib.notify({ title = 'Rozvoz', description = msg or 'Zakázka doručena.', type = 'success' })
                            else
                                lib.notify({ title = 'Rozvoz', description = msg or 'Doručení se nezdařilo.', type = 'error' })
                            end
                        end
                    end
                elseif orderTextShown then
                    orderTextShown = false
                    lib.hideTextUI()
                end
            end
        end
    end
end)

function LamaWinery.OpenBottleLabelMenu()
    local labelCfg = Config.Label or {}
    if labelCfg.Enabled == false then
        lib.notify({ title = 'Štítek lahve', description = 'Štítky lahví jsou vypnuté.', type = 'inform' })
        return
    end

    local bottles, err = lib.callback.await('lama_winery:getLabelableBottles', false)
    if not bottles then
        lib.notify({ title = 'Štítek lahve', description = err or 'Nepodařilo se načíst lahve.', type = 'error' })
        return
    end
    if #bottles == 0 then
        lib.notify({ title = 'Štítek lahve', description = 'Nemáš žádnou lahev, které by šlo dát štítek.', type = 'inform' })
        return
    end

    local options = {}
    for _, b in ipairs(bottles) do
        local title = b.custom_label and ('"%s"'):format(b.custom_label) or b.label
        local desc = ('%s | kvalita %d%% | ročník %s'):format(b.label, b.quality or 0, tostring(b.vintage or '—'))
        options[#options + 1] = {
            title = title,
            description = desc,
            icon = 'fa-solid fa-tag',
            onSelect = function()
                local input = lib.inputDialog('Štítek lahve', {
                    {
                        type = 'input',
                        label = ('Název štítku (max %d znaků, prázdné = odstranit)'):format(tonumber(labelCfg.MaxLength) or 40),
                        default = b.custom_label or '',
                        required = false
                    }
                })
                if not input then return end
                local label = input[1] or ''
                local ok, msg = lib.callback.await('lama_winery:setBottleLabel', false, b.slot, label)
                lib.notify({ title = 'Štítek lahve', description = msg or '', type = ok and 'success' or 'error' })
                if ok then
                    LamaWinery.OpenBottleLabelMenu()
                end
            end
        }
    end

    lib.registerContext({
        id = 'winery_bottle_label_menu',
        title = 'Štítek lahve',
        options = options
    })
    lib.showContext('winery_bottle_label_menu')
end

function LamaWinery.OpenBossMembersMenu(members)
    local options = {}
    if #members == 0 then
        options[1] = {
            title = 'Žádní členové',
            description = 'V jobu winery zatím nikdo není.',
            icon = 'fa-solid fa-user-slash',
            onSelect = function() end
        }
    else
        for _, m in ipairs(members) do
            options[#options + 1] = {
                title = ('%s — %s'):format(m.name or m.identifier, m.gradeLabel or tostring(m.grade or 0)),
                description = m.identifier,
                icon = 'fa-solid fa-user',
                onSelect = function() end
            }
        end
    end

    lib.registerContext({
        id = 'winery_boss_members',
        title = 'Členové jobu winery',
        options = options,
        menu = 'winery_boss_menu'
    })
    lib.showContext('winery_boss_members')
end

function LamaWinery.OpenBossReservationsMenu(reservations)
    local options = {}
    if #reservations == 0 then
        options[1] = {
            title = 'Žádné rezervace',
            description = 'Ve všech zracích sudech je prázdno.',
            icon = 'fa-solid fa-hourglass-empty',
            onSelect = function() end
        }
    else
        for _, r in ipairs(reservations) do
            local mins = math.floor((tonumber(r.elapsed) or 0) / 60)
            options[#options + 1] = {
                title = ('#%d %s (%dx) — %s'):format(r.id or 0, r.itemLabel or 'Víno', r.amount or 1, r.stageLabel or 'Mladé'),
                description = ('%s | %s | %d min | kvalita %d%% | hráč: %s'):format(
                    r.placeLabel or '—', r.variety or '—', mins, r.quality or 0, r.ownerName or '—'
                ),
                icon = 'fa-solid fa-hourglass-half',
                onSelect = function() end
            }
        end
    end

    lib.registerContext({
        id = 'winery_boss_reservations',
        title = 'Rezervace sudů',
        options = options,
        menu = 'winery_boss_menu'
    })
    lib.showContext('winery_boss_reservations')
end

function LamaWinery.OpenBossMenu()
    local data, err = lib.callback.await('lama_winery:getBossData', false)
    if type(data) ~= 'table' then
        lib.notify({ title = 'Boss menu', description = err or 'Nemáš oprávnění k boss menu.', type = 'error' })
        return
    end

    local stats = data.stats or {}
    local options = {
        {
            title = 'Tržby firmy',
            description = ('Prodejů a rozvozů: %d | Firma: $%d | Hráči: $%d'):format(
                stats.salesCount or 0, stats.societyTotal or 0, stats.playerTotal or 0
            ),
            icon = 'fa-solid fa-chart-line',
            onSelect = function()
                lib.alertDialog({
                    title = 'Tržby firmy',
                    content = ('Účet: %s\nPočet prodejů a rozvozů: %d\nProdaných kusů / lahví: %d\nPříjem firmy: $%d\nPříjem hráčů: $%d'):format(
                        data.societyAccount or 'society_winery', stats.salesCount or 0, stats.itemsSold or 0,
                        stats.societyTotal or 0, stats.playerTotal or 0
                    ),
                    centered = false,
                    cancel = false
                })
            end
        },
        {
            title = ('Členové jobu (%d)'):format(#(data.members or {})),
            description = 'Náhled členů jobu winery a jejich grade',
            icon = 'fa-solid fa-users',
            onSelect = function()
                LamaWinery.OpenBossMembersMenu(data.members or {})
            end
        },
        {
            title = ('Rezervace sudů (%d)'):format(#(data.reservations or {})),
            description = 'Obsazené sloty zrání napříč všemi sudy',
            icon = 'fa-solid fa-hourglass-half',
            onSelect = function()
                LamaWinery.OpenBossReservationsMenu(data.reservations or {})
            end
        }
    }

    lib.registerContext({
        id = 'winery_boss_menu',
        title = ('Boss menu — %s'):format(data.societyAccount or 'Vinařství'),
        options = options
    })
    lib.showContext('winery_boss_menu')
end

RegisterCommand((Config.Boss and Config.Boss.Command) or 'wineryboss', function()
    if not Config.Boss or Config.Boss.Enabled == false then return end
    if not LamaWinery.CanBoss then
        lib.notify({ title = 'Boss menu', description = 'Nemáš oprávnění k boss menu.', type = 'error' })
        return
    end
    LamaWinery.OpenBossMenu()
end, false)
