CREATE SCHEMA IF NOT EXISTS core;


-- TASK 1

CREATE OR REPLACE VIEW core.sales_revenue_by_category_qtr AS
SELECT
    c.category_id,
    c.name AS category_name,
    EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER AS sales_year,
    EXTRACT(QUARTER FROM CURRENT_DATE)::INTEGER AS sales_quarter,
    SUM(p.amount)::NUMERIC(12,2) AS total_sales_revenue
FROM public.payment AS p
INNER JOIN public.rental AS r ON r.rental_id = p.rental_id
INNER JOIN public.inventory AS i ON i.inventory_id = r.inventory_id
INNER JOIN public.film AS f ON f.film_id = i.film_id
INNER JOIN public.film_category AS fc ON fc.film_id = f.film_id
INNER JOIN public.category AS c ON c.category_id = fc.category_id
WHERE p.payment_date >= DATE_TRUNC('quarter', CURRENT_DATE::TIMESTAMP)
    AND p.payment_date < DATE_TRUNC('quarter', CURRENT_DATE::TIMESTAMP) + INTERVAL '3 months'
GROUP BY c.category_id, c.name;


SELECT *
FROM core.sales_revenue_by_category_qtr
ORDER BY total_sales_revenue DESC;


SELECT
    c.category_id,
    c.name
FROM public.category AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM core.sales_revenue_by_category_qtr AS v
    WHERE v.category_id = c.category_id
)
ORDER BY c.name;


SELECT *
FROM core.sales_revenue_by_category_qtr
WHERE total_sales_revenue <= 0;


SELECT *
FROM core.sales_revenue_by_category_qtr
WHERE sales_year <> EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER
    OR sales_quarter <> EXTRACT(QUARTER FROM CURRENT_DATE)::INTEGER;



-- TASK 2

CREATE OR REPLACE FUNCTION core.get_sales_revenue_by_category_qtr(
    p_quarter_start DATE
)
RETURNS TABLE (
    category_id INTEGER,
    category_name TEXT,
    sales_year INTEGER,
    sales_quarter INTEGER,
    total_sales_revenue NUMERIC
)
LANGUAGE SQL
STABLE
AS $function$
    SELECT
        c.category_id,
        c.name::TEXT,
        EXTRACT(YEAR FROM p_quarter_start)::INTEGER,
        EXTRACT(QUARTER FROM p_quarter_start)::INTEGER,
        SUM(p.amount)::NUMERIC
    FROM public.payment AS p
    INNER JOIN public.rental AS r ON r.rental_id = p.rental_id
    INNER JOIN public.inventory AS i ON i.inventory_id = r.inventory_id
    INNER JOIN public.film AS f ON f.film_id = i.film_id
    INNER JOIN public.film_category AS fc ON fc.film_id = f.film_id
    INNER JOIN public.category AS c ON c.category_id = fc.category_id
    WHERE p_quarter_start IS NOT NULL
        AND p_quarter_start = DATE_TRUNC('quarter', p_quarter_start::TIMESTAMP)::DATE
        AND p.payment_date >= p_quarter_start::TIMESTAMP
        AND p.payment_date < p_quarter_start::TIMESTAMP + INTERVAL '3 months'
    GROUP BY c.category_id, c.name;
$function$;


SELECT *
FROM core.get_sales_revenue_by_category_qtr(
    DATE_TRUNC('quarter', CURRENT_DATE::TIMESTAMP)::DATE
)
ORDER BY total_sales_revenue DESC;


SELECT *
FROM core.get_sales_revenue_by_category_qtr(DATE '2005-01-01');


SELECT *
FROM core.get_sales_revenue_by_category_qtr(DATE '2026-02-01');


SELECT *
FROM core.get_sales_revenue_by_category_qtr(NULL::DATE);


(
    SELECT *
    FROM core.sales_revenue_by_category_qtr

    EXCEPT

    SELECT *
    FROM core.get_sales_revenue_by_category_qtr(
        DATE_TRUNC('quarter', CURRENT_DATE::TIMESTAMP)::DATE
    )
)

UNION ALL

(
    SELECT *
    FROM core.get_sales_revenue_by_category_qtr(
        DATE_TRUNC('quarter', CURRENT_DATE::TIMESTAMP)::DATE
    )

    EXCEPT

    SELECT *
    FROM core.sales_revenue_by_category_qtr
);



-- TASK 3

