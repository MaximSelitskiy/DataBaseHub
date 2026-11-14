-- SELECT game_title, game_price
-- FROM Game
-- WHERE game_price < (SELECT AVG(game_price) FROM Game)
-- ORDER BY game_price;

-- SELECT usr_email, usr_login
-- FROM "User"
-- WHERE usr_role_id = 3
--     AND usr_is_active = TRUE
--     AND (usr_email NOT ILIKE '@gmail.com');

-- SELECT usr_login
-- FROM "User"
-- WHERE usr_id IN (
--     SELECT rev_usr_id
--     FROM Review
--     WHERE rev_rating = 2 
-- );

-- SELECT u.usr_login, g.game_title, std.std_name
-- FROM Purchase p
-- INNER JOIN "User" u ON p.pur_usr_id = u.usr_id
-- INNER JOIN Game g ON p.pur_game_id = g.game_id
-- INNER JOIN DeveloperStudio std ON g.game_std_id = std.std_id;

SELECT usr_id, usr_login, usr_email
FROM "User"
JOIN Review r ON r.rev_usr_id = usr_id
WHERE rev_rating = 10;

SELECT 
    g1.game_id, 
    g1.game_title, 
    g1.game_price, 
    g1.game_release_date
FROM Game g1
CROSS JOIN Game g2
GROUP BY 
    g1.game_id, 
    g1.game_title, 
    g1.game_price, 
    g1.game_release_date
HAVING g1.game_price > AVG(g2.game_price)
ORDER BY g1.game_price DESC;

SELECT DISTINCT 
    u.usr_id, 
    u.usr_login, 
    u.usr_email
FROM "User" u
JOIN Review r ON u.usr_id = r.rev_usr_id
WHERE r.rev_rating = 10;

SELECT 
    u.usr_login,
    ROUND(SUM(ps.ps_duration_sec)::NUMERIC / 3600, 2) AS total_hours,
    COUNT(ps.ps_id) AS sessions_count
FROM "User" u
JOIN PlaySession ps ON u.usr_id = ps.ps_usr_id
GROUP BY u.usr_id, u.usr_login
HAVING ROUND(SUM(ps.ps_duration_sec)::NUMERIC / 3600, 2) > 1.0;

SELECT DISTINCT 
    g.game_title,
    ps.ps_device AS target_platform
FROM Game g
CROSS JOIN PlaySession ps
ORDER BY g.game_title, target_platform;


SELECT DISTINCT 
    s.std_id, 
    s.std_name, 
    s.std_website
FROM DeveloperStudio s
JOIN Game g ON s.std_id = g.game_std_id
WHERE g.game_price >= 50.00;

SELECT 
    u.usr_id, 
    u.usr_login, 
    u.usr_email
FROM "User" u
LEFT JOIN Purchase p ON u.usr_id = p.pur_usr_id
WHERE p.pur_id IS NULL;