-- 1. Неявное соединение с фильтром и сортировкой
-- Администратор видит список новых заявок (там где id_status = 1) с названием услуги, отсортированный от новых к старым
SELECT r.id_request, r.client_last_name, s.official_name, r.created_at
FROM Request r, Service s
WHERE r.id_service = s.id_service AND r.id_status = 1
ORDER BY r.created_at DESC;

-- 2. Явное соединение таблиц (JOIN)
-- Вывод активных услуг с указанием категории для группировки по направлениям
SELECT s.id_service, s.official_name, s.price, c.name AS category_name
FROM Service s
INNER JOIN Category c ON s.id_category = c.id_category
WHERE s.is_active = TRUE;

-- 3. Агрегирующие операции (SUM, AVG, COUNT, MAX, MIN)
-- Подсчет общего количества услуг, их суммарной, средней, минимальной и максимальной стоимости
SELECT
COUNT(id_service) AS total_services_count,
SUM(price) AS total_cost_of_all_services,
AVG(price) AS average_service_price,
MIN(price) AS minimum_service_price,
MAX(price) AS maximum_service_price
FROM Service
WHERE is_active = TRUE;

-- 4. Группировка и фильтрация (GROUP BY, HAVING)
-- Показывает, сколько услуг в каждой категории, позволяя выявить самые наполненные направления
SELECT c.name, c.description, COUNT(s.id_service) AS services_count
FROM Category c
INNER JOIN Service s ON s.id_category = c.id_category
GROUP BY c.name, c.description
HAVING COUNT(s.id_service) >= 0;

-- 5. Вложенный подзапрос с оператором IN
-- Поиск клиентов, которые когда-либо интересовались услугами из категории "Хирургия"
SELECT client_first_name, client_last_name, phone 
FROM Request
WHERE id_service IN (
  SELECT id_service 
  FROM Service 
  WHERE id_category = (SELECT id_category FROM Category WHERE name = 'Хирургия')
);

-- 6. Вложенный подзапрос с оператором ALL
-- Находит услуги, которые дороже абсолютно всех услуг в категории "Диагностика"
SELECT official_name, price 
FROM Service
WHERE price > ALL (
  SELECT price 
  FROM Service 
  WHERE id_category = (SELECT id_category FROM Category WHERE name = 'Диагностика')
);

-- 7. Функция управления потоком (CASE)
-- Автоматически делит услуги на "Премиум", "Средний чек" и "Бюджет" для удобства администратора
SELECT r.id_request, r.client_last_name, s.official_name, s.price,
CASE
    WHEN s.price >= 30000 THEN 'Премиум-сегмент (Имплантация/Ортодонтия)'
    WHEN s.price BETWEEN 5000 AND 29999 THEN 'Средний чек (Терапия/Ортопедия)'
    ELSE 'Бюджетный сегмент/Диагностика'
END AS service_class
FROM Request r
JOIN Service s ON r.id_service = s.id_service;

-- 8. Создание представления (CREATE VIEW)
-- Показывает, на какие услуги чаще всего записываются и какую потенциальную выручку они приносят
CREATE VIEW view_popular_services AS
SELECT 
s.official_name AS service_name, 
COUNT(r.id_request) AS total_requests, 
SUM(s.price) AS total_money             
FROM Service s
LEFT JOIN Request r ON s.id_service = r.id_service
GROUP BY s.id_service, s.official_name;

SELECT * FROM view_popular_services 
ORDER BY total_requests DESC;

-- 9. Временное представление (WITH)
-- Выводит список клиентов, с которыми не смогли связаться (статусы "Не дозвонились" и "Отказ")
WITH UnreachableClients AS (
    SELECT 
    client_first_name, 
    client_last_name, 
    phone, 
    admin_comment
    FROM Request
    WHERE id_status IN (4, 5)
)
SELECT DISTINCT client_last_name, client_first_name, phone, admin_comment
FROM UnreachableClients;

-- 10. Анализ и оптимизация запросов (EXPLAIN, CREATE INDEX)
-- Ускорение поиска клиента по номеру телефона: создаем индекс, чтобы база не перебирала всю таблицу
EXPLAIN SELECT * FROM Request WHERE phone = '+7 (000) 123-45-67';

CREATE INDEX idx_request_phone ON Request(phone);
CREATE INDEX idx_request_status ON Request(id_status);

EXPLAIN SELECT * FROM Request WHERE phone = '+7 (000) 123-45-67';

-- 11. Механизм транзакций (START TRANSACTION)
-- Гарантирует, что комментарий об оплате и смена статуса на Записан сохранятся в базе только вместе
START TRANSACTION;

UPDATE Request 
SET admin_comment = 'Оплачено онлайн через сайт. Чек №48291.'
WHERE id_request = 3; 

UPDATE Request 
SET id_status = 3 
WHERE id_request = 3;

COMMIT;

-- 12. Динамический SQL (PREPARE, EXECUTE, DEALLOCATE)
-- Администратор передает ID статуса как параметр, что защищает от SQL-инъекций и позволяет переиспользовать запрос
PREPARE stmt FROM 'SELECT id_request, client_last_name, admin_comment FROM Request WHERE id_status = ?';
SET @status_id = 1;
EXECUTE stmt USING @status_id;
DEALLOCATE PREPARE stmt;