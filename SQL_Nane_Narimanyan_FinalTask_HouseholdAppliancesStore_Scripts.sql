-- EPAM Database Basics Final Task
-- Nane Narimanyan
-- Subject area: Household Appliances Store
-- Database: household_appliances_db
-- Schema: appliance_store

-- Database creation must be executed separately
-- while connected to the postgres database.
-- Execute only if the database does not already exist.

-- CREATE DATABASE household_appliances_db;


-- TASK 3. PHYSICAL DATABASE MODEL

BEGIN;

DO $$
BEGIN
    IF current_database() <> 'household_appliances_db' THEN
        RAISE EXCEPTION
            'Connect to household_appliances_db first';
    END IF;
END $$;


CREATE SCHEMA IF NOT EXISTS appliance_store;

SET search_path TO appliance_store;


-- DATA TYPE EXPLANATIONS

-- INTEGER is used for primary and foreign keys because
-- it is sufficient for the expected database size.

-- GENERATED ALWAYS AS IDENTITY generates surrogate keys
-- automatically without manually specifying identifiers.

-- VARCHAR is used for names, codes, emails and model numbers
-- because these values have reasonable maximum lengths.

-- Phone numbers use VARCHAR instead of INTEGER because
-- they may contain leading zeros and the + symbol.

-- NUMERIC is used for prices, costs and salaries because
-- financial calculations require exact decimal precision.
-- FLOAT could introduce rounding errors.

-- DATE is used when only the calendar date is required.
-- TIMESTAMP is used for transactions because both date
-- and time are important.

-- BOOLEAN is used for the active status of products.

-- TEXT is used for descriptions of variable length.


-- NORMALIZATION

-- Categories, brands, customers, employees and suppliers
-- are stored separately to prevent unnecessary duplication.

-- order_items resolves the many-to-many relationship
-- between orders and products.

-- procurement_items resolves the many-to-many relationship
-- between procurements and products.

-- Historical selling prices and procurement costs are
-- stored in transaction items because they may differ
-- from the current product price.

-- Stock quantities and transaction totals are calculated
-- from transaction records instead of being stored separately.

-- Generated line amounts are intentional physical derived
-- attributes and cannot be modified independently.

-- The independent business attributes follow 3NF.
-- Generated amounts are a deliberate physical exception
-- because they are derived from quantity and price.


-- DDL ORDER

-- Parent tables are created before dependent tables.
-- Otherwise PostgreSQL may return:
-- ERROR: relation "table_name" does not exist.

-- Foreign keys prevent references to nonexistent records.
-- The default ON DELETE NO ACTION prevents deletion of
-- parent records while dependent records reference them.


-- 1. CATEGORIES

CREATE TABLE IF NOT EXISTS appliance_store.categories (
    category_id INTEGER GENERATED ALWAYS AS IDENTITY,
    category_name VARCHAR(100) NOT NULL,
    description TEXT,

    CONSTRAINT pk_categories
        PRIMARY KEY (category_id),

    CONSTRAINT uq_category_name
        UNIQUE (category_name)
);


-- 2. BRANDS

CREATE TABLE IF NOT EXISTS appliance_store.brands (
    brand_id INTEGER GENERATED ALWAYS AS IDENTITY,
    brand_name VARCHAR(100) NOT NULL,
    country_of_origin VARCHAR(100),

    CONSTRAINT pk_brands
        PRIMARY KEY (brand_id),

    CONSTRAINT uq_brand_name
        UNIQUE (brand_name)
);


-- 3. PRODUCTS

CREATE TABLE IF NOT EXISTS appliance_store.products (
    product_id INTEGER GENERATED ALWAYS AS IDENTITY,
    product_code VARCHAR(30) NOT NULL,
    product_name VARCHAR(150) NOT NULL,
    brand_id INTEGER NOT NULL,
    category_id INTEGER NOT NULL,
    model_number VARCHAR(100) NOT NULL,
    unit_price NUMERIC(12, 2) NOT NULL,
    warranty_months INTEGER NOT NULL DEFAULT 12,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT pk_products
        PRIMARY KEY (product_id),

    CONSTRAINT uq_product_code
        UNIQUE (product_code),

    CONSTRAINT fk_products_brand
        FOREIGN KEY (brand_id)
        REFERENCES appliance_store.brands(brand_id),

    CONSTRAINT fk_products_category
        FOREIGN KEY (category_id)
        REFERENCES appliance_store.categories(category_id)
);


-- 4. CUSTOMERS

CREATE TABLE IF NOT EXISTS appliance_store.customers (
    customer_id INTEGER GENERATED ALWAYS AS IDENTITY,
    customer_code VARCHAR(30) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    address VARCHAR(255),
    registered_at DATE NOT NULL DEFAULT CURRENT_DATE,

    CONSTRAINT pk_customers
        PRIMARY KEY (customer_id),

    CONSTRAINT uq_customer_code
        UNIQUE (customer_code),

    CONSTRAINT uq_customer_email
        UNIQUE (email)
);


-- 5. EMPLOYEES

CREATE TABLE IF NOT EXISTS appliance_store.employees (
    employee_id INTEGER GENERATED ALWAYS AS IDENTITY,
    employee_code VARCHAR(30) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL,
    phone VARCHAR(20),
    position VARCHAR(50) NOT NULL,
    hire_date DATE NOT NULL,
    salary NUMERIC(12, 2) NOT NULL,

    CONSTRAINT pk_employees
        PRIMARY KEY (employee_id),

    CONSTRAINT uq_employee_code
        UNIQUE (employee_code),

    CONSTRAINT uq_employee_email
        UNIQUE (email)
);


-- 6. SUPPLIERS

CREATE TABLE IF NOT EXISTS appliance_store.suppliers (
    supplier_id INTEGER GENERATED ALWAYS AS IDENTITY,
    supplier_code VARCHAR(30) NOT NULL,
    supplier_name VARCHAR(150) NOT NULL,
    email VARCHAR(255) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    address VARCHAR(255),
    country VARCHAR(100) NOT NULL,

    CONSTRAINT pk_suppliers
        PRIMARY KEY (supplier_id),

    CONSTRAINT uq_supplier_code
        UNIQUE (supplier_code),

    CONSTRAINT uq_supplier_email
        UNIQUE (email)
);


-- 7. ORDERS

CREATE TABLE IF NOT EXISTS appliance_store.orders (
    order_id INTEGER GENERATED ALWAYS AS IDENTITY,
    order_number VARCHAR(30) NOT NULL,
    customer_id INTEGER NOT NULL,
    employee_id INTEGER NOT NULL,
    order_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    order_status VARCHAR(30) NOT NULL DEFAULT 'pending',
    payment_method VARCHAR(30) NOT NULL,

    CONSTRAINT pk_orders
        PRIMARY KEY (order_id),

    CONSTRAINT uq_order_number
        UNIQUE (order_number),

    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id)
        REFERENCES appliance_store.customers(customer_id),

    CONSTRAINT fk_orders_employee
        FOREIGN KEY (employee_id)
        REFERENCES appliance_store.employees(employee_id)
);


-- 8. ORDER ITEMS

-- The composite primary key prevents the same product
-- from appearing multiple times within one order.

-- The line amount is generated automatically.
-- Users cannot insert or update it independently.

CREATE TABLE IF NOT EXISTS appliance_store.order_items (
    order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    quantity INTEGER NOT NULL,
    unit_price NUMERIC(12, 2) NOT NULL,

    line_amount NUMERIC(18, 2)
        GENERATED ALWAYS AS (quantity * unit_price) STORED,

    CONSTRAINT pk_order_items
        PRIMARY KEY (order_id, product_id),

    CONSTRAINT fk_order_items_order
        FOREIGN KEY (order_id)
        REFERENCES appliance_store.orders(order_id),

    CONSTRAINT fk_order_items_product
        FOREIGN KEY (product_id)
        REFERENCES appliance_store.products(product_id)
);


-- 9. PROCUREMENTS

CREATE TABLE IF NOT EXISTS appliance_store.procurements (
    procurement_id INTEGER GENERATED ALWAYS AS IDENTITY,
    procurement_number VARCHAR(30) NOT NULL,
    supplier_id INTEGER NOT NULL,
    employee_id INTEGER NOT NULL,
    procurement_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    procurement_status VARCHAR(30) NOT NULL DEFAULT 'pending',
    received_at TIMESTAMP,

    CONSTRAINT pk_procurements
        PRIMARY KEY (procurement_id),

    CONSTRAINT uq_procurement_number
        UNIQUE (procurement_number),

    CONSTRAINT fk_procurements_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES appliance_store.suppliers(supplier_id),

    CONSTRAINT fk_procurements_employee
        FOREIGN KEY (employee_id)
        REFERENCES appliance_store.employees(employee_id)
);


-- 10. PROCUREMENT ITEMS

-- The composite primary key prevents duplicate products
-- within the same procurement transaction.