CREATE OR REPLACE FUNCTION core.most_popular_films_by_countries(
    p_countries TEXT[]
)
RETURNS TABLE (
    country TEXT,
    film TEXT,
    rating TEXT,
    language TEXT,
    length INTEGER,
    release_year INTEGER
)
LANGUAGE PLPGSQL
AS $function$
DECLARE
    v_country TEXT;
BEGIN
    IF p_countries IS NULL OR CARDINALITY(p_countries) = 0 THEN
        RAISE EXCEPTION 'Country array cannot be NULL or empty';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM UNNEST(p_countries) AS u(country_name)
        WHERE u.country_name IS NULL
            OR TRIM(u.country_name) = ''
    ) THEN
        RAISE EXCEPTION 'Country names cannot be NULL or blank';
    END IF;

    -- Remove duplicate countries and preserve input order.
    FOR v_country IN
        SELECT UPPER(TRIM(u.country_name))
        FROM UNNEST(p_countries) WITH ORDINALITY AS u(country_name, position)
        GROUP BY UPPER(TRIM(u.country_name))
        ORDER BY MIN(u.position)
    LOOP
        IF NOT EXISTS (
            SELECT 1
            FROM public.country AS c
            WHERE UPPER(c.country) = v_country
        ) THEN
            RAISE NOTICE 'Country "%" does not exist', v_country;

            RETURN QUERY
            SELECT
                v_country,
                NULL::TEXT,
                NULL::TEXT,
                NULL::TEXT,
                NULL::INTEGER,
                NULL::INTEGER;

            CONTINUE;
        END IF;

        -- DENSE_RANK preserves all films tied for first place.
        RETURN QUERY
        WITH film_popularity AS (
            SELECT
                c.country::TEXT AS country_name,
                f.title::TEXT AS film_title,
                f.rating::TEXT AS film_rating,
                TRIM(l.name)::TEXT AS film_language,
                f.length::INTEGER AS film_length,
                f.release_year::INTEGER AS film_year,
                DENSE_RANK() OVER (
                    ORDER BY COUNT(r.rental_id) DESC
                ) AS popularity_rank
            FROM public.country AS c
            INNER JOIN public.city AS ci ON ci.country_id = c.country_id
            INNER JOIN public.address AS a ON a.city_id = ci.city_id
            INNER JOIN public.customer AS cu ON cu.address_id = a.address_id
            INNER JOIN public.rental AS r ON r.customer_id = cu.customer_id
            INNER JOIN public.inventory AS i ON i.inventory_id = r.inventory_id
            INNER JOIN public.film AS f ON f.film_id = i.film_id
            INNER JOIN public.language AS l ON l.language_id = f.language_id
            WHERE UPPER(c.country) = v_country
            GROUP BY
                c.country,
                f.film_id,
                f.title,
                f.rating,
                l.name,
                f.length,
                f.release_year
        )
        SELECT
            fp.country_name,
            fp.film_title,
            fp.film_rating,
            fp.film_language,
            fp.film_length,
            fp.film_year
        FROM film_popularity AS fp
        WHERE fp.popularity_rank = 1
        ORDER BY fp.film_title;

        IF NOT FOUND THEN
            RETURN QUERY
            SELECT
                c.country::TEXT,
                NULL::TEXT,
                NULL::TEXT,
                NULL::TEXT,
                NULL::INTEGER,
                NULL::INTEGER
            FROM public.country AS c
            WHERE UPPER(c.country) = v_country;
        END IF;
    END LOOP;
END;
$function$;


SELECT *
FROM core.most_popular_films_by_countries(
    ARRAY['Afghanistan', 'Brazil', 'United States']
);


SELECT *
FROM core.most_popular_films_by_countries(
    ARRAY['Brazil', 'BRAZIL', 'brazil', 'United States']
);


SELECT *
FROM core.most_popular_films_by_countries(
    ARRAY['Nonexistent Country']
);


-- Negative tests (execute separately).

-- SELECT * FROM core.most_popular_films_by_countries(NULL::TEXT[]);
-- SELECT * FROM core.most_popular_films_by_countries(ARRAY[]::TEXT[]);
-- SELECT * FROM core.most_popular_films_by_countries(ARRAY['']);
-- SELECT * FROM core.most_popular_films_by_countries(ARRAY['Brazil', NULL]);



-- TASK 4

CREATE OR REPLACE FUNCTION core.films_in_stock_by_title(
    p_pattern TEXT
)
RETURNS TABLE (
    row_num BIGINT,
    film_title TEXT,
    language TEXT,
    customer_name TEXT,
    rental_date TIMESTAMP
)
LANGUAGE PLPGSQL
STABLE
AS $function$
DECLARE
    v_film RECORD;
    v_row_num BIGINT := 0;
    v_title_found BOOLEAN := FALSE;
