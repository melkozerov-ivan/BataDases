BEGIN;


DO $$
DECLARE
    v_position integer;
    v_ingredient integer;
    v_stock_id integer;
    v_order integer;
    v_portion numeric;
    v_topping_price numeric;
    v_unit_price numeric;
    v_before numeric;
    v_after numeric;
    v_expected_total numeric;
    v_actual_total numeric;
    v_count bigint;
    v_quantity numeric;
BEGIN
    SELECT pp.price_list_position_id, tr.ingredient_id, s.stock_id,
           tr.portion_grams, tr.portion_price, pp.price
    INTO v_position, v_ingredient, v_stock_id,
         v_portion, v_topping_price, v_unit_price
    FROM price_list_position AS pp
    JOIN price_list AS pl USING (price_list_id)
    JOIN topping_rule AS tr ON tr.product_id = pp.product_id
    JOIN ingredient_stock AS s
      ON s.confectionery_id = pl.confectionery_id
     AND s.ingredient_id = tr.ingredient_id
    WHERE pl.valid_from <= CURRENT_DATE
      AND (pl.valid_to IS NULL OR pl.valid_to >= CURRENT_DATE)
      AND tr.portion_grams > 0
      AND tr.portion_price >= 0
      AND pp.price > 0
      AND s.quantity_grams >= 3 * tr.portion_grams
    ORDER BY pp.price_list_position_id, tr.rule_id
    LIMIT 1
    FOR UPDATE OF s;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Для теста нужна действующая позиция с настроенным топингом и запасом минимум на 3 порции';
    END IF;

    SELECT quantity_grams INTO v_before
    FROM ingredient_stock WHERE stock_id = v_stock_id;

    CALL public.place_order(v_order, v_position, 2, 'Проверка оформления заказа', v_ingredient);

    SELECT quantity_grams INTO v_after
    FROM ingredient_stock WHERE stock_id = v_stock_id;

    IF v_order IS NULL THEN
        RAISE EXCEPTION 'place_order не вернула ID нового заказа для позиции %', v_position;
    END IF;

    IF v_after IS DISTINCT FROM v_before - 2 * v_portion THEN
        RAISE EXCEPTION 'Заказ %, топинг %, склад %: остаток до вставки % г, после % г, ожидалось % г',
            v_order, v_ingredient, v_stock_id, v_before, v_after, v_before - 2 * v_portion;
    END IF;

    CALL public.place_order(v_order, v_position, 1, NULL, v_ingredient);

    SELECT COUNT(*), SUM(quantity) INTO v_count, v_quantity
    FROM order_item
    WHERE order_id = v_order AND topping_ingredient_id = v_ingredient;

    SELECT quantity_grams INTO v_after
    FROM ingredient_stock WHERE stock_id = v_stock_id;

    IF v_count <> 1 OR v_quantity IS DISTINCT FROM 3::numeric
       OR v_after IS DISTINCT FROM v_before - 3 * v_portion THEN
        RAISE EXCEPTION 'Ошибка: повторная покупка не объединилась со строкой или неверно списан топинг';
    END IF;

    CALL public.place_order(v_order, v_position, 1);

    SELECT COUNT(*) INTO v_count FROM order_item WHERE order_id = v_order;

    SELECT total_amount INTO v_actual_total
    FROM customer_order WHERE order_id = v_order;

    v_expected_total := round(3 * (v_unit_price + v_topping_price) + v_unit_price, 2);

    IF v_count <> 2 OR v_actual_total IS DISTINCT FROM v_expected_total THEN
        RAISE EXCEPTION 'Ошибка: позиция без топинга не добавлена отдельно или итог неверен';
    END IF;

    UPDATE customer_order SET total_amount = 0 WHERE order_id = v_order;
    CALL public.recalculate_order_total(v_order);

    SELECT total_amount INTO v_actual_total
    FROM customer_order WHERE order_id = v_order;

    IF v_actual_total IS DISTINCT FROM v_expected_total THEN
        RAISE EXCEPTION 'Ошибка пересчёта: ожидалось %, получено %', v_expected_total, v_actual_total;
    END IF;

    BEGIN
        UPDATE ingredient_stock SET quantity_grams = 0 WHERE stock_id = v_stock_id;
        CALL public.place_order(v_order, v_position, 1, NULL, v_ingredient);
        RAISE EXCEPTION 'Ошибка: добавление при нулевом остатке прошло' USING ERRCODE = 'XX000';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM NOT LIKE '%не хватает топинга%' THEN
                RAISE;
            END IF;
    END;

    IF (SELECT quantity_grams FROM ingredient_stock WHERE stock_id = v_stock_id)
           IS DISTINCT FROM v_before - 3 * v_portion
       OR (SELECT SUM(quantity) FROM order_item
           WHERE order_id = v_order AND topping_ingredient_id = v_ingredient)
           IS DISTINCT FROM 3::numeric
       OR (SELECT total_amount FROM customer_order WHERE order_id = v_order)
           IS DISTINCT FROM v_expected_total THEN
        RAISE EXCEPTION 'Ошибка: неудачная операция изменила остаток, количество или сумму';
    END IF;

    BEGIN
        CALL public.recalculate_order_total(-1);
        RAISE EXCEPTION 'Ошибка: пересчёт несуществующего заказа прошёл' USING ERRCODE = 'XX000';
    EXCEPTION
        WHEN no_data_found THEN NULL;
    END;

    RAISE NOTICE 'Оформление заказа, списание и пересчёт прошли. Тестовый заказ %, итог %',
        v_order, v_actual_total;
