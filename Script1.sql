WITH order_amounts AS (
    SELECT order_id,
           SUM(quantity * (unit_price + COALESCE(topping_price, 0))) AS revenue
    FROM order_item
    GROUP BY order_id
),
branch_orders AS (
    SELECT o.confectionery_id,
           COUNT(*) AS order_count,
           SUM(oa.revenue) AS revenue,
           COUNT(DISTINCT o.customer_name) AS customer_count
    FROM customer_order AS o
    LEFT JOIN order_amounts AS oa ON oa.order_id = o.order_id
    GROUP BY o.confectionery_id
),
branch_ingredients AS (
    SELECT confectionery_id, COUNT(*) AS ingredient_count
    FROM ingredient
    GROUP BY confectionery_id
)
SELECT c.confectionery_id                  AS "Номер кондитерской",
       c.address                           AS "Адрес кондитерской",
       c.rent_cost                         AS "Стоимость аренды",
       COALESCE(bo.order_count, 0)          AS "Количество заказов",
       COALESCE(bo.revenue, 0)              AS "Доход кондитерской",
       COALESCE(bo.customer_count, 0)       AS "Количество клиентов",
       COALESCE(bi.ingredient_count, 0)     AS "Количество ингредиентов"
FROM confectionery AS c
LEFT JOIN branch_orders AS bo USING (confectionery_id)
LEFT JOIN branch_ingredients AS bi USING (confectionery_id)
ORDER BY c.confectionery_id;