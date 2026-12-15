CREATE TABLE IF NOT EXISTS `lama_winery_places` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `place_type` VARCHAR(32) NOT NULL,      -- 'bush' nebo 'station'
    `subtype` VARCHAR(64) NOT NULL,         -- odrůda keře ('portugal', 'riesling', 'palava') nebo stanice ('press', 'ferment', 'aging', 'bottle', 'still')
    `placement_mode` VARCHAR(32) NOT NULL DEFAULT 'spawn_prop', -- 'spawn_prop' nebo 'target_only'
    `label` VARCHAR(128) NOT NULL,
    `model` VARCHAR(128) DEFAULT NULL,      -- u keřů v režimu 'target_only' může být NULL/prázdné, u stanic vždy z Config.StationTypes
    `coords` LONGTEXT NOT NULL,             -- JSON {x, y, z, rx, ry, rz}
    `job_required` TINYINT(1) NOT NULL DEFAULT 1,
    `min_grade` INT NOT NULL DEFAULT 0,
    `created_by` VARCHAR(64) DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_place_type` (`place_type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `lama_winery_aging` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `place_id` INT UNSIGNED NOT NULL,
    `owner_identifier` VARCHAR(64) NOT NULL,
    `owner_name` VARCHAR(128) NOT NULL,
    `recipe_id` VARCHAR(64) NOT NULL,
    `input_item` VARCHAR(64) NOT NULL,
    `output_item` VARCHAR(64) NOT NULL,
    `amount` INT NOT NULL DEFAULT 1,
    `variety` VARCHAR(64) NOT NULL DEFAULT 'Směs',
    `quality` INT NOT NULL DEFAULT 100,
    `started_at` BIGINT NOT NULL,
    `collected` TINYINT(1) NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    KEY `idx_place_collected` (`place_id`, `collected`),
    KEY `idx_owner` (`owner_identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- Job vinaře 'winery' (ESX tabulka jobs) – INSERT IGNORE, lze pouštět opakovaně
-- ============================================================================
INSERT IGNORE INTO `jobs` (`name`, `label`, `whitelisted`) VALUES ('winery', 'Vinař', 0);

-- ============================================================================
-- Firemní účet 'society_winery' (ESX addon_account + addon_account_data)
-- ============================================================================
INSERT IGNORE INTO `addon_account` (`name`, `label`, `shared`) VALUES ('society_winery', 'Vinařství', 1);

INSERT IGNORE INTO `addon_account_data` (`account_name`, `money`, `owner`) VALUES ('society_winery', 0, NULL);

-- ============================================================================
-- Perzistence stavu stanic (špína 0–100 a zničení) – přežije restart resource
-- ============================================================================
CREATE TABLE IF NOT EXISTS `lama_winery_station_state` (
    `place_id` INT UNSIGNED NOT NULL,          -- ID stanice z lama_winery_places.id
    `dirt` INT NOT NULL DEFAULT 0,             -- špína 0–100
    `broken` TINYINT(1) NOT NULL DEFAULT 0,    -- 1 = stanice je zničená
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`place_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- Statistika prodejů a rozvozů pro boss menu firmy (lama_winery_sales)
-- ============================================================================
CREATE TABLE IF NOT EXISTS `lama_winery_sales` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,             -- identifier hráče, který prodal / doručil
    `player_name` VARCHAR(128) NOT NULL,           -- jméno hráče v době prodeje
    `sale_type` VARCHAR(32) NOT NULL DEFAULT 'sale', -- 'sale' = rychlý výkup, 'delivery' = rozvoz zakázky
    `item_name` VARCHAR(64) DEFAULT NULL,          -- název prodávaného předmětu (u rozvozu NULL)
    `custom_label` VARCHAR(128) DEFAULT NULL,      -- vlastní štítek lahví (pokud byl nastavený)
    `amount` INT NOT NULL DEFAULT 0,               -- počet prodaných kusů / lahví
    `player_earned` INT NOT NULL DEFAULT 0,        -- kolik dostal hráč ($)
    `society_earned` INT NOT NULL DEFAULT 0,       -- kolik šlo na účet firmy ($)
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_sale_type` (`sale_type`),
    KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
