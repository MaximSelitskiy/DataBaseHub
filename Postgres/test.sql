CREATE TEMP TABLE trigger_demo_log (
    id SERIAL,
    level_type TEXT,
    info TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE FUNCTION fn_demo_trigger_level()
RETURNS TRIGGER AS $$ BEGIN IF TG_LEVEL = 'ROW' THEN INSERT INTO trigger_demo_log(level_type, info) VALUES ('FOR EACH ROW', FORMAT('Изменена игра "\%s": цена \%s -> \%s', NEW.game_title, OLD.game_price, NEW.game_price)); ELSE INSERT INTO trigger_demo_log(level_type, info) VALUES ('FOR EACH STATEMENT', 'Выполнен массовый запрос UPDATE на таблице Game'); END IF; RETURN NEW; END; $$ LANGUAGE plpgsql;

CREATE TRIGGER trg_demo_row
AFTER UPDATE ON Game
FOR EACH ROW EXECUTE FUNCTION fn_demo_trigger_level();

CREATE TRIGGER trg_demo_stmt
AFTER UPDATE ON Game
FOR EACH STATEMENT EXECUTE FUNCTION fn_demo_trigger_level();

CALL sp_apply_studio_discount(1, 10);
SELECT * FROM trigger_demo_log;