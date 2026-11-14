DROP TABLE IF EXISTS PlaySession CASCADE;
DROP TABLE IF EXISTS UserAchievement CASCADE;
DROP TABLE IF EXISTS Achievement CASCADE;
DROP TABLE IF EXISTS Review CASCADE;
DROP TABLE IF EXISTS Purchase CASCADE;
DROP TABLE IF EXISTS GameDLC CASCADE;
DROP TABLE IF EXISTS GameGenre CASCADE;
DROP TABLE IF EXISTS Game CASCADE;
DROP TABLE IF EXISTS Genre CASCADE;
DROP TABLE IF EXISTS StudioMember CASCADE;
DROP TABLE IF EXISTS DeveloperStudio CASCADE;
DROP TABLE IF EXISTS ActionLog CASCADE;
DROP TABLE IF EXISTS UserProfile CASCADE;
DROP TABLE IF EXISTS "User" CASCADE;
DROP TABLE IF EXISTS Country CASCADE;
DROP TABLE IF EXISTS Role CASCADE;

CREATE TABLE Role (
    role_id SERIAL PRIMARY KEY,
    role_name VARCHAR(50) NOT NULL UNIQUE,
    role_description VARCHAR(250)
);

CREATE TABLE Country (
    cnt_id SERIAL PRIMARY KEY,
    cnt_name VARCHAR(100) NOT NULL UNIQUE,
    cnt_code_iso VARCHAR(3) NOT NULL UNIQUE
);

CREATE TABLE "User" (
    usr_id SERIAL PRIMARY KEY,
    usr_role_id INT NOT NULL REFERENCES Role(role_id) ON DELETE RESTRICT,
    usr_login VARCHAR(50) NOT NULL UNIQUE,
    usr_email VARCHAR(100) NOT NULL UNIQUE,
    usr_password_hash VARCHAR(255) NOT NULL,
    usr_is_active BOOLEAN NOT NULL DEFAULT TRUE,
    usr_created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE UserProfile (
    prf_usr_id INT PRIMARY KEY REFERENCES "User"(usr_id) ON DELETE CASCADE,
    prf_cnt_id INT REFERENCES Country(cnt_id) ON DELETE SET NULL,
    prf_display_name VARCHAR(100) NOT NULL,
    prf_avatar_url VARCHAR(255),
    prf_birth_date DATE,
    prf_updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ActionLog (
    log_id BIGSERIAL PRIMARY KEY,
    log_usr_id INT NOT NULL REFERENCES "User"(usr_id) ON DELETE CASCADE,
    log_action VARCHAR(100) NOT NULL,
    log_ip_address VARCHAR(45) NOT NULL,
    log_description VARCHAR(500),
    log_timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE DeveloperStudio (
    std_id SERIAL PRIMARY KEY,
    std_cnt_id INT REFERENCES Country(cnt_id) ON DELETE SET NULL,
    std_name VARCHAR(100) NOT NULL UNIQUE,
    std_founded_at DATE,
    std_website VARCHAR(255)
);

CREATE TABLE StudioMember (
    stm_usr_id INT REFERENCES "User"(usr_id) ON DELETE CASCADE,
    stm_std_id INT REFERENCES DeveloperStudio(std_id) ON DELETE CASCADE,
    stm_role VARCHAR(50) NOT NULL,
    stm_joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (stm_usr_id, stm_std_id)
);

CREATE TABLE Genre (
    gnr_id SERIAL PRIMARY KEY,
    gnr_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE Game (
    game_id SERIAL PRIMARY KEY,
    game_std_id INT NOT NULL REFERENCES DeveloperStudio(std_id) ON DELETE RESTRICT,
    game_title VARCHAR(150) NOT NULL,
    game_price NUMERIC(10, 2) NOT NULL CHECK (game_price >= 0),
    game_release_date DATE NOT NULL
);

CREATE TABLE GameGenre (
    gg_game_id INT REFERENCES Game(game_id) ON DELETE CASCADE,
    gg_gnr_id INT REFERENCES Genre(gnr_id) ON DELETE CASCADE,
    PRIMARY KEY (gg_game_id, gg_gnr_id)
);

CREATE TABLE GameDLC (
    dlc_id SERIAL PRIMARY KEY,
    dlc_game_id INT NOT NULL REFERENCES Game(game_id) ON DELETE CASCADE,
    dlc_title VARCHAR(150) NOT NULL,
    dlc_price NUMERIC(10, 2) NOT NULL CHECK (dlc_price >= 0),
    dlc_release_date DATE NOT NULL
);

CREATE TABLE Purchase (
    pur_id BIGSERIAL PRIMARY KEY,
    pur_usr_id INT NOT NULL REFERENCES "User"(usr_id) ON DELETE RESTRICT,
    pur_game_id INT NOT NULL REFERENCES Game(game_id) ON DELETE RESTRICT,
    pur_amount NUMERIC(10, 2) NOT NULL CHECK (pur_amount >= 0),
    pur_payment_method VARCHAR(50) NOT NULL,
    pur_status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED',
    pur_created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE Review (
    rev_id SERIAL PRIMARY KEY,
    rev_usr_id INT NOT NULL REFERENCES "User"(usr_id) ON DELETE CASCADE,
    rev_game_id INT NOT NULL REFERENCES Game(game_id) ON DELETE CASCADE,
    rev_rating INT NOT NULL CHECK (rev_rating BETWEEN 1 AND 10),
    rev_text TEXT,
    rev_created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE Achievement (
    ach_id SERIAL PRIMARY KEY,
    ach_game_id INT NOT NULL REFERENCES Game(game_id) ON DELETE CASCADE,
    ach_name VARCHAR(100) NOT NULL,
    ach_description VARCHAR(250),
    ach_points INT NOT NULL CHECK (ach_points > 0)
);

CREATE TABLE UserAchievement (
    uach_usr_id INT REFERENCES "User"(usr_id) ON DELETE CASCADE,
    uach_ach_id INT REFERENCES Achievement(ach_id) ON DELETE CASCADE,
    uach_unlock_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (uach_usr_id, uach_ach_id)
);

CREATE TABLE PlaySession (
    ps_id BIGSERIAL PRIMARY KEY,
    ps_usr_id INT NOT NULL REFERENCES "User"(usr_id) ON DELETE CASCADE,
    ps_game_id INT NOT NULL REFERENCES Game(game_id) ON DELETE CASCADE,
    ps_started_at TIMESTAMP NOT NULL,
    ps_duration_sec INT NOT NULL CHECK (ps_duration_sec > 0),
    ps_device VARCHAR(50) NOT NULL
);

CREATE INDEX idx_user_role ON "User"(usr_role_id);
CREATE INDEX idx_action_log_usr ON ActionLog(log_usr_id);
CREATE INDEX idx_game_std ON Game(game_std_id);
CREATE INDEX idx_purchase_usr ON Purchase(pur_usr_id);
CREATE INDEX idx_purchase_game ON Purchase(pur_game_id);
CREATE INDEX idx_review_game ON Review(rev_game_id);
CREATE INDEX idx_play_session_usr_game ON PlaySession(ps_usr_id, ps_game_id);