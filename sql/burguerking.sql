CREATE TABLE IF NOT EXISTS `burguerking_society` (
    `id` TINYINT UNSIGNED NOT NULL DEFAULT 1,
    `balance` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`)
);

CREATE TABLE IF NOT EXISTS `burguerking_stock` (
    `item` VARCHAR(80) NOT NULL,
    `amount` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`item`)
);

CREATE TABLE IF NOT EXISTS `burguerking_orders` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `customer_identifier` VARCHAR(80) NOT NULL,
    `customer_name` VARCHAR(90) NOT NULL,
    `burger_key` VARCHAR(60) NOT NULL,
    `quantity` INT NOT NULL DEFAULT 1,
    `price` INT NOT NULL DEFAULT 0,
    `status` VARCHAR(20) NOT NULL DEFAULT 'pending',
    `assigned_identifier` VARCHAR(80) DEFAULT NULL,
    `assigned_name` VARCHAR(90) DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_burguerking_orders_status` (`status`),
    KEY `idx_burguerking_orders_customer` (`customer_identifier`)
);

INSERT INTO `burguerking_society` (`id`, `balance`)
VALUES (1, 0)
ON DUPLICATE KEY UPDATE `id` = VALUES(`id`);

INSERT IGNORE INTO `burguerking_stock` (`item`, `amount`) VALUES
('bk_meat', 0),
('bk_bun', 0),
('bk_onion', 0),
('bk_mustard', 0),
('bk_mayo', 0),
('bk_ketchup', 0),
('bk_tomato', 0),
('bk_lettuce', 0),
('bk_cheese', 0),
('bk_bacon', 0);