CREATE TABLE IF NOT EXISTS appliance_store.procurement_items (
    procurement_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    quantity INTEGER NOT NULL,
    unit_cost NUMERIC(12, 2) NOT NULL,

    line_amount NUMERIC(18, 2)
        GENERATED ALWAYS AS (quantity * unit_cost) STORED,

    CONSTRAINT pk_procurement_items
        PRIMARY KEY (procurement_id, product_id),

    CONSTRAINT fk_procurement_items_procurement
        FOREIGN KEY (procurement_id)
        REFERENCES appliance_store.procurements(procurement_id),

    CONSTRAINT fk_procurement_items_product
        FOREIGN KEY (product_id)
        REFERENCES appliance_store.products(product_id)
);


-- CHECK CONSTRAINTS

-- PostgreSQL does not support ADD CONSTRAINT IF NOT EXISTS.
-- Existing named constraints are dropped and recreated
-- within the transaction to make the script rerunnable.


-- 1. Product price must be positive.
-- Prevents invalid zero or negative selling prices.
-- Without this constraint, sales calculations could be incorrect.

ALTER TABLE appliance_store.products
DROP CONSTRAINT IF EXISTS chk_product_price;

ALTER TABLE appliance_store.products
ADD CONSTRAINT chk_product_price
CHECK (unit_price > 0);


-- 2. Warranty duration cannot be negative.
-- Zero represents a product without a warranty.

ALTER TABLE appliance_store.products
DROP CONSTRAINT IF EXISTS chk_product_warranty;

ALTER TABLE appliance_store.products
ADD CONSTRAINT chk_product_warranty
CHECK (warranty_months >= 0);


-- 3. Employee salary must be positive.
-- Prevents invalid salary records.

ALTER TABLE appliance_store.employees
DROP CONSTRAINT IF EXISTS chk_employee_salary;

ALTER TABLE appliance_store.employees
ADD CONSTRAINT chk_employee_salary
CHECK (salary > 0);


-- 4. Employee position must belong to the supported list.
-- Prevents invalid or inconsistent position values.

ALTER TABLE appliance_store.employees
DROP CONSTRAINT IF EXISTS chk_employee_position;

ALTER TABLE appliance_store.employees
ADD CONSTRAINT chk_employee_position
CHECK (
    position IN (
        'manager',
        'sales assistant',
        'warehouse worker',
        'procurement specialist'
    )
);


-- 5. Order date must be after January 1, 2026.
-- Casting to DATE excludes the entire January 1 date.
-- Prevents transactions outside the permitted business period.

ALTER TABLE appliance_store.orders
DROP CONSTRAINT IF EXISTS chk_order_date;

ALTER TABLE appliance_store.orders
ADD CONSTRAINT chk_order_date
CHECK (order_date::DATE > DATE '2026-01-01');


-- 6. Order status must be a supported value.
-- Prevents unknown statuses from affecting sales and inventory.

ALTER TABLE appliance_store.orders
DROP CONSTRAINT IF EXISTS chk_order_status;

ALTER TABLE appliance_store.orders
ADD CONSTRAINT chk_order_status
CHECK (
    order_status IN (
        'pending',
        'shipped',
        'delivered',
        'cancelled'
    )
);


-- 7. Payment method must belong to the supported list.
-- Prevents inconsistent payment method descriptions.

ALTER TABLE appliance_store.orders
DROP CONSTRAINT IF EXISTS chk_order_payment_method;

ALTER TABLE appliance_store.orders
ADD CONSTRAINT chk_order_payment_method
CHECK (
    payment_method IN (
        'cash',
        'card',
        'bank transfer'
    )
);


-- 8. Ordered quantity must be positive.
-- Prevents orders containing zero or negative quantities.

ALTER TABLE appliance_store.order_items
DROP CONSTRAINT IF EXISTS chk_order_item_quantity;

ALTER TABLE appliance_store.order_items
ADD CONSTRAINT chk_order_item_quantity
CHECK (quantity > 0);


-- 9. Historical selling price must be positive.
-- Prevents invalid transaction amounts.

ALTER TABLE appliance_store.order_items
DROP CONSTRAINT IF EXISTS chk_order_item_price;

ALTER TABLE appliance_store.order_items
ADD CONSTRAINT chk_order_item_price
CHECK (unit_price > 0);


-- 10. Procurement date must be after January 1, 2026.

ALTER TABLE appliance_store.procurements
DROP CONSTRAINT IF EXISTS chk_procurement_date;

ALTER TABLE appliance_store.procurements
ADD CONSTRAINT chk_procurement_date
CHECK (procurement_date::DATE > DATE '2026-01-01');


-- 11. Procurement status must be a supported value.
-- Prevents invalid inventory transaction statuses.

ALTER TABLE appliance_store.procurements
DROP CONSTRAINT IF EXISTS chk_procurement_status;

ALTER TABLE appliance_store.procurements
ADD CONSTRAINT chk_procurement_status
CHECK (
    procurement_status IN (
        'pending',
        'received',
        'cancelled'
    )
);


-- 12. Received date cannot precede procurement date.
-- A received procurement must have a received timestamp.
-- Pending and cancelled procurements must not have one.
-- Prevents inconsistent procurement history.

ALTER TABLE appliance_store.procurements
DROP CONSTRAINT IF EXISTS chk_procurement_received_at;

ALTER TABLE appliance_store.procurements
ADD CONSTRAINT chk_procurement_received_at
CHECK (
    (
        procurement_status = 'received'
        AND received_at IS NOT NULL
        AND received_at >= procurement_date
    )
    OR
    (
        procurement_status IN ('pending', 'cancelled')
        AND received_at IS NULL
    )
);


-- 13. Procurement quantity must be positive.
-- Prevents invalid incoming inventory quantities.

ALTER TABLE appliance_store.procurement_items
DROP CONSTRAINT IF EXISTS chk_procurement_item_quantity;

ALTER TABLE appliance_store.procurement_items
ADD CONSTRAINT chk_procurement_item_quantity
CHECK (quantity > 0);


-- 14. Procurement unit cost must be positive.
-- Prevents invalid procurement expenses.

ALTER TABLE appliance_store.procurement_items
DROP CONSTRAINT IF EXISTS chk_procurement_item_cost;

ALTER TABLE appliance_store.procurement_items
ADD CONSTRAINT chk_procurement_item_cost
CHECK (unit_cost > 0);


-- UNIQUE AND NOT NULL CONSTRAINTS

-- UNIQUE constraints prevent duplicate business identifiers,
-- including product codes, customer codes, employee codes,
-- supplier codes and transaction numbers.

-- Without these constraints, the same business identifier
-- could refer to multiple records.

-- NOT NULL prevents incomplete mandatory information,
-- such as orders without customers or products without prices.

-- CHECK constraints do not automatically reject NULL values.
-- Therefore NOT NULL is applied separately where necessary.


-- CASE-INSENSITIVE UNIQUENESS

-- Standard VARCHAR UNIQUE constraints are case-sensitive.
-- These additional unique indexes prevent duplicate natural
-- keys that differ only in letter case.

CREATE UNIQUE INDEX IF NOT EXISTS ux_category_name_ci
ON appliance_store.categories (LOWER(category_name));

CREATE UNIQUE INDEX IF NOT EXISTS ux_brand_name_ci
ON appliance_store.brands (LOWER(brand_name));

CREATE UNIQUE INDEX IF NOT EXISTS ux_product_code_ci
ON appliance_store.products (LOWER(product_code));

CREATE UNIQUE INDEX IF NOT EXISTS ux_customer_code_ci
ON appliance_store.customers (LOWER(customer_code));

CREATE UNIQUE INDEX IF NOT EXISTS ux_customer_email_ci
ON appliance_store.customers (LOWER(email));

CREATE UNIQUE INDEX IF NOT EXISTS ux_employee_code_ci
ON appliance_store.employees (LOWER(employee_code));

CREATE UNIQUE INDEX IF NOT EXISTS ux_employee_email_ci
ON appliance_store.employees (LOWER(email));

CREATE UNIQUE INDEX IF NOT EXISTS ux_supplier_code_ci
ON appliance_store.suppliers (LOWER(supplier_code));

CREATE UNIQUE INDEX IF NOT EXISTS ux_supplier_email_ci
ON appliance_store.suppliers (LOWER(email));

CREATE UNIQUE INDEX IF NOT EXISTS ux_order_number_ci
ON appliance_store.orders (LOWER(order_number));

CREATE UNIQUE INDEX IF NOT EXISTS ux_procurement_number_ci
ON appliance_store.procurements (LOWER(procurement_number));


-- FOREIGN KEY INDEXES

-- PostgreSQL automatically indexes primary keys and
-- UNIQUE constraints, but not every foreign key.

-- These indexes improve JOIN performance and lookups
-- involving related records.

CREATE INDEX IF NOT EXISTS ix_products_brand
ON appliance_store.products (brand_id);

CREATE INDEX IF NOT EXISTS ix_products_category
ON appliance_store.products (category_id);

CREATE INDEX IF NOT EXISTS ix_orders_customer
ON appliance_store.orders (customer_id);

CREATE INDEX IF NOT EXISTS ix_orders_employee
ON appliance_store.orders (employee_id);

CREATE INDEX IF NOT EXISTS ix_order_items_product
ON appliance_store.order_items (product_id);

