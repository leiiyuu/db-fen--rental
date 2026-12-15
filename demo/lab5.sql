-- 1. Размер таблицы и индексов
-- expect: rows
SELECT pg_size_pretty(pg_total_relation_size('equipment')) AS table_total,
       pg_size_pretty(pg_relation_size('equipment')) AS table_only,
       pg_size_pretty(pg_indexes_size('equipment')) AS indexes;

-- 2. запрос-1 ДО индекса: поиск по point_id
-- expect: plan seq
BEGIN;
DROP INDEX IF EXISTS equipment_point_idx;
EXPLAIN ANALYZE SELECT * FROM equipment WHERE point_id = 5;
ROLLBACK;

-- 3. запрос-1 ПОСЛЕ индекса
-- expect: plan index
EXPLAIN ANALYZE SELECT * FROM equipment WHERE point_id = 5;

-- 4. запрос-2 ДО индекса: составной (point_id + category + price_day)
-- expect: plan seq
BEGIN;
DROP INDEX IF EXISTS equipment_point_category_price_idx;
EXPLAIN ANALYZE
SELECT * FROM equipment
WHERE point_id = 5 AND category = 'tent'
ORDER BY price_day;
ROLLBACK;

-- 5. запрос-2 ПОСЛЕ индекса
-- expect: plan index
EXPLAIN ANALYZE
SELECT * FROM equipment
WHERE point_id = 5 AND category = 'tent'
ORDER BY price_day;

-- 6. запрос-3 ДО индекса: частичный (только доступное)
-- expect: plan seq
BEGIN;
DROP INDEX IF EXISTS equipment_available_idx;
EXPLAIN ANALYZE SELECT * FROM equipment WHERE status = 'available' ORDER BY price_day LIMIT 10;
ROLLBACK;

-- 7. запрос-3 ПОСЛЕ индекса
-- expect: plan index
EXPLAIN ANALYZE SELECT * FROM equipment WHERE status = 'available' ORDER BY price_day LIMIT 10;

-- 8. индекс НЕ используется (без DROP INDEX)
-- expect: plan seq
EXPLAIN ANALYZE SELECT * FROM equipment WHERE upper(name) = 'СНАРЯЖЕНИЕ 42';

-- 8a. запрос-4 ДО индекса: поиск по середине строки
-- expect: plan seq
EXPLAIN ANALYZE SELECT * FROM equipment WHERE name LIKE '%Снаряжение 42%';



-- 9. ★ покрывающий индекс: Index Only Scan
-- expect: plan only
VACUUM ANALYZE equipment;
EXPLAIN ANALYZE SELECT name, price_day FROM equipment WHERE category = 'tent';

-- 10. ★ частичный индекс: план использует имя индекса
-- expect: plan equipment_available_idx
EXPLAIN ANALYZE SELECT * FROM equipment WHERE status = 'available' AND price_day < 300;


