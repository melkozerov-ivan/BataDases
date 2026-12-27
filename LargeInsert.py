import argparse
from collections import Counter
from datetime import date, datetime, time, timedelta
from decimal import Decimal
import os
import random
import sys
from uuid import uuid4

COLUMNS = {
    "confectionery": "confectionery_id address opening_time closing_time rent_cost",
    "employee": "employee_id confectionery_id full_name passport_data position hourly_rate minimum_monthly_hours password_hash monthly_salary hours_worked role",
    "work_schedule": "schedule_id employee_id confectionery_id work_date start_time end_time break_start break_end",
    "product": "product_id name",
    "recipe": "recipe_id product_id chef_employee_id description",
    "ingredient": "ingredient_id confectionery_id name weight_grams cost calories_per_100g expiration_date average_daily_consumption",
    "price_list": "price_list_id name confectionery_id valid_from valid_to",
    "price_list_position": "price_list_position_id price_list_id product_id recipe_id price preparation_time_min calories",
    "recipe_ingredient": "recipe_id ingredient_id quantity unit taste_contribution_percent",
    "alternative_group": "group_id recipe_id group_name",
    "alternative_group_ingredient": "group_id ingredient_id taste_contribution_percent",
    "topping_rule": "rule_id product_id ingredient_id taste_reduction_percent",
    "utensil": "utensil_id name description",
    "recipe_utensil": "recipe_id utensil_id",
    "store": "store_id name address",
    "store_assortment": "assortment_item_id store_id ingredient_id utensil_id ingredient_price ingredient_stock_quantity utensil_price utensil_stock_quantity",
    "customer_order": "order_id confectionery_id price_list_id order_datetime customer_name",
    "order_item": "order_item_id order_id price_list_position_id topping_ingredient_id quantity unit_price production_quantity topping_price",
    "order_exclusion": "order_item_id ingredient_id",
    "delivery_note": "waybill_id order_id courier_employee_id delivery_datetime delivery_address customer_name customer_signature claim_text return_status",
    "ingredient_stock": "stock_id confectionery_id ingredient_id quantity_grams quantity_pieces",
    "action_log": "audit_id user_employee_id action_type entity_name entity_id action_datetime",
    "branch_utensil": "branch_utensil_id confectionery_id utensil_id quantity",
}
COMPOSITE = {
    "recipe_ingredient", "alternative_group_ingredient",
    "recipe_utensil", "order_exclusion",
}
ALIASES = {
    "chef_employee_id": "employee_id", "courier_employee_id": "employee_id",
    "user_employee_id": "employee_id", "topping_ingredient_id": "ingredient_id",
}
IDENTITIES = {
    table: columns.split()[0] for table, columns in COLUMNS.items()
    if table not in COMPOSITE
}
PARENTS = {column: table for table, column in IDENTITIES.items()}
FOREIGN_KEYS = {
    (table, column, PARENTS[ALIASES.get(column, column)], ALIASES.get(column, column))
    for table, columns in COLUMNS.items()
    for column in columns.split()
    if column != IDENTITIES.get(table) and ALIASES.get(column, column) in PARENTS
}

STOCK = {
    # Название, цена за кг, ккал на 100 г, срок хранения в днях.
    "мука": ("Мука пшеничная", 85, 334, 180),
    "мёд": ("Мёд цветочный", 420, 304, 365),
    "сметана": ("Сметана 20%", 210, 206, 12),
    "сыр": ("Сливочный сыр", 650, 342, 25),
    "сахар": ("Сахар-песок", 95, 399, 365),
    "яйца": ("Яйца куриные", 180, 157, 25),
    "молоко": ("Молоко 3,2%", 110, 60, 10),
    "ваниль": ("Ванильный экстракт", 900, 288, 180),
    "какао": ("Какао-порошок", 560, 289, 180),
    "шоколад": ("Шоколадная стружка", 730, 540, 90),
}
PRODUCTS = (
    ("Торт «Медовик»", "Медовые коржи со сметанным кремом.", 1800, 90, 420,
     1, (("мука", 500), ("мёд", 180), ("сметана", 600))),
    ("Чизкейк классический", "Песочная основа и начинка из сливочного сыра.", 2200,
     75, 390, 1, (("сыр", 700), ("сахар", 180), ("яйца", 150))),
    ("Эклер ванильный", "Заварное тесто с ванильным кремом.", 180, 35, 260,
     2, (("мука", 200), ("яйца", 120), ("молоко", 250))),
    ("Торт «Прага»", "Шоколадный бисквит, крем и шоколадная глазурь.", 2050, 95, 410,
     1, (("мука", 250), ("какао", 50), ("яйца", 180))),
)
FORMATS = ("фирменный", "семейный", "по заказу", "подарочный", "выходного дня")
OPTIONAL_COLUMNS = {
    "work_schedule": {"weekday"},
    "customer_order": {"total_amount"},
    "topping_rule": {"portion_grams", "portion_price"},
}