END;
$$;

DO $$
DECLARE
    v_employee integer;
    v_branch integer;
    v_day date;
    v_open time;
    v_weekday smallint;
BEGIN
    SELECT e.employee_id, c.confectionery_id, c.opening_time
    INTO v_employee, v_branch, v_open
    FROM employee AS e
    JOIN confectionery AS c USING (confectionery_id)
    WHERE c.opening_time >= TIME '01:01'
      AND c.closing_time - c.opening_time >= INTERVAL '4 hours'
    ORDER BY e.employee_id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Для теста нужен сотрудник в филиале с открытием после 01:00 и минимум четырьмя часами работы';
    END IF;

    SELECT GREATEST(CURRENT_DATE, COALESCE(MAX(work_date), CURRENT_DATE)) + 1
    INTO v_day
    FROM work_schedule
    WHERE employee_id = v_employee;

    INSERT INTO work_schedule (
        employee_id, confectionery_id, work_date, start_time, end_time, break_start, break_end
    ) VALUES (
        v_employee, v_branch, v_day,
        v_open - INTERVAL '1 hour', v_open + INTERVAL '2 hours',
        v_open + INTERVAL '30 minutes', v_open + INTERVAL '1 hour'
    )
    RETURNING weekday INTO v_weekday;

    IF v_weekday IS DISTINCT FROM EXTRACT(ISODOW FROM v_day)::smallint THEN
        RAISE EXCEPTION 'Ошибка вычисления дня недели для даты %', v_day;
    END IF;

    BEGIN
        INSERT INTO work_schedule (
            employee_id, confectionery_id, work_date, start_time, end_time, break_start, break_end
        ) VALUES (
            v_employee, v_branch, v_day,
            v_open + INTERVAL '1 hour', v_open + INTERVAL '3 hours',
            v_open + INTERVAL '90 minutes', v_open + INTERVAL '2 hours'
        );
        RAISE EXCEPTION 'Ошибка: пересекающаяся смена была добавлена' USING ERRCODE = 'XX000';
    EXCEPTION
        WHEN exclusion_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO work_schedule (
            employee_id, confectionery_id, work_date, start_time, end_time, break_start, break_end
        ) VALUES (
            v_employee, v_branch, v_day + 1,
            v_open - INTERVAL '61 minutes', v_open + INTERVAL '2 hours',
            v_open + INTERVAL '30 minutes', v_open + INTERVAL '1 hour'
        );
        RAISE EXCEPTION 'Ошибка: смена раньше допустимого времени была добавлена'
            USING ERRCODE = 'XX000';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM NOT LIKE '%выходит за часы работы%' THEN
                RAISE;
            END IF;
    END;

    RAISE NOTICE 'График прошёл проверку: день недели %, пересечение и ранняя смена отклонены',
        v_weekday;
END;
$$;

SELECT 'Все проверки прошли' AS "Результат";

ROLLBACK;

