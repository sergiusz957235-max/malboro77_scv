CREATE TABLE IF NOT EXISTS `characters` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `firstname` VARCHAR(50) NOT NULL,
    `lastname` VARCHAR(50) NOT NULL,
    `dob` DATE NOT NULL,
    `gender` VARCHAR(16) NOT NULL,
    `cash` INT UNSIGNED NOT NULL DEFAULT 0,
    `bank` INT UNSIGNED NOT NULL DEFAULT 0,
    `job` VARCHAR(50) NOT NULL DEFAULT 'unemployed',
    `job_grade` INT UNSIGNED NOT NULL DEFAULT 0,
    `position` JSON DEFAULT NULL,
    `skin` JSON DEFAULT NULL,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_characters_identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_houses` (
    `house_id` VARCHAR(32) NOT NULL,
    `char_id` INT UNSIGNED NOT NULL,
    `purchased_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`house_id`),
    UNIQUE KEY `uq_player_houses_char_id` (`char_id`),
    CONSTRAINT `fk_player_houses_character`
        FOREIGN KEY (`char_id`) REFERENCES `characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_house_keys` (
    `house_id` VARCHAR(32) NOT NULL,
    `char_id` INT UNSIGNED NOT NULL,
    `granted_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`house_id`, `char_id`),
    KEY `idx_player_house_keys_char_id` (`char_id`),
    CONSTRAINT `fk_player_house_keys_house`
        FOREIGN KEY (`house_id`) REFERENCES `player_houses` (`house_id`) ON DELETE CASCADE,
    CONSTRAINT `fk_player_house_keys_character`
        FOREIGN KEY (`char_id`) REFERENCES `characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_vehicles` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `char_id` INT UNSIGNED NOT NULL,
    `plate` VARCHAR(12) NOT NULL,
    `vehicle` VARCHAR(64) NOT NULL,
    `mods` JSON DEFAULT NULL,
    `fuel` DECIMAL(5,2) NOT NULL DEFAULT 100.00,
    `engine` DECIMAL(7,2) NOT NULL DEFAULT 1000.00,
    `body` DECIMAL(7,2) NOT NULL DEFAULT 1000.00,
    `stored` TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_player_vehicles_plate` (`plate`),
    KEY `idx_player_vehicles_char_id` (`char_id`),
    CONSTRAINT `fk_player_vehicles_character`
        FOREIGN KEY (`char_id`) REFERENCES `characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `character_factions` (
    `char_id` INT UNSIGNED NOT NULL,
    `faction` VARCHAR(50) NOT NULL,
    `rank` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`char_id`),
    KEY `idx_character_factions_faction` (`faction`),
    CONSTRAINT `fk_character_factions_character`
        FOREIGN KEY (`char_id`) REFERENCES `characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `character_crimes` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `char_id` INT UNSIGNED NOT NULL,
    `crime` VARCHAR(50) NOT NULL,
    `severity` TINYINT UNSIGNED NOT NULL DEFAULT 1,
    `description` VARCHAR(255) NOT NULL DEFAULT '',
    `active` TINYINT(1) NOT NULL DEFAULT 1,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_character_crimes_active` (`char_id`, `active`, `created_at`),
    CONSTRAINT `fk_character_crimes_character`
        FOREIGN KEY (`char_id`) REFERENCES `characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