BEGIN
    IF p_pattern IS NULL OR BTRIM(p_pattern) = '' THEN
        RAISE EXCEPTION 'Title pattern cannot be NULL or blank'
            USING ERRCODE = '22023';
    END IF;

    -- UPPER makes the comparison case-insensitive.
    -- A leading wildcard limits ordinary B-tree index usage.
    -- A pg_trgm index can improve partial-title searches.

    FOR v_film IN
        SELECT
            f.film_id,
            f.title,
            l.name AS language_name,
            EXISTS (
                SELECT 1
                FROM public.inventory AS i
                WHERE i.film_id = f.film_id
                    AND NOT EXISTS (
                        SELECT 1
                        FROM public.rental AS r
                        WHERE r.inventory_id = i.inventory_id
                            AND r.return_date IS NULL
                    )
            ) AS in_stock,
            latest.customer_name AS latest_customer,
            latest.rental_date AS latest_rental_date
        FROM public.film AS f
        INNER JOIN public.language AS l ON l.language_id = f.language_id
        LEFT JOIN LATERAL (
            SELECT
                cu.first_name || ' ' || cu.last_name AS customer_name,
                r.rental_date
            FROM public.inventory AS i
            INNER JOIN public.rental AS r ON r.inventory_id = i.inventory_id
            INNER JOIN public.customer AS cu ON cu.customer_id = r.customer_id
            WHERE i.film_id = f.film_id
            ORDER BY r.rental_date DESC, r.rental_id DESC
            LIMIT 1
        ) AS latest ON TRUE
        WHERE UPPER(f.title) LIKE UPPER(p_pattern)
        ORDER BY f.title, f.film_id
    LOOP
        v_title_found := TRUE;

        IF v_film.in_stock THEN
            v_row_num := v_row_num + 1;

            row_num := v_row_num;
            film_title := v_film.title;
            language := v_film.language_name;
            customer_name := v_film.latest_customer;
            rental_date := v_film.latest_rental_date;

            RETURN NEXT;
        END IF;
    END LOOP;

    IF NOT v_title_found THEN
        RETURN QUERY
        SELECT
            NULL::BIGINT,
            'No film title matches the pattern'::TEXT,
            NULL::TEXT,
            NULL::TEXT,
            NULL::TIMESTAMP;

    ELSIF v_row_num = 0 THEN
        RETURN QUERY
        SELECT
            NULL::BIGINT,
            'Matching film(s) are not in stock'::TEXT,
            NULL::TEXT,
            NULL::TEXT,
            NULL::TIMESTAMP;
    END IF;
END;
$function$;


SELECT *
FROM core.films_in_stock_by_title('%LOVE%');


SELECT *
FROM core.films_in_stock_by_title('%love%');


SELECT *
FROM core.films_in_stock_by_title('%ZZZ_NOT_A_FILM%');


-- Negative tests (execute separately).

-- SELECT * FROM core.films_in_stock_by_title(NULL::TEXT);
-- SELECT * FROM core.films_in_stock_by_title('');



-- TASK 5

BEGIN;

DROP FUNCTION IF EXISTS core.new_movie(
    TEXT,
    NUMERIC,
    INTEGER,
    TEXT
);


INSERT INTO public.language (name)
SELECT 'Klingon'
WHERE NOT EXISTS (
    SELECT 1
    FROM public.language AS l
    WHERE UPPER(TRIM(l.name)) = 'KLINGON'
);


CREATE OR REPLACE FUNCTION core.new_movie(
    p_title TEXT,
    p_rental_rate NUMERIC DEFAULT 4.99,
    p_rental_duration INTEGER DEFAULT 3,
    p_language_name TEXT DEFAULT 'Klingon',
    p_release_year INTEGER DEFAULT EXTRACT(YEAR FROM CURRENT_DATE)::INTEGER
)
RETURNS INTEGER
LANGUAGE PLPGSQL
AS $function$
DECLARE
    v_language_id INTEGER;
    v_film_id INTEGER;
