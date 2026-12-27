BEGIN;
ANALYZE;
SHOW work_mem;

CREATE TEMP VIEW lab7_report_3 AS
WITH employee_branches AS (
    SELECT employee_id, confectionery_id FROM public.employee
    UNION
    SELECT employee_id, confectionery_id FROM public.work_schedule
),
branch_counts AS (
    SELECT employee_id, COUNT(confectionery_id) AS branch_count
    FROM employee_branches GROUP BY employee_id
),
order_amounts AS (
    SELECT order_id,
           SUM(quantity * (unit_price + COALESCE(topping_price, 0))) AS revenue
    FROM public.order_item
    GROUP BY order_id
),
delivery_counts AS (
    SELECT courier_employee_id AS employee_id, COUNT(*) AS waybill_count
    FROM public.delivery_note
    GROUP BY courier_employee_id
),
delivered_orders AS (
    SELECT DISTINCT courier_employee_id AS employee_id, order_id
    FROM public.delivery_note
    WHERE return_status = 'delivered'
),
delivery_revenue AS (
    SELECT d.employee_id, SUM(oa.revenue) AS revenue
    FROM delivered_orders AS d LEFT JOIN order_amounts AS oa USING (order_id)
    GROUP BY d.employee_id
),
recorded_checks AS (
    SELECT DISTINCT a.user_employee_id AS employee_id, o.order_id
    FROM public.action_log AS a
    JOIN public.customer_order AS o ON a.entity_id::text = o.order_id::text
    WHERE a.action_type = 'CREATE' AND a.entity_name = 'customer_order'
),
check_stats AS (
    SELECT rc.employee_id, COUNT(*) AS check_count, SUM(oa.revenue) AS revenue
    FROM recorded_checks AS rc LEFT JOIN order_amounts AS oa USING (order_id)
    GROUP BY rc.employee_id
)
SELECT e.employee_id AS "Номер работника",
       e.full_name AS "ФИО",
       e.position AS "Должность",
       COALESCE(bc.branch_count, 0) AS "Количество кондитерских",
       COALESCE(dc.waybill_count, 0) AS "Количество накладных",
       COALESCE(cs.check_count, 0) AS "Количество чеков",
       COALESCE(dr.revenue, 0) AS "Выручка с доставленных заказов",
       COALESCE(cs.revenue, 0) AS "Выручка по сформированным чекам"
FROM public.employee AS e
LEFT JOIN branch_counts AS bc USING (employee_id)
LEFT JOIN delivery_counts AS dc USING (employee_id)
LEFT JOIN delivery_revenue AS dr USING (employee_id)
LEFT JOIN check_stats AS cs USING (employee_id)
ORDER BY e.employee_id;

CREATE TEMP VIEW lab7_report_5 AS
WITH ingredient_counts AS (
    SELECT r.product_id, COUNT(DISTINCT ri.ingredient_id) AS ingredient_count
    FROM public.recipe AS r JOIN public.recipe_ingredient AS ri USING (recipe_id)
    GROUP BY r.product_id
),
utensil_counts AS (
    SELECT r.product_id, COUNT(DISTINCT ru.utensil_id) AS utensil_count
    FROM public.recipe AS r JOIN public.recipe_utensil AS ru USING (recipe_id)
    GROUP BY r.product_id
),
sales_per_order AS (
    SELECT pp.product_id, o.order_id, o.confectionery_id, SUM(oi.quantity) AS units,
           SUM(oi.quantity * (oi.unit_price + COALESCE(oi.topping_price, 0))) AS revenue
    FROM public.order_item AS oi
    JOIN public.price_list_position AS pp USING (price_list_position_id)
    JOIN public.customer_order AS o USING (order_id)
    GROUP BY pp.product_id, o.order_id, o.confectionery_id
),
sales AS (
    SELECT product_id, COUNT(*) AS order_count, AVG(units::numeric) AS average_units,
           SUM(revenue) AS revenue,
           COUNT(DISTINCT confectionery_id) AS historical_branch_count
    FROM sales_per_order GROUP BY product_id
),
current_offers AS (
    SELECT pp.product_id, COUNT(DISTINCT pl.confectionery_id) AS current_branch_count
    FROM public.price_list_position AS pp JOIN public.price_list AS pl USING (price_list_id)
    WHERE pl.valid_from <= CURRENT_DATE
      AND (pl.valid_to IS NULL OR pl.valid_to >= CURRENT_DATE)
    GROUP BY pp.product_id
)
SELECT p.name AS "Название продукции",
       COALESCE(ic.ingredient_count, 0) AS "Количество ингредиентов",
       COALESCE(uc.utensil_count, 0) AS "Количество используемой утвари",
       COALESCE(s.order_count, 0) AS "Количество заказов",
       ROUND(s.average_units, 2) AS "Среднее количество штук в заказе",
       COALESCE(s.revenue, 0) AS "Суммарная выручка",
       COALESCE(s.historical_branch_count, 0) AS "Кондитерских, где продавалась",
       COALESCE(co.current_branch_count, 0) AS "Кондитерских, где продаётся сейчас"
