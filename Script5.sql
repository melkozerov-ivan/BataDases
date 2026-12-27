WITH ingredient_counts AS (
    SELECT r.product_id, COUNT(DISTINCT ri.ingredient_id) AS ingredient_count
    FROM recipe AS r
    JOIN recipe_ingredient AS ri USING (recipe_id)
    GROUP BY r.product_id
),
utensil_counts AS (
    SELECT r.product_id, COUNT(DISTINCT ru.utensil_id) AS utensil_count
    FROM recipe AS r
    JOIN recipe_utensil AS ru USING (recipe_id)
    GROUP BY r.product_id
),
sales_per_order AS (
    SELECT pp.product_id, o.order_id, o.confectionery_id,
           SUM(oi.quantity) AS units,
           SUM(oi.quantity * (oi.unit_price + COALESCE(oi.topping_price, 0)))
               AS revenue
    FROM order_item AS oi
    JOIN price_list_position AS pp USING (price_list_position_id)
    JOIN customer_order AS o USING (order_id)
    GROUP BY pp.product_id, o.order_id, o.confectionery_id
),
sales AS (
    SELECT product_id,
           COUNT(*) AS order_count,
           AVG(units::numeric) AS average_units,
           SUM(revenue) AS revenue,
           COUNT(DISTINCT confectionery_id) AS historical_branch_count
    FROM sales_per_order
    GROUP BY product_id
),
current_offers AS (
    SELECT pp.product_id,
           COUNT(DISTINCT pl.confectionery_id) AS current_branch_count
    FROM price_list_position AS pp
    JOIN price_list AS pl USING (price_list_id)
    WHERE pl.valid_from <= CURRENT_DATE
      AND (pl.valid_to IS NULL OR pl.valid_to >= CURRENT_DATE)
    GROUP BY pp.product_id
)
SELECT p.name                                      AS "Название продукции",
       COALESCE(ic.ingredient_count, 0)             AS "Количество ингредиентов",
       COALESCE(uc.utensil_count, 0)                AS "Количество используемой утвари",
       COALESCE(s.order_count, 0)                   AS "Количество заказов",
       ROUND(s.average_units, 2)                   AS "Среднее количество штук в заказе",
       COALESCE(s.revenue, 0)                       AS "Суммарная выручка",
       COALESCE(s.historical_branch_count, 0)       AS "Кондитерских, где продавалась",
       COALESCE(co.current_branch_count, 0)         AS "Кондитерских, где продаётся сейчас"
FROM product AS p
LEFT JOIN ingredient_counts AS ic USING (product_id)
LEFT JOIN utensil_counts AS uc USING (product_id)
LEFT JOIN sales AS s USING (product_id)
LEFT JOIN current_offers AS co USING (product_id)
ORDER BY COALESCE(s.revenue, 0) DESC, p.name, p.product_id;