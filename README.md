# llama_job_winery

> Kompletní RP systém vinařství pro FiveM
> **ESX + ox_lib + ox_target + ox_inventory + oxmysql**

Resource přidává celý koloběh vinařiny: hráč sklidí hrozny z keřů, zpracuje je ve stanicích podle receptur, nechá víno zrát ve zracím sudu, dá lahvi vlastní štítek a nakonec ho prodá výkupčímu nebo rozveze zákazníkovi. Stanice se špiní a mohou se zničit, firma dostává podíl z prodeje, boss menu sleduje tržby a rezervace sudů a sklizeň ovlivňuje sezóna a počasí. Vše je možné umisťovat přímo ve hře přes `wineplacer`.

---

## ✨ Funkce

- 🍇 **Sběr hroznů** — tři odrůdy keřů (Modrý Portugal, Ryzlink, Pálava), cooldown, kvalita a bonusy za `pruning_shears`, náhodné vedlejší dropy (bobule, med, bylinky)
- 🌦️ **Sezóna a počasí** — reálný měsíc (jaro / léto / podzim / zima) a `GlobalState.weather` ovlivňují počet hroznů i šanci na kvalitnější hrozen; aktuální bonus je vidět v HUD u keře
- 🏭 **Výrobní stanice** — lis, kvasná nádoba, lahvovací stůl, zrací sud a destilační kotel, každá s vlastními recepturami
- 🧪 **Skillcheck u výroby** — klient skillcheck zobrazí, ale o úspěchu rozhoduje server podle šance z configu
- ⏳ **Zrání ve sudu** — várky zrají v reálném čase (Mladé → Uleželé → Archivní), stupeň zvyšuje kvalitu i prodejní cenu, sud má omezený počet slotů
- 💰 **Cena podle kvality a ročníku** — výkupní cena se reálně násobí kvalitou (lineárně kolem neutrálu 75 %) a přidává bonus za starší ročník; stupeň zrání se počítá dál
- 🏷️ **Vlastní štítek lahve** — pojmenování lahve (max 40 znaků) přes stanici lahování, štítek se uloží do metadat a zobrazí se v inventáři i v prodejním webhooku
- 🚚 **Skutečný rozvoz** — zakázka s bednou `wine_crate`, kterou hráč naloží do auta přes ox_target, doveze na bod na mapě, vystoupí a dostane odměnu s bonusem; hlídá časový limit i serverová kontrola
- 🏢 **Firma vinařství a boss menu** — job `winery`, účet `society_winery`, podíl firmy z prodeje, přehled tržeb, členů jobu a rezervací sudů pro bosse/admina
- 🧹 **Opotřebení stanic** — špína 0–100 %, snížení kvality na špinavé stanici, možné zničení stanice, čištění a placená oprava
- 💾 **Perzistence stanic** — špína a stav `broken` se ukládají do databáze a přežijí restart resource
- 📍 **Umisťování ve hře** — `/wineplacer` (míření myší, otočení, uložení) a `/delwineplace [id]`, pro adminy i vinařské bossy
- 🖥️ **3D NUI štítek** — informace nad keřem nebo stanicí (odrůda, kvalita, sezóna, stav, cooldown, naplnění sudu)
- 🛡️ **Serverové kontroly** — vzdálenost hráče od místa, vlastník várky, validace štítku, kontrola rozvozu (vzdálenost, bedna, bod, čas), kontrola předmětů/jobu/účtu při startu
- 🔔 **Discord webhooky** — kategorie `Placer`, `Production`, `Aging`, `Sales`, vše nastavené v `config.lua`

---

## 📦 Požadavky

| Resource | Účel |
|---|---|
| `es_extended` | ESX framework |
| `ox_lib` | UI, callbacky, notifikace, skillcheck, context menu |
| `ox_target` | interakce s keři, stanicemi, NPC a vozidly |
| `ox_inventory` | předměty, metadata, sloty |
| `oxmysql` | databáze |
| `esxlogs90bad830` | anticheat (zůstává zapojený v `fxmanifest.lua`) |

---

## 🚀 Instalace