CREATE INDEX IF NOT EXISTS ix_procurements_supplier
ON appliance_store.procurements (supplier_id);

CREATE INDEX IF NOT EXISTS ix_procurements_employee
ON appliance_store.procurements (employee_id);

CREATE INDEX IF NOT EXISTS ix_procurement_items_product
ON appliance_store.procurement_items (product_id);


-- TRANSACTION DATE INDEXES

-- These indexes support date-based filtering
-- and quarterly analytical queries.

CREATE INDEX IF NOT EXISTS ix_orders_date
ON appliance_store.orders (order_date);

CREATE INDEX IF NOT EXISTS ix_procurements_date
ON appliance_store.procurements (procurement_date);


-- STRUCTURE VERIFICATION

DO $$
DECLARE
    v_tables INTEGER;
    v_foreign_keys INTEGER;
    v_primary_keys INTEGER;
    v_checks INTEGER;
    v_generated INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO v_tables
    FROM information_schema.tables
    WHERE table_schema = 'appliance_store'
        AND table_type = 'BASE TABLE';

    SELECT COUNT(*)
    INTO v_foreign_keys
    FROM information_schema.table_constraints
    WHERE table_schema = 'appliance_store'
        AND constraint_type = 'FOREIGN KEY';

    SELECT COUNT(*)
    INTO v_primary_keys
    FROM information_schema.table_constraints
    WHERE table_schema = 'appliance_store'
        AND constraint_type = 'PRIMARY KEY';

    SELECT COUNT(*)
    INTO v_checks
    FROM pg_constraint AS c
    INNER JOIN pg_namespace AS n ON n.oid = c.connamespace
    WHERE n.nspname = 'appliance_store'
        AND c.contype = 'c';

    SELECT COUNT(*)
    INTO v_generated
    FROM information_schema.columns
    WHERE table_schema = 'appliance_store'
        AND is_generated = 'ALWAYS';

    IF v_tables <> 10
        OR v_foreign_keys <> 10
        OR v_primary_keys <> 10
        OR v_checks <> 14
        OR v_generated <> 2
    THEN
        RAISE EXCEPTION
            'Physical model verification failed';
    END IF;

    RAISE NOTICE 'Tables: %', v_tables;
    RAISE NOTICE 'Primary keys: %', v_primary_keys;
    RAISE NOTICE 'Foreign keys: %', v_foreign_keys;
    RAISE NOTICE 'CHECK constraints: %', v_checks;
    RAISE NOTICE 'Generated columns: %', v_generated;

    RAISE NOTICE
        'Physical database structure successfully verified';
END $$;

COMMIT;


-- FINAL VERIFICATION RESULTS

SELECT
    (
        SELECT COUNT(*)
        FROM information_schema.tables
        WHERE table_schema = 'appliance_store'
            AND table_type = 'BASE TABLE'
    ) AS total_tables,

    (
        SELECT COUNT(*)
        FROM information_schema.table_constraints
        WHERE table_schema = 'appliance_store'
            AND constraint_type = 'PRIMARY KEY'
    ) AS primary_keys,

    (
        SELECT COUNT(*)
        FROM information_schema.table_constraints
        WHERE table_schema = 'appliance_store'
            AND constraint_type = 'FOREIGN KEY'
    ) AS foreign_keys,

    (
        SELECT COUNT(*)
        FROM pg_constraint AS c
        INNER JOIN pg_namespace AS n ON n.oid = c.connamespace
        WHERE n.nspname = 'appliance_store'
            AND c.contype = 'c'
    ) AS check_constraints,

    (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'appliance_store'
            AND is_generated = 'ALWAYS'
    ) AS generated_columns;


-- TASK 4. POPULATE TABLES WITH SAMPLE DATA

BEGIN;

-- Parent tables are populated before child tables.
-- Surrogate keys are generated automatically.
-- Foreign keys are resolved using natural business keys.
-- LOWER() ensures case-insensitive comparisons.
-- ON CONFLICT DO NOTHING prevents duplicate records
-- when the script is executed multiple times.
-- All financial amounts are expressed in AMD.


-- 1. CATEGORIES

INSERT INTO appliance_store.categories (
    category_name,
    description
)
VALUES
    ('Refrigerators', 'Food cooling and freezing appliances'),
    ('Washing Machines', 'Laundry washing appliances'),
    ('Televisions', 'Home entertainment televisions'),
    ('Vacuum Cleaners', 'Household cleaning appliances'),
    ('Microwaves', 'Microwave cooking appliances'),
    ('Air Conditioners', 'Indoor climate control appliances')
ON CONFLICT DO NOTHING;


-- 2. BRANDS

INSERT INTO appliance_store.brands (
    brand_name,
    country_of_origin
)
VALUES
    ('Samsung', 'South Korea'),
    ('LG', 'South Korea'),
    ('Bosch', 'Germany'),
    ('Philips', 'Netherlands'),
    ('Panasonic', 'Japan'),
    ('Daikin', 'Japan')
ON CONFLICT DO NOTHING;


-- 3. PRODUCTS

INSERT INTO appliance_store.products (
    product_code,
    product_name,
    brand_id,
    category_id,
    model_number,
    unit_price,
    warranty_months,
    description
)
SELECT
    v.product_code,
    v.product_name,
    b.brand_id,
    c.category_id,
    v.model_number,
    v.unit_price,
    v.warranty_months,
    v.description
FROM (
    VALUES
        ('PRD-001', 'Samsung Refrigerator', 'Samsung',
         'Refrigerators', 'RB33', 320000, 24,
         'Energy-efficient refrigerator'),

        ('PRD-002', 'LG Washing Machine', 'LG',
         'Washing Machines', 'F2J3', 245000, 24,
         'Front-loading washing machine'),

        ('PRD-003', 'Samsung Smart TV', 'Samsung',
         'Televisions', 'AU7000', 280000, 24,
         'Smart television'),

        ('PRD-004', 'Philips Vacuum Cleaner', 'Philips',
         'Vacuum Cleaners', 'FC9332', 65000, 12,
         'Bagless vacuum cleaner'),

        ('PRD-005', 'Panasonic Microwave', 'Panasonic',
         'Microwaves', 'NN-ST34', 58000, 12,
         'Digital microwave oven'),

        ('PRD-006', 'Daikin Air Conditioner', 'Daikin',
         'Air Conditioners', 'FTXF25', 350000, 36,
         'Inverter air conditioner'),

        ('PRD-007', 'Bosch Washing Machine', 'Bosch',
         'Washing Machines', 'WAN242', 290000, 24,
         'Automatic washing machine'),

        ('PRD-008', 'LG Refrigerator', 'LG',
         'Refrigerators', 'GA-B509', 375000, 24,
         'No-frost refrigerator')
) AS v (
    product_code,
    product_name,
    brand_name,
    category_name,
    model_number,
    unit_price,
    warranty_months,
    description
)
INNER JOIN appliance_store.brands AS b ON LOWER(b.brand_name) = LOWER(v.brand_name)
INNER JOIN appliance_store.categories AS c ON LOWER(c.category_name) = LOWER(v.category_name)
ON CONFLICT DO NOTHING;

-- is_active is omitted to demonstrate DEFAULT TRUE.


-- 4. CUSTOMERS

INSERT INTO appliance_store.customers (
    customer_code,
    first_name,
    last_name,
    email,
    phone,
    address,
    registered_at
)
VALUES
    ('CUS-001', 'Anna', 'Petrosyan',
     'anna@example.com', '+37491000001',
     'Yerevan', CURRENT_DATE - 85),

    ('CUS-002', 'Aram', 'Sargsyan',
     'aram@example.com', '+37491000002',
     'Yerevan', CURRENT_DATE - 84),

    ('CUS-003', 'Mariam', 'Hakobyan',
     'mariam@example.com', '+37491000003',
     'Gyumri', CURRENT_DATE - 83),

    ('CUS-004', 'David', 'Grigoryan',
     'david@example.com', '+37491000004',
     'Vanadzor', CURRENT_DATE - 82),

    ('CUS-005', 'Lilit', 'Martirosyan',
     'lilit@example.com', '+37491000005',
     'Abovyan', CURRENT_DATE - 81),

    ('CUS-006', 'Hayk', 'Avetisyan',
     'hayk@example.com', '+37491000006',
     'Yerevan', CURRENT_DATE - 80)
ON CONFLICT DO NOTHING;


-- 5. EMPLOYEES

INSERT INTO appliance_store.employees (
    employee_code,
    first_name,
    last_name,
    email,
    phone,
    position,
    hire_date,
    salary
)
VALUES
    ('EMP-001', 'Ani', 'Harutyunyan',
     'ani.staff@example.com', '+37493000001',
     'manager', CURRENT_DATE - 89, 450000),

    ('EMP-002', 'Karen', 'Minasyan',
     'karen.staff@example.com', '+37493000002',
     'sales assistant', CURRENT_DATE - 88, 220000),

    ('EMP-003', 'Sona', 'Danielyan',
     'sona.staff@example.com', '+37493000003',
     'sales assistant', CURRENT_DATE - 87, 220000),

    ('EMP-004', 'Gor', 'Melkonyan',
     'gor.staff@example.com', '+37493000004',
     'warehouse worker', CURRENT_DATE - 86, 200000),

    ('EMP-005', 'Narek', 'Hovhannisyan',
     'narek.staff@example.com', '+37493000005',
     'procurement specialist', CURRENT_DATE - 85, 300000),

    ('EMP-006', 'Tigran', 'Stepanyan',
     'tigran.staff@example.com', '+37493000006',
     'procurement specialist', CURRENT_DATE - 84, 300000)
