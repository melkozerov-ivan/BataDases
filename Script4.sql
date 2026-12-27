WITH effects AS (
    SELECT ri.ingredient_id, r.product_id,
           'positive' AS effect_type,
           ri.taste_contribution_percent AS effect
    FROM recipe_ingredient AS ri
    JOIN recipe AS r USING (recipe_id)
    WHERE ri.taste_contribution_percent > 0

    UNION ALL

    SELECT tr.ingredient_id, tr.product_id,
           'negative', -tr.taste_reduction_percent
    FROM topping_rule AS tr
    WHERE tr.taste_reduction_percent > 0

    UNION ALL

    SELECT ai.ingredient_id, r.product_id,
           'substitute', ai.taste_contribution_percent
    FROM alternative_group_ingredient AS ai
    JOIN alternative_group AS ag USING (group_id)
    JOIN recipe AS r USING (recipe_id)
),
product_effects AS (
    SELECT ingredient_id, product_id, effect_type,
           AVG(effect::numeric) AS average_effect
    FROM effects
    GROUP BY ingredient_id, product_id, effect_type
)
SELECT i.name AS "Название ингредиента",
       i.ingredient_id AS "ID ингредиента",
       COUNT(*) FILTER (WHERE pe.effect_type = 'positive')
           AS "Изделий с положительным влиянием",
       ROUND(AVG(pe.average_effect) FILTER (WHERE pe.effect_type = 'positive'), 2)
           AS "Среднее положительное влияние, %",
       COUNT(*) FILTER (WHERE pe.effect_type = 'negative')
           AS "Изделий с отрицательным влиянием",
       ROUND(AVG(pe.average_effect) FILTER (WHERE pe.effect_type = 'negative'), 2)
           AS "Среднее отрицательное влияние, %",
       COUNT(*) FILTER (WHERE pe.effect_type = 'substitute')
           AS "Изделий, где ингредиент может быть заменителем",
       ROUND(AVG(pe.average_effect) FILTER (WHERE pe.effect_type = 'substitute'), 2)
           AS "Среднее влияние заменителя, %",
       COUNT(DISTINCT pe.product_id) AS "Всего изделий"
FROM ingredient AS i
LEFT JOIN product_effects AS pe USING (ingredient_id)
GROUP BY i.ingredient_id, i.name
ORDER BY COUNT(DISTINCT pe.product_id) DESC, i.name, i.ingredient_id;