1. Naklonuj nebo stáhni resource do složky `resources/`.
2. Spusť SQL soubor **[`sql/lama_winery.sql`](sql/lama_winery.sql)**. Vytvoří tabulky `lama_winery_places`, `lama_winery_aging`, `lama_winery_station_state`, `lama_winery_sales` a přidá job `winery` a firemní účet `society_winery`. Lze pustit opakovaně.
3. Přidej předměty do `ox_inventory/data/items.lua`. Hotový seznam je v souboru **[`items_install.lua`](items_install.lua)** — zkopíruj položky z jeho tabulky do existujícího `return { ... }` v `items.lua`.
4. Zkontroluj job `winery` v tabulce `jobs` a účet `society_winery` v `addon_account` / `addon_account_data` (SQL je vytvoří sám).
5. V `config.lua` nastav `Config.WineryJobs`, ceny, recepty, `Config.Society`, `Config.Price`, `Config.Delivery`, `Config.Label`, `Config.Boss`, `Config.Season`, `Config.Harvest` a případně `Config.Webhooks`.
6. Umísti keře a stanice ve hře příkazem `/wineplacer` (nebo je vlož ručně do `lama_winery_places`).
7. Přidej resource do `server.cfg` a nastartuj.

```cfg
ensure llama_job_winery
```

Při aktualizaci z verze 1.2.0 stačí znovu spustit `sql/lama_winery.sql` (přibude tabulka `lama_winery_sales`) a nahradit soubory resource. Nový soubor `server/features.lua` je už zapsaný ve `fxmanifest.lua`.

Při startu resource se do konzole vypíše kontrola pod prefixem `[llama_winery]`:

- chybějící předměty v `ox_inventory` (podle `Config.ItemsDefinition`)
- existence jobu `winery` v tabulce `jobs`
- existence firemního účtu `society_winery` v tabulce `addon_account`

Kontrola nic neblokuje, jen upozorní na chybějící části instalace.

---

## 🎮 Jak to funguje

### Sběr hroznů, sezóna a počasí

Ke každému keři přistup přes **ox_target** a zvol **„Sklidit…“**. Po skončení progress baru dostaneš hrozny s metadaty (odrůda, kvalita, kdo sklidil). Keř má cooldown z `Config.BushTypes[typ].cooldown`. Kdo má v inventáři `pruning_shears`, dostane vyšší výnos. Keře s `job_required` vyžadují job vinaře.

Množství hroznů a šanci na kvalitnější hrozen ovlivňuje sezóna a počasí:

- **Sezóna** se počítá ze skutečného měsíce na serveru (`os.date('*t').month`) podle `Config.Season.Months`. Klient ji nemůže podvrhnout. Násobek množství a šanci na kvalitnější hrozen nastavuje `Config.Harvest.SeasonBonus`.
- **Počasí** se čte ze serverového `GlobalState.weather` (např. od weathersync), pokud je `Config.Season.UseGlobalWeather = true`. Mapa počasí → násobek je v `Config.Harvest.WeatherBonus`.
- Výsledný násobek se použije na počet kusů hroznů a šance na kvalitnější hrozen zvyšuje pravděpodobnost horní poloviny `qualityRange`.

V HUD u keře je řádek **Sezóna** (např. `Podzim +15 %` nebo `Podzim +15 % | Déšť +10 %`).

### Stanice a recepty

Stanice umístěné přes `/wineplacer` mají v **ox_target** tyto volby:

- **Použít stanici** — otevře nabídku receptur daného typu (`press`, `ferment`, `bottle`, `aging`, `still`)
- **Vyčistit stanici** — vrátí špínu na 0 % (u zničené stanice nejde)
- **Opravit zničenou stanici** — stojí hotovost (`RepairCost`) nebo předmět (`RepairRequiredItem`)
- **Pojmenovat lahev (štítek)** — jen u stanice `bottle`, viz část Štítek lahve

Receptura odebere suroviny, spustí progress bar (a případně skillcheck) a podle výsledku přidá výstup nebo vedlejší `failOutput` (vinný ocet). Kvalita výrobku klesá na špinavé stanici.

### Skillcheck

Klient skillcheck zobrazí jako součást animace, ale jeho výsledek server ignoruje. Server si úspěch vylosuje sám podle `Config.CraftSkillcheck.SuccessChance` (v procentech). Když je `Enabled = false`, skillcheck vždy uspěje.

### Zrání

U zracího sudu otevři **„Správa zrání vína“**:

- **Vložit várku** — odebere suroviny podle receptury a uloží várku k zrání (max. `Config.StationTypes.aging.maxSlots` várek)
- **Vyzvednout várku** — várku může vyzvednout jen její vlastník (`owner_identifier`) nebo hráč s jobem vinaře; ostatním server odpoví `Tato várka není tvoje.`

