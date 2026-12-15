Config = {}

Config.Debug = false
Config.WineryJobs = {
    ['winery'] = 0,
}

-- Maximální vzdálenost (v metrech) mezi hráčem a rostlinou/stanicí pro serverové callbacky
Config.MaxInteractDistance = 4.0

Config.Society = {
    Enabled = true,
    AccountName = 'society_winery',
    SocietyCutPercent = 25,
    RequireJobForProduction = false
}

Config.PlacerCommand = 'wineplacer'
Config.DeletePlaceCommand = 'delwineplace'
Config.PlacerAdminGroups = { 'admin', 'superadmin', 'mod', 'owner', '_dev' }
Config.PlacerAllowWineryBoss = true
Config.PlacerBossMinGrade = 0

Config.AimPlacement = {
    MaxDistance = 14.0,
    RotationStep = 15.0,
    ShowAimReticle = true
}

Config.InfoHud = {
    Enabled = true,
    MaxDistance = 4.5,
    RequireAim = false,
    WorldHeightOffset = 1.25, -- výška nad modelem/pozicí ve světě
    DataRefreshInterval = 500 -- ms pro dotazy stavu zrání ze serveru
}

-- Špinění, snižování kvality a zničení stanic
Config.StationWear = {
    Enabled = true,
    DirtPerUse = 25,               -- kolik % špíny přibude při použití stanice
    DirtyThreshold = 50,           -- od kolika % špíny je stanice ve stavu 'Špinavý'
    DirtyQualityPenalty = 22,      -- o kolik bodů kvality se sníží víno/mošt na špinavé stanici
    DirtyExtraFailChance = 15,     -- dodatečná šance (%) na nepovedenou várku na špinavé stanici
    BreakChanceWhenDirty = 20,     -- šance (%) na zničení stanice při použití, když už je špinavá (nebo při 100 % špíny)
    CleanTime = 5000,
    CleanRewardMoney = 0,
    RepairTime = 8000,
    RepairCost = 350,              -- cena opravy zničené stanice
    RepairRequiredItem = nil       -- např. 'wine_crate' nebo nil pro platbu v hotovosti/firmě
}

-- Serverové vyhodnocení skillchecku u výroby (výsledek skillchecku z klienta se nepoužívá)
Config.CraftSkillcheck = {
    Enabled = true,
    SuccessChance = 75 -- procentuální šance na úspěch skillchecku
}

Config.MainBlip = {
    Enabled = true,
    Coords = vec3(-1888.45, 2050.12, 140.98),
    Sprite = 93,
    Color = 27,
    Scale = 0.85,
    Label = 'Vinařství'
}

Config.VendorNPC = {
    Enabled = true,
    Model = 'cs_old_man2',
    Coords = vec4(-1874.20, 2058.80, 140.98, 295.0),
    Label = 'Dodavatel & Výkupčí vína',
    ShopItems = {
        { name = 'wine_yeast', label = 'Vinařské kvasnice', price = 150 },
        { name = 'pruning_shears', label = 'Vinařské nůžky', price = 1200 },
        { name = 'wine_crate', label = 'Prázdná bedna na víno', price = 250 }
    }
}

Config.DeliveryPoints = {
    vec4(-1515.40, -422.10, 35.44, 140.0),
    vec4(128.50, -1285.30, 29.27, 30.0),
    vec4(-562.10, 286.40, 82.18, 175.0),
    vec4(1984.20, 3052.90, 47.22, 240.0)
}
Config.DeliveryBonusMultiplier = 1.25

Config.BushProps = {
    { label = 'Réva / Třtina (varianta 1)', model = 'prop_plant_cane_01a' },
    { label = 'Réva / Třtina (varianta 2)', model = 'prop_plant_cane_02a' },
    { label = 'Kapradí / Keř (varianta 3)', model = 'prop_plant_fern_02a' },
    { label = 'Střední keř (varianta 4)', model = 'prop_bush_med_01' }
}

