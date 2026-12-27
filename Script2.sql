WITH ingredient_uses AS (
    SELECT ri.ingredient_id, oi.order_id, FALSE AS is_topping
    FROM order_item AS oi
    JOIN price_list_position AS pp
      ON pp.price_list_position_id = oi.price_list_position_id
    JOIN recipe_ingredient AS ri ON ri.recipe_id = pp.recipe_id
    WHERE NOT EXISTS (
        SELECT 1
        FROM order_exclusion AS oe
        WHERE oe.order_item_id = oi.order_item_id
          AND oe.ingredient_id = ri.ingredient_id
    )

    UNION ALL

    SELECT oi.topping_ingredient_id, oi.order_id, TRUE
    FROM order_item AS oi
    WHERE oi.topping_ingredient_id IS NOT NULL
)
SELECT i.name                                     AS "Название ингредиента",
       COUNT(*)                                   AS "Суммарное количество использований",
       COUNT(DISTINCT iu.order_id)                AS "Количество заказов с ингредиентом",
       COUNT(*) FILTER (WHERE iu.is_topping)      AS "Количество топингов с ингредиентом"
FROM ingredient_uses AS iu
JOIN ingredient AS i USING (ingredient_id)
GROUP BY i.name
ORDER BY COUNT(*) DESC, i.name;