def unique_value(used, generate):
    for _ in range(1000):
        value = generate()
        if value.casefold() not in used:
            used.add(value.casefold())
            return value
    raise ValueError("Не удалось подобрать свободное название или адрес.")


def positive(value):
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("Укажите целое число от 1.")
    return number


def verify_schema(cur, schema):
    cur.execute("""
        SELECT cls.relname, att.attname, att.attidentity
        FROM pg_catalog.pg_class cls
        JOIN pg_catalog.pg_namespace ns ON ns.oid = cls.relnamespace
        JOIN pg_catalog.pg_attribute att ON att.attrelid = cls.oid
        WHERE ns.nspname = %s AND cls.relkind IN ('r', 'p')
          AND cls.relname::text = ANY(%s)
          AND att.attnum > 0 AND NOT att.attisdropped
    """, (schema, list(COLUMNS)))
    actual = {(table, col): identity for table, col, identity in cur}
    problems = []
    for table, columns in COLUMNS.items():
        expected = set(columns.split())
        found = {col for name, col in actual if name == table}
        found -= OPTIONAL_COLUMNS.get(table, set())
        if expected != found:
            problems.append(f"{table}: отсутствуют {sorted(expected - found)}, "
                            f"лишние {sorted(found - expected)}")
    expected_identity = {(table, col): "a" for table, col in IDENTITIES.items()}
    if {key: value for key, value in actual.items() if value} != expected_identity:
        problems.append("Ожидались 19 столбцов GENERATED ALWAYS AS IDENTITY.")

    cur.execute("""
        SELECT src.relname, con.contype, con.confupdtype,
               ARRAY(SELECT a.attname::text FROM unnest(con.conkey)
                     WITH ORDINALITY AS k(num, pos)
                     JOIN pg_catalog.pg_attribute a
                       ON a.attrelid = con.conrelid AND a.attnum = k.num
                     ORDER BY k.pos),
               dst.relname, dn.nspname,
               ARRAY(SELECT a.attname::text FROM unnest(con.confkey)
                     WITH ORDINALITY AS k(num, pos)
                     JOIN pg_catalog.pg_attribute a
                       ON a.attrelid = con.confrelid AND a.attnum = k.num
                     ORDER BY k.pos)
        FROM pg_catalog.pg_constraint con
        JOIN pg_catalog.pg_class src ON src.oid = con.conrelid
        JOIN pg_catalog.pg_namespace sn ON sn.oid = src.relnamespace
        LEFT JOIN pg_catalog.pg_class dst ON dst.oid = con.confrelid
        LEFT JOIN pg_catalog.pg_namespace dn ON dn.oid = dst.relnamespace
        WHERE sn.nspname = %s AND src.relname::text = ANY(%s)
          AND con.contype IN ('p', 'f')
    """, (schema, list(COLUMNS)))
    primary_keys = {}
    actual_fks = set()
    for table, kind, update, cols, parent, parent_schema, refs in cur:
        if kind == "p":
            primary_keys[table] = set(cols)
        elif update == "r" and parent_schema == schema and len(cols) == len(refs) == 1:
            actual_fks.add((table, cols[0], parent, refs[0]))
        else:
            problems.append(f"{table}({', '.join(cols)}): неожиданный внешний ключ.")
    for table, columns in COLUMNS.items():
        expected = set(columns.split()[:2 if table in COMPOSITE else 1])
        if primary_keys.get(table) != expected:
            problems.append(f"{table}: ожидался PK {sorted(expected)}.")
    for fk in sorted(FOREIGN_KEYS - actual_fks):
        problems.append(f"Отсутствует FK с ON UPDATE RESTRICT: {fk}.")
    for fk in sorted(actual_fks - FOREIGN_KEYS):
        problems.append(f"Неожиданный FK: {fk}.")
    if problems:
        raise ValueError(f"Схема {schema!r} отличается от ожидаемой:\n- " + "\n- ".join(problems))
    return set(actual)


