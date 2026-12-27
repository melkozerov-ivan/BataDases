INSERT INTO confectionery
(confectionery_id, address, opening_time, closing_time, rent_cost)
OVERRIDING USER VALUE
VALUES
(1, 'Москва, ул. Тверская, 10', '08:00', '22:00', 180000.00),
(2, 'Москва, ул. Арбат, 25', '09:00', '21:00', 145000.00);

INSERT INTO employee
(employee_id, confectionery_id, full_name, passport_data, position,
 hourly_rate, minimum_monthly_hours, password_hash, monthly_salary,
 hours_worked, role)
OVERRIDING USER VALUE
VALUES
(1, 1, 'Иванова Анна Сергеевна', 'TEST-PASSPORT-001', 'Кондитер',
 450.00, 120.00, 'demo_hash_employee_001', 0, 0, 'chef'),
(2, 1, 'Петров Максим Олегович', 'TEST-PASSPORT-002', 'Курьер',
 300.00, 100.00, 'demo_hash_employee_002', 0, 0, 'courier'),
(3, 2, 'Смирнова Елена Павловна', 'TEST-PASSPORT-003', 'Кондитер',
 430.00, 120.00, 'demo_hash_employee_003', 0, 0, 'chef');

INSERT INTO work_schedule
(schedule_id, employee_id, confectionery_id, work_date,
 start_time, end_time, break_start, break_end)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, DATE '2026-11-20', TIME '08:00', TIME '17:00', TIME '12:00', TIME '12:30'),
(2, 2, 1, DATE '2026-11-20', TIME '10:00', TIME '19:00', TIME '14:00', TIME '14:30'),
(3, 3, 2, DATE '2026-11-20', TIME '09:00', TIME '18:00', TIME '13:00', TIME '13:30');

INSERT INTO product (product_id, name)
OVERRIDING USER VALUE
VALUES
(1, 'Торт «Медовик»'),
(2, 'Чизкейк классический'),
(3, 'Эклер ванильный');

INSERT INTO recipe (recipe_id, product_id, chef_employee_id, description)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, 'Медовые коржи, сметанный крем, выдержка перед подачей 8 часов.'),
(2, 2, 1, 'Песочная основа, сливочный сыр, выпекание на водяной бане.'),
(3, 3, 3, 'Заварное тесто с ванильным кремом.');

INSERT INTO ingredient
(ingredient_id, confectionery_id, name, weight_grams, cost,
 calories_per_100g, expiration_date, average_daily_consumption)
OVERRIDING USER VALUE
VALUES
(1, 1, 'Мука пшеничная', 10000.000, 85.00, 334.00, DATE '2027-02-28', 1200.000),
(2, 1, 'Мёд', 3000.000, 420.00, 304.00, DATE '2027-06-30', 250.000),
(3, 1, 'Сметана 20%', 5000.000, 210.00, 206.00, DATE '2026-11-25', 700.000),
(4, 1, 'Сливочный сыр', 4000.000, 650.00, 342.00, DATE '2026-12-10', 500.000),
(5, 1, 'Сахар', 10000.000, 95.00, 399.00, DATE '2028-01-01', 900.000),
(6, 2, 'Яйца', 3000.000, 180.00, 157.00, DATE '2026-12-05', 350.000),
(7, 2, 'Молоко', 5000.000, 110.00, 60.00, DATE '2026-11-26', 600.000),
(8, 2, 'Ванильный экстракт', 500.000, 900.00, 288.00, DATE '2027-05-01', 30.000),
(9, 1, 'Яйца', 2500.000, 180.00, 157.00, DATE '2026-12-05', 300.000),
(10, 2, 'Мука пшеничная', 8000.000, 85.00, 334.00, DATE '2027-02-28', 1000.000);

INSERT INTO price_list
(price_list_id, name, confectionery_id, valid_from, valid_to)
OVERRIDING USER VALUE
VALUES
(1, 'Основное меню — Тверская', 1, DATE '2026-11-01', DATE '2026-12-31'),
(2, 'Основное меню — Арбат', 2, DATE '2026-11-01', NULL);

INSERT INTO price_list_position
(price_list_position_id, price_list_id, product_id, recipe_id,
 price, preparation_time_min, calories)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, 1, 1800.00, 90, 420.00),
(2, 1, 2, 2, 2200.00, 75, 390.00),
(3, 2, 3, 3, 180.00, 35, 260.00);

INSERT INTO recipe_ingredient
(recipe_id, ingredient_id, quantity, unit, taste_contribution_percent)
OVERRIDING USER VALUE
VALUES
(1, 1, 500.000, 'г', 35.00),
(1, 2, 180.000, 'г', 25.00),
(1, 3, 600.000, 'г', 40.00),
(2, 4, 700.000, 'г', 55.00),
(2, 5, 180.000, 'г', 15.00),
(2, 9, 150.000, 'г', 30.00),
(3, 10, 200.000, 'г', 25.00),
(3, 6, 120.000, 'г', 25.00),
(3, 7, 250.000, 'мл', 35.00),
(3, 8, 5.000, 'мл', 15.00);

