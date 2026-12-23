-- Run once after the player_houses and characters tables exist.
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