class Inserts:
    def __init__(self, cur, schema, sql, actual):
        from psycopg import DatabaseError

        self.cur = cur
        self.database_error = DatabaseError
        self.counts = Counter()
        self.statements = {}
        self.sql = sql
        self.schema = schema
        self.has_portions = all(("topping_rule", col) in actual
                                for col in OPTIONAL_COLUMNS["topping_rule"])
        self.has_totals = ("customer_order", "total_amount") in actual
        for table, names in COLUMNS.items():
            key = IDENTITIES.get(table)
            columns = [name for name in names.split() if name != key]
            if table == "topping_rule" and self.has_portions:
                columns.extend(["portion_grams", "portion_price"])
            statement = sql.SQL("INSERT INTO {} ({}) VALUES ({})").format(
                sql.Identifier(schema, table),
                sql.SQL(", ").join(map(sql.Identifier, columns)),
                sql.SQL(", ").join(sql.Placeholder() for _ in columns),
            )
            if key:
                statement += sql.SQL(" RETURNING {}").format(sql.Identifier(key))
            self.statements[table] = statement

    def catalog(self, table, column="name"):
        sql = self.sql
        self.cur.execute(sql.SQL("SELECT {}, {} FROM {}").format(
            sql.Identifier(column), sql.Identifier(IDENTITIES[table]),
            sql.Identifier(self.schema, table)))
        return {value.casefold(): key for value, key in self.cur if value}

    def add(self, table, *values):
        try:
            self.cur.execute(self.statements[table], values)
        except self.database_error as exc:
            raise ValueError(f"{table}: {exc}") from exc
        self.counts[table] += 1
        if table in IDENTITIES:
            return self.cur.fetchone()[0]
        return None


