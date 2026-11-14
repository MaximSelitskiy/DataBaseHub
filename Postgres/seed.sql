INSERT INTO Role (role_name, role_description) VALUES
('ADMIN', 'Администратор системы с полными правами'),
('PLAYER', 'Обычный игрок'),
('DEVELOPER', 'Представитель студии-разработчика');

INSERT INTO Country (cnt_name, cnt_code_iso) VALUES
('Belarus', 'BLR'),
('Poland', 'POL'),
('United States', 'USA'),
('Germany', 'DEU');

INSERT INTO "User" (usr_role_id, usr_login, usr_email, usr_password_hash) VALUES
(1, 'admin_alex', 'admin@gamestore.com', '$2a$12$eImiTXuWVxfM37uY4JANjO...'),
(3, 'cdprojekt_dev', 'dev@cdprojekt.com', '$2a$12$K89s7xN32yYh82xLks...'),
(2, 'gamer_pro', 'gamer1@gmail.com', '$2a$12$98sDfkjhSDf89234jh...'),
(2, 'casual_john', 'john@yahoo.com', '$2a$12$123jkhSDf89234jh...');

INSERT INTO UserProfile (prf_usr_id, prf_cnt_id, prf_display_name, prf_birth_date) VALUES
(1, 1, 'Алексей Администратор', '1995-04-12'),
(2, 2, 'Marcin Dev', '1988-11-23'),
(3, 1, 'Дмитрий Про-Игрок', '2001-08-05'),
(4, 3, 'John Smith', '1999-01-15');

INSERT INTO ActionLog (log_usr_id, log_action, log_ip_address, log_description) VALUES
(1, 'LOGIN', '192.168.1.10', 'Успешная авторизация в админ-панели'),
(3, 'LOGIN', '178.124.10.5', 'Вход в профиль'),
(3, 'PURCHASE', '178.124.10.5', 'Покупка игры ID: 1');

INSERT INTO DeveloperStudio (std_cnt_id, std_name, std_founded_at, std_website) VALUES
(2, 'CD Projekt Red', '1994-05-01', 'https://cdprojektred.com'),
(3, 'Valve Corporation', '1996-08-24', 'https://valvesoftware.com');

INSERT INTO StudioMember (stm_usr_id, stm_std_id, stm_role) VALUES
(2, 1, 'Lead Developer');

INSERT INTO Genre (gnr_name) VALUES
('RPG'),
('Action'),
('Strategy'),
('Cyberpunk');

INSERT INTO Game (game_std_id, game_title, game_price, game_release_date) VALUES
(1, 'The Witcher 3: Wild Hunt', 29.99, '2015-05-19'),
(1, 'Cyberpunk 2077', 59.99, '2020-12-10'),
(2, 'Half-Life 2', 9.99, '2004-11-16');

INSERT INTO GameGenre (gg_game_id, gg_gnr_id) VALUES
(1, 1), (1, 2),
(2, 1), (2, 2), (2, 4),
(3, 2);

INSERT INTO GameDLC (dlc_game_id, dlc_title, dlc_price, dlc_release_date) VALUES
(1, 'Hearts of Stone', 9.99, '2015-10-13'),
(1, 'Blood and Wine', 19.99, '2016-05-31'),
(2, 'Phantom Liberty', 29.99, '2023-09-26');

INSERT INTO Purchase (pur_usr_id, pur_game_id, pur_amount, pur_payment_method) VALUES
(3, 1, 29.99, 'CARD'),
(3, 2, 59.99, 'PAYPAL'),
(4, 3, 9.99, 'CARD');

INSERT INTO Review (rev_usr_id, rev_game_id, rev_rating, rev_text) VALUES
(3, 1, 10, 'Шедевр на все времена!'),
(3, 2, 8, 'После патчей игра стала отличной.'),
(4, 3, 10, 'Классика FPS.');

INSERT INTO Achievement (ach_game_id, ach_name, ach_description, ach_points) VALUES
(1, 'Lilac and Gooseberries', 'Найти Йеннифэр из Венгерберга', 15),
(1, 'Passed the Trial', 'Пройти игру на любой сложности', 50),
(2, 'The Fool', 'Стать наемником в Найт-Сити', 10);

INSERT INTO UserAchievement (uach_usr_id, uach_ach_id) VALUES
(3, 1),
(3, 2);

INSERT INTO PlaySession (ps_usr_id, ps_game_id, ps_started_at, ps_duration_sec, ps_device) VALUES
(3, 1, '2026-10-10 14:00:00', 7200, 'PC'),
(3, 2, '2026-10-11 18:30:00', 3600, 'PC'),
(4, 3, '2026-10-09 20:15:00', 1800, 'Steam Deck');