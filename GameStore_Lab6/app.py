import os
from functools import wraps
from flask import (
    Flask,
    render_template,
    request,
    redirect,
    url_for,
    session,
    flash,
)
from werkzeug.security import generate_password_hash, check_password_hash
import psycopg2
from dotenv import load_dotenv
from db import query_all, query_one, execute, log_action

load_dotenv()

app = Flask(__name__)
app.secret_key = os.getenv("SECRET_KEY", "super_secret_lab6_key")


# ============================================================================
# ВСПОМОГАТЕЛЬНЫЕ ДЕКОРАТОРЫ (RBAC)
# ============================================================================

def login_required(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        if "user_id" not in session:
            flash("Необходимо войти в систему.", "warning")
            return redirect(url_for("login"))
        return f(*args, **kwargs)
    return decorated


def role_required(*roles):
    def decorator(f):
        @wraps(f)
        def decorated(*args, **kwargs):
            if "user_id" not in session:
                flash("Необходимо войти в систему.", "warning")
                return redirect(url_for("login"))
            if session.get("role_name") not in roles:
                flash("Недостаточно прав для выполнения этого действия.", "danger")
                return redirect(url_for("catalog"))
            return f(*args, **kwargs)
        return decorated
    return decorator


@app.context_processor
def inject_user():
    return {
        "current_user": {
            "id": session.get("user_id"),
            "login": session.get("usr_login"),
            "role": session.get("role_name", "GUEST"),
        }
    }


# ============================================================================
# 1. КАТАЛОГ ИГР И ДЕТАЛЬНАЯ КАРТОЧКА (Доступно всем, включая Гостя)
# ============================================================================

@app.route("/")
def catalog():
    search = request.args.get("q", "").strip()
    genre_id = request.args.get("genre_id", "").strip()
    min_price = request.args.get("min_price", "").strip()
    max_price = request.args.get("max_price", "").strip()
    sort = request.args.get("sort", "rating_desc")

    # Используем представление v_game_extended_catalog из ЛР 4
    sql = """
        SELECT DISTINCT v.*
        FROM v_game_extended_catalog v
        LEFT JOIN GameGenre gg ON v.game_id = gg.gg_game_id
        WHERE 1=1
    """
    params = []

    if search:
        sql += " AND v.game_title ILIKE %s"
        params.append(f"%{search}%")
    if genre_id.isdigit():
        sql += " AND gg.gg_gnr_id = %s"
        params.append(int(genre_id))
    if min_price:
        sql += " AND v.game_price >= %s"
        params.append(float(min_price))
    if max_price:
        sql += " AND v.game_price <= %s"
        params.append(float(max_price))

    order_map = {
        "rating_desc": "v.avg_rating DESC, v.game_title ASC",
        "price_asc": "v.game_price ASC",
        "price_desc": "v.game_price DESC",
        "newest": "v.game_release_date DESC",
    }
    sql += f" ORDER BY {order_map.get(sort, 'v.avg_rating DESC')}"

    games = query_all(sql, params)
    genres = query_all("SELECT gnr_id, gnr_name FROM Genre ORDER BY gnr_name")

    # Получаем жанры для каждой игры
    game_genres = query_all(
        """
        SELECT gg.gg_game_id, g.gnr_name
        FROM GameGenre gg
        JOIN Genre g ON gg.gg_gnr_id = g.gnr_id
        """
    )
    genres_by_game = {}
    for row in game_genres:
        genres_by_game.setdefault(row["gg_game_id"], []).append(row["gnr_name"])

    return render_template(
        "catalog.html",
        games=games,
        genres=genres,
        genres_by_game=genres_by_game,
        filters={"q": search, "genre_id": genre_id, "min_price": min_price, "max_price": max_price, "sort": sort},
    )


@app.route("/game/<int:game_id>")
def game_detail(game_id):
    game = query_one(
        "SELECT * FROM v_game_extended_catalog WHERE game_id = %s",
        (game_id,),
    )
    if not game:
        flash("Игра не найдена.", "danger")
        return redirect(url_for("catalog"))

    genres = query_all(
        """
        SELECT g.gnr_name
        FROM Genre g
        JOIN GameGenre gg ON g.gnr_id = gg.gg_gnr_id
        WHERE gg.gg_game_id = %s
        """,
        (game_id,),
    )
    dlcs = query_all(
        "SELECT * FROM GameDLC WHERE dlc_game_id = %s ORDER BY dlc_release_date",
        (game_id,),
    )
    achievements = query_all(
        "SELECT * FROM Achievement WHERE ach_game_id = %s ORDER BY ach_points ASC",
        (game_id,),
    )
    reviews = query_all(
        """
        SELECT r.rev_id, r.rev_rating, r.rev_text, r.rev_created_at,
               u.usr_login, COALESCE(up.prf_display_name, u.usr_login) AS display_name
        FROM Review r
        JOIN "User" u ON r.rev_usr_id = u.usr_id
        LEFT JOIN UserProfile up ON u.usr_id = up.prf_usr_id
        WHERE r.rev_game_id = %s
        ORDER BY r.rev_created_at DESC
        """,
        (game_id,),
    )

    owns_game = False
    if "user_id" in session:
        owned = query_one(
            """
            SELECT 1 FROM Purchase
            WHERE pur_usr_id = %s AND pur_game_id = %s AND pur_status = 'COMPLETED'
            """,
            (session["user_id"], game_id),
        )
        owns_game = owned is not None

    return render_template(
        "game_detail.html",
        game=game,
        genres=genres,
        dlcs=dlcs,
        achievements=achievements,
        reviews=reviews,
        owns_game=owns_game,
    )


# ============================================================================
# 2. АВТОРИЗАЦИЯ И РЕГИСТРАЦИЯ
# ============================================================================

@app.route("/register", methods=["GET", "POST"])
def register():
    countries = query_all("SELECT cnt_id, cnt_name FROM Country ORDER BY cnt_name")
    if request.method == "POST":
        login_val = request.form.get("login", "").strip()
        email = request.form.get("email", "").strip()
        password = request.form.get("password", "")
        display_name = request.form.get("display_name", "").strip() or login_val
        cnt_id = request.form.get("cnt_id") or None
        cnt_id = int(cnt_id) if cnt_id and cnt_id.isdigit() else None

        if not login_val or not email or not password:
            flash("Заполните логин, email и пароль.", "danger")
            return render_template("register.html", countries=countries)

        pw_hash = generate_password_hash(password)
        try:
            # Вызов хранимой процедуры sp_register_user из ЛР 5
            execute(
                "CALL sp_register_user(%s, %s, %s, %s, %s, %s)",
                (login_val, email, pw_hash, display_name, cnt_id, request.remote_addr or "127.0.0.1"),
            )
            flash("Регистрация прошла успешно! Теперь войдите в систему.", "success")
            return redirect(url_for("login"))
        except psycopg2.Error as e:
            flash(f"Ошибка регистрации: {e.pgerror or str(e)}", "danger")

    return render_template("register.html", countries=countries)


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        identifier = request.form.get("identifier", "").strip()
        password = request.form.get("password", "")

        user = query_one(
            """
            SELECT u.usr_id, u.usr_login, u.usr_email, u.usr_password_hash,
                   u.usr_is_active, r.role_name
            FROM "User" u
            JOIN Role r ON u.usr_role_id = r.role_id
            WHERE u.usr_login = %s OR u.usr_email = %s
            """,
            (identifier, identifier),
        )

        if not user:
            flash("Пользователь не найден.", "danger")
            return render_template("login.html")

        if not user["usr_is_active"]:
            flash("Учетная запись заблокирована администратором.", "danger")
            return render_template("login.html")

        # Поддержка как реальных хэшей werkzeug, так и демо-аккаунтов из seed.sql (пароль: demo123)
        is_demo_seed = user["usr_password_hash"].startswith("$2a$12$") and password == "demo123"
        is_valid_hash = (not user["usr_password_hash"].startswith("$2a$12$")) and check_password_hash(
            user["usr_password_hash"], password
        )

        if not (is_demo_seed or is_valid_hash):
            flash("Неверный пароль.", "danger")
            return render_template("login.html")

        session["user_id"] = user["usr_id"]
        session["usr_login"] = user["usr_login"]
        session["role_name"] = user["role_name"]

        log_action(user["usr_id"], "LOGIN", request.remote_addr, f"Вход в систему ({user['role_name']})")
        flash(f"Добро пожаловать, {user['usr_login']}!", "success")
        return redirect(url_for("catalog"))

    return render_template("login.html")


@app.route("/logout")
def logout():
    if "user_id" in session:
        log_action(session["user_id"], "LOGOUT", request.remote_addr, "Выход из системы")
    session.clear()
    flash("Вы вышли из системы.", "info")
    return redirect(url_for("catalog"))


# ============================================================================
# 3. ПОКУПКА, ВОЗВРАТ, ОТЗЫВЫ, ИГРОВЫЕ СЕССИИ, ПРОФИЛЬ (PLAYER+)
# ============================================================================

@app.route("/game/<int:game_id>/buy", methods=["POST"])
@login_required
def buy_game(game_id):
    payment_method = request.form.get("payment_method", "CARD")
    try:
        # Вызов хранимой процедуры sp_buy_game (ЛР 5) -> сработают триггеры цены и ActionLog
        execute("CALL sp_buy_game(%s, %s, %s)", (session["user_id"], game_id, payment_method))
        flash("Игра успешно куплена и добавлена в библиотеку!", "success")
    except psycopg2.Error as e:
        flash(f"Ошибка покупки: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("game_detail", game_id=game_id))


@app.route("/purchase/<int:pur_id>/refund", methods=["POST"])
@login_required
def refund_purchase(pur_id):
    reason = request.form.get("reason", "Возврат по запросу пользователя").strip()
    # Проверяем, что чек принадлежит текущему пользователю или это админ
    purchase = query_one("SELECT pur_usr_id FROM Purchase WHERE pur_id = %s", (pur_id,))
    if not purchase or (purchase["pur_usr_id"] != session["user_id"] and session["role_name"] != "ADMIN"):
        flash("Нет доступа к этой транзакции.", "danger")
        return redirect(url_for("library"))

    try:
        # Вызов хранимой процедуры sp_refund_purchase (ЛР 5)
        execute("CALL sp_refund_purchase(%s, %s)", (pur_id, reason))
        flash(f"Средства по чеку #{pur_id} возвращены.", "info")
    except psycopg2.Error as e:
        flash(f"Ошибка возврата: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("library"))


@app.route("/game/<int:game_id>/review", methods=["POST"])
@login_required
def add_review(game_id):
    rating = int(request.form.get("rating", 10))
    text = request.form.get("text", "").strip()
    try:
        # Триггер trg_review_before_insert проверит владение игрой и отсутствие дубля
        execute(
            """
            INSERT INTO Review (rev_usr_id, rev_game_id, rev_rating, rev_text)
            VALUES (%s, %s, %s, %s)
            """,
            (session["user_id"], game_id, rating, text),
        )
        log_action(session["user_id"], "REVIEW_ADD", request.remote_addr, f"Отзыв на игру ID {game_id} (оценка {rating})")
        flash("Отзыв опубликован!", "success")
    except psycopg2.Error as e:
        flash(f"Не удалось опубликовать отзыв: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("game_detail", game_id=game_id))


@app.route("/review/<int:rev_id>/delete", methods=["POST"])
@role_required("ADMIN")
def delete_review(rev_id):
    rev = query_one("SELECT rev_game_id FROM Review WHERE rev_id = %s", (rev_id,))
    if rev:
        execute("DELETE FROM Review WHERE rev_id = %s", (rev_id,))
        log_action(session["user_id"], "REVIEW_DELETE", request.remote_addr, f"Удален отзыв ID {rev_id}")
        flash("Отзыв удален модератором.", "info")
        return redirect(url_for("game_detail", game_id=rev["rev_game_id"]))
    return redirect(url_for("catalog"))


@app.route("/library")
@login_required
def library():
    purchases = query_all(
        """
        SELECT * FROM v_detailed_purchases
        WHERE usr_id = %s
        ORDER BY pur_created_at DESC
        """,
        (session["user_id"],),
    )
    sessions = query_all(
        """
        SELECT ps.ps_id, g.game_title, ps.ps_started_at, ps.ps_duration_sec, ps.ps_device
        FROM PlaySession ps
        JOIN Game g ON ps.ps_game_id = g.game_id
        WHERE ps.ps_usr_id = %s
        ORDER BY ps.ps_started_at DESC
        """,
        (session["user_id"],),
    )
    achievements = query_all(
        """
        SELECT g.game_title, a.ach_name, a.ach_description, a.ach_points, ua.uach_unlock_date
        FROM UserAchievement ua
        JOIN Achievement a ON ua.uach_ach_id = a.ach_id
        JOIN Game g ON a.ach_game_id = g.game_id
        WHERE ua.uach_usr_id = %s
        ORDER BY ua.uach_unlock_date DESC
        """,
        (session["user_id"],),
    )
    return render_template("library.html", purchases=purchases, sessions=sessions, achievements=achievements)


@app.route("/play/<int:game_id>", methods=["POST"])
@login_required
def start_play_session(game_id):
    duration_sec = int(request.form.get("duration_sec", 1800))
    device = request.form.get("device", "PC")
    try:
        # При вставке сработает триггер trg_playsession_after_insert (выдача стартового достижения)
        execute(
            """
            INSERT INTO PlaySession (ps_usr_id, ps_game_id, ps_started_at, ps_duration_sec, ps_device)
            VALUES (%s, %s, CURRENT_TIMESTAMP, %s, %s)
            """,
            (session["user_id"], game_id, duration_sec, device),
        )
        flash("Игровая сессия зафиксирована! Проверьте полученные достижения.", "success")
    except psycopg2.Error as e:
        flash(f"Ошибка: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("library"))


@app.route("/profile", methods=["GET", "POST"])
@login_required
def profile():
    countries = query_all("SELECT cnt_id, cnt_name FROM Country ORDER BY cnt_name")
    if request.method == "POST":
        display_name = request.form.get("display_name", "").strip()
        avatar_url = request.form.get("avatar_url", "").strip() or None
        birth_date = request.form.get("birth_date") or None
        cnt_id = request.form.get("cnt_id") or None
        cnt_id = int(cnt_id) if cnt_id and cnt_id.isdigit() else None

        # Триггер trg_userprofile_before_update автоматически обновит prf_updated_at
        execute(
            """
            UPDATE UserProfile
            SET prf_display_name = %s,
                prf_avatar_url = %s,
                prf_birth_date = %s,
                prf_cnt_id = %s
            WHERE prf_usr_id = %s
            """,
            (display_name, avatar_url, birth_date, cnt_id, session["user_id"]),
        )
        log_action(session["user_id"], "PROFILE_UPDATE", request.remote_addr, "Обновление профиля пользователя")
        flash("Профиль обновлен!", "success")
        return redirect(url_for("profile"))

    user_profile = query_one(
        """
        SELECT u.usr_id, u.usr_login, u.usr_email, u.usr_created_at, r.role_name,
               up.prf_display_name, up.prf_avatar_url, up.prf_birth_date,
               up.prf_cnt_id, up.prf_updated_at
        FROM "User" u
        JOIN Role r ON u.usr_role_id = r.role_id
        LEFT JOIN UserProfile up ON u.usr_id = up.prf_usr_id
        WHERE u.usr_id = %s
        """,
        (session["user_id"],),
    )
    return render_template("profile.html", profile=user_profile, countries=countries)


# ============================================================================
# 4. ПАНЕЛЬ РАЗРАБОТЧИКА (DEVELOPER / ADMIN)
# ============================================================================

@app.route("/developer", methods=["GET"])
@role_required("DEVELOPER", "ADMIN")
def developer_panel():
    studios = query_all("SELECT std_id, std_name, std_website FROM DeveloperStudio ORDER BY std_name")
    genres = query_all("SELECT gnr_id, gnr_name FROM Genre ORDER BY gnr_name")
    games = query_all(
        """
        SELECT g.game_id, g.game_title, g.game_price, g.game_release_date, s.std_name
        FROM Game g
        JOIN DeveloperStudio s ON g.game_std_id = s.std_id
        ORDER BY g.game_id DESC
        """
    )
    return render_template("developer.html", studios=studios, genres=genres, games=games)


@app.route("/developer/game/add", methods=["POST"])
@role_required("DEVELOPER", "ADMIN")
def add_game():
    std_id = int(request.form.get("std_id"))
    title = request.form.get("title", "").strip()
    price = float(request.form.get("price", 0))
    release_date = request.form.get("release_date")
    genre_ids = request.form.getlist("genre_ids")

    try:
        new_game = query_one(
            """
            INSERT INTO Game (game_std_id, game_title, game_price, game_release_date)
            VALUES (%s, %s, %s, %s)
            RETURNING game_id
            """,
            (std_id, title, price, release_date),
        )
        for gid in genre_ids:
            execute(
                "INSERT INTO GameGenre (gg_game_id, gg_gnr_id) VALUES (%s, %s)",
                (new_game["game_id"], int(gid)),
            )
        log_action(session["user_id"], "GAME_PUBLISH", request.remote_addr, f"Опубликована игра '{title}'")
        flash(f"Игра '{title}' опубликована!", "success")
    except psycopg2.Error as e:
        flash(f"Ошибка публикации игры: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("developer_panel"))


@app.route("/developer/dlc/add", methods=["POST"])
@role_required("DEVELOPER", "ADMIN")
def add_dlc():
    game_id = int(request.form.get("game_id"))
    title = request.form.get("title", "").strip()
    price = float(request.form.get("price", 0))
    release_date = request.form.get("release_date")
    try:
        execute(
            """
            INSERT INTO GameDLC (dlc_game_id, dlc_title, dlc_price, dlc_release_date)
            VALUES (%s, %s, %s, %s)
            """,
            (game_id, title, price, release_date),
        )
        flash(f"DLC '{title}' добавлено!", "success")
    except psycopg2.Error as e:
        flash(f"Ошибка добавления DLC: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("developer_panel"))


@app.route("/developer/discount", methods=["POST"])
@role_required("DEVELOPER", "ADMIN")
def apply_discount():
    std_id = int(request.form.get("std_id"))
    percent = float(request.form.get("percent", 10))
    try:
        # Вызов хранимой процедуры sp_apply_studio_discount из ЛР 5
        execute("CALL sp_apply_studio_discount(%s, %s)", (std_id, percent))
        log_action(session["user_id"], "STUDIO_DISCOUNT", request.remote_addr, f"Скидка {percent}% для студии ID {std_id}")
        flash(f"Скидка {percent}% применена к играм студии!", "success")
    except psycopg2.Error as e:
        flash(f"Ошибка применения скидки: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("developer_panel"))


# ============================================================================
# 5. АНАЛИТИКА (Запросы из ЛР 4: GROUP BY, HAVING, WINDOW, UNION ALL)
# ============================================================================

@app.route("/analytics")
@role_required("DEVELOPER", "ADMIN")
def analytics():
    # 1. Выручка по студиям (GROUP BY + агрегаты из ЛР 4)
    studio_revenue = query_all(
        """
        SELECT s.std_name,
               COUNT(p.pur_id) AS total_sales_count,
               COALESCE(SUM(p.pur_amount), 0.00) AS total_revenue,
               COALESCE(ROUND(AVG(p.pur_amount), 2), 0.00) AS avg_purchase_amount,
               COALESCE(MAX(p.pur_amount), 0.00) AS max_purchase_amount
        FROM DeveloperStudio s
        JOIN Game g ON s.std_id = g.game_std_id
        LEFT JOIN Purchase p ON g.game_id = p.pur_game_id AND p.pur_status = 'COMPLETED'
        GROUP BY s.std_id, s.std_name
        ORDER BY total_revenue DESC
        """
    )

    # 2. Активные игроки по игровым сессиям (подзапрос из ЛР 4)
    session_stats = query_all(
        """
        SELECT u.usr_login, total_stat.total_hours, total_stat.sessions_count
        FROM "User" u
        JOIN (
            SELECT ps_usr_id,
                   ROUND(SUM(ps_duration_sec)::NUMERIC / 3600, 2) AS total_hours,
                   COUNT(ps_id) AS sessions_count
            FROM PlaySession
            GROUP BY ps_usr_id
        ) total_stat ON u.usr_id = total_stat.ps_usr_id
        ORDER BY total_stat.total_hours DESC
        """
    )

    # 3. Накопительный итог трат по пользователям (оконная функция SUM() OVER из ЛР 4)
    running_totals = query_all(
        """
        SELECT p.pur_id, u.usr_login, g.game_title, p.pur_amount, p.pur_created_at,
               SUM(p.pur_amount) OVER (
                   PARTITION BY p.pur_usr_id
                   ORDER BY p.pur_created_at
                   ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
               ) AS running_total_spent
        FROM Purchase p
        JOIN "User" u ON p.pur_usr_id = u.usr_id
        JOIN Game g ON p.pur_game_id = g.game_id
        ORDER BY p.pur_created_at DESC
        """
    )

    # 4. Объединенный прайс-лист Игр и DLC (UNION ALL из ЛР 4)
    unified_catalog = query_all(
        """
        SELECT game_id AS item_id, game_title AS item_title, 'BASE_GAME' AS item_type,
               game_price AS price, game_release_date AS release_date
        FROM Game
        UNION ALL
        SELECT dlc_id AS item_id, dlc_title AS item_title, 'DLC' AS item_type,
               dlc_price AS price, dlc_release_date AS release_date
        FROM GameDLC
        ORDER BY price DESC
        """
    )

    return render_template(
        "analytics.html",
        studio_revenue=studio_revenue,
        session_stats=session_stats,
        running_totals=running_totals,
        unified_catalog=unified_catalog,
    )


# ============================================================================
# 6. АДМИН-ПАНЕЛЬ: CRUD ПОЛЬЗОВАТЕЛЕЙ И ЖУРНАЛ АУДИТА (ADMIN)
# ============================================================================

@app.route("/admin/users")
@role_required("ADMIN")
def admin_users():
    q = request.args.get("q", "").strip()
    role_filter = request.args.get("role_id", "").strip()

    sql = """
        SELECT u.usr_id, u.usr_login, u.usr_email, u.usr_is_active, u.usr_created_at,
               r.role_id, r.role_name, up.prf_display_name
        FROM "User" u
        JOIN Role r ON u.usr_role_id = r.role_id
        LEFT JOIN UserProfile up ON u.usr_id = up.prf_usr_id
        WHERE 1=1
    """
    params = []
    if q:
        sql += " AND (u.usr_login ILIKE %s OR u.usr_email ILIKE %s)"
        params.extend([f"%{q}%", f"%{q}%"])
    if role_filter.isdigit():
        sql += " AND u.usr_role_id = %s"
        params.append(int(role_filter))

    sql += " ORDER BY u.usr_id ASC"
    users = query_all(sql, params)
    roles = query_all("SELECT role_id, role_name FROM Role ORDER BY role_id")
    return render_template("admin_users.html", users=users, roles=roles, q=q, role_filter=role_filter)


@app.route("/admin/users/create", methods=["POST"])
@role_required("ADMIN")
def admin_create_user():
    login_val = request.form.get("login", "").strip()
    email = request.form.get("email", "").strip()
    password = request.form.get("password", "")
    role_id = int(request.form.get("role_id", 2))
    display_name = request.form.get("display_name", "").strip() or login_val

    try:
        pw_hash = generate_password_hash(password)
        new_u = query_one(
            """
            INSERT INTO "User" (usr_role_id, usr_login, usr_email, usr_password_hash)
            VALUES (%s, %s, %s, %s)
            RETURNING usr_id
            """,
            (role_id, login_val, email, pw_hash),
        )
        execute(
            "INSERT INTO UserProfile (prf_usr_id, prf_display_name) VALUES (%s, %s)",
            (new_u["usr_id"], display_name),
        )
        log_action(session["user_id"], "USER_CREATE", request.remote_addr, f"Создан пользователь {login_val} (ID {new_u['usr_id']})")
        flash(f"Пользователь {login_val} создан.", "success")
    except psycopg2.Error as e:
        flash(f"Ошибка создания пользователя: {e.pgerror or str(e)}", "danger")
    return redirect(url_for("admin_users"))


@app.route("/admin/users/<int:usr_id>/update", methods=["POST"])
@role_required("ADMIN")
def admin_update_user(usr_id):
    role_id = int(request.form.get("role_id"))
    is_active = request.form.get("is_active") == "true"
    execute(
        'UPDATE "User" SET usr_role_id = %s, usr_is_active = %s WHERE usr_id = %s',
        (role_id, is_active, usr_id),
    )
    log_action(
        session["user_id"],
        "USER_UPDATE",
        request.remote_addr,
        f"Обновлен пользователь ID {usr_id}: role_id={role_id}, active={is_active}",
    )
    flash("Данные пользователя обновлены.", "success")
    return redirect(url_for("admin_users"))


@app.route("/admin/users/<int:usr_id>/delete", methods=["POST"])
@role_required("ADMIN")
def admin_delete_user(usr_id):
    if usr_id == session["user_id"]:
        flash("Нельзя удалить самого себя.", "danger")
        return redirect(url_for("admin_users"))
    try:
        execute('DELETE FROM "User" WHERE usr_id = %s', (usr_id,))
        log_action(session["user_id"], "USER_DELETE", request.remote_addr, f"Удален пользователь ID {usr_id}")
        flash(f"Пользователь ID {usr_id} удален.", "info")
    except psycopg2.Error as e:
        flash(f"Нельзя удалить пользователя (есть связанные покупки). Используйте блокировку. ({e.pgerror or str(e)})", "warning")
    return redirect(url_for("admin_users"))


@app.route("/admin/logs")
@role_required("ADMIN")
def admin_logs():
    usr_filter = request.args.get("usr_login", "").strip()
    date_from = request.args.get("date_from", "").strip()

    sql = """
        SELECT l.log_id, u.usr_login, l.log_action, l.log_ip_address,
               l.log_description, l.log_timestamp
        FROM ActionLog l
        JOIN "User" u ON l.log_usr_id = u.usr_id
        WHERE 1=1
    """
    params = []
    if usr_filter:
        sql += " AND u.usr_login ILIKE %s"
        params.append(f"%{usr_filter}%")
    if date_from:
        sql += " AND l.log_timestamp >= %s"
        params.append(date_from)

    sql += " ORDER BY l.log_timestamp DESC LIMIT 100"
    logs = query_all(sql, params)
    return render_template("admin_logs.html", logs=logs, usr_filter=usr_filter, date_from=date_from)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