FROM public.product AS p
LEFT JOIN ingredient_counts AS ic USING (product_id)
LEFT JOIN utensil_counts AS uc USING (product_id)
LEFT JOIN sales AS s USING (product_id)
LEFT JOIN current_offers AS co USING (product_id)
ORDER BY COALESCE(s.revenue, 0) DESC, p.name, p.product_id;

CREATE TEMP VIEW lab7_rewrite_3 AS
WITH employee_branches AS (
    SELECT employee_id, confectionery_id FROM public.employee
    UNION
    SELECT employee_id, confectionery_id FROM public.work_schedule
),
branch_counts AS (
    SELECT employee_id, COUNT(confectionery_id) AS branch_count
    FROM employee_branches GROUP BY employee_id
),
order_amounts AS (
    SELECT order_id,
           SUM(quantity * (unit_price + COALESCE(topping_price, 0))) AS revenue
    FROM public.order_item
    GROUP BY order_id
),
delivery_by_order AS (
    SELECT courier_employee_id AS employee_id, order_id,
           COUNT(*) AS waybill_count,
           BOOL_OR(return_status = 'delivered') AS delivered
    FROM public.delivery_note
    GROUP BY courier_employee_id, order_id
),
delivery_stats AS (
    SELECT d.employee_id, SUM(d.waybill_count)::bigint AS waybill_count,
           SUM(oa.revenue) FILTER (WHERE d.delivered) AS revenue
    FROM delivery_by_order d
    LEFT JOIN order_amounts oa USING (order_id)
    GROUP BY d.employee_id
),
recorded_checks AS (
    SELECT DISTINCT a.user_employee_id AS employee_id, o.order_id
    FROM public.action_log AS a
    JOIN public.customer_order AS o ON a.entity_id::text = o.order_id::text
    WHERE a.action_type = 'CREATE' AND a.entity_name = 'customer_order'
),
check_stats AS (
    SELECT rc.employee_id, COUNT(*) AS check_count, SUM(oa.revenue) AS revenue
    FROM recorded_checks AS rc LEFT JOIN order_amounts AS oa USING (order_id)
    GROUP BY rc.employee_id
)
SELECT e.employee_id AS "Номер работника",
       e.full_name AS "ФИО",
       e.position AS "Должность",
       COALESCE(bc.branch_count, 0) AS "Количество кондитерских",
       COALESCE(ds.waybill_count, 0) AS "Количество накладных",
       COALESCE(cs.check_count, 0) AS "Количество чеков",
       COALESCE(ds.revenue, 0) AS "Выручка с доставленных заказов",
       COALESCE(cs.revenue, 0) AS "Выручка по сформированным чекам"
FROM public.employee AS e
LEFT JOIN branch_counts AS bc USING (employee_id)
LEFT JOIN delivery_stats AS ds USING (employee_id)
LEFT JOIN check_stats AS cs USING (employee_id)
ORDER BY e.employee_id;

