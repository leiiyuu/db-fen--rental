
-- 1. внешний ключ equipment.point_id
CREATE INDEX IF NOT EXISTS equipment_point_idx ON equipment (point_id);

-- 2. внешний ключ rental_items.equipment_id
CREATE INDEX IF NOT EXISTS rental_items_equipment_idx ON rental_items (equipment_id);

-- 3. внешний ключ rentals.client_id
CREATE INDEX IF NOT EXISTS rentals_client_idx ON rentals (client_id);

-- 4. внешний ключ rentals.point_id
CREATE INDEX IF NOT EXISTS rentals_point_idx ON rentals (point_id);

-- 5. составной индекс под запрос «доступное снаряжение в пункте по категории»
CREATE INDEX IF NOT EXISTS equipment_point_category_price_idx
    ON equipment (point_id, category, price_day);

-- 6. частичный индекс ★: только доступное снаряжение
CREATE INDEX IF NOT EXISTS equipment_available_idx
    ON equipment (price_day) WHERE status = 'available';

-- 7. покрывающий индекс ★: запрос «id и цена по категории» без чтения таблицы
CREATE INDEX IF NOT EXISTS equipment_category_covering_idx
    ON equipment (category) INCLUDE (name, price_day);

-- 8. функциональный индекс ★: поиск по lower(name)
CREATE INDEX IF NOT EXISTS equipment_lower_name_idx ON equipment (lower(name));


CREATE INDEX IF NOT EXISTS deposits_rental_idx ON deposits (rental_id);