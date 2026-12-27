WITH employee_branches AS (
    SELECT employee_id, confectionery_id FROM employee
    UNION
    SELECT employee_id, confectionery_id FROM work_schedule
),
branch_counts AS (
    SELECT employee_id, COUNT(confectionery_id) AS branch_count
    FROM employee_branches
    GROUP BY employee_id
),
order_amounts AS (
    SELECT order_id,
           SUM(quantity * (unit_price + COALESCE(topping_price, 0))) AS revenue
    FROM order_item
    GROUP BY order_id
),
delivery_counts AS (
    SELECT courier_employee_id AS employee_id, COUNT(*) AS waybill_count
    FROM delivery_note
    GROUP BY courier_employee_id
),
delivered_orders AS (
    SELECT DISTINCT courier_employee_id AS employee_id, order_id
    FROM delivery_note
    WHERE return_status = 'delivered'
),
delivery_revenue AS (
    SELECT d.employee_id, SUM(oa.revenue) AS revenue
    FROM delivered_orders AS d
    LEFT JOIN order_amounts AS oa USING (order_id)
    GROUP BY d.employee_id
),
recorded_checks AS (
    SELECT DISTINCT a.user_employee_id AS employee_id, o.order_id
    FROM action_log AS a
    JOIN customer_order AS o ON a.entity_id::text = o.order_id::text
    WHERE a.action_type = 'CREATE'
      AND a.entity_name = 'customer_order'
),
check_stats AS (
    SELECT rc.employee_id,
           COUNT(*) AS check_count,
           SUM(oa.revenue) AS revenue
    FROM recorded_checks AS rc
    LEFT JOIN order_amounts AS oa USING (order_id)
    GROUP BY rc.employee_id
)
SELECT e.employee_id                  AS "Номер работника",
       e.full_name                    AS "ФИО",
       e.position                     AS "Должность",
       COALESCE(bc.branch_count, 0)    AS "Количество кондитерских",
       COALESCE(dc.waybill_count, 0)   AS "Количество накладных",
       COALESCE(cs.check_count, 0)     AS "Количество чеков",
       COALESCE(dr.revenue, 0)        AS "Выручка с доставленных заказов",
       COALESCE(cs.revenue, 0)        AS "Выручка по сформированным чекам"
FROM employee AS e
LEFT JOIN branch_counts AS bc USING (employee_id)
LEFT JOIN delivery_counts AS dc USING (employee_id)
LEFT JOIN delivery_revenue AS dr USING (employee_id)
LEFT JOIN check_stats AS cs USING (employee_id)
ORDER BY e.employee_id;