def seed_data(db, args, fake):
    rng = random.Random(args.seed)
    fake.seed_instance(args.seed)
    tag = uuid4().hex[:12]
    today = date.today()
    first_date = today - timedelta(days=args.days - 1)
    opening, closing = time(8), time(22)
    addresses = set(db.catalog("store", "address")) | set(db.catalog("confectionery", "address"))
    product_names = set(db.catalog("product"))
    store_names = set(db.catalog("store"))
    menu_names = set(db.catalog("price_list"))
    existing_utensils = db.catalog("utensil")

    def address_in_moscow():
        return f"Москва, {fake.street_name()}, д. {rng.randint(1, 90)}"

    def collection():
        adjective = rng.choice(("Летняя", "Зимняя", "Весенняя", "Осенняя", "Сладкая",
                                "Лунная", "Майская", "Утренняя", "Вечерняя", "Медовая"))
        noun = rng.choice(("сказка", "мечта", "симфония", "мелодия", "фантазия",
                           "акварель", "звезда", "гармония", "соната", "рапсодия"))
        return f"{adjective} {noun}"

    def supplier():
        brand = rng.choice(("Мир кондитера", "Сладкий дом", "Пекарская лавка",
                            "Всё для выпечки", "Кондитерский двор", "Мастер крема"))
        return f"{brand} «{collection()}»"

    utensils = [
        existing_utensils.get(name.casefold()) or db.add("utensil", name, description)
        for name, description in (
            ("Планетарный миксер", "Взбивание кремов и замес теста."),
            ("Кольцо для торта 20 см", "Сборка и формовка тортов."),
            ("Кондитерский мешок", "Отсадка теста и крема."),
        )
    ]
    stores = [
        db.add("store", unique_value(store_names, supplier),
               unique_value(addresses, address_in_moscow))
        for _ in range(args.stores)
    ]
    for store in stores:
        for utensil, price, amount in zip(utensils, (24500, 780, 350), (3, 24, 50)):
            db.add("store_assortment", store, None, utensil, None, None, price, amount)

    branch_menus = []
    for branch_no in range(args.branches):
        address = unique_value(addresses, address_in_moscow)
        street = address.split(", ", 1)[1].rsplit(", д.", 1)[0]
        branch = db.add("confectionery", address, opening, closing,
                        rng.randrange(120000, 240001, 5000))
        chefs, couriers = [], []
        for i in range(args.employees_per_branch):
            is_chef = i % 2 == 0
            role, position = ("chef", "Кондитер") if is_chef else ("courier", "Курьер")
            rate = rng.randrange(430, 651, 10) if is_chef else rng.randrange(300, 451, 10)
            employee = db.add(
                "employee", branch, fake.name(), f"Т{tag[:8]}{branch_no:03x}{i:03x}",
                position, rate, 120 if is_chef else 100,
                f"demo_hash_{tag}_{branch_no}_{i}", 0, 0, role,
            )
            (chefs if is_chef else couriers).append(employee)
            shift_start, shift_end = (time(8), time(17)) if is_chef else (time(10), time(19))
            break_start = time(12 if is_chef else 14)
            break_end = break_start.replace(minute=30)
            for day in range(args.shifts_per_employee):
                shift_date = first_date + timedelta(days=day)
                db.add("work_schedule", employee, branch, shift_date, shift_start,
                       shift_end, break_start, break_end)

        ingredients = {}
        for key, (name, price, calories, shelf_life) in STOCK.items():
            weight = rng.randrange(5000, 16001, 500)
            ingredient = db.add("ingredient", branch, name, weight, price, calories,
                                today + timedelta(days=shelf_life), weight // 10)
            ingredients[key] = ingredient
            db.add("ingredient_stock", branch, ingredient, weight, 0)
            for store in stores:
                db.add("store_assortment", store, ingredient, None,
                       price, weight * 3, None, None)

        for utensil, quantity in zip(utensils, (1, 4, 10)):
            db.add("branch_utensil", branch, utensil, quantity)
        menu_name = f"Основное меню — {street}"
        if menu_name.casefold() in menu_names:
            menu_name = unique_value(menu_names, lambda: f"Меню «{collection()}» — {street}")
        menu_names.add(menu_name.casefold())
        menu = db.add("price_list", menu_name, branch, first_date, None)
        positions = []
        topping = ingredients["шоколад"]
        for i in range(args.products_per_branch):
            name, description, base, minutes, calories, utensil_no, components = (
                PRODUCTS[i % len(PRODUCTS)]
            )
            variety = FORMATS[(i // len(PRODUCTS)) % len(FORMATS)]
            label = f"{name}, {variety}"
            if label.casefold() in product_names:
                label = unique_value(product_names, lambda: f"{name}, {variety} — «{collection()}»")
            else:
                product_names.add(label.casefold())
            product = db.add("product", label)
            recipe = db.add("recipe", product, rng.choice(chefs), description)
            for (key, weight), contribution in zip(components, (45, 30, 25)):
                db.add("recipe_ingredient", recipe, ingredients[key], weight, "г", contribution)
            group = db.add("alternative_group", recipe, "Вариант аромата")
            for key in ("ваниль", "какао"):
                db.add("alternative_group_ingredient", group, ingredients[key], 100)
            for utensil in (utensils[0], utensils[utensil_no]):
                db.add("recipe_utensil", recipe, utensil)
            portions = (10, 40) if db.has_portions else ()
            db.add("topping_rule", product, topping, 8, *portions)
            price = Decimal(base + rng.randrange(0, 21, 5))
            position = db.add("price_list_position", menu, product, recipe, price, minutes, calories)
            positions.append((position, price, minutes, ingredients[components[1][0]]))
        branch_menus.append((branch, menu, chefs, couriers, topping, positions))

    for i in range(args.orders):
        branch, menu, chefs, couriers, topping, positions = branch_menus[i % args.branches]
        day = first_date + timedelta(days=rng.randrange(args.days))
        ordered_at = datetime.combine(day, time(10)) + timedelta(minutes=rng.randrange(361))
        customer = fake.name()
        order = db.add("customer_order", branch, menu, ordered_at, customer)
        selected = rng.sample(positions, rng.randint(1, args.max_items))
        for index, (position, price, _, excluded_ingredient) in enumerate(selected):
            has_topping = rng.random() < 0.3
            quantity = rng.randint(1, 4) if price < 500 else 1
            item = db.add("order_item", order, position, topping if has_topping else None,
                          quantity, price, quantity, 40 if has_topping else 0)
            if (i == 0 and index == 0) or rng.random() < 0.12:
                db.add("order_exclusion", item, excluded_ingredient)
        if i == 0 or rng.random() < 0.65:
            delivered_at = ordered_at + timedelta(minutes=max(row[2] for row in selected) + 35)
            db.add("delivery_note", order, rng.choice(couriers), delivered_at,
                   f"Москва, {fake.street_address()}", customer,
                   f"Получено: {customer}", None, "delivered")
        db.add("action_log", rng.choice(chefs), "CREATE", "customer_order", str(order),
               ordered_at + timedelta(seconds=5))
        if db.has_totals:
            db.cur.execute(db.sql.SQL("""
                UPDATE {} SET total_amount = (
                    SELECT SUM(quantity * (unit_price + COALESCE(topping_price, 0)))
                    FROM {} WHERE order_id = %s
                ) WHERE order_id = %s
            """).format(db.sql.Identifier(db.schema, "customer_order"),
                        db.sql.Identifier(db.schema, "order_item")), (order, order))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--schema", default=os.environ.get("PGSCHEMA", "public"))
    parser.add_argument("--branches", type=positive, default=10)
    parser.add_argument("--employees-per-branch", type=positive, default=10)
    parser.add_argument("--products-per-branch", type=positive, default=5)
    parser.add_argument("--stores", type=positive, default=3)
    parser.add_argument("--orders", type=positive, default=1000)
    parser.add_argument("--max-items", type=positive, default=4)
    parser.add_argument("--days", type=positive, default=30)
    parser.add_argument("--shifts-per-employee", type=positive, default=5)
    parser.add_argument("--seed", type=int)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check-schema", action="store_true", help="Сверить структуру без вставки.")
    mode.add_argument("--dry-run", action="store_true", help="Вставить данные, проверить и откатить.")
    args = parser.parse_args()
    if not args.check_schema:
        if args.employees_per_branch < 2:
            parser.error("Нужно минимум два сотрудника на филиал.")
        if args.max_items > args.products_per_branch:
            parser.error("--max-items не может превышать --products-per-branch.")
        if args.shifts_per_employee > args.days:
            parser.error("--shifts-per-employee не может превышать --days.")
    if not os.environ.get("PGDATABASE"):
        parser.error("Укажите имя базы в переменной окружения PGDATABASE.")
    try:
        import psycopg
        from psycopg import sql
        from faker import Faker
    except ImportError:
        print('Установите зависимости: python -m pip install "psycopg[binary]" Faker',
              file=sys.stderr)
        return 2
    try:
        with psycopg.connect(connect_timeout=10, autocommit=True) as conn:
            with conn.transaction(force_rollback=args.dry_run), conn.cursor() as cur:
                actual = verify_schema(cur, args.schema)
                if not args.check_schema:
                    cur.execute("SELECT pg_advisory_xact_lock(hashtext(%s))",
                                ("seed_confectionery:" + args.schema,))
                    db = Inserts(cur, args.schema, sql, actual)
                    seed_data(db, args, Faker("ru_RU"))
                    cur.execute("SET CONSTRAINTS ALL IMMEDIATE")
    except (psycopg.Error, ValueError, OverflowError) as exc:
        print(f"Запуск завершился ошибкой: {exc}", file=sys.stderr)
        return 1
    if args.check_schema:
        print(f"Схема {args.schema}: проверены столбцы, PK, IDENTITY и FK.")
    else:
        print("Пробная вставка прошла, транзакция отменена." if args.dry_run
              else "Данные добавлены.")
        for table in COLUMNS:
            print(f"{table:30} {db.counts[table]:8,}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
