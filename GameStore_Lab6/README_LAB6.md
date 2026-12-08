# Лабораторная работа №6 — Веб-приложение GameStore (PostgreSQL + Flask)

Приложение реализовано на **Python 3 + Flask + psycopg2** с использованием **исключительно прямых SQL-запросов** (без ORM), включая представления из ЛР 4, а также триггеры и хранимые процедуры из ЛР 5.

## Быстрый запуск на Ubuntu 26.10

### 1. Подготовка базы данных PostgreSQL
Если база еще не развернута или нужно применить представления/триггеры/процедуры:
```bash
psql -h localhost -U db_user -d gamedb -f ../Postgres/schema.sql
psql -h localhost -U db_user -d gamedb -f ../Postgres/seed.sql
psql -h localhost -U db_user -d gamedb -f sql/04_views_triggers_procedures.sql
```

### 2. Настройка подключения
Скопируйте `.env.example` в `.env` и укажите пароль от `db_user`:
```bash
cp .env.example .env
nano .env
```

### 3. Запуск приложения
```bash
chmod +x run.sh
./run.sh
```
Откройте в браузере: **http://localhost:5000**

## Тестовые аккаунты (из `seed.sql`)
Для всех тестовых аккаунтов из `seed.sql` установлен демо-пароль **`demo123`**:
- `admin_alex` — **ADMIN** (CRUD пользователей, модерация отзывов, журнал аудита, аналитика)
- `cdprojekt_dev` — **DEVELOPER** (публикация игр и DLC, массовые скидки, аналитика)
- `gamer_pro` — **PLAYER** (покупка, возврат, запуск сессий, достижения, отзывы)
- Новые пользователи регистрируются через хранимую процедуру `sp_register_user` с хэшированием пароля (`werkzeug.security`).
