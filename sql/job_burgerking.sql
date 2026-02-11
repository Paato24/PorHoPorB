INSERT INTO `jobs` (`name`, `label`)
VALUES ('burgerking', 'Burguerking')
ON DUPLICATE KEY UPDATE `label` = VALUES(`label`);

INSERT INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`)
VALUES
    ('burgerking', 0, 'trainee', 'Aprendiz', 200, '{}', '{}'),
    ('burgerking', 1, 'worker', 'Cocinero', 300, '{}', '{}'),
    ('burgerking', 2, 'manager', 'Encargado', 450, '{}', '{}'),
    ('burgerking', 3, 'boss', 'Jefe', 600, '{}', '{}')
ON DUPLICATE KEY UPDATE
    `name` = VALUES(`name`),
    `label` = VALUES(`label`),
    `salary` = VALUES(`salary`);
