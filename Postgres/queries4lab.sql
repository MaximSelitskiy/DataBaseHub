SELECT usr_id, usr_login, usr_email, usr_created_at
FROM "User"
WHERE usr_role_id = 2
  AND usr_is_active = TRUE
  AND (usr_email NOT ILIKE '%@yahoo.com' AND usr_email NOT ILIKE '%@tempmail.com')
  AND usr_created_at >= '2020-01-01';

SELECT game_id, game_title, game_price, game_release_date
FROM Game
WHERE game_price > (SELECT AVG(game_price) FROM Game)
ORDER BY game_price DESC;

SELECT usr_id, usr_login, usr_email
FROM "User"
WHERE usr_id IN (
    SELECT rev_usr_id
    FROM Review
    WHERE rev_rating = 10
);

SELECT usr_id, usr_login, usr_email
FROM "User"
JOIN Review r ON r.rev_usr_id = usr_id
WHERE r.rev_rating = 10;

SELECT u.usr_login,total_stat.total_hours,total_stat.sessions_count
FROM "User" u
JOIN (
    SELECT 
        ps_usr_id, 
        ROUND(SUM(ps_duration_sec)::NUMERIC / 3600, 2) AS total_hours,
        COUNT(ps_id) AS sessions_count
    FROM PlaySession
    GROUP BY ps_usr_id
) total_stat ON u.usr_id = total_stat.ps_usr_id
WHERE total_stat.total_hours > 1.0;

CREATE OR REPLACE VIEW v_detailed_purchases AS
SELECT 
    p.pur_id,
    u.usr_login,
    g.game_title,
    s.std_name AS studio_name,
    p.pur_amount,
    p.pur_payment_method,
    p.pur_status,
    p.pur_created_at
FROM Purchase p
INNER JOIN "User" u ON p.pur_usr_id = u.usr_id
INNER JOIN Game g ON p.pur_game_id = g.game_id
INNER JOIN DeveloperStudio s ON g.game_std_id = s.std_id;

CREATE OR REPLACE VIEW v_game_extended_catalog AS
SELECT g.game_id,g.game_title,g.game_price,s.std_name AS studio_name,
    COUNT(DISTINCT d.dlc_id) AS dlc_count,
    COALESCE(ROUND(AVG(r.rev_rating), 2), 0.00) AS avg_rating
FROM Game g
JOIN DeveloperStudio s ON g.game_std_id = s.std_id
LEFT JOIN GameDLC d ON g.game_id = d.dlc_game_id
LEFT JOIN Review r ON g.game_id = r.rev_game_id
GROUP BY g.game_id, g.game_title, g.game_price, s.std_name;

SELECT c.cnt_name,c.cnt_code_iso,p.prf_display_name,u.usr_login
FROM UserProfile p
JOIN "User" u ON p.prf_usr_id = u.usr_id
RIGHT JOIN Country c ON p.prf_cnt_id = c.cnt_id;

SELECT u.usr_id,u.usr_login,sm.stm_role,ds.std_name AS studio_name
FROM "User" u
FULL OUTER JOIN StudioMember sm ON u.usr_id = sm.stm_usr_id
FULL OUTER JOIN DeveloperStudio ds ON sm.stm_std_id = ds.std_id;

SELECT g.game_title,d.ps_device AS target_platform
FROM Game g
CROSS JOIN (
    SELECT DISTINCT ps_device FROM PlaySession
) d
ORDER BY g.game_title, d.ps_device;

SELECT s.std_name, g1.game_title AS game_first,g2.game_title AS game_second
FROM Game g1
JOIN Game g2 ON g1.game_std_id = g2.game_std_id AND g1.game_id < g2.game_id
JOIN DeveloperStudio s ON g1.game_std_id = s.std_id;

SELECT 
    s.std_name,
    COUNT(p.pur_id) AS total_sales_count,
    COALESCE(SUM(p.pur_amount), 0.00) AS total_revenue,
    COALESCE(ROUND(AVG(p.pur_amount), 2), 0.00) AS avg_purchase_amount,
    COALESCE(MAX(p.pur_amount), 0.00) AS max_purchase_amount
FROM DeveloperStudio s
JOIN Game g ON s.std_id = g.game_std_id
LEFT JOIN Purchase p ON g.game_id = p.pur_game_id
GROUP BY s.std_id, s.std_name;

SELECT u.usr_id,u.usr_login,COUNT(p.pur_id) AS purchases_count,SUM(p.pur_amount) AS total_spent
FROM "User" u
JOIN Purchase p ON u.usr_id = p.pur_usr_id
GROUP BY u.usr_id, u.usr_login
HAVING COUNT(p.pur_id) > 1 AND SUM(p.pur_amount) > 30.00;

SELECT s.std_name,g.game_title,g.game_price,
    ROW_NUMBER() OVER (PARTITION BY g.game_std_id ORDER BY g.game_price DESC) AS price_row_num,
    DENSE_RANK() OVER (PARTITION BY g.game_std_id ORDER BY g.game_price DESC) AS price_rank
FROM Game g
JOIN DeveloperStudio s ON g.game_std_id = s.std_id;

SELECT p.pur_id,u.usr_login,g.game_title,p.pur_amount,p.pur_created_at,
    SUM(p.pur_amount) OVER (
        PARTITION BY p.pur_usr_id 
        ORDER BY p.pur_created_at 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_total_spent
FROM Purchase p
JOIN "User" u ON p.pur_usr_id = u.usr_id
JOIN Game g ON p.pur_game_id = g.game_id;

SELECT game_id AS item_id,game_title AS item_title,'BASE_GAME' AS item_type,game_price AS price,game_release_date AS release_date
FROM Game
UNION ALL
SELECT 
    dlc_id AS item_id,
    dlc_title AS item_title,
    'DLC' AS item_type,
    dlc_price AS price,
    dlc_release_date AS release_date
FROM GameDLC
ORDER BY price DESC;


SELECT s.std_id, s.std_name, s.std_website
FROM DeveloperStudio s
WHERE EXISTS (
    SELECT 1 
    FROM Game g 
    WHERE g.game_std_id = s.std_id 
      AND g.game_price >= 50.00
);

SELECT u.usr_id, u.usr_login, u.usr_email
FROM "User" u
WHERE NOT EXISTS (
    SELECT 1 
    FROM Purchase p 
    WHERE p.pur_usr_id = u.usr_id
);

EXPLAIN ANALYZE
SELECT 
    u.usr_login, 
    p.pur_amount, 
    p.pur_payment_method
FROM Purchase p
JOIN "User" u ON p.pur_usr_id = u.usr_id
WHERE p.pur_amount > 20.00;

CALL sp_apply_studio_discount(1, 20.00);
SELECT game_title, game_price FROM Game WHERE game_std_id = 1;