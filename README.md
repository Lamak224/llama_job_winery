# llama_job_winery

> Kompletní RP systém vinařství pro FiveM
> **ESX + ox_lib + ox_target + ox_inventory + oxmysql**

Resource přidává celý koloběh vinařiny: hráč sklidí hrozny z keřů, zpracuje je ve stanicích podle receptur, nechá víno zrát ve zracím sudu a nakonec ho prodá výkupčímu nebo rozveze zákazníkovi. Stanice se špiní a mohou se zničit, firma dostává podíl z prodeje a vše je možné umisťovat přímo ve hře přes `wineplacer`.

---

## ✨ Funkce

- 🍇 **Sběr hroznů** — tři odrůdy keřů (Modrý Portugal, Ryzlink, Pálava), cooldown, kvalita a bonusy za `pruning_shears`, náhodné vedlejší dropy (bobule, med, bylinky)
- 🏭 **Výrobní stanice** — lis, kvasná nádoba, lahvovací stůl, zrací sud a destilační kotel, každá s vlastními recepturami
- 🧪 **Skillcheck u výroby** — klient skillcheck zobrazí, ale o úspěchu rozhoduje server podle šance z configu
- ⏳ **Zrání ve sudu** — várky zrají v reálném čase (Mladé → Uleželé → Archivní), stupeň zvyšuje kvalitu i prodejní cenu, sud má omezený počet slotů
- 💰 **Prodej a rozvoz** — okamžitý výkup u NPC nebo rozvozová zakázka s bonusem za doručení; cena závisí na stupni zrání konkrétního kusu
- 🏢 **Firma vinařství** — job `winery`, firemní účet `society_winery` a nastavitelný procentuální podíl z prodeje
- 🧹 **Opotřebení stanic** — špína 0–100 %, zpomalení kvality na špinavé stanici, možné zničení stanice, čištění a placená oprava
- 💾 **Perzistence stanic** — špína a stav `broken` se ukládají do databáze a přežijí restart resource
- 📍 **Umisťování ve hře** — `/wineplacer` (míření myší, otočení, uložení) a `/delwineplace [id]`, pro adminy i vinařské bossy
- 🖥️ **3D NUI štítek** — informace nad keřem nebo stanicí (odrůda, kvalita, stav, kooldown, naplnění sudu)
- 🛡️ **Serverové kontroly** — vzdálenost hráče od místa, vlastník várky při výběru ze sudu, kontrola předmětů/jobu/účtu při startu
- 🔔 **Discord webhooky** — kategorie `Placer`, `Production`, `Aging`, `Sales`, vše nastavené v `config.lua`

---

## 📦 Požadavky

| Resource | Účel |
|---|---|
| `es_extended` | ESX framework |
| `ox_lib` | UI, callbacky, notifikace, skillcheck |
| `ox_target` | interakce s keři, stanicemi a NPC |
| `ox_inventory` | předměty, metadata, sloty |
| `oxmysql` | databáze |
| `esxlogs90bad830` | anticheat (zůstává zapojený v `fxmanifest.lua`) |

---

## 🚀 Instalace

1. Naklonuj nebo stáhni resource do složky `resources/`.
2. Spusť SQL soubor **[`sql/lama_winery.sql`](sql/lama_winery.sql)**. Vytvoří tabulky `lama_winery_places`, `lama_winery_aging`, `lama_winery_station_state` a přidá job `winery` a firemní účet `society_winery`. Lze pustit opakovaně.
3. Přidej předměty do `ox_inventory/data/items.lua`. Hotový seznam je v souboru **[`items_install.lua`](items_install.lua)** — zkopíruj položky z jeho tabulky do existujícího `return { ... }` v `items.lua`.
4. Zkontroluj job `winery` v tabulce `jobs` a účet `society_winery` v `addon_account` / `addon_account_data` (SQL je vytvoří sám).
5. V `config.lua` nastav `Config.WineryJobs`, ceny, recepty, `Config.Society` a případně `Config.Webhooks`.
6. Umísti keře a stanice ve hře příkazem `/wineplacer` (nebo je vlož ručně do `lama_winery_places`).
7. Přidej resource do `server.cfg` a nastartuj.

```cfg
ensure llama_job_winery
```

Při startu resource se do konzole vypíše kontrola pod prefixem `[llama_winery]`:

- chybějící předměty v `ox_inventory` (podle `Config.ItemsDefinition`)
- existence jobu `winery` v tabulce `jobs`
- existence firemního účtu `society_winery` v tabulce `addon_account`

Kontrola nic neblokuje, jen upozorní na chybějící části instalace.

---

## 🎮 Jak to funguje

### Sběr hroznů

Ke každému keři přistup přes **ox_target** a zvol **„Sklidit…“**. Po skončení progress baru dostaneš hrozny s metadaty (odrůda, kvalita, kdo sklidil). Keř má cooldown z `Config.BushTypes[typ].cooldown`. Kdo má v inventáři `pruning_shears`, dostane vyšší výnos. Keře s `job_required` vyžadují job vinaře.

### Stanice a recepty

Stanice umístěné přes `/wineplacer` mají v **ox_target** tři volby:

- **Použít stanici** — otevře nabídku receptur daného typu (`press`, `ferment`, `bottle`, `aging`, `still`)
- **Vyčistit stanici** — vrátí špínu na 0 % (u zničené stanice nejde)
- **Opravit zničenou stanici** — stojí hotovost (`RepairCost`) nebo předmět (`RepairRequiredItem`)

Receptura odebere suroviny, spustí progress bar (a případně skillcheck) a podle výsledku přidá výstup nebo vedlejší `failOutput` (vinný ocet). Kvalita výrobku klesá na špinavé stanici.

### Skillcheck

Klient skillcheck zobrazí jako součást animace, ale jeho výsledek server ignoruje. Server si úspěch vylosuje sám podle `Config.CraftSkillcheck.SuccessChance` (v procentech). Když je `Enabled = false`, skillcheck vždy uspěje.

### Zrání

U zracího sudu otevři **„Správa zrání vína“**:

- **Vložit várku** — odebere suroviny podle receptury a uloží várku k zrání (max. `Config.StationTypes.aging.maxSlots` várek)
- **Vyzvednout várku** — várku může vyzvednout jen její vlastník (`owner_identifier`) nebo hráč s jobem vinaře; ostatním server odpoví `Tato várka není tvoje.`

Stupeň zrání (`Mladé`, `Uleželé`, `Archivní`) se počítá ze serverového času a upravuje kvalitu i cenu (`priceMultiplier`). Když `SpoilAfterSeconds` vyprší, várka zkvasí v ocet.

### Prodej a rozvoz

U NPC dodavatele/výkupčího lze:

- **Nakoupit suroviny** — kvasnice, nůžky, bedny
- **Prodat víno** — okamžitý výkup podle `Config.SellableItems`, server odebere přesně ty sloty, ze kterých spočítal cenu (podle `aging_stage`)
- **Přijmout rozvozovou zakázku** — náhodný bod na mapě, po dojetí a prodeji je cena vynásobená `Config.DeliveryBonusMultiplier`

Hráč s jobem vinaře dostává k ceně navíc +10 %. Z celkové částky se strhne `SocietyCutPercent` procent na účet `society_winery`, zbytek jde hráči.

### Umisťování objektů

- `/wineplacer` — otevře dialog pro výběr keře/stanice, poté míříš myší, otáčíš kolečkem nebo Q/E, potvrdíš ENTER / levým tlačítkem, zrušíš BACKSPACE / pravým tlačítkem
- `/delwineplace [id]` — smaže objekt podle ID, bez ID smaže nejbližší objekt do 6 m

Oprávnění mají admin skupiny z `Config.PlacerAdminGroups`, ACE na příkaz a při `Config.PlacerAllowWineryBoss` i vinařští bossové.

### HUD

Nad keřem nebo stanicí do 4,5 m se zobrazí 3D NUI štítek (HTML/CSS/JS v `html/`):

- keř: odrůda, rozsah kvality, stav (připraven / cooldown)
- stanice: stav (čistý / špinavý / zničený), znečištění v %, u zracího sudu obsazení a nejlepší stupeň zrání

### Firma

V `Config.Society` lze zapnout/vypnout firemní účet, změnit jeho název (`society_winery`) a procento podílu firmy. `RequireJobForProduction = true` omezí výrobu jen na hráče s jobem vinaře.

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
| `Config.DeliveryPoints` / `Config.DeliveryBonusMultiplier` | body rozvozu a bonus za doručení |
| `Config.BushProps` | povolené prop modely pro keře |
| `Config.BushTypes` | odrůdy, předměty, časy, cooldowny, výnosy, kvalita a extra dropy |
| `Config.StationTypes` | typy stanic, jejich prop, label, ikona, vzdálenost a `maxSlots` |
| `Config.Aging` | stupně zrání (`Stages`) a doba zkažení (`SpoilAfterSeconds`) |
| `Config.Recipes` | receptury (stanice, čas, vstupy, výstup, `failOutput`, skillcheck, cena) |
| `Config.SellableItems` | prodejní ceny předmětů |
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

---

## 🗄️ Databázové tabulky

| Tabulka | Účel |
|---|---|
| `lama_winery_places` | umístěné keře a stanice (typ, podtyp, prop, koordináty, požadovaný job) |
| `lama_winery_aging` | várky ve zracím sudu (vlastník, recept, výstup, kvalita, čas, vyzvednuto) |
| `lama_winery_station_state` | uložený stav stanic (špína 0–100, `broken`), přežije restart |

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
| `Sales` | prodej vína a rozvoz zakázky |

`server/webhooks.lua` jen čte `Config.Webhooks` a posílá Discord embed. Prázdná URL nebo `YOUR_WEBHOOK` zprávu přeskočí.

---

## 📁 Struktura

```
llama_job_winery/
├── client/
│   ├── main.lua          # načtení míst, ox_target zóny, NUI HUD, NPC a blip
│   ├── winery.lua        # sběr, stanice, recepty, zrání, prodej, rozvoz
│   └── placer.lua        # umisťování a mazání objektů (wineplacer / delwineplace)
├── server/
│   ├── main.lua          # callbacky, databáze, kontroly vzdálenosti a oprávnění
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