CREATE TEMP VIEW lab7_rewrite_5 AS
WITH ingredient_counts AS (
    SELECT r.product_id, COUNT(DISTINCT ri.ingredient_id) AS ingredient_count
    FROM public.recipe AS r JOIN public.recipe_ingredient AS ri USING (recipe_id)
    GROUP BY r.product_id
),
utensil_counts AS (
    SELECT r.product_id, COUNT(DISTINCT ru.utensil_id) AS utensil_count
    FROM public.recipe AS r JOIN public.recipe_utensil AS ru USING (recipe_id)
    GROUP BY r.product_id
),
sales_per_order AS (
    SELECT pp.product_id, oi.order_id, SUM(oi.quantity) AS units,
           SUM(oi.quantity * (oi.unit_price + COALESCE(oi.topping_price, 0))) AS revenue
    FROM public.order_item AS oi
    JOIN public.price_list_position AS pp USING (price_list_position_id)
    GROUP BY pp.product_id, oi.order_id
),
sales_by_branch AS (
    SELECT s.product_id, o.confectionery_id,
           COUNT(*) AS order_count, COUNT(s.units) AS orders_with_units,
           SUM(s.units) AS total_units, SUM(s.revenue) AS revenue
    FROM sales_per_order AS s
    JOIN public.customer_order AS o USING (order_id)
    GROUP BY s.product_id, o.confectionery_id
),
sales AS (
    SELECT product_id, SUM(order_count)::bigint AS order_count,
           SUM(total_units)::numeric / NULLIF(SUM(orders_with_units), 0) AS average_units,
           SUM(revenue) AS revenue,
           COUNT(confectionery_id) AS historical_branch_count
    FROM sales_by_branch
    GROUP BY product_id
),
current_offers AS (
    SELECT pp.product_id, COUNT(DISTINCT pl.confectionery_id) AS current_branch_count
    FROM public.price_list_position AS pp JOIN public.price_list AS pl USING (price_list_id)
    WHERE pl.valid_from <= CURRENT_DATE
      AND (pl.valid_to IS NULL OR pl.valid_to >= CURRENT_DATE)
    GROUP BY pp.product_id
)
SELECT p.name AS "Название продукции",
       COALESCE(ic.ingredient_count, 0) AS "Количество ингредиентов",
       COALESCE(uc.utensil_count, 0) AS "Количество используемой утвари",
       COALESCE(s.order_count, 0) AS "Количество заказов",
       ROUND(s.average_units, 2) AS "Среднее количество штук в заказе",
       COALESCE(s.revenue, 0) AS "Суммарная выручка",
       COALESCE(s.historical_branch_count, 0) AS "Кондитерских, где продавалась",
       COALESCE(co.current_branch_count, 0) AS "Кондитерских, где продаётся сейчас"
FROM public.product AS p
LEFT JOIN ingredient_counts AS ic USING (product_id)
LEFT JOIN utensil_counts AS uc USING (product_id)
LEFT JOIN sales AS s USING (product_id)
LEFT JOIN current_offers AS co USING (product_id)
ORDER BY COALESCE(s.revenue, 0) DESC, p.name, p.product_id;

CREATE TEMP TABLE lab7_result_report_3 ON COMMIT DROP AS SELECT * FROM lab7_report_3;
CREATE TEMP TABLE lab7_result_report_5 ON COMMIT DROP AS SELECT * FROM lab7_report_5;
CREATE TEMP TABLE lab7_result_rewrite_5 ON COMMIT DROP AS SELECT * FROM lab7_rewrite_5;

SELECT '№3 — до оптимизации' AS stage;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM lab7_report_3;

SELECT '№5 — до оптимизации' AS stage;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM lab7_report_5;

SELECT '№5 — после переписывания' AS stage;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM lab7_rewrite_5;

CREATE INDEX lab7_final_order_amount_idx
    ON public.order_item (order_id) INCLUDE (quantity, unit_price, topping_price);

CREATE INDEX lab7_final_order_log_idx
    ON public.action_log ((entity_id::text)) INCLUDE (user_employee_id)
    WHERE action_type = 'CREATE' AND entity_name = 'customer_order';

ANALYZE;

CREATE TEMP TABLE lab7_result_indexed_3 ON COMMIT DROP AS SELECT * FROM lab7_rewrite_3;

SELECT '№3 — после переписывания и индексации' AS stage;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM lab7_rewrite_3;

SELECT 3 AS report, NOT EXISTS (
    (TABLE lab7_result_report_3 EXCEPT ALL TABLE lab7_result_indexed_3)
    UNION ALL
    (TABLE lab7_result_indexed_3 EXCEPT ALL TABLE lab7_result_report_3)
) AS same_rows
UNION ALL
SELECT 5, NOT EXISTS (
    (TABLE lab7_result_report_5 EXCEPT ALL TABLE lab7_result_rewrite_5)
    UNION ALL
    (TABLE lab7_result_rewrite_5 EXCEPT ALL TABLE lab7_result_report_5)
);

ROLLBACK;
