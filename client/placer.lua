LamaWinery = LamaWinery or {}
LamaWinery.IsPlacing = false

local previewObj = nil
local draftData = nil

local function cleanupPreview()
    LamaWinery.IsPlacing = false
    draftData = nil
    lib.hideTextUI()
    if previewObj and DoesEntityExist(previewObj) then
        DeleteEntity(previewObj)
    end
    previewObj = nil
end

local function raycastFromAim(maxDist)
    local camPos = GetGameplayCamCoord()
    local camRot = GetGameplayCamRot(2)

    local radX = math.rad(camRot.x)
    local radZ = math.rad(camRot.z)
    local dir = vec3(
        -math.sin(radZ) * math.abs(math.cos(radX)),
        math.cos(radZ) * math.abs(math.cos(radX)),
        math.sin(radX)
    )

    local dest = camPos + dir * (maxDist or 14.0)
    local handle = StartShapeTestRay(camPos.x, camPos.y, camPos.z, dest.x, dest.y, dest.z, 1 + 16, cache.ped, 7)
    local _, hit, hitCoords, _, _ = GetShapeTestResult(handle)

    if hit == 1 and hitCoords then
        return true, vec3(hitCoords.x, hitCoords.y, hitCoords.z)
    end

    -- Fallback na zem pod cílovým bodem
    local found, groundZ = GetGroundZFor_3dCoord(dest.x, dest.y, dest.z + 3.0, false)
    if found then
        return true, vec3(dest.x, dest.y, groundZ)
    end

    return false, dest
end

local function spawnPreviewModel(modelName)
    if previewObj and DoesEntityExist(previewObj) then
        DeleteEntity(previewObj)
        previewObj = nil
    end

    if not modelName or modelName == '' then return false end
    local hash = joaat(modelName)
    if not IsModelValid(hash) then
        lib.notify({ title = 'Pokládání', description = ('Neplatný model: %s'):format(modelName), type = 'error' })
        return false
    end

    lib.requestModel(hash, 5000)
    local obj = CreateObject(hash, 0.0, 0.0, 0.0, false, false, false)
    SetEntityAlpha(obj, 185, false)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(hash)
    previewObj = obj
    return true
end

function LamaWinery.StartAimPlacement(placeType, subtype, placementMode, modelName, label, jobRequired, minGrade)
    if LamaWinery.IsPlacing then
        cleanupPreview()
    end

    local previewModel = modelName
    if placeType == 'bush' and placementMode == 'target_only' then
        local bushCfg = Config.BushTypes[subtype]
        previewModel = (bushCfg and bushCfg.targetOnlyProp) or 'prop_prop_cone_01a'
    end

    draftData = {
        placeType = placeType,
        subtype = subtype,
        placementMode = placementMode or 'spawn_prop',
        model = (placementMode == 'target_only') and nil or modelName,
        label = label,
        jobRequired = jobRequired == true,
        minGrade = tonumber(minGrade) or 0,
        heading = GetEntityHeading(cache.ped),
        coords = nil
    }

    if not spawnPreviewModel(previewModel) then
        draftData = nil
        return
    end

    LamaWinery.IsPlacing = true
    LamaWinery.HideInfoHud()

    lib.showTextUI(
        'Míř kam chceš položit | [Kolečko myši / Q / E] Otočit | [ENTER / LMB] Uložit | [BACKSPACE / RMB] Zrušit',
        { position = 'top-center' }
    )

    CreateThread(function()
        local rotStep = (Config.AimPlacement and Config.AimPlacement.RotationStep) or 15.0
        local maxDist = (Config.AimPlacement and Config.AimPlacement.MaxDistance) or 14.0
        local showReticle = Config.AimPlacement and Config.AimPlacement.ShowAimReticle ~= false

        while LamaWinery.IsPlacing and draftData and previewObj and DoesEntityExist(previewObj) do
            Wait(0)

            if showReticle then
                DrawRect(0.5, 0.5, 0.004, 0.007, 255, 255, 255, 210)
            end

            -- Otočení kolečkem myši (14 = scroll up, 15 = scroll down) nebo Q (44) / E (38)
            if IsControlJustReleased(0, 14) or IsControlJustReleased(0, 44) then
                draftData.heading = (draftData.heading + rotStep) % 360.0
            elseif IsControlJustReleased(0, 15) or IsControlJustReleased(0, 38) then
                draftData.heading = (draftData.heading - rotStep) % 360.0
            end

            local hasHit, aimPoint = raycastFromAim(maxDist)
            draftData.coords = {
                x = aimPoint.x,
                y = aimPoint.y,
                z = aimPoint.z,
                rx = 0.0,
                ry = 0.0,
                rz = draftData.heading
            }

            SetEntityCoordsNoOffset(previewObj, aimPoint.x, aimPoint.y, aimPoint.z, false, false, false)
            SetEntityRotation(previewObj, 0.0, 0.0, draftData.heading, 2, true)

            -- Potvrzení: ENTER (191) nebo Levé tlačítko myši (24)
            if IsControlJustReleased(0, 191) or IsControlJustReleased(0, 24) then
                if not hasHit then
                    lib.notify({ title = 'Pokládání', description = 'Namiř na povrch nebo terén.', type = 'error' })
                else
                    local payload = {
                        placeType = draftData.placeType,
                        subtype = draftData.subtype,
                        placementMode = draftData.placementMode,
                        model = draftData.model,
                        label = draftData.label,
                        jobRequired = draftData.jobRequired,
                        minGrade = draftData.minGrade,
                        coords = draftData.coords
                    }
                    cleanupPreview()
                    local ok, msg = lib.callback.await('lama_winery:createPlace', false, payload)
                    lib.notify({
                        title = 'Pokládání',
                        description = msg or (ok and 'Uloženo.' or 'Chyba ukládání.'),
                        type = ok and 'success' or 'error'
                    })
                    break
                end
            end

            -- Zrušení: BACKSPACE (177) nebo Pravé tlačítko myši (25)
            if IsControlJustReleased(0, 177) or IsControlJustReleased(0, 25) then
                cleanupPreview()
                lib.notify({ title = 'Pokládání', description = 'Pokládání zrušeno.', type = 'inform' })
                break
            end
        end
    end)