ON CONFLICT DO NOTHING;


-- 6. SUPPLIERS

INSERT INTO appliance_store.suppliers (
    supplier_code,
    supplier_name,
    email,
    phone,
    address,
    country
)
VALUES
    ('SUP-001', 'Samsung Distribution',
     'samsung@example.com', '+37495000001',
     'Yerevan', 'Armenia'),

    ('SUP-002', 'LG Distribution',
     'lg@example.com', '+37495000002',
     'Yerevan', 'Armenia'),

    ('SUP-003', 'Bosch Appliances Supply',
     'bosch@example.com', '+37495000003',
     'Berlin', 'Germany'),

    ('SUP-004', 'Philips Distribution',
     'philips@example.com', '+37495000004',
     'Amsterdam', 'Netherlands'),

    ('SUP-005', 'Panasonic Supply',
     'panasonic@example.com', '+37495000005',
     'Tokyo', 'Japan'),

    ('SUP-006', 'Daikin Distribution',
     'daikin@example.com', '+37495000006',
     'Osaka', 'Japan')
ON CONFLICT DO NOTHING;


-- 7. PROCUREMENTS

-- Transaction dates are calculated relative to CURRENT_DATE.
-- Received timestamps are derived from procurement dates.
-- Procurement transactions precede customer orders.

WITH procurement_data AS (
    SELECT
        v.procurement_number,
        v.supplier_code,
        v.employee_code,
        CURRENT_DATE - v.days_ago
            + TIME '10:00:00' AS procurement_date
    FROM (
        VALUES
            ('PROC-001', 'SUP-001', 'EMP-005', 75),
            ('PROC-002', 'SUP-002', 'EMP-006', 72),
            ('PROC-003', 'SUP-003', 'EMP-005', 69),
            ('PROC-004', 'SUP-004', 'EMP-006', 66),
            ('PROC-005', 'SUP-005', 'EMP-005', 63),
            ('PROC-006', 'SUP-006', 'EMP-006', 60)
    ) AS v (
        procurement_number,
        supplier_code,
        employee_code,
        days_ago
    )
)
INSERT INTO appliance_store.procurements (
    procurement_number,
    supplier_id,
    employee_id,
    procurement_date,
    procurement_status,
    received_at
)
SELECT
    p.procurement_number,
    s.supplier_id,
    e.employee_id,
    p.procurement_date,
    'received',
    p.procurement_date + INTERVAL '3 days'
FROM procurement_data AS p
INNER JOIN appliance_store.suppliers AS s ON LOWER(s.supplier_code) = LOWER(p.supplier_code)
INNER JOIN appliance_store.employees AS e ON LOWER(e.employee_code) = LOWER(p.employee_code)
ON CONFLICT DO NOTHING;


-- 8. PROCUREMENT ITEMS

-- Incoming stock quantities are recorded here.
-- Historical procurement costs are calculated from
-- the product selling price for sample data purposes.
-- The generated line_amount column is omitted.

INSERT INTO appliance_store.procurement_items (
    procurement_id,
    product_id,
    quantity,
    unit_cost
)
SELECT
    pr.procurement_id,
    p.product_id,
    v.quantity,
    ROUND(p.unit_price * v.cost_ratio, 2)
FROM (
    VALUES
        ('PROC-001', 'PRD-001', 15, 0.75),
        ('PROC-001', 'PRD-003', 20, 0.72),
        ('PROC-002', 'PRD-002', 18, 0.75),
        ('PROC-002', 'PRD-008', 12, 0.76),
        ('PROC-003', 'PRD-007', 10, 0.74),
        ('PROC-004', 'PRD-004', 30, 0.70),
        ('PROC-005', 'PRD-005', 25, 0.70),
        ('PROC-006', 'PRD-006', 14, 0.78)
) AS v (
    procurement_number,
    product_code,
    quantity,
    cost_ratio
)
INNER JOIN appliance_store.procurements AS pr ON LOWER(pr.procurement_number) = LOWER(v.procurement_number)
INNER JOIN appliance_store.products AS p ON LOWER(p.product_code) = LOWER(v.product_code)
ON CONFLICT DO NOTHING;


-- 9. ORDERS

-- Orders are created after the products are received.
-- Different dates provide data across calendar quarters.
-- Customer and employee identifiers are resolved
-- through their unique business codes.

INSERT INTO appliance_store.orders (
    order_number,
    customer_id,
    employee_id,
    order_date,
    order_status,
    payment_method
)
SELECT
    v.order_number,
    c.customer_id,
    e.employee_id,
    CURRENT_DATE - v.days_ago + TIME '14:00:00',
    v.order_status,
    v.payment_method
FROM (
    VALUES
        ('ORD-001', 'CUS-001', 'EMP-002',
         65, 'delivered', 'card'),

        ('ORD-002', 'CUS-002', 'EMP-003',
         55, 'delivered', 'cash'),

        ('ORD-003', 'CUS-003', 'EMP-002',
         45, 'delivered', 'card'),

        ('ORD-004', 'CUS-004', 'EMP-003',
         35, 'delivered', 'bank transfer'),

        ('ORD-005', 'CUS-005', 'EMP-002',
         25, 'delivered', 'card'),

        ('ORD-006', 'CUS-006', 'EMP-003',
         15, 'delivered', 'cash'),

        ('ORD-007', 'CUS-001', 'EMP-002',
         5, 'shipped', 'card'),

        ('ORD-008', 'CUS-002', 'EMP-003',
         2, 'pending', 'bank transfer'),

        ('ORD-009', 'CUS-003', 'EMP-002',
         1, 'cancelled', 'card')
) AS v (
    order_number,
    customer_code,
    employee_code,
    days_ago,
    order_status,
    payment_method
)
INNER JOIN appliance_store.customers AS c ON LOWER(c.customer_code) = LOWER(v.customer_code)
INNER JOIN appliance_store.employees AS e ON LOWER(e.employee_code) = LOWER(v.employee_code)
ON CONFLICT DO NOTHING;


-- 10. ORDER ITEMS

-- The current product price is copied into each order item
-- to preserve the historical selling price.
-- Future product price changes do not modify old orders.
-- Multiple products in one order demonstrate the M:N
-- relationship between orders and products.
-- line_amount is calculated automatically by PostgreSQL.

INSERT INTO appliance_store.order_items (
    order_id,
    product_id,
    quantity,
    unit_price
)
SELECT
    o.order_id,
    p.product_id,
    v.quantity,
    p.unit_price
FROM (
    VALUES
        ('ORD-001', 'PRD-001', 1),
        ('ORD-001', 'PRD-003', 1),
        ('ORD-002', 'PRD-002', 2),
        ('ORD-003', 'PRD-004', 1),
        ('ORD-003', 'PRD-005', 2),
        ('ORD-004', 'PRD-006', 1),
        ('ORD-005', 'PRD-007', 1),
        ('ORD-006', 'PRD-008', 1),
        ('ORD-007', 'PRD-003', 2),
        ('ORD-007', 'PRD-004', 1),
        ('ORD-008', 'PRD-005', 1),
        ('ORD-009', 'PRD-001', 1)
) AS v (
    order_number,
    product_code,
    quantity
)
INNER JOIN appliance_store.orders AS o ON LOWER(o.order_number) = LOWER(v.order_number)
INNER JOIN appliance_store.products AS p ON LOWER(p.product_code) = LOWER(v.product_code)
ON CONFLICT DO NOTHING;


-- SAMPLE DATA VERIFICATION

-- Each table must contain at least six records.
-- The transaction is rejected if this requirement fails.

DO $$
DECLARE
    v_table RECORD;
    v_count BIGINT;
    v_total BIGINT := 0;
BEGIN
    FOR v_table IN
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'appliance_store'
            AND table_type = 'BASE TABLE'
        ORDER BY table_name
    LOOP
        EXECUTE FORMAT(
            'SELECT COUNT(*) FROM %I.%I',
            'appliance_store',
            v_table.table_name
        )
        INTO v_count;

        IF v_count < 6 THEN
            RAISE EXCEPTION
                'Table % contains only % rows',
                v_table.table_name,
                v_count;
        END IF;

        v_total := v_total + v_count;

        RAISE NOTICE '%: % rows',
            v_table.table_name,
            v_count;
    END LOOP;

    RAISE NOTICE 'Total records: %', v_total;
    RAISE NOTICE 'Sample data verification passed';
END $$;

COMMIT;


-- FINAL ROW COUNT VERIFICATION

