# Changelog

## 1.3.0

### Nové funkce

- **Ceny podle kvality a ročníku** — `Config.Price` (`QualityEnabled`, `QualityNeutral`, `QualityMultiplierMin/Max`, `VintageBonusPerYear`, `VintageBonusMax`). Kvalita se lineárně násobí kolem neutrálu (výchozí 75 % = ×1.0, 100 % = +20 %, 50 % = −20 %), starší ročník přidává bonus až do stropu. Cena se dál počítá ze skutečně odebíraných slotů. Rozpad ceny je v tooltipu lahve, v notifikaci po prodeji, ve webhooku a v nabídce výkupu.
- **Skutečný rozvoz zakázek** — `Config.Delivery`: zakázka s bednou `wine_crate` a metadaty (počet lahví, odměna, bod), naložení bedny do vozidla přes ox_target, blip a checkpoint na mapě, doručení do 5 m s vystoupením z auta, časový limit, zrušení zakázky u NPC. Server validuje vlastníka, čas, naložení, vzdálenost, vystoupení i bednu v inventáři. Rychlý výkup u NPC zůstal bez rozvozového bonusu.
- **Vlastní štítek lahve** — `Config.Label`: nová volba „Pojmenovat lahev (štítek)“ u stanice `bottle`, ox_lib input (max 40 znaků), server validuje délku (UTF-8) a zakázané znaky, ukládá `custom_label` a `label` do metadat přes `ox_inventory:SetMetadata`. Štítek se zobrazí v inventáři a propíše se do prodejní zprávy, webhooku a statistiky.
- **Boss menu firmy** — `Config.Boss`: příkaz `/wineryboss` a volba u NPC pro bosse/admina. Přehled tržeb firmy z nové tabulky `lama_winery_sales`, náhled členů jobu `winery` s grade (jen pro čtení) a přehled rezervací zracích sudů napříč všemi místy. Vše kontrolováno na serveru.
- **Sezóna a počasí** — `Config.Season` a `Config.Harvest`: bonus podle reálného měsíce (jaro/léto/podzim/zima) a podle `GlobalState.weather` ovlivňuje počet hroznů a šanci na kvalitnější hrozen. Aktuální bonus je zobrazený v HUD u keře („Sezóna: Podzim +15 %“).
- **Statistika prodejů** — nová tabulka `lama_winery_sales` (rychlý výkup i rozvoz).

### Změny

- `server/features.lua` — nové callbacky pro rozvoz, štítek, boss menu a sezónní info; načítá se ve `fxmanifest.lua` po `server/main.lua`.
- Server exportuje pomocné funkce na `LamaWineryServer` (`CanUseBoss`, `FindPlace`, `ComputeAgingStage`, `GetHarvestInfo`, `RecordSale`, `IsWineryJob`).
- `fxmanifest.lua` — verze zvýšena na `1.3.0`, přidán `server/features.lua`.
- README aktualizované o všechny nové funkce, config hodnoty a SQL tabulky.

## 1.2.0

### Opravy a zabezpečení

- `Config.WineryJobs` změněno z testovacího `taxi` na reálný job `winery` (grade 0).
- `sql/lama_winery.sql` nově přidává job `winery`, firemní účet `society_winery` (`addon_account` + `addon_account_data`) a tabulku `lama_winery_station_state`.
- Serverové callbacky `harvestBush`, `craftRecipe`, `cleanStation`, `repairStation`, `depositAgingBatch`, `collectAgingBatch`, `getStationHudInfo` a `getAgingBatches` nově kontrolují vzdálenost hráče od místa (`Config.MaxInteractDistance`, výchozí 4.0 m). Při velké vzdálenosti vrátí `false, 'Jsi příliš daleko.'`.
- `collectAgingBatch` může vyzvednout jen vlastník várky nebo hráč s jobem vinaře; ostatní dostanou `false, 'Tato várka není tvoje.'`.
- `craftRecipe` už nepřijímá `skillSuccess` od klienta. Úspěch skillchecku si server losuje sám podle `Config.CraftSkillcheck`.
- `sellWine` odebírá přesně ty sloty, ze kterých vypočítal cenu (`RemoveItem` se slotem). Cena odpovídá skutečně odebraným kusům.
- Stav stanic (špína a `broken`) se ukládá do `lama_winery_station_state` a načítá při startu resource. Záznam se zakládá i tehdy, když pro `place_id` ještě neexistuje.

### Nové funkce a vylepšení

- Přidán soubor `items_install.lua` s hotovým blokem 16 předmětů pro `ox_inventory/data/items.lua`.
- Při startu resource proběhne kontrola: předměty v ox_inventory, job `winery` a účet `society_winery`. Chybějící věci se vypíšou do konzole s prefixem `[llama_winery]`.
- Webhooky jsou sjednocené: `server/webhooks.lua` čte jen `Config.Webhooks` (kategorie `Placer`, `Production`, `Aging`, `Sales`).
- Přidáno české README a tento changelog.
- Verze v `fxmanifest.lua` zvýšena na `1.2.0`.