end

function LamaWinery.OpenPlacerSetup()
    local typeChoice = lib.inputDialog('Vinařství — Nový objekt', {
        {
            type = 'select',
            label = 'Co chceš umístit?',
            options = {
                { value = 'bush', label = 'Keř (sběr hroznů / bobulí)' },
                { value = 'station', label = 'Výrobní / zrací stanice (prop z configu)' }
            },
            required = true
        },
        {
            type = 'checkbox',
            label = 'Vyžadovat job vinaře',
            checked = true
        },
        {
            type = 'number',
            label = 'Minimální grade',
            default = 0,
            min = 0,
            max = 10
        }
    })

    if not typeChoice or not typeChoice[1] then return end
    local placeType = typeChoice[1]
    local jobRequired = typeChoice[2] == true
    local minGrade = typeChoice[3] or 0

    if placeType == 'bush' then
        local bushOptions = {}
        for k, v in pairs(Config.BushTypes) do
            bushOptions[#bushOptions + 1] = { value = k, label = v.label }
        end

        local propOptions = {}
        for _, p in ipairs(Config.BushProps or {}) do
            propOptions[#propOptions + 1] = { value = p.model, label = ('%s (%s)'):format(p.label, p.model) }
        end

        local bushDetail = lib.inputDialog('Nastavení keře', {
            {
                type = 'select',
                label = 'Odrůda keře',
                options = bushOptions,
                required = true
            },
            {
                type = 'select',
                label = 'Režim keře',
                options = {
                    { value = 'spawn_prop', label = 'Položit prop + target' },
                    { value = 'target_only', label = 'Pouze target pozice (bez propu)' }
                },
                default = 'spawn_prop',
                required = true
            },
            {
                type = 'select',
                label = 'Výběr propu keře (při režimu s propem)',
                options = propOptions
            },
            {
                type = 'input',
                label = 'Vlastní popisek (nepovinné)'
            }
        })

        if not bushDetail or not bushDetail[1] then return end
        local subtype = bushDetail[1]
        local placementMode = bushDetail[2] or 'spawn_prop'
        local bushCfg = Config.BushTypes[subtype]
        local chosenProp = bushDetail[3] or (bushCfg and bushCfg.defaultProp)
        local customLabel = bushDetail[4]

        LamaWinery.StartAimPlacement('bush', subtype, placementMode, chosenProp, customLabel, jobRequired, minGrade)
    else
        local stationOptions = {}
        for k, v in pairs(Config.StationTypes) do
            stationOptions[#stationOptions + 1] = {
                value = k,
                label = ('%s [prop: %s]'):format(v.label, v.prop)
            }
        end

        local stationDetail = lib.inputDialog('Výběr stanice (prop pevně dle configu)', {
            {
                type = 'select',
                label = 'Typ stanice',
                options = stationOptions,
                required = true
            },
            {
                type = 'input',
                label = 'Vlastní popisek (nepovinné)'
            }
        })

        if not stationDetail or not stationDetail[1] then return end
        local subtype = stationDetail[1]
        local stCfg = Config.StationTypes[subtype]
        local fixedProp = stCfg and stCfg.prop
        local customLabel = stationDetail[2]

        -- U stanic nelze vybrat jiný prop než ten, který je v Config.StationTypes
        LamaWinery.StartAimPlacement('station', subtype, 'spawn_prop', fixedProp, customLabel, jobRequired, minGrade)
    end
end

function LamaWinery.DeletePlaceById(placeId)
    local ok, msg = lib.callback.await('lama_winery:deletePlace', false, placeId)
    lib.notify({
        title = 'Pokládání',
        description = msg or (ok and 'Smazáno.' or 'Chyba.'),
        type = ok and 'success' or 'error'
    })
end

RegisterCommand(Config.PlacerCommand or 'wineplacer', function()
    if not LamaWinery.CanPlace then
        lib.notify({ title = 'Pokládání', description = 'Nemáš oprávnění.', type = 'error' })
        return
    end
    LamaWinery.OpenPlacerSetup()
end, false)

RegisterCommand(Config.DeletePlaceCommand or 'delwineplace', function(_, args)
    if not LamaWinery.CanPlace then
        lib.notify({ title = 'Pokládání', description = 'Nemáš oprávnění.', type = 'error' })
        return
    end

    local targetId = tonumber(args[1])
    if not targetId then
        local pCoords = GetEntityCoords(cache.ped)
        local bestDist = 6.0
        for id, p in pairs(LamaWinery.Places) do
            local d = #(pCoords - vec3(p.coords.x, p.coords.y, p.coords.z))
            if d < bestDist then
                bestDist = d
                targetId = id
            end
        end
    end

    if not targetId then
        lib.notify({ title = 'Pokládání', description = 'Zadej ID nebo se postav blíž k objektu.', type = 'error' })
        return
    end

    LamaWinery.DeletePlaceById(targetId)
end, false)

AddEventHandler('onResourceStop', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    cleanupPreview()
    LamaWinery.HideInfoHud()
end)