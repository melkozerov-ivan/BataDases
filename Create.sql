CREATE TABLE confectionery (
    confectionery_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    address varchar(255) NOT NULL,
    opening_time time NOT NULL,
    closing_time time NOT NULL,
    rent_cost numeric(12,2) NOT NULL CHECK (rent_cost >= 0),
    CHECK (opening_time <> closing_time)
);

CREATE TABLE employee (
    employee_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    full_name varchar(200) NOT NULL,
    passport_data varchar(100) NOT NULL UNIQUE,
    position varchar(40) NOT NULL,
    hourly_rate numeric(10,2) NOT NULL CHECK (hourly_rate >= 0),
    minimum_monthly_hours numeric(6,2) NOT NULL CHECK (minimum_monthly_hours >= 0),
    password_hash varchar(255) NOT NULL UNIQUE,
    monthly_salary numeric(12,2) NOT NULL DEFAULT 0 CHECK (monthly_salary >= 0),
    hours_worked numeric(6,2) NOT NULL DEFAULT 0 CHECK (hours_worked >= 0),
    role varchar(40) NOT NULL
);

CREATE TABLE work_schedule (
    schedule_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_id integer NOT NULL REFERENCES employee(employee_id) ON UPDATE RESTRICT,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    work_date date NOT NULL,
    start_time time NOT NULL,
    end_time time NOT NULL,
    break_start time,
    break_end time,
    CHECK (start_time <> end_time),
    CHECK ((break_start IS NULL AND break_end IS NULL)
        OR (break_start IS NOT NULL AND break_end IS NOT NULL)),
    UNIQUE (employee_id, work_date, start_time)
);

CREATE TABLE product (
    product_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(150) NOT NULL UNIQUE
);

CREATE TABLE recipe (
    recipe_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id integer NOT NULL REFERENCES product(product_id) ON UPDATE RESTRICT,
    chef_employee_id integer NOT NULL REFERENCES employee(employee_id) ON UPDATE RESTRICT,
    description text
);

CREATE TABLE ingredient (
    ingredient_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    name varchar(150) NOT NULL,
    weight_grams numeric(10,3) NOT NULL DEFAULT 0 CHECK (weight_grams >= 0),
    cost numeric(12,2) NOT NULL CHECK (cost >= 0),
    calories_per_100g numeric(8,2) NOT NULL CHECK (calories_per_100g >= 0),
    expiration_date date,
    average_daily_consumption numeric(10,3) NOT NULL DEFAULT 0
        CHECK (average_daily_consumption >= 0),
    UNIQUE (confectionery_id, name)
);

CREATE TABLE price_list (
    price_list_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(150) NOT NULL,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    valid_from date NOT NULL,
    valid_to date,
    CHECK (valid_to IS NULL OR valid_to >= valid_from)
);

CREATE TABLE price_list_position (
    price_list_position_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    price_list_id integer NOT NULL REFERENCES price_list(price_list_id) ON UPDATE RESTRICT,
    product_id integer NOT NULL REFERENCES product(product_id) ON UPDATE RESTRICT,
    recipe_id integer NOT NULL REFERENCES recipe(recipe_id) ON UPDATE RESTRICT,
    price numeric(12,2) NOT NULL CHECK (price >= 0),
    preparation_time_min integer NOT NULL CHECK (preparation_time_min >= 0),
    calories numeric(8,2) NOT NULL CHECK (calories >= 0),
    UNIQUE (price_list_id, product_id)
);

