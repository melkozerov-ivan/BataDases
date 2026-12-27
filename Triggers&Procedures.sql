CREATE OR REPLACE FUNCTION public.consume_order_topping()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_branch public.customer_order.confectionery_id%TYPE;
    v_portion public.topping_rule.portion_grams%TYPE;
    v_added numeric := NEW.quantity;
    v_needed numeric;
BEGIN
    IF NEW.topping_ingredient_id IS NULL THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.topping_ingredient_id IS NOT DISTINCT FROM OLD.topping_ingredient_id
           AND NEW.order_id = OLD.order_id
           AND NEW.price_list_position_id = OLD.price_list_position_id THEN
            v_added := NEW.quantity - OLD.quantity;
        END IF;
    END IF;

    IF v_added <= 0 THEN
        RETURN NEW;
    END IF;

    SELECT o.confectionery_id, (
        SELECT tr.portion_grams
        FROM topping_rule AS tr
        WHERE tr.product_id = pp.product_id
          AND tr.ingredient_id = NEW.topping_ingredient_id
    )
    INTO v_branch, v_portion
    FROM customer_order AS o
    JOIN price_list_position AS pp
      ON pp.price_list_position_id = NEW.price_list_position_id
    WHERE o.order_id = NEW.order_id;

    IF v_portion IS NULL THEN
        RAISE EXCEPTION 'Для топинга % в позиции прайс-листа % не задан вес порции',
            NEW.topping_ingredient_id, NEW.price_list_position_id;
    END IF;

    v_needed := round(v_added * v_portion, 3);
    IF v_needed <= 0 THEN
        RAISE EXCEPTION 'Масса топинга меньше точности складского учёта';
    END IF;

    UPDATE ingredient_stock
    SET quantity_grams = quantity_grams - v_needed
    WHERE confectionery_id = v_branch
      AND ingredient_id = NEW.topping_ingredient_id
      AND quantity_grams >= v_needed;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'В филиале % не хватает топинга %: требуется % г',
            v_branch, NEW.topping_ingredient_id, v_needed;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS order_item_consume_topping ON public.order_item;
CREATE TRIGGER order_item_consume_topping
AFTER INSERT OR UPDATE OF quantity, topping_ingredient_id, order_id, price_list_position_id
ON public.order_item
FOR EACH ROW EXECUTE FUNCTION public.consume_order_topping();

CREATE OR REPLACE FUNCTION public.validate_work_shift()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_open public.confectionery.opening_time%TYPE;
    v_close public.confectionery.closing_time%TYPE;
    v_previous_id public.work_schedule.schedule_id%TYPE;
BEGIN
    IF NEW.work_date IS NULL OR NEW.start_time IS NULL OR NEW.end_time IS NULL
       OR NEW.start_time >= NEW.end_time THEN
        RAISE EXCEPTION 'Укажите дату и время смены: начало должно предшествовать концу';
    END IF;

    SELECT opening_time, closing_time INTO v_open, v_close
    FROM confectionery
    WHERE confectionery_id = NEW.confectionery_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Кондитерская % не найдена', NEW.confectionery_id;
    END IF;

    IF NEW.work_date + NEW.start_time < (NEW.work_date + v_open) - interval '1 hour'
       OR NEW.work_date + NEW.end_time > (NEW.work_date + v_close) + interval '1 hour' THEN
        RAISE EXCEPTION 'Смена выходит за часы работы кондитерской % больше чем на час',
            NEW.confectionery_id;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        v_previous_id := OLD.schedule_id;
    END IF;

    IF EXISTS (
        SELECT 1 FROM work_schedule AS s
        WHERE s.employee_id = NEW.employee_id
          AND s.work_date = NEW.work_date
          AND s.schedule_id IS DISTINCT FROM v_previous_id
          AND s.start_time < NEW.end_time
          AND s.end_time > NEW.start_time
    ) THEN
        RAISE EXCEPTION 'У сотрудника % уже есть пересекающаяся смена на %',
            NEW.employee_id, NEW.work_date
            USING ERRCODE = '23P01';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS work_schedule_validate_shift ON public.work_schedule;
CREATE TRIGGER work_schedule_validate_shift
BEFORE INSERT OR UPDATE OF employee_id, confectionery_id, work_date, start_time, end_time
ON public.work_schedule
FOR EACH ROW EXECUTE FUNCTION public.validate_work_shift();

CREATE OR REPLACE PROCEDURE public.recalculate_order_total(IN p_order_id integer)
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
BEGIN
    PERFORM 1 FROM customer_order WHERE order_id = p_order_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Заказ % не найден', p_order_id USING ERRCODE = 'P0002';
    END IF;

    UPDATE customer_order
    SET total_amount = (
        SELECT round(COALESCE(SUM(quantity * (unit_price + COALESCE(topping_price, 0))), 0), 2)
        FROM order_item
        WHERE order_id = p_order_id
    )
    WHERE order_id = p_order_id;