WITH table_counts AS (
    SELECT 'categories' AS table_name,
           COUNT(*) AS row_count
    FROM appliance_store.categories

    UNION ALL

    SELECT 'brands', COUNT(*)
    FROM appliance_store.brands

    UNION ALL

    SELECT 'products', COUNT(*)
    FROM appliance_store.products

    UNION ALL

    SELECT 'customers', COUNT(*)
    FROM appliance_store.customers

    UNION ALL

    SELECT 'employees', COUNT(*)
    FROM appliance_store.employees

    UNION ALL

    SELECT 'suppliers', COUNT(*)
    FROM appliance_store.suppliers

    UNION ALL

    SELECT 'orders', COUNT(*)
    FROM appliance_store.orders

    UNION ALL

    SELECT 'order_items', COUNT(*)
    FROM appliance_store.order_items

    UNION ALL

    SELECT 'procurements', COUNT(*)
    FROM appliance_store.procurements

    UNION ALL

    SELECT 'procurement_items', COUNT(*)
    FROM appliance_store.procurement_items
)
SELECT table_name, row_count
FROM table_counts

UNION ALL

SELECT 'TOTAL', SUM(row_count)
FROM table_counts;

-- TASK 5.1. FUNCTION TO UPDATE PRODUCT DATA

-- The function updates one selected product attribute.
-- The primary key identifies the record to be updated.
-- Only explicitly permitted columns can be modified.
-- FORMAT with %I safely handles column identifiers.
-- USING passes values separately to prevent SQL injection.
-- Existing constraints continue to validate updated data.

BEGIN;

CREATE OR REPLACE FUNCTION appliance_store.update_product(
    p_product_id INTEGER,
    p_column_name TEXT,
    p_new_value TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_column TEXT;
    v_data_type TEXT;
    v_updated_rows INTEGER;
BEGIN
    IF p_product_id IS NULL OR p_product_id <= 0 THEN
        RAISE EXCEPTION 'Invalid product ID';
    END IF;

    IF p_column_name IS NULL
        OR TRIM(p_column_name) = ''
    THEN
        RAISE EXCEPTION 'Column name cannot be empty';
    END IF;

    v_column := LOWER(TRIM(p_column_name));

    -- Restrict updates to permitted business attributes.
    -- Primary and foreign keys cannot be modified.

    CASE v_column
        WHEN 'product_code' THEN
            v_data_type := 'VARCHAR';

        WHEN 'product_name' THEN
            v_data_type := 'VARCHAR';

        WHEN 'model_number' THEN
            v_data_type := 'VARCHAR';

        WHEN 'unit_price' THEN
            v_data_type := 'NUMERIC';

        WHEN 'warranty_months' THEN
            v_data_type := 'INTEGER';

        WHEN 'description' THEN
            v_data_type := 'TEXT';

        WHEN 'is_active' THEN
            v_data_type := 'BOOLEAN';

        ELSE
            RAISE EXCEPTION
                'Column "%" cannot be updated',
                p_column_name;
    END CASE;

    -- Only the optional description may be NULL.

    IF p_new_value IS NULL
        AND v_column <> 'description'
    THEN
        RAISE EXCEPTION
            'Column "%" cannot be NULL',
            v_column;
    END IF;

    IF v_column IN (
        'product_code',
        'product_name',
        'model_number'
    )
        AND TRIM(p_new_value) = ''
    THEN
        RAISE EXCEPTION
            'Column "%" cannot be empty',
            v_column;
    END IF;

    -- The column name is safely quoted.
    -- The data type comes from the fixed list above.
    -- User-supplied values are passed through USING.

    EXECUTE FORMAT(
        'UPDATE appliance_store.products
         SET %I = $1::%s
         WHERE product_id = $2',
        v_column,
        v_data_type
    )
    USING p_new_value, p_product_id;

    GET DIAGNOSTICS v_updated_rows = ROW_COUNT;

    IF v_updated_rows = 0 THEN
        RAISE EXCEPTION
            'Product with ID % does not exist',
            p_product_id;
    END IF;

    RAISE NOTICE
        'Product % successfully updated: %',
        p_product_id,
        v_column;
END;
$$;

-- Commit function creation before starting the tests.
-- Otherwise ROLLBACK could remove the function itself.

COMMIT;


-- TEST 1. VALID INPUT

-- Expected result:
-- The warranty of PRD-001 changes to 36 months.
-- The test is rolled back to preserve original data.
-- The product ID is resolved through its natural key.

BEGIN;

SELECT appliance_store.update_product(
    (
        SELECT product_id
        FROM appliance_store.products
        WHERE LOWER(product_code) = LOWER('PRD-001')
    ),
    'warranty_months',
    '36'
);

SELECT
    product_code,
    product_name,
    warranty_months
FROM appliance_store.products
WHERE LOWER(product_code) = LOWER('PRD-001');


-- Verify that the requested update was successful.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM appliance_store.products
        WHERE LOWER(product_code) = LOWER('PRD-001')
            AND warranty_months = 36
    ) THEN
        RAISE EXCEPTION 'Valid update test failed';
    END IF;

    RAISE NOTICE 'Valid update test passed';
END $$;

ROLLBACK;


-- TEST 2. INVALID INPUT

-- Expected result:
-- Updating the primary key is rejected.
-- A negative price is rejected by the CHECK constraint.
-- A nonexistent product ID is rejected.
-- Exceptions are handled so the script continues.

DO $$
DECLARE
    v_product_id INTEGER;
    v_missing_id INTEGER;
    v_rejected BOOLEAN;