CREATE TABLE recipe_ingredient (
    recipe_id integer NOT NULL REFERENCES recipe(recipe_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    ingredient_id integer NOT NULL REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    quantity numeric(10,3) NOT NULL CHECK (quantity > 0),
    unit varchar(10) NOT NULL,
    taste_contribution_percent numeric(5,2) NOT NULL
        CHECK (taste_contribution_percent BETWEEN 0 AND 100),
    PRIMARY KEY (recipe_id, ingredient_id)
);

CREATE TABLE alternative_group (
    group_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    recipe_id integer NOT NULL REFERENCES recipe(recipe_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    group_name varchar(150) NOT NULL,
    UNIQUE (recipe_id, group_name)
);

CREATE TABLE alternative_group_ingredient (
    group_id integer NOT NULL REFERENCES alternative_group(group_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    ingredient_id integer NOT NULL REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    taste_contribution_percent numeric(5,2) NOT NULL
        CHECK (taste_contribution_percent BETWEEN 0 AND 100),
    PRIMARY KEY (group_id, ingredient_id)
);

CREATE TABLE topping_rule (
    rule_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id integer NOT NULL REFERENCES product(product_id) ON UPDATE RESTRICT,
    ingredient_id integer NOT NULL REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    taste_reduction_percent numeric(5,2) NOT NULL
        CHECK (taste_reduction_percent BETWEEN 0 AND 100),
    UNIQUE (product_id, ingredient_id)
);

CREATE TABLE utensil (
    utensil_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(150) NOT NULL UNIQUE,
    description text
);

CREATE TABLE recipe_utensil (
    recipe_id integer NOT NULL REFERENCES recipe(recipe_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    utensil_id integer NOT NULL REFERENCES utensil(utensil_id) ON UPDATE RESTRICT,
    PRIMARY KEY (recipe_id, utensil_id)
);

CREATE TABLE store (
    store_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(150) NOT NULL,
    address varchar(255) NOT NULL
);

CREATE TABLE store_assortment (
    assortment_item_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    store_id integer NOT NULL REFERENCES store(store_id) ON UPDATE RESTRICT,
    ingredient_id integer REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    utensil_id integer REFERENCES utensil(utensil_id) ON UPDATE RESTRICT,
    ingredient_price numeric(12,2),
    ingredient_stock_quantity numeric(10,3),
    utensil_price numeric(12,2),
    utensil_stock_quantity integer,
    CHECK (ingredient_id IS NOT NULL OR utensil_id IS NOT NULL),
    CHECK (ingredient_price IS NULL OR ingredient_price >= 0),
    CHECK (ingredient_stock_quantity IS NULL OR ingredient_stock_quantity >= 0),
    CHECK (utensil_price IS NULL OR utensil_price >= 0),
    CHECK (utensil_stock_quantity IS NULL OR utensil_stock_quantity >= 0)
);

CREATE TABLE customer_order (
    order_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    price_list_id integer NOT NULL REFERENCES price_list(price_list_id) ON UPDATE RESTRICT,
    order_datetime timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    customer_name varchar(200) NOT NULL
);

CREATE TABLE order_item (
    order_item_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id integer NOT NULL REFERENCES customer_order(order_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    price_list_position_id integer NOT NULL
        REFERENCES price_list_position(price_list_position_id) ON UPDATE RESTRICT,
    topping_ingredient_id integer REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    quantity numeric(10,3) NOT NULL CHECK (quantity > 0),
    unit_price numeric(12,2) NOT NULL CHECK (unit_price >= 0),
    production_quantity numeric(10,3) NOT NULL DEFAULT 0
        CHECK (production_quantity >= 0),
    topping_price numeric(12,2) NOT NULL DEFAULT 0 CHECK (topping_price >= 0)
);

CREATE TABLE order_exclusion (
    order_item_id integer NOT NULL REFERENCES order_item(order_item_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    ingredient_id integer NOT NULL REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    PRIMARY KEY (order_item_id, ingredient_id)
);

CREATE TABLE delivery_note (
    waybill_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id integer NOT NULL UNIQUE REFERENCES customer_order(order_id) ON UPDATE RESTRICT,
    courier_employee_id integer NOT NULL REFERENCES employee(employee_id) ON UPDATE RESTRICT,
    delivery_datetime timestamp NOT NULL,
    delivery_address varchar(255) NOT NULL,
    customer_name varchar(200) NOT NULL,
    customer_signature text,
    claim_text text,
    return_status varchar(30)
);

CREATE TABLE ingredient_stock (
    stock_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    ingredient_id integer NOT NULL REFERENCES ingredient(ingredient_id) ON UPDATE RESTRICT,
    quantity_grams numeric(12,3) NOT NULL DEFAULT 0 CHECK (quantity_grams >= 0),
    quantity_pieces integer NOT NULL DEFAULT 0 CHECK (quantity_pieces >= 0),
    UNIQUE (confectionery_id, ingredient_id)
);

CREATE TABLE action_log (
    audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_employee_id integer NOT NULL REFERENCES employee(employee_id) ON UPDATE RESTRICT,
    action_type varchar(50) NOT NULL,
    entity_name varchar(100) NOT NULL,
    entity_id varchar(100) NOT NULL,
    action_datetime timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE branch_utensil (
    branch_utensil_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    confectionery_id integer NOT NULL REFERENCES confectionery(confectionery_id) ON UPDATE RESTRICT,
    utensil_id integer NOT NULL REFERENCES utensil(utensil_id) ON UPDATE RESTRICT,
    quantity numeric(12,3) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
    UNIQUE (confectionery_id, utensil_id)
);
