-- TASK 1

WITH annual_sales AS (
    SELECT
        co.country_region,
        t.calendar_year,
        ch.channel_desc,
        SUM(s.amount_sold) AS amount_sold
    FROM sh.sales AS s
    INNER JOIN sh.customers AS cu ON cu.cust_id = s.cust_id
    INNER JOIN sh.countries AS co ON co.country_id = cu.country_id
    INNER JOIN sh.channels AS ch ON ch.channel_id = s.channel_id
    INNER JOIN sh.times AS t ON t.time_id = s.time_id
    WHERE t.calendar_year BETWEEN 1998 AND 2001
        AND UPPER(co.country_region) IN ('AMERICAS', 'ASIA', 'EUROPE')
    GROUP BY
        co.country_region,
        t.calendar_year,
        ch.channel_desc
),
channel_percentages AS (
    SELECT
        country_region,
        calendar_year,
        channel_desc,
        amount_sold,
        100.0 * amount_sold / NULLIF(
            SUM(amount_sold) OVER (
                PARTITION BY country_region, calendar_year
            ), 0
        ) AS channel_percentage
    FROM annual_sales
),
previous_period AS (
    SELECT
        country_region,
        calendar_year,
        channel_desc,
        amount_sold,
        channel_percentage,
        LAG(channel_percentage) OVER (
            PARTITION BY country_region, channel_desc
            ORDER BY calendar_year
        ) AS previous_percentage,
        LAG(calendar_year) OVER (
            PARTITION BY country_region, channel_desc
            ORDER BY calendar_year
        ) AS previous_year
    FROM channel_percentages
)
SELECT
    country_region,
    calendar_year,
    channel_desc,
    ROUND(amount_sold, 2) AS amount_sold,
    ROUND(channel_percentage, 2) AS "% BY CHANNELS",
    CASE
        WHEN previous_year = calendar_year - 1
        THEN ROUND(previous_percentage, 2)
    END AS "% PREVIOUS PERIOD",
    CASE
        WHEN previous_year = calendar_year - 1
        THEN ROUND(channel_percentage - previous_percentage, 2)
    END AS "% DIFF"
FROM previous_period
WHERE calendar_year BETWEEN 1999 AND 2001
ORDER BY
    country_region,
    calendar_year,
    channel_desc;




-- TASK 2

WITH daily_sales AS (
    SELECT
        t.calendar_week_number,
        t.time_id,
        t.day_name,
        COALESCE(SUM(s.amount_sold), 0) AS sales
    FROM sh.times AS t
    LEFT JOIN sh.sales AS s ON s.time_id = t.time_id
    WHERE t.calendar_year = 1999
        AND t.calendar_week_number BETWEEN 48 AND 52
    GROUP BY
        t.calendar_week_number,
        t.time_id,
        t.day_name
),
sales_analysis AS (
    SELECT
        calendar_week_number,
        time_id,
        day_name,
        sales,
        SUM(sales) OVER (
            PARTITION BY calendar_week_number
            ORDER BY time_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cum_sum,
        CASE
            WHEN UPPER(TRIM(day_name)) = 'MONDAY' THEN
                AVG(sales) OVER (
                    ORDER BY time_id
                    ROWS BETWEEN 2 PRECEDING AND 1 FOLLOWING
                )
            WHEN UPPER(TRIM(day_name)) = 'FRIDAY' THEN
                AVG(sales) OVER (
                    ORDER BY time_id
                    ROWS BETWEEN 1 PRECEDING AND 2 FOLLOWING
                )
            ELSE
                AVG(sales) OVER (
                    ORDER BY time_id
                    ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING
                )
        END AS centered_3_day_avg
    FROM daily_sales
)
SELECT
    calendar_week_number,
    time_id,
    day_name,
    ROUND(sales, 2) AS sales,
    ROUND(cum_sum, 2) AS cum_sum,
    ROUND(centered_3_day_avg, 2) AS centered_3_day_avg
FROM sales_analysis
WHERE calendar_week_number BETWEEN 49 AND 51
ORDER BY time_id;



-- TASK 3

-- Example 1: RANGE
-- RANGE is used because the frame depends on calendar dates,
-- rather than a fixed number of rows.

WITH daily_sales AS (
    SELECT
        s.time_id,
        SUM(s.amount_sold) AS daily_amount
    FROM sh.sales AS s
    WHERE s.time_id >= DATE '1999-01-01'
        AND s.time_id < DATE '2000-01-01'
    GROUP BY s.time_id
)
SELECT
    time_id,
    ROUND(daily_amount, 2) AS daily_sales,
    ROUND(
        SUM(daily_amount) OVER (
            ORDER BY time_id
            RANGE BETWEEN INTERVAL '6 days' PRECEDING
                AND CURRENT ROW
        ), 2
    ) AS seven_day_sales
FROM daily_sales
ORDER BY time_id;



-- Example 2: ROWS
-- ROWS is used because the calculation requires a fixed
-- number of rows, regardless of their date values.

WITH daily_sales AS (
    SELECT
        s.time_id,
        SUM(s.amount_sold) AS daily_amount
    FROM sh.sales AS s
    WHERE s.time_id >= DATE '1999-01-01'
        AND s.time_id < DATE '2000-01-01'
    GROUP BY s.time_id
)
SELECT
    time_id,
    ROUND(daily_amount, 2) AS daily_sales,
    ROUND(
        AVG(daily_amount) OVER (
            ORDER BY time_id
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2
    ) AS moving_average
FROM daily_sales
ORDER BY time_id;


-- Example 3: GROUPS
-- GROUPS is used because all sales channels belonging to
-- the same calendar year must be treated as one peer group.

WITH annual_sales AS (
    SELECT
        co.country_region,
        t.calendar_year,
        ch.channel_desc,
        SUM(s.amount_sold) AS amount_sold
    FROM sh.sales AS s
    INNER JOIN sh.customers AS cu ON cu.cust_id = s.cust_id
    INNER JOIN sh.countries AS co ON co.country_id = cu.country_id
    INNER JOIN sh.channels AS ch ON ch.channel_id = s.channel_id
    INNER JOIN sh.times AS t ON t.time_id = s.time_id
    WHERE t.calendar_year BETWEEN 1998 AND 2001
        AND UPPER(co.country_region) IN ('AMERICAS', 'ASIA', 'EUROPE')
    GROUP BY
        co.country_region,
        t.calendar_year,
        ch.channel_desc
)
SELECT
    country_region,
    calendar_year,
    channel_desc,
    ROUND(amount_sold, 2) AS amount_sold,
    ROUND(
        SUM(amount_sold) OVER (
            PARTITION BY country_region
            ORDER BY calendar_year
            GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW
        ), 2
    ) AS two_year_regional_sales
FROM annual_sales
ORDER BY
    country_region,
    calendar_year,
    channel_desc;