INSERT INTO alternative_group (group_id, recipe_id, group_name)
OVERRIDING USER VALUE
VALUES
(1, 1, 'Вариант подсластителя'),
(2, 2, 'Вариант основы');

INSERT INTO alternative_group_ingredient
(group_id, ingredient_id, taste_contribution_percent)
OVERRIDING USER VALUE
VALUES
(1, 2, 100.00),
(1, 5, 100.00),
(2, 1, 100.00),
(2, 5, 100.00);

INSERT INTO topping_rule
(rule_id, product_id, ingredient_id, taste_reduction_percent)
OVERRIDING USER VALUE
VALUES
(1, 1, 5, 10.00),
(2, 2, 8, 5.00),
(3, 3, 5, 8.00);

INSERT INTO utensil (utensil_id, name, description)
OVERRIDING USER VALUE
VALUES
(1, 'Кондитерский миксер', 'Планетарный миксер для теста и кремов.'),
(2, 'Кольцо для торта 20 см', 'Разъёмное кондитерское кольцо.'),
(3, 'Кондитерский мешок', 'Многоразовый мешок для отсадки крема.');

INSERT INTO recipe_utensil (recipe_id, utensil_id)
OVERRIDING USER VALUE
VALUES
(1, 1), (1, 2), (1, 3),
(2, 1), (2, 2),
(3, 1), (3, 3);

INSERT INTO store (store_id, name, address)
OVERRIDING USER VALUE
VALUES
(1, 'Снабжение Плюс', 'Москва, ул. Складочная, 5'),
(2, 'ПрофКондитер', 'Москва, ул. Промышленная, 12');

INSERT INTO store_assortment
(assortment_item_id, store_id, ingredient_id, utensil_id,
 ingredient_price, ingredient_stock_quantity, utensil_price, utensil_stock_quantity)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, NULL, 85.00, 10000.000, NULL, NULL),
(2, 1, 5, NULL, 95.00, 15000.000, NULL, NULL),
(3, 2, NULL, 1, NULL, NULL, 24500.00, 3),
(4, 2, NULL, 3, NULL, NULL, 350.00, 50);

INSERT INTO customer_order
(order_id, confectionery_id, price_list_id, order_datetime, customer_name)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, TIMESTAMP '2026-11-19 10:15:00', 'Алексей Морозов'),
(2, 1, 1, TIMESTAMP '2026-11-19 11:30:00', 'Ольга Кузнецова'),
(3, 2, 2, TIMESTAMP '2026-11-19 12:05:00', 'Дмитрий Волков');

INSERT INTO order_item
(order_item_id, order_id, price_list_position_id, topping_ingredient_id,
 quantity, unit_price, production_quantity, topping_price)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, 5, 1.000, 1800.00, 1.000, 100.00),
(2, 1, 2, NULL, 1.000, 2200.00, 1.000, 0.00),
(3, 2, 3, 8, 4.000, 180.00, 4.000, 40.00),
(4, 3, 3, NULL, 2.000, 180.00, 2.000, 0.00);

INSERT INTO order_exclusion (order_item_id, ingredient_id)
OVERRIDING USER VALUE
VALUES
(1, 2),
(3, 5);

INSERT INTO delivery_note
(waybill_id, order_id, courier_employee_id, delivery_datetime,
 delivery_address, customer_name, customer_signature, claim_text, return_status)
OVERRIDING USER VALUE
VALUES
(1, 1, 2, TIMESTAMP '2026-11-19 13:00:00',
 'Москва, ул. Лесная, 7', 'Алексей Морозов', 'Получено: А. Морозов', NULL, 'delivered');

INSERT INTO ingredient_stock
(stock_id, confectionery_id, ingredient_id, quantity_grams, quantity_pieces)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, 8500.000, 0),
(2, 1, 2, 2500.000, 0),
(3, 1, 3, 4200.000, 0),
(4, 1, 4, 3000.000, 0),
(5, 1, 5, 9000.000, 0),
(6, 2, 6, 2600.000, 0),
(7, 2, 7, 4100.000, 0),
(8, 2, 8, 420.000, 0),
(9, 1, 9, 2100.000, 0),
(10, 2, 10, 7000.000, 0);

INSERT INTO action_log
(audit_id, user_employee_id, action_type, entity_name, entity_id, action_datetime)
OVERRIDING USER VALUE
VALUES
(1, 1, 'CREATE', 'customer_order', '1', TIMESTAMP '2026-11-19 10:15:05'),
(2, 1, 'CREATE', 'customer_order', '2', TIMESTAMP '2026-11-19 11:30:05'),
(3, 3, 'UPDATE', 'ingredient_stock', '8', TIMESTAMP '2026-11-19 12:10:00');

INSERT INTO branch_utensil
(branch_utensil_id, confectionery_id, utensil_id, quantity)
OVERRIDING USER VALUE
VALUES
(1, 1, 1, 1.000),
(2, 1, 2, 4.000),
(3, 1, 3, 10.000),
(4, 2, 1, 1.000),
(5, 2, 3, 6.000);

