SET @hunger_exists = (
    SELECT COUNT(*)
    FROM information_schema.columns
    WHERE table_schema = DATABASE()
        AND table_name = 'characters'
        AND column_name = 'hunger'
);
SET @hunger_migration = IF(
    @hunger_exists = 0,
    'ALTER TABLE `characters` ADD COLUMN `hunger` TINYINT UNSIGNED NOT NULL DEFAULT 100 AFTER `bank`',
    'SELECT 1'
);
PREPARE hunger_statement FROM @hunger_migration;
EXECUTE hunger_statement;
DEALLOCATE PREPARE hunger_statement;

SET @thirst_exists = (
    SELECT COUNT(*)
    FROM information_schema.columns
    WHERE table_schema = DATABASE()
        AND table_name = 'characters'
        AND column_name = 'thirst'
);
SET @thirst_migration = IF(
    @thirst_exists = 0,
    'ALTER TABLE `characters` ADD COLUMN `thirst` TINYINT UNSIGNED NOT NULL DEFAULT 100 AFTER `hunger`',
    'SELECT 1'
);
PREPARE thirst_statement FROM @thirst_migration;
EXECUTE thirst_statement;
DEALLOCATE PREPARE thirst_statement;