Stupeň zrání (`Mladé`, `Uleželé`, `Archivní`) se počítá ze serverového času a upravuje kvalitu i násobek ceny (`priceMultiplier`). Když `SpoilAfterSeconds` vyprší, várka zkvasí v ocet.

### Ceny podle kvality a ročníku

Výkupní cena každé lahve se skládá z:

- **základní ceny** z `Config.SellableItems`,
- **kvality** — násobek se počítá lineárně kolem `Config.Price.QualityNeutral` (výchozí 75 = ×1.0). Při výchozích hodnotách je kvalita 100 % = ×1.20 (+20 %), kvalita 50 % = ×0.80 (−20 %),
- **stupně zrání** — `priceMultiplier` ze `Config.Aging.Stages` (×1.0 / ×1.30 / ×1.75),
- **ročníku** — `Config.Price.VintageBonusPerYear` za každý rok stáří ročníku (výchozí +3 %/rok), max. `Config.Price.VintageBonusMax` (+15 %),
- **job bonusu** — hráč s jobem vinaře má +10 %.

Vše je vidět v popisu lahve: tooltip ukazuje `kvalita ×…`, `zrání ×…` a `ročník +… %`. Po prodeji notifikace i webhook ukážou průměrné násobky a štítek. Server odebírá přesně ty sloty, ze kterých cenu spočítal (`RemoveItem` se slotem). Rychlý výkup u výkupčího je bez bonusu za rozvoz.

### Rozvoz zakázky

U NPC výkupčího lze **„Vyzvednout rozvozovou zakázku“** (`Config.Delivery`):

1. Server vygeneruje zakázku — náhodný počet lahví (`MinBottles`–`MaxBottles`), náhodný bod z `Config.DeliveryPoints` a odměnu `(RewardBase + RewardPerBottle × lahve) × BonusMultiplier`.
2. Hráč dostane do inventáře bednu `wine_crate` s metadaty zakázky (`order_id`, `bottles`, `reward`, `point`). Na mapě se objeví blip s trasou a checkpoint.
3. Bednu naloží do vozidla přes **ox_target** na vozidle — volba **„Naložit bednu vína“**.
4. Dojede na bod na mapě, vystoupí z vozidla (do `Config.Delivery.DeliverDistance`, výchozí 5 m) a server ověří vzdálenost, vystoupení, existenci bedny, vlastníka, správný bod a čas. Poté bednu odebere a vyplatí odměnu (hráč + podíl firmy).
5. **Časový limit** hlídá `Config.Delivery.TimeLimitSeconds`; po vypršení bedna zmizí a zakázka propadá. Zrušit ji lze u NPC volbou **„Zrušit rozvozovou zakázku“** — bedna se vrátí.

Rychlý prodej vína u výkupčího zůstává jako druhá možnost bez rozvozového bonusu.

### Vlastní štítek lahve

U stanice **Lahvovací & míchací stůl** (`bottle`) přibyla v ox_target volba **„Pojmenovat lahev (štítek)“**:

- zobrazí se seznam vlastních lahví (předměty z `Config.Label.Items`), u každé kvalita a ročník,
- hráč přes ox_lib input zadá název (max. `Config.Label.MaxLength`, výchozí 40 znaků); prázdné pole štítek odstraní,
- server validuje délku (včetně UTF-8 znaků) a zakázané znaky (`Config.Label.ForbiddenPattern`), poté uloží `custom_label` a `label` do metadat lahve,
- ox_inventory díky `metadata.label` zobrazí štítek v inventáři místo výchozího názvu,
- štítek se propíše do prodejní zprávy, Discord webhooku a statistiky prodeje; klient štítek při prodeji neposílá, server ho čte z metadat slotu.

### Boss menu firmy

Boss menu otevřeš příkazem `/wineryboss` (`Config.Boss.Command`) nebo u NPC výkupčího volbou **„Boss menu vinařství“**. Přístup má hráč s jobem z `Config.WineryJobs` a grade ≥ `Config.Boss.MinGrade` (výchozí 0 = každý vinař; nastav vyšší, pokud má job více úrovní) a admin skupiny z `Config.Boss.AdminGroups`. Server oprávnění kontroluje v každém callbacku.

Obsah boss menu:

- **Tržby firmy** — počet prodejů a rozvozů, počet prodaných kusů/lahví, příjem firmy a příjem hráčů (součty z tabulky `lama_winery_sales`)
- **Členové jobu** — náhled členů jobu `winery` a jejich grade (jen pro čtení; najímání/propouštění není součástí)
- **Rezervace sudů** — přehled všech nevyzvednutých várek napříč zracími sudy (druh vína, počet, stupeň zrání, čas, kvalita, hráč)

### Umisťování objektů

- `/wineplacer` — otevře dialog pro výběr keře/stanice, poté míříš myší, otáčíš kolečkem nebo Q/E, potvrdíš ENTER / levým tlačítkem, zrušíš BACKSPACE / pravým tlačítkem
- `/delwineplace [id]` — smaže objekt podle ID, bez ID smaže nejbližší objekt do 6 m

Oprávnění mají admin skupiny z `Config.PlacerAdminGroups`, ACE na příkaz a při `Config.PlacerAllowWineryBoss` i vinařští bossové.

### HUD

Nad keřem nebo stanicí do 4,5 m se zobrazí 3D NUI štítek (HTML/CSS/JS v `html/`):

- keř: odrůda, rozsah kvality, sezóna a počasí (bonus v %), stav (připraven / cooldown)
- stanice: stav (čistý / špinavý / zničený), znečištění v %, u zracího sudu obsazení a nejlepší stupeň zrání

### Firma

V `Config.Society` lze zapnout/vypnout firemní účet, změnit jeho název (`society_winery`) a procento podílu firmy. Podíl se strhává z rychlého prodeje i z odměny za rozvoz. `RequireJobForProduction = true` omezí výrobu jen na hráče s jobem vinaře.

---

## ⚙️ Konfigurace (`config.lua`)

| Volba | Popis |
|---|---|
| `Config.Debug` | ladicí výpisy a debug zóny ox_target |
| `Config.WineryJobs` | joby a minimální grade vinařů (`['winery'] = 0`) |
| `Config.MaxInteractDistance` | max. vzdálenost hráče od místa pro serverové callbacky (m) |
| `Config.Society` | firemní účet, podíl firmy a povinný job pro výrobu |
| `Config.PlacerCommand` / `Config.DeletePlaceCommand` | názvy příkazů pro umisťování a mazání |
| `Config.PlacerAdminGroups` | admin skupiny s právem umisťovat |
| `Config.PlacerAllowWineryBoss` / `Config.PlacerBossMinGrade` | právo umisťovat pro vinařské bossy |
| `Config.AimPlacement` | max. vzdálenost, krok rotace a reticle pro umisťování |
| `Config.InfoHud` | zapnutí HUD, vzdálenost, výška a interval obnovy |
| `Config.StationWear` | špína, prahy, penalizace kvality, šance na zničení, čištění a oprava |
| `Config.CraftSkillcheck` | serverové vyhodnocení skillchecku (`Enabled`, `SuccessChance` v %) |
| `Config.MainBlip` | blip vinařství na mapě |
| `Config.VendorNPC` | NPC výkupčího, jeho pozice a nabídka surovin |
| `Config.DeliveryPoints` | body doručení pro rozvozové zakázky |
| `Config.Delivery` | rozvoz: bedna, počet lahví, odměna, bonus, časový limit, vzdálenost, naložení a vystoupení, povinný job |
| `Config.BushProps` | povolené prop modely pro keře |
| `Config.BushTypes` | odrůdy, předměty, časy, cooldowny, výnosy, kvalita a extra dropy |
| `Config.StationTypes` | typy stanic, jejich prop, label, ikona, vzdálenost a `maxSlots` |
| `Config.Aging` | stupně zrání (`Stages`) a doba zkažení (`SpoilAfterSeconds`) |
| `Config.Recipes` | receptury (stanice, čas, vstupy, výstup, `failOutput`, skillcheck, cena) |
| `Config.SellableItems` | prodejní ceny předmětů |
| `Config.Price` | ceny podle kvality (`QualityEnabled`, `QualityNeutral`, `QualityMultiplierMin/Max`) a ročníku (`VintageBonusPerYear`, `VintageBonusMax`) |
| `Config.Label` | štítek lahve: zapnutí, `MaxLength`, zakázané znaky, povolené předměty |
| `Config.Boss` | boss menu: zapnutí, `MinGrade`, admin skupiny, příkaz |
| `Config.Season` | roční období: měsíce, názvy a čtení `GlobalState.weather` |
| `Config.Harvest` | `SeasonBonus` (násobek množství, šance na kvalitu) a `WeatherBonus` (mapa počasí → násobek) |
| `Config.ItemsDefinition` | definice všech předmětů (label, weight, stack, close, description) |
| `Config.Webhooks` | zapnutí a URL webhooků pro kategorie `Placer`, `Production`, `Aging`, `Sales` |