END;
$$;

CREATE OR REPLACE PROCEDURE public.place_order(
    INOUT p_order_id integer,
    IN p_price_list_position_id integer,
    IN p_quantity numeric,
    IN p_customer_name text DEFAULT NULL,
    IN p_topping_ingredient_id integer DEFAULT NULL
)
LANGUAGE plpgsql
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_position price_list_position%ROWTYPE;
    v_menu price_list%ROWTYPE;
    v_order customer_order%ROWTYPE;
    v_order_date date;
    v_topping_price topping_rule.portion_price%TYPE := 0;
    v_item_id order_item.order_item_id%TYPE;
BEGIN
    IF p_quantity IS NULL OR p_quantity <= 0 OR p_quantity >= 'Infinity'::numeric
       OR p_quantity <> round(p_quantity, 3) THEN
        RAISE EXCEPTION 'Количество должно быть положительным числом с точностью до 0,001';
    END IF;

    SELECT * INTO v_position FROM price_list_position
    WHERE price_list_position_id = p_price_list_position_id
    FOR SHARE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Позиция прайс-листа % не найдена', p_price_list_position_id
            USING ERRCODE = 'P0002';
    END IF;

    SELECT * INTO STRICT v_menu FROM price_list
    WHERE price_list_id = v_position.price_list_id
    FOR SHARE;

    IF p_order_id IS NULL THEN
        IF NULLIF(btrim(p_customer_name), '') IS NULL THEN
            RAISE EXCEPTION 'Для нового заказа укажите имя клиента';
        END IF;
        v_order_date := CURRENT_DATE;
    ELSE
        SELECT * INTO v_order FROM customer_order
        WHERE order_id = p_order_id
        FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Заказ % не найден', p_order_id USING ERRCODE = 'P0002';
        END IF;
        IF v_order.price_list_id IS DISTINCT FROM v_position.price_list_id
           OR v_order.confectionery_id IS DISTINCT FROM v_menu.confectionery_id THEN
            RAISE EXCEPTION 'Позиция % не входит в прайс-лист заказа %',
                p_price_list_position_id, p_order_id;
        END IF;
        v_order_date := v_order.order_datetime::date;
    END IF;

    IF v_order_date < v_menu.valid_from OR v_order_date > v_menu.valid_to THEN
        RAISE EXCEPTION 'Прайс-лист % не действует на дату %',
            v_menu.price_list_id, v_order_date;
    END IF;

    SELECT oi.order_item_id INTO v_item_id
    FROM order_item AS oi
    WHERE oi.order_id = p_order_id
      AND oi.price_list_position_id = p_price_list_position_id
      AND oi.topping_ingredient_id IS NOT DISTINCT FROM p_topping_ingredient_id
      AND NOT EXISTS (
          SELECT 1 FROM order_exclusion AS oe WHERE oe.order_item_id = oi.order_item_id
      )
    ORDER BY oi.order_item_id
    LIMIT 1
    FOR UPDATE OF oi;

    IF v_item_id IS NOT NULL THEN
        UPDATE order_item
        SET quantity = quantity + p_quantity,
            production_quantity = production_quantity + p_quantity
        WHERE order_item_id = v_item_id;
    ELSE
        IF p_topping_ingredient_id IS NOT NULL THEN
            v_topping_price := (
                SELECT tr.portion_price
                FROM topping_rule AS tr
                WHERE tr.product_id = v_position.product_id
                  AND tr.ingredient_id = p_topping_ingredient_id
            );
            IF v_topping_price IS NULL THEN
                RAISE EXCEPTION 'Для топинга % и изделия % не задана цена порции',
                    p_topping_ingredient_id, v_position.product_id;
            END IF;
        END IF;

        IF p_order_id IS NULL THEN
            INSERT INTO customer_order (confectionery_id, price_list_id, order_datetime, customer_name)
            VALUES (v_menu.confectionery_id, v_menu.price_list_id, CURRENT_TIMESTAMP,
                    btrim(p_customer_name))
            RETURNING order_id INTO p_order_id;
        END IF;

        INSERT INTO order_item (
            order_id, price_list_position_id, topping_ingredient_id,
            quantity, unit_price, production_quantity, topping_price
        ) VALUES (
            p_order_id, p_price_list_position_id, p_topping_ingredient_id,
            p_quantity, v_position.price, p_quantity, v_topping_price
        );
    END IF;

    CALL public.recalculate_order_total(p_order_id);
END;
$$;
