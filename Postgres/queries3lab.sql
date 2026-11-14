SELECT usr_id, usr_login, usr_email, usr_created_at
FROM "User"
WHERE usr_is_active = TRUE
ORDER BY usr_created_at DESC;

SELECT game_id, game_title, game_price, game_release_date
FROM Game
WHERE game_price BETWEEN 10.00 AND 60.00
  AND game_title ILIKE '%Witcher%';

SELECT rev_id, rev_usr_id, rev_game_id, rev_rating, rev_text
FROM Review
WHERE rev_rating >= 8;

SELECT game_title, game_price
FROM Game
ORDER BY game_price DESC
LIMIT 2 OFFSET 0;

UPDATE Game
SET game_price = 19.99
WHERE game_id = 1;

UPDATE UserProfile
SET prf_display_name = 'Дмитрий (ProGamer)',
    prf_updated_at = CURRENT_TIMESTAMP
WHERE prf_usr_id = 3;

SELECT pur_id, pur_game_id, pur_amount, pur_created_at
FROM Purchase
WHERE pur_usr_id = 3 AND pur_payment_method = 'CARD';

DELETE FROM ActionLog
WHERE log_id = 1;

SELECT game_title, game_release_date
FROM Game
WHERE game_release_date >= '2020-01-01';

SELECT u.usr_login, g.game_title, p.pur_amount, p.pur_created_at
FROM Purchase p
JOIN "User" u ON p.pur_usr_id = u.usr_id
JOIN Game g ON p.pur_game_id = g.game_id;

SELECT role_name
FROM Role;

SELECT game_title
FROM Game
WHERE game_id > -1;