Config.BushTypes = {
    portugal = {
        label = 'Keř: Modrý Portugal',
        item = 'grape_portugal',
        itemLabel = 'Hrozny: Modrý Portugal',
        variety = 'Modrý Portugal',
        defaultProp = 'prop_plant_cane_01a',
        targetOnlyProp = 'prop_prop_cone_01a',
        harvestTime = 5000,
        cooldown = 180,
        baseMin = 2,
        baseMax = 4,
        shearsBonusMin = 1,
        shearsBonusMax = 2,
        qualityRange = { 65, 95 },
        extraDrops = {
            { item = 'wild_berries', chance = 20, min = 1, max = 2 },
            { item = 'wine_herbs', chance = 15, min = 1, max = 1 }
        }
    },
    riesling = {
        label = 'Keř: Ryzlink',
        item = 'grape_riesling',
        itemLabel = 'Hrozny: Ryzlink',
        variety = 'Ryzlink',
        defaultProp = 'prop_plant_cane_02a',
        targetOnlyProp = 'prop_prop_cone_01a',
        harvestTime = 5500,
        cooldown = 180,
        baseMin = 2,
        baseMax = 4,
        shearsBonusMin = 1,
        shearsBonusMax = 2,
        qualityRange = { 70, 98 },
        extraDrops = {
            { item = 'wild_honey', chance = 15, min = 1, max = 1 },
            { item = 'wine_herbs', chance = 20, min = 1, max = 1 }
        }
    },
    palava = {
        label = 'Keř: Pálava',
        item = 'grape_palava',
        itemLabel = 'Hrozny: Pálava',
        variety = 'Pálava',
        defaultProp = 'prop_plant_fern_02a',
        targetOnlyProp = 'prop_prop_cone_01a',
        harvestTime = 6000,
        cooldown = 210,
        baseMin = 1,
        baseMax = 3,
        shearsBonusMin = 1,
        shearsBonusMax = 2,
        qualityRange = { 75, 100 },
        extraDrops = {
            { item = 'wild_berries', chance = 25, min = 1, max = 2 },
            { item = 'wild_honey', chance = 20, min = 1, max = 1 }
        }
    }
}

Config.StationTypes = {
    press = {
        label = 'Lis na hrozny',
        prop = 'prop_barrel_02a',
        targetLabel = 'Lisovat hrozny / mošt',
        icon = 'fa-solid fa-wine-bottle',
        distance = 2.5
    },
    ferment = {
        label = 'Kvasná nádoba',
        prop = 'prop_wooden_barrel',
        targetLabel = 'Kvasit mošt',
        icon = 'fa-solid fa-flask',
        distance = 2.5
    },
    bottle = {
        label = 'Lahvovací & míchací stůl',
        prop = 'prop_venice_crate_01',
        targetLabel = 'Zpracovat / Lahvovat víno',
        icon = 'fa-solid fa-champagne-glasses',
        distance = 2.5
    },
    aging = {
        label = 'Zrací sud (Sklep)',
        prop = 'prop_barrel_03a',
        targetLabel = 'Správa zrání vína',
        icon = 'fa-solid fa-hourglass-half',
        distance = 2.5,
        maxSlots = 4
    },
    still = {
        label = 'Destilační kotel',
        prop = 'prop_still_01',
        targetLabel = 'Destilovat vinný destilát',
        icon = 'fa-solid fa-fire-flame-simple',
        distance = 2.5
    }
}

Config.Aging = {
    Stages = {
        { key = 'young', label = 'Mladé', minSeconds = 0, priceMultiplier = 1.0, qualityBonus = 0 },
        { key = 'aged', label = 'Uleželé', minSeconds = 900, priceMultiplier = 1.30, qualityBonus = 5 },
        { key = 'archive', label = 'Archivní', minSeconds = 2400, priceMultiplier = 1.75, qualityBonus = 12 }
    },
    SpoilAfterSeconds = 0
}

Config.Recipes = {
    { id = 'press_portugal', label = 'Lisování: Mošt Modrý Portugal', station = 'press', time = 6000, skillcheck = true, inputs = { { item = 'grape_portugal', amount = 4 } }, output = { item = 'grape_must', amount = 2, variety = 'Modrý Portugal' }, failOutput = { item = 'wine_vinegar', amount = 1 }, basePrice = 0 },
    { id = 'press_riesling', label = 'Lisování: Mošt Ryzlink', station = 'press', time = 6500, skillcheck = true, inputs = { { item = 'grape_riesling', amount = 4 } }, output = { item = 'grape_must', amount = 2, variety = 'Ryzlink' }, failOutput = { item = 'wine_vinegar', amount = 1 }, basePrice = 0 },
    { id = 'press_palava', label = 'Lisování: Mošt Pálava', station = 'press', time = 7000, skillcheck = true, inputs = { { item = 'grape_palava', amount = 4 } }, output = { item = 'grape_must', amount = 2, variety = 'Pálava' }, failOutput = { item = 'wine_vinegar', amount = 1 }, basePrice = 0 },
    { id = 'make_table_wine', label = 'Stolní víno (Mošt + Kvasnice)', station = 'ferment', time = 8000, skillcheck = false, inputs = { { item = 'grape_must', amount = 2 }, { item = 'wine_yeast', amount = 1 } }, output = { item = 'wine_table', amount = 2 }, basePrice = 420 },
    { id = 'make_burcak', label = 'Čerstvý burčák (Mošt + Bobule)', station = 'ferment', time = 7500, skillcheck = true, inputs = { { item = 'grape_must', amount = 2 }, { item = 'wild_berries', amount = 2 } }, output = { item = 'wine_burcak', amount = 2 }, failOutput = { item = 'wine_vinegar', amount = 1 }, basePrice = 520 },
    { id = 'make_fruit_wine', label = 'Ovocné / Medové víno (Mošt + Med + Bylinky)', station = 'bottle', time = 9500, skillcheck = true, inputs = { { item = 'grape_must', amount = 2 }, { item = 'wild_honey', amount = 1 }, { item = 'wine_herbs', amount = 1 } }, output = { item = 'wine_fruit', amount = 2 }, failOutput = { item = 'wine_vinegar', amount = 1 }, basePrice = 780 },
    { id = 'age_archive_wine', label = 'Uložit ke zrání: Archivní víno', station = 'aging', time = 3000, inputs = { { item = 'grape_must', amount = 3 }, { item = 'wine_yeast', amount = 1 } }, output = { item = 'wine_archive', amount = 2 }, basePrice = 1150 },
    { id = 'age_table_to_archive', label = 'Uložit ke zrání: Ušlechtilé archivní víno', station = 'aging', time = 3000, inputs = { { item = 'wine_table', amount = 2 } }, output = { item = 'wine_archive', amount = 2 }, basePrice = 1250 },
    { id = 'distill_pomace', label = 'Destilace: Vinný destilát', station = 'still', time = 10000, skillcheck = true, inputs = { { item = 'wine_vinegar', amount = 2 }, { item = 'wild_honey', amount = 1 } }, output = { item = 'wine_pomace_spirit', amount = 1 }, failOutput = { item = 'wine_vinegar', amount = 1 }, basePrice = 950 }
}

