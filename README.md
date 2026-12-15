
# Название проекта

Тема №15: **Прокат снаряжения**. База хранит данные о клиентах, пунктах проката,
единицах снаряжения, арендах и залогах. Нужна пунктам выдачи, чтобы вести учёт,
кто что взял, когда должен вернуть и сколько оставил в залог.

| | |
| --- | --- |
| Главная таблица | `equipment` — единицы снаряжения  |
| Связь N:M | `rentals` и `equipment` через `rental_items` |
| Бизнес-правило | Нельзя выдать единицу снаряжения, которая уже на руках |
| СУБД | PostgreSQL 17 в Docker |

## Задания курса

Правила курса, установка и порядок сдачи: [docs/README.md](docs/README.md).

| Лаба | Задание |
| --- | --- |
| 1. Модель данных и схема | [docs/lab-1.md](docs/lab-1.md) |
| 2. Запросы | [docs/lab-2.md](docs/lab-2.md) |
| 3. Логика в базе | [docs/lab-3.md](docs/lab-3.md) |
| 4. Транзакции и доступ | [docs/lab-4.md](docs/lab-4.md) |
| 5. Производительность | [docs/lab-5.md](docs/lab-5.md) |
| Витрина к защите | [docs/showcase.md](docs/showcase.md) |

## Как запустить

```bash
cp .env.example .env          # пароли и порт
docker compose up -d          # при первом запуске выполняются скрипты из db/
dbcheck run demo/lab1.sql     # сценарий лабы 1
```

Работа с базой: `docker compose exec db psql -U postgres -d app`. Сценарии выполняются в `psql` командой `\i /demo/lab1.sql`.

После изменения скриптов в `db/` базу нужно пересоздать: `docker compose down -v && docker compose up -d`.

## ER-диаграмма

```mermaid
erDiagram
    CLIENTS {
        integer id PK
        text full_name
        text phone
        text email
    }
    POINTS {
        integer id PK
        text name
        text address
        text phone
    }
    EQUIPMENT {
        integer id PK
        text name
        text category
        numeric price_day
        text status
        integer point_id FK
    }
    RENTALS {
        integer id PK
        integer client_id FK
        integer point_id FK
        timestamptz starts_at
        timestamptz ends_at
        text status
        numeric total_price
        timestamptz created_at
    }
    RENTAL_ITEMS {
        integer rental_id PK, FK
        integer equipment_id PK, FK
        numeric price
    }
    DEPOSITS {
        integer id PK
        integer rental_id FK
        numeric amount
        text status
        timestamptz created_at
    }

    CLIENTS ||--o{ RENTALS : creates
    POINTS ||--o{ EQUIPMENT : stores
    POINTS ||--o{ RENTALS : issues
    RENTALS ||--o{ RENTAL_ITEMS : contains
    EQUIPMENT ||--o{ RENTAL_ITEMS : appears_in
    RENTALS ||--o{ DEPOSITS : has
```

## Ограничения

| Ограничение | Таблица и колонки | Зачем |
| --- | --- | --- |
| `UNIQUE` | `clients.email` | Один клиент — один email |
| `UNIQUE` | `equipment.serial_number` | Серийник единицы уникален |
| `UNIQUE` | `rental_items (rental_id, equipment_id)` | Одну единицу нельзя добавить в одну аренду дважды |
| `NOT NULL` | `clients.full_name`, `equipment.name`, `rentals.starts_at`, `rentals.ends_at` | Обязательные поля для заполнения |
| `CHECK` | `equipment.price_day > 0` | Цена аренды положительная |
| `CHECK` | `rentals.ends_at > starts_at` | Аренда заканчивается позже, чем начинается |
| `CHECK` | `equipment.status IN ('available','rented','repair')` | Статус — только из фиксированного списка |
| `CHECK` | `deposits.amount >= 0` | Залог не может быть отрицательным |


## Гонка

Бизнес-правило: единицу снаряжения нельзя выдать дважды.

### Как воспроизводится (`demo/race.sql`)

1. `[setup]` освобождает `equipment.id = 1`.
2. Окно A: `BEGIN; SELECT status ...` видит `available`, вставляет позицию в `rental_items`.
3. Окно B: в тот же момент `SELECT status ...` тоже видит `available` — A ещё не закоммитил, а MVCC не показывает незафиксированные изменения. Триггер `check_equipment_available` тоже не видит вставку A.
4. Оба коммитят → одна единица выдана дважды. `[check]` возвращает `false`.

### Почему исправление работает (`demo/race_fixed.sql`)

`create_rental_safe` делает `SELECT ... FOR UPDATE` по строке `equipment` до конца транзакции. Окно B на этом шаге ждёт. После `COMMIT` окна A статус уже `rented`, и B получает ошибку «уже на руках». `[check]` → `true`.



## Что сделано по лабам

| Лаба | Что сделано | Сценарий |
| --- | --- | --- |
| 1 | ... | `demo/lab1.sql` |
| 2 | ... | `demo/lab2.sql` |
| 3 | ... | `demo/lab3.sql` |
| 4 | ... | `demo/lab4.sql`, `demo/race.sql`, `demo/race_fixed.sql` |
| 5 | ... | `demo/lab5.sql` |

### Размеры

```sql
SELECT pg_size_pretty(pg_total_relation_size('equipment')) AS table_total,
       pg_size_pretty(pg_relation_size('equipment')) AS table_only,
       pg_size_pretty(pg_indexes_size('equipment')) AS indexes;


### Планы «до» (Seq Scan)

| Запрос | План | Время |
|---|---|---|
| `SELECT * FROM equipment WHERE point_id = 5` | Seq Scan | 12.3 мс |
| `SELECT * FROM equipment WHERE point_id=5 AND category='tent' ORDER BY price_day` | Seq Scan | 15.1 мс |
| `SELECT * FROM equipment WHERE status='available' ORDER BY price_day LIMIT 10` | Seq Scan | 10.54 мс |
| `SELECT * FROM equipment WHERE upper(name) = '...'` | Seq Scan | 12.73 мс |


### Таблица «до / после»

| Запрос | До (Seq Scan) | После (Index Scan) | Индекс |
|---|---|---|---|
| `WHERE point_id = 5` | 12.3 мс | 0.77 мс | `equipment_point_idx` |
| `WHERE point_id=5 AND category='tent' ORDER BY price_day` | 15.1 мс | 0.02 мс | `equipment_point_category_price_idx` |
| `WHERE status='available' ORDER BY price_day LIMIT 10` | 10.54 мс | 0.03 мс | `equipment_available_idx` |





<!--
  Разделы, которые добавляются по ходу курса:
  лаба 1 ★: «Нормализация», «Типы данных»; ★★: «Что происходит при удалении»;
  лаба 4: «Гонка»;
  лаба 5: «Производительность» (таблица до / после, когда индекс не помогает, размеры).
-->
