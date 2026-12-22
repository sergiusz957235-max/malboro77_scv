CREATE TABLE IF NOT EXISTS `characters` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `identifier` VARCHAR(64) NOT NULL,
    `firstname` VARCHAR(50) NOT NULL,
    `lastname` VARCHAR(50) NOT NULL,
    `dob` DATE NOT NULL,
    `gender` VARCHAR(16) NOT NULL,
    `cash` INT UNSIGNED NOT NULL DEFAULT 0,
    `bank` INT UNSIGNED NOT NULL DEFAULT 0,
    `hunger` TINYINT UNSIGNED NOT NULL DEFAULT 100,
    `thirst` TINYINT UNSIGNED NOT NULL DEFAULT 100,
    `job` VARCHAR(50) NOT NULL DEFAULT 'unemployed',
    `job_grade` INT UNSIGNED NOT NULL DEFAULT 0,
    `position` JSON DEFAULT NULL,
    `skin` JSON DEFAULT NULL,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_characters_identifier` (`identifier`)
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
