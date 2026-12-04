-- СОЗДАНИЕ СЫРОЙ ТАБЛИЦЫ И ЗАГРУЗКА ДАННЫХ ИЗ CSV --

CREATE TABLE analytics_raw (
    id_req INT,
    client_name VARCHAR(100),
    phone VARCHAR(50),
    category VARCHAR(100),
    service_name VARCHAR(150),
    price VARCHAR(50),
    status VARCHAR(50),
    created_date VARCHAR(50)
);

LOAD DATA INFILE 'C:/xampp/htdocs/import_requests.csv'
INTO TABLE analytics_raw
FIELDS TERMINATED BY ';'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;


-- 1. ПРОВЕРКА НА ПРОПУСКИ (ISNULL, COALESCE)
-- Находим пустые телефоны и цены и подставляем вместо них заглушки
SELECT 
    id_req,
    client_name,
    ISNULL(NULLIF(phone, '')) AS is_phone_missing, --нулиф 1 если нул и 0 если не нул(нул если а=б)
    COALESCE(NULLIF(phone, ''), 'Телефон не указан') AS clean_phone, -- если нул то 2 аргумент
    COALESCE(NULLIF(price, ''), '0') AS clean_price
FROM analytics_raw;


-- 2. ПОИСК ДУБЛИКАТОВ
-- Группируем заявки и выводим те, которые повторяются больше одного раза
SELECT client_name, service_name, created_date, COUNT(*) AS cnt 
FROM analytics_raw
GROUP BY client_name, service_name, created_date
HAVING cnt > 1; -- фильтрация уник значений

-- 3. УНИФИКАЦИЯ СПРАВОЧНЫХ ДАННЫХ (CASE WHEN)
-- Приводим кривые названия статусов и категорий к единому стандарту
UPDATE analytics_raw
SET 
    status = CASE 
        WHEN status = 'новый' THEN 'Новая'
        ELSE status 
    END,
    category = CASE 
        WHEN category = 'терапия' THEN 'Терапия'
        ELSE category 
    END;


-- 4. ПРЕОБРАЗОВАНИЕ ТИПОВ ДАННЫХ (CONVERT, REPLACE, STR_TO_DATE)
-- Создаем чистую таблицу без дублей, убираем слово "руб", пробелы и меняем типы
CREATE TABLE analytics_clean AS
SELECT DISTINCT
    id_req,
    client_name,
    COALESCE(NULLIF(phone, ''), 'Нет данных') AS phone,
    category,
    service_name,
    CONVERT(REPLACE(REPLACE(COALESCE(NULLIF(price, ''), '0'), ' ', ''), 'руб', ''), FLOAT) AS price_num,
    status,
    STR_TO_DATE(TRIM(created_date), '%d.%m.%Y') AS req_date
FROM analytics_raw;


-- 5. ПРОВЕРКА НА ВЫБРОСЫ И ИХ УДАЛЕНИЕ
-- Сначала находим аномально высокие или нулевые цены, затем удаляем их
SELECT * FROM analytics_clean
WHERE price_num > (SELECT AVG(price_num) * 3 FROM analytics_clean)
   OR price_num = 0;

DELETE FROM analytics_clean
WHERE price_num > (
    SELECT avg_limit FROM (SELECT AVG(price_num) * 3 AS avg_limit FROM analytics_clean) AS temp
)
OR price_num = 0;


-- 6. ОПИСАТЕЛЬНЫЕ СТАТИСТИКИ
-- Считаем среднюю цену, стандартное отклонение, минимум и максимум
SELECT 
    ROUND(AVG(price_num), 2) AS avg_price,
    ROUND(STDDEV(price_num), 2) AS std_dev_price,
    MIN(price_num) AS min_price,
    MAX(price_num) AS max_price
FROM analytics_clean;

-- Находим моду (самую частую цену в таблице)
SELECT price_num AS mode_price, COUNT(*) AS frequency
FROM analytics_clean
GROUP BY price_num
ORDER BY frequency DESC
LIMIT 1;

-- Находим квартили (2-й квартиль = медиана)
WITH ranked AS (
    SELECT price_num, NTILE(4) OVER w AS quartile
    FROM analytics_clean
    WINDOW w AS (ORDER BY price_num)
)
SELECT quartile, MAX(price_num) AS max_val_in_quartile
FROM ranked
GROUP BY quartile;


-- 7. РАНЖИРОВАНИЕ ДАННЫХ (DENSE_RANK)
-- Расставляем услуги по местам от самой дорогой к дешевой внутри каждой категории
SELECT 
    DENSE_RANK() OVER w AS price_rank, -- ранжирование 1 2 3 без пропусков номеров
    category,
    service_name,
    price_num
FROM analytics_clean
WINDOW w AS (PARTITION BY category ORDER BY price_num DESC) -- параметр окна w и делим таб на отсеки по категориям
ORDER BY category, price_rank;


-- 8. РАЗБИВКА НА ГРУППЫ (NTILE) агрегация
-- Делим все заявки на 3 равные ценовые категории (дорогие, средние, дешевые)
SELECT 
    
FROM analytics_clean
WINDOW w AS (ORDER BY price_num DESC)
ORDER BY price_num DESC;


-- 9. СМЕЩЕНИЕ (LAG)
-- Сравниваем цену текущей заявки с предыдущей и считаем разницу в процентах
SELECT 
    req_date,
    service_name,
    price_num,
    LAG(price_num, 1) OVER w AS prev_price, -- посмотреть на 1 строку вверх и достать оттуда цену
    ROUND((price_num - LAG(price_num, 1) OVER w) * 100.0 / price_num) AS diff_perc --разница
FROM analytics_clean
WINDOW w AS (ORDER BY req_date, id_req)
ORDER BY req_date, id_req;


-- 10. ФРЕЙМЫ И СКОЛЬЗЯЩЕЕ СРЕДНЕЕ (ROWS BETWEEN)
-- Считаем сглаженную среднюю цену по трем соседним заявкам (предыдущая, текущая, следующая)
SELECT 
    req_date,
    service_name,
    price_num,
    ROUND(AVG(price_num) OVER w) AS roll_avg
FROM analytics_clean
WINDOW w AS (
    ORDER BY req_date, id_req -- заявки по порядку времени и айди
    ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING -- берем 1 сверху текущую и 1 снизу - 3 строки
)
ORDER BY req_date, id_req;