BEGIN
    SELECT product_id
    INTO STRICT v_product_id
    FROM appliance_store.products
    WHERE LOWER(product_code) = LOWER('PRD-001');

    SELECT COALESCE(MAX(product_id), 0) + 1
    INTO v_missing_id
    FROM appliance_store.products;


    -- Test 2.1. Attempt to update a primary key.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.update_product(
            v_product_id,
            'product_id',
            '100'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Primary key protection test failed';
    END IF;


    -- Test 2.2. Attempt to insert a negative price.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.update_product(
            v_product_id,
            'unit_price',
            '-500'
        );
    EXCEPTION
        WHEN check_violation THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: negative price rejected';
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Negative price test failed';
    END IF;


    -- Test 2.3. Attempt to update a nonexistent product.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.update_product(
            v_missing_id,
            'warranty_months',
            '12'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Missing product test failed';
    END IF;


    -- Test 2.4. Attempt to assign NULL to a mandatory column.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.update_product(
            v_product_id,
            'product_name',
            NULL
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'NULL validation test failed';
    END IF;

    RAISE NOTICE 'All update_product tests passed';
END $$;


-- FINAL VERIFICATION

-- Expected result:
-- Original price: 320000 AMD.
-- Original warranty: 24 months.
-- The valid test was rolled back.
-- Invalid tests did not modify the product.
-- The function remains available in the database.

SELECT
    product_code,
    product_name,
    unit_price,
    warranty_months
FROM appliance_store.products
WHERE LOWER(product_code) = LOWER('PRD-001');




-- TASK 5.2. FUNCTION TO ADD A NEW ORDER TRANSACTION

-- An order represents a customer sales transaction.
-- Customer, employee and product IDs are resolved
-- using their natural business keys.
-- Arrays allow multiple products in one transaction.
-- Product prices are retrieved from the products table.
-- Generated columns calculate line amounts automatically.
-- If any operation fails, the entire function call fails,
-- preventing incomplete transactions.

BEGIN;

CREATE OR REPLACE FUNCTION appliance_store.add_order(
    p_order_number TEXT,
    p_customer_code TEXT,
    p_employee_code TEXT,
    p_product_codes TEXT[],
    p_quantities INTEGER[],
    p_payment_method TEXT,
    p_order_status TEXT DEFAULT 'pending',
    p_order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id INTEGER;
    v_customer_id INTEGER;
    v_employee_id INTEGER;
    v_product_id INTEGER;
    v_unit_price NUMERIC(12,2);
    v_product_code TEXT;
    v_quantity INTEGER;
    v_total_amount NUMERIC;
    v_index INTEGER;
BEGIN
    -- Validate mandatory transaction attributes.

    IF p_order_number IS NULL
        OR TRIM(p_order_number) = ''
    THEN
        RAISE EXCEPTION 'Order number cannot be empty';
    END IF;

    IF p_customer_code IS NULL
        OR TRIM(p_customer_code) = ''
    THEN
        RAISE EXCEPTION 'Customer code cannot be empty';
    END IF;

    IF p_employee_code IS NULL
        OR TRIM(p_employee_code) = ''
    THEN
        RAISE EXCEPTION 'Employee code cannot be empty';
    END IF;

    IF p_order_date IS NULL
        OR p_order_date <= TIMESTAMP '2026-01-01'
        OR p_order_date > CURRENT_TIMESTAMP
    THEN
        RAISE EXCEPTION 'Invalid order date';
    END IF;


    -- Validate product and quantity arrays.

    IF p_product_codes IS NULL
        OR p_quantities IS NULL
        OR CARDINALITY(p_product_codes) = 0
        OR CARDINALITY(p_product_codes)
            <> CARDINALITY(p_quantities)
        OR ARRAY_NDIMS(p_product_codes) <> 1
        OR ARRAY_NDIMS(p_quantities) <> 1
        OR ARRAY_LOWER(p_product_codes, 1) <> 1
        OR ARRAY_LOWER(p_quantities, 1) <> 1
    THEN
        RAISE EXCEPTION
            'Product and quantity arrays must be nonempty and have equal lengths';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM UNNEST(p_product_codes) AS t(product_code)
        WHERE product_code IS NULL
            OR TRIM(product_code) = ''
    ) THEN
        RAISE EXCEPTION 'Product codes cannot be empty';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM UNNEST(p_quantities) AS t(quantity)
        WHERE quantity IS NULL
            OR quantity <= 0
    ) THEN
        RAISE EXCEPTION 'Quantities must be positive';
    END IF;


    -- Prevent duplicate products within the same order.

    IF EXISTS (
        SELECT LOWER(TRIM(product_code))
        FROM UNNEST(p_product_codes) AS t(product_code)
        GROUP BY LOWER(TRIM(product_code))
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION
            'Duplicate products are not allowed in one order';
    END IF;


    -- Validate payment method and order status.

    IF p_payment_method IS NULL
        OR LOWER(TRIM(p_payment_method)) NOT IN (
            'cash',
            'card',
            'bank transfer'
        )
    THEN
        RAISE EXCEPTION 'Invalid payment method';
    END IF;

    IF p_order_status IS NULL
        OR LOWER(TRIM(p_order_status)) NOT IN (
            'pending',
            'shipped',
            'delivered',
            'cancelled'
        )
    THEN
        RAISE EXCEPTION 'Invalid order status';
    END IF;


    -- Serialize calls using the same order number.
    -- This prevents concurrent function calls from
    -- inserting duplicate case-insensitive order numbers.

    PERFORM PG_ADVISORY_XACT_LOCK(
        HASHTEXT(
            'appliance_store.orders:'
            || LOWER(TRIM(p_order_number))
        )::BIGINT
    );

    IF EXISTS (
        SELECT 1
        FROM appliance_store.orders
        WHERE LOWER(order_number) =
            LOWER(TRIM(p_order_number))
    ) THEN
        RAISE EXCEPTION
            'Order number "%" already exists',
            p_order_number;
    END IF;


    -- Resolve the customer using the natural key.

    SELECT customer_id
    INTO v_customer_id
    FROM appliance_store.customers
    WHERE LOWER(customer_code) =
        LOWER(TRIM(p_customer_code));

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Customer "%" does not exist',
            p_customer_code;
    END IF;


    -- Resolve the employee using the natural key.

    SELECT employee_id
    INTO v_employee_id
    FROM appliance_store.employees
    WHERE LOWER(employee_code) =
        LOWER(TRIM(p_employee_code));

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Employee "%" does not exist',
            p_employee_code;
    END IF;


    -- Insert the order header.
    -- The identity column generates the surrogate key.
    -- RETURNING retrieves the generated ID for order items.

    INSERT INTO appliance_store.orders (
        order_number,
        customer_id,
        employee_id,
        order_date,
        order_status,
        payment_method
    )
    VALUES (
        UPPER(TRIM(p_order_number)),
        v_customer_id,
        v_employee_id,
        p_order_date,
        LOWER(TRIM(p_order_status)),
        LOWER(TRIM(p_payment_method))
    )
    RETURNING order_id
    INTO v_order_id;


    -- Insert all products belonging to the transaction.

    FOR v_index IN 1..CARDINALITY(p_product_codes)
    LOOP
        v_product_code :=
            TRIM(p_product_codes[v_index]);

        v_quantity :=
            p_quantities[v_index];

        SELECT
            product_id,
            unit_price
        INTO
            v_product_id,
            v_unit_price
        FROM appliance_store.products
        WHERE LOWER(product_code) =
            LOWER(v_product_code)
            AND is_active = TRUE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Product "%" does not exist or is inactive',
                v_product_code;
        END IF;


        -- Store the selling price at the transaction time.
        -- Future price changes will not affect old orders.
        -- line_amount is generated automatically.

        INSERT INTO appliance_store.order_items (
            order_id,
            product_id,
            quantity,
            unit_price
        )
        VALUES (
            v_order_id,
            v_product_id,
            v_quantity,
            v_unit_price
        );
    END LOOP;


    -- Calculate the total transaction amount.

    SELECT SUM(line_amount)
    INTO v_total_amount
    FROM appliance_store.order_items
    WHERE order_id = v_order_id;

    RAISE NOTICE
        'Order "%" successfully inserted. Total amount: % AMD',
        p_order_number,
        v_total_amount;
END;
$$;

-- Save the function before running rollback tests.

COMMIT;


-- TEST 1. VALID TRANSACTION

-- Expected result:
-- One order with two order items.
-- Samsung Refrigerator: 1 x 320000 = 320000 AMD.
-- LG Washing Machine: 2 x 245000 = 490000 AMD.
-- Total amount: 810000 AMD.
-- The transaction is rolled back after verification.

BEGIN;

SELECT appliance_store.add_order(
    'TEST-ORD-001',
    'CUS-001',
    'EMP-002',
    ARRAY['PRD-001', 'PRD-002'],
    ARRAY[1, 2],
    'card'
);

SELECT
    o.order_number,
    c.customer_code,
    p.product_code,
    p.product_name,
    oi.quantity,
    oi.unit_price,
    oi.line_amount,
    o.order_status,
    o.payment_method
FROM appliance_store.orders AS o
INNER JOIN appliance_store.customers AS c ON c.customer_id = o.customer_id
INNER JOIN appliance_store.order_items AS oi ON oi.order_id = o.order_id
INNER JOIN appliance_store.products AS p ON p.product_id = oi.product_id
WHERE LOWER(o.order_number) = LOWER('TEST-ORD-001')
ORDER BY p.product_code;


-- Verify the number of items and calculated total.

DO $$
DECLARE
    v_item_count BIGINT;
    v_total_amount NUMERIC;
BEGIN
    SELECT
        COUNT(*),
        SUM(oi.line_amount)
    INTO
        v_item_count,
        v_total_amount
    FROM appliance_store.orders AS o
    INNER JOIN appliance_store.order_items AS oi ON oi.order_id = o.order_id
    WHERE LOWER(o.order_number) =
        LOWER('TEST-ORD-001');

    IF v_item_count <> 2
        OR v_total_amount IS DISTINCT FROM 810000
    THEN
        RAISE EXCEPTION 'Valid transaction test failed';
    END IF;

    RAISE NOTICE
        'Valid transaction test passed. Total: % AMD',
        v_total_amount;
END $$;

ROLLBACK;


-- TEST 2. INVALID TRANSACTIONS

-- Invalid inputs must raise exceptions.
-- Exception handlers allow the script to continue.
-- No invalid or incomplete transaction should remain.

DO $$
DECLARE
    v_rejected BOOLEAN;
BEGIN

    -- Test 2.1. Duplicate order number.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.add_order(
            'ord-001',
            'CUS-001',
            'EMP-002',
            ARRAY['PRD-001'],
            ARRAY[1],
            'card'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Duplicate order test failed';
    END IF;


    -- Test 2.2. Nonexistent customer.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.add_order(
            'TEST-ORD-002',
            'INVALID-CUSTOMER',
            'EMP-002',
            ARRAY['PRD-001'],
            ARRAY[1],
            'card'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Customer validation test failed';
    END IF;


    -- Test 2.3. Nonexistent product.
    -- The first product is valid, but the second is not.
    -- Both the order header and the first item must
    -- be rolled back when the second item fails.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.add_order(
            'TEST-ORD-003',
            'CUS-001',
            'EMP-002',
            ARRAY['PRD-001', 'INVALID-PRODUCT'],
            ARRAY[1, 1],
            'card'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Product validation test failed';
    END IF;


    -- Test 2.4. Negative quantity.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.add_order(
            'TEST-ORD-004',
            'CUS-001',
            'EMP-002',
            ARRAY['PRD-001'],
            ARRAY[-1],
            'card'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Quantity validation test failed';
    END IF;


    -- Test 2.5. Duplicate products.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.add_order(
            'TEST-ORD-005',
            'CUS-001',
            'EMP-002',
            ARRAY['PRD-001', 'prd-001'],
            ARRAY[1, 2],
            'card'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Duplicate product test failed';
    END IF;


    -- Test 2.6. Invalid payment method.

    v_rejected := FALSE;

    BEGIN
        PERFORM appliance_store.add_order(
            'TEST-ORD-006',
            'CUS-001',
            'EMP-002',
            ARRAY['PRD-001'],
            ARRAY[1],
            'invalid'
        );
    EXCEPTION
        WHEN raise_exception THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: %', SQLERRM;
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'Payment validation test failed';
    END IF;


    -- Verify that no test orders remain.

    IF EXISTS (
        SELECT 1
        FROM appliance_store.orders
        WHERE LOWER(order_number) LIKE 'test-ord-%'
    ) THEN
        RAISE EXCEPTION 'Test cleanup failed';
    END IF;

    RAISE NOTICE 'All add_order tests passed';
END $$;


-- FINAL VERIFICATION

-- Expected results:
-- 9 original orders.
-- 12 original order items.
-- 0 remaining test orders.

SELECT
    (
        SELECT COUNT(*)
        FROM appliance_store.orders
    ) AS total_orders,

    (
        SELECT COUNT(*)
        FROM appliance_store.order_items
    ) AS total_order_items,

    (
        SELECT COUNT(*)
        FROM appliance_store.orders
        WHERE LOWER(order_number) LIKE 'test-ord-%'
    ) AS remaining_test_orders;




-- TASK 6. INVENTORY AND QUARTERLY ANALYTICS VIEWS

BEGIN;

-- 6.1. PRODUCT INVENTORY VIEW

-- Stock is calculated dynamically from procurement
-- and sales transactions instead of storing a redundant
-- stock_quantity column in the products table.
--
-- Only received procurements increase physical stock.
-- Shipped and delivered orders decrease physical stock.
-- Pending orders reserve stock but do not decrease
-- physical stock until shipment.
-- Cancelled orders do not affect inventory.
--
-- Procurement and sales quantities are aggregated
-- separately to avoid duplicate rows and inflated totals.
-- LEFT JOIN preserves products without transactions.
-- COALESCE replaces missing quantities with zero.

CREATE OR REPLACE VIEW appliance_store.product_inventory AS
WITH received_products AS (
    SELECT
        pi.product_id,
        SUM(pi.quantity) AS received_quantity
    FROM appliance_store.procurement_items AS pi
    INNER JOIN appliance_store.procurements AS pr ON pr.procurement_id = pi.procurement_id
    WHERE LOWER(pr.procurement_status) = 'received'
    GROUP BY pi.product_id
),
sold_products AS (
    SELECT
        oi.product_id,
        SUM(oi.quantity) AS sold_quantity
    FROM appliance_store.order_items AS oi
    INNER JOIN appliance_store.orders AS o ON o.order_id = oi.order_id
    WHERE LOWER(o.order_status) IN ('shipped', 'delivered')
    GROUP BY oi.product_id
),
reserved_products AS (
    SELECT
        oi.product_id,
        SUM(oi.quantity) AS reserved_quantity
    FROM appliance_store.order_items AS oi
    INNER JOIN appliance_store.orders AS o ON o.order_id = oi.order_id
    WHERE LOWER(o.order_status) = 'pending'
    GROUP BY oi.product_id
)
SELECT
    p.product_code,
    p.product_name,
    b.brand_name,
    c.category_name,
    p.unit_price,
    COALESCE(rp.received_quantity, 0) AS received_quantity,
    COALESCE(sp.sold_quantity, 0) AS sold_quantity,
    COALESCE(rp.received_quantity, 0)
        - COALESCE(sp.sold_quantity, 0) AS stock_quantity,
    COALESCE(rs.reserved_quantity, 0) AS reserved_quantity,
    COALESCE(rp.received_quantity, 0)
        - COALESCE(sp.sold_quantity, 0)
        - COALESCE(rs.reserved_quantity, 0) AS available_quantity,
    p.is_active
FROM appliance_store.products AS p
INNER JOIN appliance_store.brands AS b ON b.brand_id = p.brand_id
INNER JOIN appliance_store.categories AS c ON c.category_id = p.category_id
LEFT JOIN received_products AS rp ON rp.product_id = p.product_id
LEFT JOIN sold_products AS sp ON sp.product_id = p.product_id
LEFT JOIN reserved_products AS rs ON rs.product_id = p.product_id;


-- 6.2. LATEST QUARTER ANALYTICS VIEW

-- The latest quarter is determined using MAX(order_date).
-- DATE_TRUNC identifies the beginning of that quarter.
-- A half-open date interval includes all transactions
-- from the selected quarter and excludes the next one.
--
-- Revenue includes shipped and delivered orders only.
-- Pending and cancelled orders are excluded.
-- Historical selling prices are taken from order_items,
-- not from the current product price.
--
-- COUNT(DISTINCT order_id) prevents counting the same
-- order multiple times within a category.
-- GROUP BY produces one analytical row per category.
-- Surrogate keys are excluded from the final output.
-- If no orders exist, the view returns no rows.

CREATE OR REPLACE VIEW appliance_store.latest_quarter_analytics AS
WITH latest_quarter AS (
    SELECT
        DATE_TRUNC('quarter', MAX(order_date)) AS quarter_start
    FROM appliance_store.orders
)
SELECT
    EXTRACT(YEAR FROM lq.quarter_start)::INTEGER AS sales_year,
    EXTRACT(QUARTER FROM lq.quarter_start)::INTEGER AS sales_quarter,
    c.category_name,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT o.customer_id) AS total_customers,
    COUNT(DISTINCT p.product_id) AS distinct_products_sold,
    SUM(oi.quantity) AS total_units_sold,
    SUM(oi.line_amount) AS total_revenue,
    ROUND(AVG(oi.unit_price), 2) AS average_line_unit_price
FROM appliance_store.orders AS o
INNER JOIN appliance_store.order_items AS oi ON oi.order_id = o.order_id
INNER JOIN appliance_store.products AS p ON p.product_id = oi.product_id
INNER JOIN appliance_store.categories AS c ON c.category_id = p.category_id
CROSS JOIN latest_quarter AS lq
WHERE o.order_date >= lq.quarter_start
    AND o.order_date < lq.quarter_start + INTERVAL '3 months'
    AND LOWER(o.order_status) IN ('shipped', 'delivered')
GROUP BY
    lq.quarter_start,
    c.category_name;

COMMIT;


-- TEST 1. INVENTORY VIEW

-- Expected result:
-- One row per product.
-- The current database contains 8 products.
-- Products without transactions are also included.

SELECT *
FROM appliance_store.product_inventory
ORDER BY product_code;


-- TEST 2. LATEST QUARTER ANALYTICS

-- Expected result:
-- Sales analytics for the latest recorded quarter.
-- One row per category with qualifying sales.
-- No pending or cancelled orders are included.

SELECT *
FROM appliance_store.latest_quarter_analytics
ORDER BY total_revenue DESC;


-- TEST 3. VERIFY THE LATEST QUARTER

SELECT
    MAX(order_date) AS latest_order_date,
    DATE_TRUNC('quarter', MAX(order_date))::DATE
        AS quarter_start,
    (
        DATE_TRUNC('quarter', MAX(order_date))
        + INTERVAL '3 months'
    )::DATE AS next_quarter_start
FROM appliance_store.orders;


-- TEST 4. VERIFY VIEW ACCURACY

-- Independently calculate total revenue from the
-- original transaction tables and compare it
-- with the analytical view.

DO $$
DECLARE
    v_expected_revenue NUMERIC;
    v_actual_revenue NUMERIC;
    v_product_count BIGINT;
    v_inventory_count BIGINT;
    v_quarter_start TIMESTAMP;
BEGIN
    SELECT COUNT(*)
    INTO v_product_count
    FROM appliance_store.products;

    SELECT COUNT(*)
    INTO v_inventory_count
    FROM appliance_store.product_inventory;

    IF v_product_count <> v_inventory_count THEN
        RAISE EXCEPTION 'Inventory row count test failed';
    END IF;

    RAISE NOTICE
        'Inventory row count test passed: % products',
        v_inventory_count;


    -- Verify that inventory contains no duplicate products.

    IF EXISTS (
        SELECT product_code
        FROM appliance_store.product_inventory
        GROUP BY product_code
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Duplicate inventory products found';
    END IF;

    RAISE NOTICE 'Inventory duplicate test passed';


    -- Verify that analytics contains no duplicate categories.

    IF EXISTS (
        SELECT
            sales_year,
            sales_quarter,
            category_name
        FROM appliance_store.latest_quarter_analytics
        GROUP BY
            sales_year,
            sales_quarter,
            category_name
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Duplicate analytical rows found';
    END IF;

    RAISE NOTICE 'Analytics duplicate test passed';


    -- Determine the latest recorded quarter.

    SELECT DATE_TRUNC('quarter', MAX(order_date))
    INTO v_quarter_start
    FROM appliance_store.orders;


    -- Independently calculate qualifying sales revenue.

    SELECT COALESCE(SUM(oi.quantity * oi.unit_price), 0)
    INTO v_expected_revenue
    FROM appliance_store.orders AS o
    INNER JOIN appliance_store.order_items AS oi ON oi.order_id = o.order_id
    WHERE o.order_date >= v_quarter_start
        AND o.order_date < v_quarter_start + INTERVAL '3 months'
        AND LOWER(o.order_status) IN ('shipped', 'delivered');


    SELECT COALESCE(SUM(total_revenue), 0)
    INTO v_actual_revenue
    FROM appliance_store.latest_quarter_analytics;


    IF v_expected_revenue IS DISTINCT FROM v_actual_revenue THEN
        RAISE EXCEPTION
            'Revenue test failed. Expected: %, Actual: %',
            v_expected_revenue,
            v_actual_revenue;
    END IF;

    RAISE NOTICE
        'Revenue verification passed: % AMD',
        v_actual_revenue;

    RAISE NOTICE 'All Task 6 verification tests passed';
END $$;


-- FINAL VERIFICATION

SELECT
    (
        SELECT COUNT(*)
        FROM appliance_store.product_inventory
    ) AS inventory_products,

    (
        SELECT COUNT(*)
        FROM appliance_store.latest_quarter_analytics
    ) AS analytical_categories,

    (
        SELECT COALESCE(SUM(total_revenue), 0)
        FROM appliance_store.latest_quarter_analytics
    ) AS latest_quarter_revenue,

    (
        SELECT COUNT(*)
        FROM appliance_store.product_inventory
        WHERE available_quantity < 0
    ) AS products_with_stock_shortage;





-- TASK 7. CREATE A READ-ONLY MANAGER ROLE

BEGIN;

-- Create a dedicated manager role.
-- LOGIN allows the manager to connect to the database.
-- Administrative privileges are disabled according
-- to the principle of least privilege.
-- Passwords must be configured separately and must
-- not be stored in the submitted SQL file.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'appliance_store_manager'
    ) THEN
        CREATE ROLE appliance_store_manager
            WITH LOGIN
            NOSUPERUSER
            NOCREATEDB
            NOCREATEROLE
            NOREPLICATION
            NOBYPASSRLS
            NOINHERIT;
    END IF;
END $$;


-- Ensure the role has the required security attributes.

ALTER ROLE appliance_store_manager
    WITH LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    NOINHERIT;


-- Restrict object creation through PUBLIC privileges.
-- This is a dedicated application database.

REVOKE CREATE, TEMPORARY
ON DATABASE household_appliances_db
FROM PUBLIC;

REVOKE CREATE
ON SCHEMA public
FROM PUBLIC;

REVOKE ALL PRIVILEGES
ON SCHEMA appliance_store
FROM PUBLIC;


-- Remove unnecessary permissions from the manager.

REVOKE ALL PRIVILEGES
ON DATABASE household_appliances_db
FROM appliance_store_manager;

REVOKE ALL PRIVILEGES
ON SCHEMA appliance_store
FROM appliance_store_manager;

REVOKE ALL PRIVILEGES
ON ALL TABLES IN SCHEMA appliance_store
FROM appliance_store_manager, PUBLIC;

REVOKE ALL PRIVILEGES
ON ALL SEQUENCES IN SCHEMA appliance_store
FROM appliance_store_manager, PUBLIC;

REVOKE ALL PRIVILEGES
ON ALL FUNCTIONS IN SCHEMA appliance_store
FROM appliance_store_manager, PUBLIC;


-- Grant only the permissions required for reading data.
-- CONNECT allows access to the database.
-- USAGE allows access to objects inside the schema.
-- SELECT allows reading tables and views.

GRANT CONNECT
ON DATABASE household_appliances_db
TO appliance_store_manager;

GRANT USAGE
ON SCHEMA appliance_store
TO appliance_store_manager;

GRANT SELECT
ON ALL TABLES IN SCHEMA appliance_store
TO appliance_store_manager;


-- Automatically grant SELECT on future tables and views
-- created by the current object-creating role.

ALTER DEFAULT PRIVILEGES
IN SCHEMA appliance_store
GRANT SELECT ON TABLES
TO appliance_store_manager;


-- PostgreSQL grants function execution to PUBLIC
-- by default. Remove this default for future functions
-- created by the current role in this database.

ALTER DEFAULT PRIVILEGES
REVOKE EXECUTE ON FUNCTIONS
FROM PUBLIC;


-- Set a convenient and restricted search path.

ALTER ROLE appliance_store_manager
IN DATABASE household_appliances_db
SET search_path TO appliance_store, pg_catalog;


-- Additional protection against accidental writes.
-- Object privileges remain the main security mechanism.

ALTER ROLE appliance_store_manager
IN DATABASE household_appliances_db
SET default_transaction_read_only TO ON;

COMMIT;


-- TEST 1. VERIFY ROLE ATTRIBUTES

-- Expected result:
-- LOGIN = TRUE.
-- All administrative privileges = FALSE.

SELECT
    rolname,
    rolcanlogin,
    rolsuper,
    rolcreatedb,
    rolcreaterole,
    rolreplication,
    rolbypassrls,
    rolinherit
FROM pg_roles
WHERE rolname = 'appliance_store_manager';


-- TEST 2. VERIFY TABLE AND VIEW PRIVILEGES

-- Expected result:
-- SELECT = TRUE for all 10 tables and 2 views.
-- INSERT, UPDATE, DELETE and TRUNCATE = FALSE.

SELECT
    table_name,

    HAS_TABLE_PRIVILEGE(
        'appliance_store_manager',
        FORMAT('%I.%I', table_schema, table_name),
        'SELECT'
    ) AS can_select,

    HAS_TABLE_PRIVILEGE(
        'appliance_store_manager',
        FORMAT('%I.%I', table_schema, table_name),
        'INSERT'
    ) AS can_insert,

    HAS_TABLE_PRIVILEGE(
        'appliance_store_manager',
        FORMAT('%I.%I', table_schema, table_name),
        'UPDATE'
    ) AS can_update,

    HAS_TABLE_PRIVILEGE(
        'appliance_store_manager',
        FORMAT('%I.%I', table_schema, table_name),
        'DELETE'
    ) AS can_delete,

    HAS_TABLE_PRIVILEGE(
        'appliance_store_manager',
        FORMAT('%I.%I', table_schema, table_name),
        'TRUNCATE'
    ) AS can_truncate

FROM information_schema.tables
WHERE table_schema = 'appliance_store'
ORDER BY table_name;


-- TEST 3. VERIFY ACTUAL READ ACCESS

BEGIN;

SET LOCAL ROLE appliance_store_manager;

-- Expected result: 8 products.

SELECT COUNT(*) AS accessible_products
FROM appliance_store.products;

-- Expected result: 6 analytical categories.

SELECT *
FROM appliance_store.latest_quarter_analytics
ORDER BY total_revenue DESC;


-- TEST 4. VERIFY THAT WRITE OPERATIONS ARE REJECTED

DO $$
DECLARE
    v_rejected BOOLEAN;
BEGIN

    -- Test UPDATE permission.

    v_rejected := FALSE;

    BEGIN
        UPDATE appliance_store.products
        SET unit_price = unit_price
        WHERE FALSE;
    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: UPDATE denied';
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'UPDATE permission test failed';
    END IF;


    -- Test DELETE permission.

    v_rejected := FALSE;

    BEGIN
        DELETE FROM appliance_store.products
        WHERE FALSE;
    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: DELETE denied';
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'DELETE permission test failed';
    END IF;


    -- Test INSERT permission.

    v_rejected := FALSE;

    BEGIN
        INSERT INTO appliance_store.categories (
            category_name
        )
        SELECT 'TEST-MANAGER-CATEGORY'
        WHERE FALSE;
    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: INSERT denied';
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'INSERT permission test failed';
    END IF;


    -- Test schema creation permission.

    v_rejected := FALSE;

    BEGIN
        CREATE TABLE appliance_store.manager_test (
            test_id INTEGER
        );
    EXCEPTION
        WHEN insufficient_privilege THEN
            v_rejected := TRUE;
            RAISE NOTICE 'Test passed: CREATE TABLE denied';
    END;

    IF NOT v_rejected THEN
        RAISE EXCEPTION 'CREATE TABLE permission test failed';
    END IF;

    RAISE NOTICE 'All manager access tests passed';
END $$;

ROLLBACK;


-- TEST 5. VERIFY FUNCTION EXECUTION PRIVILEGES

-- Expected result: FALSE for both functions.
-- The manager must not execute data-modification
-- functions.

SELECT
    p.proname AS function_name,
    HAS_FUNCTION_PRIVILEGE(
        'appliance_store_manager',
        p.oid,
        'EXECUTE'
    ) AS can_execute
FROM pg_proc AS p
INNER JOIN pg_namespace AS n ON n.oid = p.pronamespace
WHERE n.nspname = 'appliance_store'
ORDER BY p.proname;


-- FINAL VERIFICATION

SELECT
    r.rolname AS manager_role,
    r.rolcanlogin AS can_login,

    HAS_DATABASE_PRIVILEGE(
        r.rolname,
        'household_appliances_db',
        'CONNECT'
    ) AS can_connect,

    HAS_SCHEMA_PRIVILEGE(
        r.rolname,
        'appliance_store',
        'USAGE'
    ) AS can_use_schema,

    HAS_SCHEMA_PRIVILEGE(
        r.rolname,
        'appliance_store',
        'CREATE'
    ) AS can_create_objects,

    HAS_TABLE_PRIVILEGE(
        r.rolname,
        'appliance_store.products',
        'SELECT'
    ) AS can_read_products,

    HAS_TABLE_PRIVILEGE(
        r.rolname,
        'appliance_store.products',
        'UPDATE'
    ) AS can_update_products

FROM pg_roles AS r
WHERE r.rolname = 'appliance_store_manager';