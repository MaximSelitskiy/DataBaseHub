CREATE OR REPLACE FUNCTION fn_validate_and_price_purchase()
RETURNS TRIGGER AS $$
DECLARE
    v_is_active BOOLEAN;
    v_actual_price NUMERIC(10, 2);
BEGIN
    SELECT usr_is_active INTO v_is_active
    FROM "User"
    WHERE usr_id = NEW.pur_usr_id;
    IF NOT FOUND OR v_is_active = FALSE THEN
        RAISE EXCEPTION 'Пользователь ID % не найден или заблокирован. Покупка невозможна.', NEW.pur_usr_id;
    END IF;
    IF NEW.pur_amount IS NULL OR NEW.pur_amount = 0 THEN
        SELECT game_price INTO v_actual_price
        FROM Game
        WHERE game_id = NEW.pur_game_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Игра ID % не существует.', NEW.pur_game_id;
        END IF;

        NEW.pur_amount := v_actual_price;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_purchase_before_insert ON Purchase;
CREATE TRIGGER trg_purchase_before_insert
BEFORE INSERT ON Purchase
FOR EACH ROW
EXECUTE FUNCTION fn_validate_and_price_purchase();


CREATE OR REPLACE FUNCTION fn_verify_review_eligibility()
RETURNS TRIGGER AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 
        FROM Purchase 
        WHERE pur_usr_id = NEW.rev_usr_id 
          AND pur_game_id = NEW.rev_game_id 
          AND pur_status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'Нельзя оставить отзыв на игру ID %, так как она не была куплена пользователем ID %.', 
            NEW.rev_game_id, NEW.rev_usr_id;
    END IF;

    IF EXISTS (
        SELECT 1 
        FROM Review 
        WHERE rev_usr_id = NEW.rev_usr_id 
          AND rev_game_id = NEW.rev_game_id
    ) THEN
        RAISE EXCEPTION 'Пользователь ID % уже оставлял отзыв на игру ID %.', 
            NEW.rev_usr_id, NEW.rev_game_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_review_before_insert ON Review;
CREATE TRIGGER trg_review_before_insert
BEFORE INSERT ON Review
FOR EACH ROW
EXECUTE FUNCTION fn_verify_review_eligibility();


CREATE OR REPLACE FUNCTION fn_auto_unlock_starter_achievement()
RETURNS TRIGGER AS $$
DECLARE
    v_starter_ach_id INT;
BEGIN
    SELECT ach_id INTO v_starter_ach_id
    FROM Achievement
    WHERE ach_game_id = NEW.ps_game_id
    ORDER BY ach_points ASC, ach_id ASC
    LIMIT 1;

    IF v_starter_ach_id IS NOT NULL THEN
        INSERT INTO UserAchievement (uach_usr_id, uach_ach_id)
        VALUES (NEW.ps_usr_id, v_starter_ach_id)
        ON CONFLICT (uach_usr_id, uach_ach_id) DO NOTHING;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_playsession_after_insert ON PlaySession;
CREATE TRIGGER trg_playsession_after_insert
AFTER INSERT ON PlaySession
FOR EACH ROW
EXECUTE FUNCTION fn_auto_unlock_starter_achievement();


CREATE OR REPLACE FUNCTION fn_update_profile_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.prf_updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_userprofile_before_update ON UserProfile;
CREATE TRIGGER trg_userprofile_before_update
BEFORE UPDATE ON UserProfile
FOR EACH ROW
EXECUTE FUNCTION fn_update_profile_timestamp();