Config.SellableItems = {
    wine_table = 420,
    wine_burcak = 520,
    wine_fruit = 780,
    wine_archive = 1150,
    wine_vinegar = 110,
    wine_pomace_spirit = 950
}

Config.ItemsDefinition = {
    ['grape_portugal'] = { label = 'Hrozny: Modrý Portugal', weight = 200, stack = true, close = true, description = 'Červená odrůda vinné révy vhodná k lisování.' },
    ['grape_riesling'] = { label = 'Hrozny: Ryzlink', weight = 200, stack = true, close = true, description = 'Kvalitní bílá odrůda vinné révy.' },
    ['grape_palava'] = { label = 'Hrozny: Pálava', weight = 200, stack = true, close = true, description = 'Aromatická odrůda vinné révy s vysokou kvalitou.' },
    ['wild_berries'] = { label = 'Divoké lesní bobule', weight = 150, stack = true, close = true, description = 'Sladké lesní bobule pro ovocná vína a burčák.' },
    ['wild_honey'] = { label = 'Divoký med', weight = 250, stack = true, close = true, description = 'Přírodní med pro zjemnění a oslazení vína.' },
    ['wine_herbs'] = { label = 'Vinařské bylinky', weight = 100, stack = true, close = true, description = 'Sušené bylinky dodávající vínu osobité aroma.' },
    ['wine_yeast'] = { label = 'Vinařské kvasnice', weight = 100, stack = true, close = true, description = 'Ušlechtilé kvasnice nezbytné pro řízené kvašení.' },
    ['grape_must'] = { label = 'Vinný mošt', weight = 500, stack = true, close = true, description = 'Čerstvě vylisovaný mošt připravený ke kvašení.' },
    ['wine_table'] = { label = 'Stolní víno', weight = 750, stack = false, close = true, description = 'Lehké stolní víno z vinařství.' },
    ['wine_burcak'] = { label = 'Burčák', weight = 750, stack = false, close = true, description = 'Čerstvě kvasící sladký burčák.' },
    ['wine_fruit'] = { label = 'Ovocné / Medové víno', weight = 750, stack = false, close = true, description = 'Aromatické víno obohacené o med, bobule nebo bylinky.' },
    ['wine_archive'] = { label = 'Archivní víno', weight = 800, stack = false, close = true, description = 'Vyzrálé víno nejvyšší jakosti.' },
    ['wine_vinegar'] = { label = 'Vinný ocet', weight = 500, stack = true, close = true, description = 'Kyselý vinný ocet z nepovedené várky.' },
    ['wine_pomace_spirit'] = { label = 'Vinný destilát', weight = 750, stack = false, close = true, description = 'Silný destilát vypálený ze zbytků a surovin.' },
    ['pruning_shears'] = { label = 'Vinařské nůžky', weight = 400, stack = false, close = true, description = 'Ostré nůžky pro čistou sklizeň s vyšším výnosem.' },
    ['wine_crate'] = { label = 'Prázdná bedna na víno', weight = 1000, stack = true, close = true, description = 'Dřevěná bedna na přepravu lahví.' }
}

Config.Webhooks = {
    Enabled = false,
    Placer = '',     -- umisťování a mazání objektů (wineplacer / delwineplace)
    Production = '', -- výroba ve stanicích
    Aging = '',      -- vkládání do zracího sudu
    Sales = ''       -- prodej a rozvoz vína
}