BEGIN
    IF p_title IS NULL OR TRIM(p_title) = '' THEN
        RAISE EXCEPTION 'Film title is required'
            USING ERRCODE = '22023';
    END IF;

    IF p_rental_rate IS NULL
        OR p_rental_rate NOT BETWEEN 0 AND 99.99 THEN
        RAISE EXCEPTION 'Rental rate must be between 0 and 99.99'
            USING ERRCODE = '22023';
    END IF;

    IF p_rental_duration IS NULL
        OR p_rental_duration NOT BETWEEN 1 AND 32767 THEN
        RAISE EXCEPTION 'Rental duration must be between 1 and 32767'
            USING ERRCODE = '22023';
    END IF;

    IF p_language_name IS NULL OR TRIM(p_language_name) = '' THEN
        RAISE EXCEPTION 'Language is required'
            USING ERRCODE = '22023';
    END IF;

    IF p_release_year IS NULL OR p_release_year <= 0 THEN
        RAISE EXCEPTION 'Release year must be positive'
            USING ERRCODE = '22023';
    END IF;

    SELECT l.language_id
    INTO v_language_id
    FROM public.language AS l
    WHERE UPPER(TRIM(l.name)) = UPPER(TRIM(p_language_name))
    ORDER BY l.language_id
    LIMIT 1;

    IF v_language_id IS NULL THEN
        RAISE EXCEPTION 'Language "%" does not exist', p_language_name
            USING ERRCODE = '22023';
    END IF;

    -- Prevent concurrent duplicate inserts through this function.
    PERFORM PG_ADVISORY_XACT_LOCK(
        HASHTEXT('core.new_movie.title'),
        HASHTEXT(UPPER(TRIM(p_title)))
    );

    IF EXISTS (
        SELECT 1
        FROM public.film AS f
        WHERE UPPER(TRIM(f.title)) = UPPER(TRIM(p_title))
    ) THEN
        RAISE EXCEPTION 'Film "%" already exists', p_title
            USING ERRCODE = '23505';
    END IF;

    INSERT INTO public.film (
        title,
        rental_rate,
        rental_duration,
        language_id,
        release_year,
        replacement_cost
    )
    VALUES (
        TRIM(p_title),
        p_rental_rate,
        p_rental_duration,
        v_language_id,
        p_release_year,
        19.99
    )
    RETURNING film_id INTO v_film_id;

    RETURN v_film_id;
END;
$function$;

COMMIT;


-- Test default parameters.

BEGIN;

SELECT core.new_movie('EPAM Test Movie Default');


SELECT
    f.film_id,
    f.title,
    f.rental_rate,
    f.rental_duration,
    TRIM(l.name) AS language,
    f.release_year,
    f.replacement_cost,
    f.fulltext
FROM public.film AS f
INNER JOIN public.language AS l ON l.language_id = f.language_id
WHERE UPPER(f.title) = 'EPAM TEST MOVIE DEFAULT';

ROLLBACK;


-- Test custom parameters.

BEGIN;

SELECT core.new_movie(
    'EPAM Test Movie Custom',
    7.99,
    5,
    'French',
    2024
);


SELECT
    f.film_id,
    f.title,
    f.rental_rate,
    f.rental_duration,
    TRIM(l.name) AS language,
    f.release_year,
    f.replacement_cost
FROM public.film AS f
INNER JOIN public.language AS l ON l.language_id = f.language_id
WHERE UPPER(f.title) = 'EPAM TEST MOVIE CUSTOM';

ROLLBACK;


-- Test duplicate titles.

BEGIN;

SELECT core.new_movie('EPAM Duplicate Test');

DO $test$
BEGIN
    BEGIN
        PERFORM core.new_movie('epam duplicate test');

        RAISE EXCEPTION 'Duplicate title validation failed';
    EXCEPTION
        WHEN SQLSTATE '23505' THEN
            RAISE NOTICE 'Duplicate title correctly rejected';
    END;
END;
$test$;

ROLLBACK;


-- Negative tests (execute separately).

-- SELECT core.new_movie('');
-- SELECT core.new_movie(NULL);
-- SELECT core.new_movie('EPAM Invalid Rate', -1);
-- SELECT core.new_movie('EPAM Invalid Duration', 4.99, 0);
-- SELECT core.new_movie('EPAM Invalid Language', 4.99, 3, 'UnknownLanguage');


-- Verify that no test movies remain.

SELECT COUNT(*) AS remaining_test_movies
FROM public.film AS f
WHERE UPPER(f.title) IN (
    'EPAM TEST MOVIE DEFAULT',
    'EPAM TEST MOVIE CUSTOM',
    'EPAM DUPLICATE TEST',
    'EPAM INVALID RATE',
    'EPAM INVALID DURATION',
    'EPAM INVALID LANGUAGE'
);