---

## 🎒 Předměty (`items_install.lua`)

Všech 16 předmětů z `Config.ItemsDefinition` je připraveno v souboru [`items_install.lua`](items_install.lua).

| Předmět | Label | Váha |
|---|---|---|
| `grape_portugal` | Hrozny: Modrý Portugal | 200 |
| `grape_riesling` | Hrozny: Ryzlink | 200 |
| `grape_palava` | Hrozny: Pálava | 200 |
| `wild_berries` | Divoké lesní bobule | 150 |
| `wild_honey` | Divoký med | 250 |
| `wine_herbs` | Vinařské bylinky | 100 |
| `wine_yeast` | Vinařské kvasnice | 100 |
| `grape_must` | Vinný mošt | 500 |
| `wine_table` | Stolní víno | 750 |
| `wine_burcak` | Burčák | 750 |
| `wine_fruit` | Ovocné / Medové víno | 750 |
| `wine_archive` | Archivní víno | 800 |
| `wine_vinegar` | Vinný ocet | 500 |
| `wine_pomace_spirit` | Vinný destilát | 750 |
| `pruning_shears` | Vinařské nůžky | 400 |
| `wine_crate` | Prázdná bedna na víno | 1000 |

Bedna `wine_crate` slouží i jako předmět rozvozové zakázky — hráč ji dostane s metadaty zakázky (název bedny v inventáři se ukáže jako `Zakázka #…`).

---

## 🗄️ Databázové tabulky

| Tabulka | Účel |
|---|---|
| `lama_winery_places` | umístěné keře a stanice (typ, podtyp, prop, koordináty, požadovaný job) |
| `lama_winery_aging` | várky ve zracím sudu (vlastník, recept, výstup, kvalita, čas, vyzvednuto) |
| `lama_winery_station_state` | uložený stav stanic (špína 0–100, `broken`), přežije restart |
| `lama_winery_sales` | záznam prodejů a rozvozů pro boss menu (hráč, typ, předmět, štítek, kusy, příjem hráče a firmy, čas) |

SQL navíc přidává řádek do tabulek ESX:

- `jobs` — `winery` (Vinař, whitelisted = 0)
- `addon_account` — `society_winery` (Vinařství, shared = 1)
- `addon_account_data` — prázdný účet `society_winery`

---

## 🔔 Webhooky

Všechno se nastavuje v `config.lua` v `Config.Webhooks`:

```lua
Config.Webhooks = {
    Enabled = false,
    Placer = '',
    Production = '',
    Aging = '',
    Sales = ''
}
```

| Kategorie | Událost |
|---|---|
| `Placer` | umístění a smazání objektu |
| `Production` | úspěšná výroba ve stanici |
| `Aging` | vložení várky do zracího sudu |
| `Sales` | rychlý výkup vína (včetně štítku a rozpadu ceny) a doručená rozvozová zakázka |

`server/webhooks.lua` jen čte `Config.Webhooks` a posílá Discord embed. Prázdná URL nebo `YOUR_WEBHOOK` zprávu přeskočí.

---

## 📁 Struktura

```
llama_job_winery/
├── client/
│   ├── main.lua          # načtení míst, ox_target zóny, NUI HUD, NPC a blip
│   ├── winery.lua        # sběr, stanice, recepty, zrání, prodej, rozvoz, štítek, boss menu
│   └── placer.lua        # umisťování a mazání objektů (wineplacer / delwineplace)
├── server/
│   ├── main.lua          # callbacky, databáze, ceny, sezóna, kontroly vzdálenosti a oprávnění
│   ├── features.lua      # rozvoz zakázek, štítek lahve, boss menu, sezónní callback
│   └── webhooks.lua      # Discord webhooky
├── html/                 # NUI štítek (HTML / CSS / JS)
├── sql/
│   └── lama_winery.sql   # tabulky, job winery, účet society_winery
├── items_install.lua     # hotové předměty pro ox_inventory/data/items.lua
├── config.lua            # konfigurace
├── CHANGELOG.md          # historie změn
└── fxmanifest.lua
```

---

## 👤 Autor

**Lama224** — [github.com/Lamak224](https://github.com/Lamak224)
