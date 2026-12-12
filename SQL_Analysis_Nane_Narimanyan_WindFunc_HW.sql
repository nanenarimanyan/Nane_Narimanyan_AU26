
-- TASK 1. TOP 5 CUSTOMERS BY SALES CHANNEL

-- First, aggregate sales for each customer within each channel.
-- This ensures that ranking is based on total customer sales
-- rather than individual transactions.
--
-- SUM() OVER (PARTITION BY channel_id) calculates the total
-- sales of each channel without reducing the number of rows.
--
-- ROW_NUMBER() assigns a unique position to each customer
-- within a channel and ensures exactly five customers are
-- selected when at least five customers are available.
--
-- Customer ID is used as a secondary ordering criterion
-- to make the result deterministic when sales amounts are equal.
--
-- The sales percentage is calculated before filtering
-- the top five customers, so the denominator includes
-- all customers within the corresponding channel.

WITH customer_sales AS (
    SELECT
        s.channel_id,
        ch.channel_desc,
        c.cust_id,
        c.cust_last_name,
        c.cust_first_name,
        SUM(s.amount_sold) AS amount_sold
    FROM sh.sales AS s
    INNER JOIN sh.customers AS c ON s.cust_id = c.cust_id
    INNER JOIN sh.channels AS ch ON s.channel_id = ch.channel_id
    GROUP BY
        s.channel_id,
        ch.channel_desc,
        c.cust_id,
        c.cust_last_name,
        c.cust_first_name
),
ranked_customers AS (
    SELECT
        channel_desc,
        cust_id,
        cust_last_name,
        cust_first_name,
        amount_sold,
        SUM(amount_sold) OVER (
            PARTITION BY channel_id
        ) AS channel_total,
        ROW_NUMBER() OVER (
            PARTITION BY channel_id
            ORDER BY amount_sold DESC, cust_id
        ) AS customer_rank
    FROM customer_sales
)
SELECT
    channel_desc,
    cust_last_name,
    cust_first_name,
    ROUND(amount_sold::NUMERIC, 2) AS amount_sold,
    TO_CHAR(
        100.0 * amount_sold::NUMERIC /
        NULLIF(channel_total::NUMERIC, 0),
        'FM999999990.0000'
    ) || '%' AS sales_percentage
FROM ranked_customers
WHERE customer_rank <= 5
ORDER BY
    channel_desc,
    ranked_customers.amount_sold DESC,
    cust_id;



-- TASK 2. QUARTERLY PHOTO PRODUCT SALES IN ASIA, 2000

-- Conditional aggregation using FILTER is used instead
-- of crosstab because the four quarters are known in advance.
--
-- This approach avoids installing the tablefunc extension
-- and produces the required quarterly columns directly.
--
-- COALESCE replaces missing quarterly sales with zero.
-- The annual total is calculated from all qualifying sales
-- for each product during the year.
--
-- A date range is used instead of applying a function
-- to time_id in the WHERE clause.

WITH product_sales AS (
    SELECT
        p.prod_id,
        p.prod_name AS product_name,
        EXTRACT(QUARTER FROM s.time_id) AS quarter_number,
        s.amount_sold
    FROM sh.sales AS s
    INNER JOIN sh.products AS p ON s.prod_id = p.prod_id
    INNER JOIN sh.customers AS c ON s.cust_id = c.cust_id
    INNER JOIN sh.countries AS co ON c.country_id = co.country_id
    WHERE LOWER(p.prod_category) = 'photo'
        AND LOWER(co.country_region) = 'asia'
        AND s.time_id >= DATE '2000-01-01'
        AND s.time_id < DATE '2001-01-01'
),
quarterly_sales AS (
    SELECT
        prod_id,
        product_name,
        COALESCE(
            SUM(amount_sold) FILTER (WHERE quarter_number = 1),
            0
        ) AS q1,
        COALESCE(
            SUM(amount_sold) FILTER (WHERE quarter_number = 2),
            0
        ) AS q2,
        COALESCE(
            SUM(amount_sold) FILTER (WHERE quarter_number = 3),
            0
        ) AS q3,
        COALESCE(
            SUM(amount_sold) FILTER (WHERE quarter_number = 4),
            0
        ) AS q4,
        SUM(amount_sold) AS year_sum
    FROM product_sales
    GROUP BY
        prod_id,
        product_name
)
SELECT
    product_name,
    ROUND(q1::NUMERIC, 2) AS q1,
    ROUND(q2::NUMERIC, 2) AS q2,
    ROUND(q3::NUMERIC, 2) AS q3,
    ROUND(q4::NUMERIC, 2) AS q4,
    ROUND(year_sum::NUMERIC, 2) AS year_sum
