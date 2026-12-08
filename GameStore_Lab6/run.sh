#!/usr/bin/env bash
set -e

if [ ! -d "venv" ]; then
    echo "Создаем виртуальное окружение..."
    python3 -m venv venv
fi

source venv/bin/activate
pip install -q -r requirements.txt

if [ ! -f ".env" ]; then
    cp .env.example .env
    echo "Создан файл .env из .env.example. Укажите DB_PASSWORD в .env при необходимости."
fi

echo "Запуск приложения GameStore (Лабораторная работа №6)..."
python3 app.py