CREATE OR REPLACE FUNCTION fn_log_purchase_action()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO ActionLog (log_usr_id, log_action, log_ip_address, log_description)
    VALUES (
        NEW.pur_usr_id,
        'PURCHASE',
        '127.0.0.1',
        FORMAT('Транзакция #%s: покупка игры ID %s на сумму %s (метод: %s)', 
               NEW.pur_id, NEW.pur_game_id, NEW.pur_amount, NEW.pur_payment_method)
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_purchase_after_insert_log ON Purchase;
CREATE TRIGGER trg_purchase_after_insert_log
AFTER INSERT ON Purchase
FOR EACH ROW
EXECUTE FUNCTION fn_log_purchase_action();




CREATE OR REPLACE PROCEDURE sp_register_user(
    p_login VARCHAR(50),
    p_email VARCHAR(100),
    p_password_hash VARCHAR(255),
    p_display_name VARCHAR(100),
    p_cnt_id INT DEFAULT NULL,
    p_ip_address VARCHAR(45) DEFAULT '0.0.0.0'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_player_role_id INT;
    v_new_usr_id INT;
BEGIN
    SELECT role_id INTO v_player_role_id FROM Role WHERE role_name = 'PLAYER';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Роль PLAYER не найдена в справочнике Role.';
    END IF;

    INSERT INTO "User" (usr_role_id, usr_login, usr_email, usr_password_hash)
    VALUES (v_player_role_id, p_login, p_email, p_password_hash)
    RETURNING usr_id INTO v_new_usr_id;

    INSERT INTO UserProfile (prf_usr_id, prf_cnt_id, prf_display_name)
    VALUES (v_new_usr_id, p_cnt_id, p_display_name);

    INSERT INTO ActionLog (log_usr_id, log_action, log_ip_address, log_description)
    VALUES (v_new_usr_id, 'REGISTER', p_ip_address, 'Регистрация нового игрока в системе');
END;
$$;


CREATE OR REPLACE PROCEDURE sp_buy_game(
    p_usr_id INT,
    p_game_id INT,
    p_payment_method VARCHAR(50)
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM Purchase 
        WHERE pur_usr_id = p_usr_id 
          AND pur_game_id = p_game_id 
          AND pur_status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'Пользователь ID % уже владеет игрой ID %.', p_usr_id, p_game_id;
    END IF;

    INSERT INTO Purchase (pur_usr_id, pur_game_id, pur_amount, pur_payment_method)
    VALUES (p_usr_id, p_game_id, 0, p_payment_method);
END;
$$;


CREATE OR REPLACE PROCEDURE sp_refund_purchase(
    p_pur_id BIGINT,
    p_reason VARCHAR(250) DEFAULT 'Возврат по запросу пользователя'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_usr_id INT;
    v_game_id INT;
    v_status VARCHAR(20);
BEGIN
    SELECT pur_usr_id, pur_game_id, pur_status 
    INTO v_usr_id, v_game_id, v_status
    FROM Purchase
    WHERE pur_id = p_pur_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Транзакция #% не найдена.', p_pur_id;
    END IF;

    IF v_status = 'REFUNDED' THEN
        RAISE EXCEPTION 'Покупка #% уже была возвращена ранее.', p_pur_id;
    END IF;

    UPDATE Purchase
    SET pur_status = 'REFUNDED'
    WHERE pur_id = p_pur_id;

    DELETE FROM Review
    WHERE rev_usr_id = v_usr_id AND rev_game_id = v_game_id;

    INSERT INTO ActionLog (log_usr_id, log_action, log_ip_address, log_description)
    VALUES (v_usr_id, 'REFUND', '127.0.0.1', FORMAT('Возврат по чеку #%s. Причина: %s', p_pur_id, p_reason));
END;
$$;


CREATE OR REPLACE PROCEDURE sp_apply_studio_discount(
    p_std_id INT,
    p_discount_percent NUMERIC(5, 2),
    p_released_before DATE DEFAULT CURRENT_DATE
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_discount_percent <= 0 OR p_discount_percent >= 100 THEN
        RAISE EXCEPTION 'Процент скидки должен быть строго между 0 и 100.';
    END IF;

    UPDATE Game
    SET game_price = ROUND(game_price * (1 - p_discount_percent / 100.0), 2)
    WHERE game_std_id = p_std_id
      AND game_release_date <= p_released_before
      AND game_price > 0;
END;
$$;


CALL sp_register_user('new_hero', 'hero@mail.com', '$2a$12$hash...', 'Артем Новичок', 1, '192.168.1.55');
SELECT * FROM "User" WHERE usr_login = 'new_hero';
SELECT * FROM UserProfile WHERE prf_display_name = 'Артем Новичок';

CALL sp_buy_game(5, 3, 'CARD');
SELECT * FROM Purchase WHERE pur_usr_id = 5;
SELECT * FROM ActionLog WHERE log_usr_id = 5;

INSERT INTO Review (rev_usr_id, rev_game_id, rev_rating, rev_text) VALUES (5, 1, 9, 'Отличная игра!');

INSERT INTO PlaySession (ps_usr_id, ps_game_id, ps_started_at, ps_duration_sec, ps_device)
VALUES (4, 2, CURRENT_TIMESTAMP, 1200, 'PC');
SELECT * FROM UserAchievement WHERE uach_usr_id = 4;

CALL sp_refund_purchase(4, 'Не подошли системные требования');
SELECT * FROM Purchase WHERE pur_id = 4;


