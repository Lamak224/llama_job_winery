# Changelog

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
