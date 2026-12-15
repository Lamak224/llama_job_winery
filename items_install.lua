-- ============================================================================
-- llama_job_winery – předměty pro ox_inventory
-- Vygenerováno z Config.ItemsDefinition (config.lua).
--
-- Instalace:
--   Zkopíruj jednotlivé položky níže do tabulky v ox_inventory/data/items.lua
--   (tj. dovnitř existujícího `return { ... }`). Nic ostatního neměň.
-- ============================================================================
return {
    ['grape_portugal'] = {
        label = 'Hrozny: Modrý Portugal',
        weight = 200,
        stack = true,
        close = true,
        description = 'Červená odrůda vinné révy vhodná k lisování.'
    },
    ['grape_riesling'] = {
        label = 'Hrozny: Ryzlink',
        weight = 200,
        stack = true,
        close = true,
        description = 'Kvalitní bílá odrůda vinné révy.'
    },
    ['grape_palava'] = {
        label = 'Hrozny: Pálava',
        weight = 200,
        stack = true,
        close = true,
        description = 'Aromatická odrůda vinné révy s vysokou kvalitou.'
    },
    ['wild_berries'] = {
        label = 'Divoké lesní bobule',
        weight = 150,
        stack = true,
        close = true,
        description = 'Sladké lesní bobule pro ovocná vína a burčák.'
    },
    ['wild_honey'] = {
        label = 'Divoký med',
        weight = 250,
        stack = true,
        close = true,
        description = 'Přírodní med pro zjemnění a oslazení vína.'
    },
    ['wine_herbs'] = {
        label = 'Vinařské bylinky',
        weight = 100,
        stack = true,
        close = true,
        description = 'Sušené bylinky dodávající vínu osobité aroma.'
    },
    ['wine_yeast'] = {
        label = 'Vinařské kvasnice',
        weight = 100,
        stack = true,
        close = true,
        description = 'Ušlechtilé kvasnice nezbytné pro řízené kvašení.'
    },
    ['grape_must'] = {
        label = 'Vinný mošt',
        weight = 500,
        stack = true,
        close = true,
        description = 'Čerstvě vylisovaný mošt připravený ke kvašení.'
    },
    ['wine_table'] = {
        label = 'Stolní víno',
        weight = 750,
        stack = false,
        close = true,
        description = 'Lehké stolní víno z vinařství.'
    },
    ['wine_burcak'] = {
        label = 'Burčák',
        weight = 750,
        stack = false,
        close = true,
        description = 'Čerstvě kvasící sladký burčák.'
    },
    ['wine_fruit'] = {
        label = 'Ovocné / Medové víno',
        weight = 750,
        stack = false,
        close = true,
        description = 'Aromatické víno obohacené o med, bobule nebo bylinky.'
    },
    ['wine_archive'] = {
        label = 'Archivní víno',
        weight = 800,
        stack = false,
        close = true,
        description = 'Vyzrálé víno nejvyšší jakosti.'
    },
    ['wine_vinegar'] = {
        label = 'Vinný ocet',
        weight = 500,
        stack = true,
        close = true,
        description = 'Kyselý vinný ocet z nepovedené várky.'
    },
    ['wine_pomace_spirit'] = {
        label = 'Vinný destilát',
        weight = 750,
        stack = false,
        close = true,
        description = 'Silný destilát vypálený ze zbytků a surovin.'
    },
    ['pruning_shears'] = {
        label = 'Vinařské nůžky',
        weight = 400,
        stack = false,
        close = true,
        description = 'Ostré nůžky pro čistou sklizeň s vyšším výnosem.'
    },
    ['wine_crate'] = {
        label = 'Prázdná bedna na víno',
        weight = 1000,
        stack = true,
        close = true,
        description = 'Dřevěná bedna na přepravu lahví.'
    }
}
