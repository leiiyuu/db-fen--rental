-- генерация 100000+ строк в главной таблице equipment
SELECT setseed(0.5);

-- отключение триггеров на время 
SET session_replication_role = replica;

INSERT INTO equipment (name, category, price_day, status, point_id)
SELECT
    (ARRAY['Палатка Trek','Спальник Warm','Рюкзак 60L','Велосипед MTB',
    'Котелок 5L','Фонарь налобный','Коврик туристический'])[1 + (g % 7)] || ' ' || g,
    (ARRAY['tent','sleeping_bag','backpack','bike','cookware','light','mat'])[1 + (g % 7)],
    (100 + (random() * 900))::numeric(10,2),
    (ARRAY['available','rented','repair'])[1 + (g % 3)],
    1 + (g % 112)
FROM generate_series(1, 100000) AS g;

SET session_replication_role = DEFAULT;

--

VACUUM ANALYZE equipment;