FROM quarterly_sales
ORDER BY
    quarterly_sales.year_sum DESC,
    product_name;



-- TASK 3. CUSTOMERS IN THE TOP 300 IN 1998, 1999 AND 2001

-- Sales are first aggregated by customer, channel and year.
--
-- ROW_NUMBER() ranks customers separately within each
-- combination of sales channel and calendar year.
--
-- Customers are filtered to the top 300 for each year.
-- HAVING COUNT(DISTINCT sales_year) = 3 ensures that
-- only customers appearing in the top 300 in all three
-- required years within the same channel are included.
--
-- The final sales amount contains only purchases made
-- through the corresponding channel in the specified years.

WITH yearly_customer_sales AS (
    SELECT
        s.channel_id,
        s.cust_id,
        EXTRACT(YEAR FROM s.time_id)::INTEGER AS sales_year,
        SUM(s.amount_sold) AS yearly_amount
    FROM sh.sales AS s
    WHERE (
        s.time_id >= DATE '1998-01-01'
        AND s.time_id < DATE '2000-01-01'
    )
    OR (
        s.time_id >= DATE '2001-01-01'
        AND s.time_id < DATE '2002-01-01'
    )
    GROUP BY
        s.channel_id,
        s.cust_id,
        EXTRACT(YEAR FROM s.time_id)::INTEGER
),
ranked_customers AS (
    SELECT
        channel_id,
        cust_id,
        sales_year,
        yearly_amount,
        ROW_NUMBER() OVER (
            PARTITION BY channel_id, sales_year
            ORDER BY yearly_amount DESC, cust_id
        ) AS customer_rank
    FROM yearly_customer_sales
),
qualified_customers AS (
    SELECT
        channel_id,
        cust_id,
        SUM(yearly_amount) AS amount_sold
    FROM ranked_customers
    WHERE customer_rank <= 300
    GROUP BY
        channel_id,
        cust_id
    HAVING COUNT(DISTINCT sales_year) = 3
)
SELECT
    ch.channel_desc,
    c.cust_id,
    c.cust_last_name,
    c.cust_first_name,
    ROUND(qc.amount_sold::NUMERIC, 2) AS amount_sold
FROM qualified_customers AS qc
INNER JOIN sh.customers AS c ON qc.cust_id = c.cust_id
INNER JOIN sh.channels AS ch ON qc.channel_id = ch.channel_id
ORDER BY
    ch.channel_desc,
    qc.amount_sold DESC,
    c.cust_id;



-- TASK 4. MONTHLY SALES IN EUROPE AND THE AMERICAS

-- Sales are restricted to the first three months of 2000
-- and the two required geographical regions.
--
-- Conditional aggregation using FILTER calculates sales
-- for the Americas and Europe in separate columns.
--
-- This avoids multiple subqueries and unnecessary joins
-- between separately aggregated regional results.
--
-- COALESCE ensures that missing regional sales are
-- displayed as zero rather than NULL.
--
-- TO_CHAR formats the sales amounts with thousands
-- separators, following the requested report structure.

WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', s.time_id) AS sales_month,
        p.prod_category,
        COALESCE(
            SUM(s.amount_sold) FILTER (
                WHERE LOWER(co.country_region) = 'americas'
            ),
            0
        ) AS americas_sales,
        COALESCE(
            SUM(s.amount_sold) FILTER (
                WHERE LOWER(co.country_region) = 'europe'
            ),
            0
        ) AS europe_sales
    FROM sh.sales AS s
    INNER JOIN sh.products AS p ON s.prod_id = p.prod_id
    INNER JOIN sh.customers AS c ON s.cust_id = c.cust_id
    INNER JOIN sh.countries AS co ON c.country_id = co.country_id
    WHERE s.time_id >= DATE '2000-01-01'
        AND s.time_id < DATE '2000-04-01'
        AND LOWER(co.country_region) IN ('americas', 'europe')
    GROUP BY
        DATE_TRUNC('month', s.time_id),
        p.prod_category
)
SELECT
    TO_CHAR(sales_month, 'YYYY-MM') AS calendar_month_desc,
    prod_category,
    TO_CHAR(
        ROUND(americas_sales::NUMERIC, 0),
        'FM999,999,999,990'
    ) AS "Americas SALES",
    TO_CHAR(
        ROUND(europe_sales::NUMERIC, 0),
        'FM999,999,999,990'
    ) AS "Europe SALES"
FROM monthly_sales
ORDER BY
    sales_month,
    prod_category;