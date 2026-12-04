--ПРОЦЕДУРА 1 (СТАТИСТИКА С ЛОК. ПЕРЕМЕННЫМИ) И ПРЕДВАРИТЕЛЬНОЕ СОЗДАНИЕ ТАБЛИЦЫ 

CREATE TABLE IF NOT EXISTS price_stats_log (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    now_date DATETIME,
    avg_price DECIMAL(10, 2),
    sum_price DECIMAL(10, 2),
    max_price DECIMAL(10, 2),
    min_price DECIMAL(10, 2));

DELIMITER //

CREATE PROCEDURE calc_stats()
BEGIN
    DECLARE local_avg DECIMAL(10, 2);
    DECLARE local_sum DECIMAL(10, 2);
    DECLARE local_max DECIMAL(10, 2);
    DECLARE local_min DECIMAL(10, 2);

    SELECT 
        AVG(price), 
        SUM(price), 
        MAX(price), 
        MIN(price)
    INTO local_avg, local_sum, local_max, local_min --кладём найденное в созданные ранее локальные перем.
    FROM service;

    INSERT INTO price_stats_log (now_date, avg_price, sum_price, max_price, min_price) --доб в новую таб новую строку с высчитанными значениями
    VALUES (NOW(), local_avg, local_sum, local_max, local_min);

    SELECT * FROM price_stats_log ORDER BY id_log DESC;
END //

DELIMITER ;



--ПРОЦЕДУРА 2 - ОБНОВЛЕНИЕ ЦЕН ( УМНОЖЕНИЕ НА КОЭФФИЦИЕНТ)

DELIMITER //

CREATE PROCEDURE index_all_prices(IN p_coeff DECIMAL(5, 2)) --принятие коэфф
BEGIN
    UPDATE service
    SET price = price * p_coeff; --присваиваем

    SELECT id_service, official_name, price FROM service;
END //

DELIMITER ;



--ФУНКЦИИ

--ФУНКЦИЯ 1 - ПОДСЧЕТ ЦЕНЫ С УЧЕТОМ СКИДКИ ПРИ ВХОДНЫХ ДАННЫХ ЦЕНЫ И СКИДКИ

DELIMITER //
CREATE FUNCTION calc_discount(
    p_price DECIMAL(10, 2),
    p_discount INT)
RETURNS DECIMAL(10, 2)

BEGIN
    DECLARE local_res DECIMAL(10, 2);
    SET local_res = p_price - (p_price * p_discount / 100);
    RETURN local_res;
END //

DELIMITER ;




--ФУНКЦИЯ 2 - ВЫВОД КОЛИЧЕСТВА УСЛУГ ПО АЙДИ КАТЕГОРИИ

DELIMITER //

CREATE FUNCTION count_services_by_cat(p_cat_id INT) --принятие айди нужной категории
RETURNS INT
BEGIN
    DECLARE local_count INT DEFAULT 0;

    SELECT COUNT(*) INTO local_count --подсчёт
    FROM service
    WHERE id_category = p_cat_id;

    RETURN local_count;
END //