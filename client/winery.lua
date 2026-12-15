LamaWinery = LamaWinery or {}
local activeDeliveryBlip = nil
local activeDeliveryTarget = nil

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
        lib.notify({ title = 'Vinařství', description = 'Pro tuto stanici nejsou nastaveny receptury.', type = 'inform' })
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
    local skillSuccess = true
    if recipe.skillcheck then
        skillSuccess = lib.skillCheck({ 'easy', 'medium' }, { 'e' })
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

    local ok, msg = lib.callback.await('lama_winery:craftRecipe', false, place.id, recipe.id, skillSuccess)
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

function LamaWinery.OpenSellMenu(isDelivery)
    local options = {}
    for itemName, basePrice in pairs(Config.SellableItems) do
        local def = Config.ItemsDefinition[itemName]
        local estPrice = math.floor(basePrice * (isDelivery and (Config.DeliveryBonusMultiplier or 1.25) or 1.0))
        options[#options + 1] = {
            title = ('%s (od $%d / ks)'):format(def and def.label or itemName, estPrice),
            description = isDelivery and 'Bonus za doručenou zakázku' or 'Okamžitý výkup',
            icon = 'fa-solid fa-dollar-sign',
            onSelect = function()
                local input = lib.inputDialog(('Prodat: %s'):format(def and def.label or itemName), {
                    { type = 'number', label = 'Množství', default = 1, min = 1, max = 100 }
                })
                if not input or not input[1] then return end
                local ok, msg = lib.callback.await('lama_winery:sellWine', false, itemName, input[1], isDelivery == true)
                lib.notify({ title = 'Prodej vína', description = msg or '', type = ok and 'success' or 'error' })
                if ok and isDelivery then
                    if activeDeliveryBlip and DoesBlipExist(activeDeliveryBlip) then RemoveBlip(activeDeliveryBlip) end
                    activeDeliveryBlip = nil
                    activeDeliveryTarget = nil
                end
            end
        }
    end

    lib.registerContext({
        id = 'winery_sell_menu',
        title = isDelivery and 'Předání zakázky' or 'Výkup produktů',
        options = options
    })
    lib.showContext('winery_sell_menu')
end

function LamaWinery.StartDeliveryMission()
    if activeDeliveryTarget then
        lib.notify({ title = 'Zakázka', description = 'Už máš aktivní rozvozový bod na mapě.', type = 'inform' })
        return
    end

    local pts = Config.DeliveryPoints
    if not pts or #pts == 0 then return end
    local target = pts[math.random(1, #pts)]
    activeDeliveryTarget = target

    activeDeliveryBlip = AddBlipForCoord(target.x, target.y, target.z)
    SetBlipSprite(activeDeliveryBlip, 478)
    SetBlipColour(activeDeliveryBlip, 27)
    SetBlipRoute(activeDeliveryBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName('Rozvoz vína')
    EndTextCommandSetBlipName(activeDeliveryBlip)

    lib.notify({ title = 'Rozvoz', description = 'Vyraz na označený bod na mapě a předej objednávku.', type = 'success' })

    CreateThread(function()
        while activeDeliveryTarget do
            local sleep = 1000
            local pCoords = GetEntityCoords(cache.ped)
            local dist = #(pCoords - vec3(activeDeliveryTarget.x, activeDeliveryTarget.y, activeDeliveryTarget.z))
            if dist < 12.0 then
                sleep = 0
                lib.showTextUI('[E] Odevzdat zakázku vína')
                if IsControlJustReleased(0, 38) then
                    lib.hideTextUI()
                    LamaWinery.OpenSellMenu(true)
                end
            else
                lib.hideTextUI()
            end
            Wait(sleep)
        end
        lib.hideTextUI()
    end)
end