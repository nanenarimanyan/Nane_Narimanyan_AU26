/* PART 1 */


/* TASK 1 */

/* The marketing team needs a list of animation movies between 2017 and 2019
to promote family-friendly content in an upcoming season in stores.
Show all animation movies released during this period with rate more than 1,
sorted alphabetically. */


/* Task 1 with joins */

SELECT
    f.film_id,
    f.title,
    f.description,
    f.release_year,
    f.rental_rate
FROM public.film AS f
INNER JOIN public.film_category AS fc ON f.film_id = fc.film_id
INNER JOIN public.category AS c ON fc.category_id = c.category_id
WHERE f.release_year BETWEEN 2017 AND 2019
    AND f.rental_rate > 1
    AND LOWER(c.name) = 'animation'
GROUP BY
    f.film_id,
    f.title,
    f.description,
    f.release_year,
    f.rental_rate
ORDER BY f.title, f.film_id;

/* INNER JOIN returns only films that have matching category records.
LOWER makes the category comparison case-insensitive, so Animation,
animation and ANIMATION are treated equally.

GROUP BY prevents duplicate films if a film is associated with
multiple category records having the same case-insensitive name.

The JOIN solution is simple and easy to read because we can clearly
see how the tables are connected. It can be efficient, especially
when the joining columns are indexed. */


/* Task 1 with subquery */

SELECT
    f.film_id,
    f.title,
    f.description,
    f.release_year,
    f.rental_rate
FROM public.film AS f
WHERE f.film_id IN (
    SELECT fc.film_id
    FROM public.film_category AS fc
    INNER JOIN public.category AS c ON fc.category_id = c.category_id
    WHERE LOWER(c.name) = 'animation'
)
    AND f.release_year BETWEEN 2017 AND 2019
    AND f.rental_rate > 1
ORDER BY f.title, f.film_id;

/* The subquery solution separates the category filtering from the
main query. Using IN prevents duplicate film rows caused by
multiple matching category records.

However, nested queries can become harder to understand
when the logic gets more complicated. */


/* Task 1 with CTE */

WITH animation_films AS (
    SELECT DISTINCT fc.film_id
    FROM public.film_category AS fc
    INNER JOIN public.category AS c ON fc.category_id = c.category_id
    WHERE LOWER(c.name) = 'animation'
)
SELECT
    f.film_id,
    f.title,
    f.description,
    f.release_year,
    f.rental_rate
FROM public.film AS f
INNER JOIN animation_films AS af ON f.film_id = af.film_id
WHERE f.release_year BETWEEN 2017 AND 2019 AND f.rental_rate > 1
ORDER BY f.title, f.film_id;

/* The CTE solution makes the query more organized by separating
it into logical parts. It is easier to read, debug and modify.
However, for a simple task like this, it requires more code. */


/* I would use the JOIN solution because the task is simple and
the relationships between the tables are clear.

All three solutions return the same columns in the same order.

If the dataset does not contain films released between 2017 and
2019, all three queries return zero rows. This is an expected
result and not an SQL error. */



/* TASK 2 */

/* The finance department requires a report on store performance
to assess profitability and plan resource allocation for stores
after March 2017.

Calculate the revenue earned by each rental store after
March 2017 (since April).

Include columns: address and address2 as one column, revenue. */


/* Task 2 with joins */

SELECT
    CONCAT_WS(', ', a.address, NULLIF(TRIM(a.address2), ''))
        AS full_address,
    SUM(p.amount) AS revenue
FROM public.payment AS p
INNER JOIN public.rental AS r ON p.rental_id = r.rental_id
INNER JOIN public.inventory AS i ON r.inventory_id = i.inventory_id
INNER JOIN public.store AS s ON i.store_id = s.store_id
INNER JOIN public.address AS a ON s.address_id = a.address_id
WHERE p.payment_date >= DATE '2017-04-01'
GROUP BY s.store_id, a.address, a.address2
ORDER BY s.store_id;

/* This solution calculates the revenue directly by connecting
payments to rentals, inventory, stores and addresses.

CONCAT_WS ignores NULL values but does not ignore empty strings.
NULLIF converts an empty address2 into NULL, while TRIM also
handles addresses containing only spaces.

This prevents an unnecessary comma at the end of the address. */


/* Task 2 with subquery */

SELECT
    CONCAT_WS(', ', a.address, NULLIF(TRIM(a.address2), ''))
        AS full_address,
    sr.revenue
FROM public.store AS s
INNER JOIN public.address AS a ON s.address_id = a.address_id
INNER JOIN (
    SELECT
        i.store_id,
        SUM(p.amount) AS revenue
    FROM public.payment AS p
    INNER JOIN public.rental AS r ON p.rental_id = r.rental_id
    INNER JOIN public.inventory AS i ON r.inventory_id = i.inventory_id
    WHERE p.payment_date >= DATE '2017-04-01'
    GROUP BY i.store_id
) AS sr
    ON s.store_id = sr.store_id
ORDER BY s.store_id;

/* Here, I first calculate the total revenue for each store
and then connect the results to the store addresses.

I like that the revenue calculation is independent of the
address information. However, the subquery makes the SQL longer. */


/* Task 2 with CTE */

WITH store_revenue AS (
    SELECT
        i.store_id,
        SUM(p.amount) AS revenue
    FROM public.payment AS p
    INNER JOIN public.rental AS r ON p.rental_id = r.rental_id
    INNER JOIN public.inventory AS i ON r.inventory_id = i.inventory_id
    WHERE p.payment_date >= DATE '2017-04-01'
    GROUP BY i.store_id
)
SELECT
    CONCAT_WS(', ', a.address, NULLIF(TRIM(a.address2), ''))
        AS full_address,
    sr.revenue
FROM public.store AS s
INNER JOIN public.address AS a ON s.address_id = a.address_id
INNER JOIN store_revenue AS sr ON s.store_id = sr.store_id
ORDER BY s.store_id;

/* The CTE creates a separate store_revenue result before adding
the addresses.

This is useful for a financial report because we can easily
check the revenue totals before showing the final result.
However, it requires more code. */


/* I would choose the CTE solution because the revenue calculation
is the most important part. Keeping it separate from the address
information makes it easier to verify the totals and update
the report later.

All three solutions return the address first and revenue second.

Stores without matching payments during the requested period
are not included. */



/* TASK 3 */

/* The marketing department in our stores aims to identify the
most successful actors since 2015 to boost customer interest
in their films.

Show top-5 actors by number of movies released since 2015
they took part in.

Columns: first_name, last_name, number_of_movies.
Sort by number_of_movies in descending order. */


/* Task 3 with joins */

SELECT
    a.first_name,
    a.last_name,
    COUNT(f.film_id) AS number_of_movies
FROM public.actor AS a
INNER JOIN public.film_actor AS fa ON a.actor_id = fa.actor_id
INNER JOIN public.film AS f ON fa.film_id = f.film_id
WHERE f.release_year >= 2015
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY number_of_movies DESC, a.actor_id
LIMIT 5;

/* The JOIN solution connects actors with their movies and
counts how many films each actor appeared in since 2015.

COUNT(DISTINCT f.film_id) is not necessary here because
film_actor has a composite primary key consisting of
actor_id and film_id.

Therefore, the same actor-film combination cannot appear
more than once.

film_id is also the primary key of the film table, so joining
these tables does not duplicate an actor-film combination. */


/* Task 3 with subquery */

SELECT
    a.first_name,
    a.last_name,
    ac.number_of_movies
FROM public.actor AS a
INNER JOIN (
    SELECT
        fa.actor_id,
        COUNT(f.film_id) AS number_of_movies
    FROM public.film_actor AS fa
    INNER JOIN public.film AS f ON fa.film_id = f.film_id
    WHERE f.release_year >= 2015
    GROUP BY fa.actor_id
) AS ac
    ON a.actor_id = ac.actor_id
ORDER BY ac.number_of_movies DESC, a.actor_id
LIMIT 5;

/* The subquery calculates the number of movies for each actor
before connecting the results to the actor information.

This separates the counting logic from the final result.
However, it requires an additional query structure. */


/* Task 3 with CTE */

WITH actor_movies AS (
    SELECT
        fa.actor_id,
        COUNT(f.film_id) AS number_of_movies
    FROM public.film_actor AS fa
    INNER JOIN public.film AS f ON fa.film_id = f.film_id
    WHERE f.release_year >= 2015
    GROUP BY fa.actor_id
)
SELECT
    a.first_name,
    a.last_name,
    am.number_of_movies
FROM public.actor AS a
INNER JOIN actor_movies AS am ON a.actor_id = am.actor_id
ORDER BY am.number_of_movies DESC, a.actor_id
LIMIT 5;

/* The CTE first calculates the number of movies for each actor
and then connects these results to their names.

This makes it easier to separate the counting logic from
the final ranking. However, for this task, the additional
structure may not be necessary. */


/* I would choose the JOIN solution because the main goal is
to count movies for each actor and identify the top 5.

It allows us to perform the calculation and ranking in one
query without unnecessary nesting.

actor_id is used as an additional sorting condition to make
the result consistent when actors have the same movie count. */



/* TASK 4 */

/* The marketing team needs to track the production trends of
Drama, Travel and Documentary films to inform genre-specific
marketing strategies.

Show the number of Drama, Travel and Documentary movies per year.

Columns: release_year, number_of_drama_movies,
number_of_travel_movies, number_of_documentary_movies.

Sort by release year in descending order.
Dealing with NULL values is encouraged. */


/* Checking whether category names are unique ignoring case. */

SELECT
    LOWER(name) AS category_name,
    COUNT(*) AS number_of_categories
FROM public.category
GROUP BY LOWER(name)
HAVING COUNT(*) > 1;

/* If this verification query returns zero rows, each
case-insensitive category name corresponds to one category ID.

film_category has a composite primary key consisting of
film_id and category_id. Therefore, the same film cannot
be assigned to the same category ID twice.

With unique category names ignoring case, COUNT(DISTINCT)
is unnecessary for this task. */


/* Task 4 with joins */

SELECT
    f.release_year,
    COUNT(f.film_id) FILTER (
        WHERE LOWER(c.name) = 'drama'
    ) AS number_of_drama_movies,
    COUNT(f.film_id) FILTER (
        WHERE LOWER(c.name) = 'travel'
    ) AS number_of_travel_movies,
    COUNT(f.film_id) FILTER (
        WHERE LOWER(c.name) = 'documentary'
    ) AS number_of_documentary_movies
FROM public.film AS f
LEFT JOIN public.film_category AS fc ON f.film_id = fc.film_id
LEFT JOIN public.category AS c ON fc.category_id = c.category_id
GROUP BY f.release_year
ORDER BY f.release_year DESC NULLS LAST;

/* The JOIN solution connects the three tables and uses FILTER
to count Drama, Travel and Documentary movies separately.

LOWER makes the category comparisons case-insensitive.

LEFT JOIN keeps release years even if there are no films
in the three requested categories.

COUNT returns zero when there are no matching records,
so COALESCE is not necessary.

NULL release years, if present, are shown at the end. */


/* Task 4 with subquery */

SELECT
    movie_data.release_year,
    COUNT(*) FILTER (
        WHERE movie_data.category_name = 'drama'
    ) AS number_of_drama_movies,
    COUNT(*) FILTER (
        WHERE movie_data.category_name = 'travel'
    ) AS number_of_travel_movies,
    COUNT(*) FILTER (
        WHERE movie_data.category_name = 'documentary'
    ) AS number_of_documentary_movies
FROM (
    SELECT
        f.release_year,
        LOWER(c.name) AS category_name
    FROM public.film AS f
    LEFT JOIN public.film_category AS fc ON f.film_id = fc.film_id
    LEFT JOIN public.category AS c ON fc.category_id = c.category_id
) AS movie_data
GROUP BY movie_data.release_year
ORDER BY movie_data.release_year DESC NULLS LAST;

/* The subquery first prepares the release years and category
names, and the outer query calculates the movie counts.

A separate release years query is not necessary because
LEFT JOIN already preserves all release years from film.

COALESCE around SUM(CASE) was unnecessary in the previous
solution because CASE returned zero for nonmatching categories
and every grouped year had at least one row.

COALESCE would be useful if SUM returned NULL, for example
when there were no input rows or all input values were NULL.

In this solution, COUNT with FILTER directly returns zero
when there are no matching categories. */


/* Task 4 with CTE */

WITH movie_data AS (
    SELECT
        f.release_year,
        LOWER(c.name) AS category_name
    FROM public.film AS f
    LEFT JOIN public.film_category AS fc ON f.film_id = fc.film_id
    LEFT JOIN public.category AS c ON fc.category_id = c.category_id
)
SELECT
    release_year,
    COUNT(*) FILTER (
        WHERE category_name = 'drama'
    ) AS number_of_drama_movies,
    COUNT(*) FILTER (
        WHERE category_name = 'travel'
    ) AS number_of_travel_movies,
    COUNT(*) FILTER (
        WHERE category_name = 'documentary'
    ) AS number_of_documentary_movies
FROM movie_data
GROUP BY release_year
ORDER BY release_year DESC NULLS LAST;

/* The CTE solution separates the preparation of movie data
from the final counting.

One CTE is enough because we do not need to calculate
the release years separately.

It is useful if we want to expand the report later.
However, for this specific task, the additional structure
is not necessary. */


/* I would choose the JOIN solution for production because
it is the shortest and most direct approach.

It calculates all three category counts in one query
without unnecessary subqueries, CTEs or additional aggregation.

If different category IDs had the same case-insensitive
name, additional deduplication by film and category name
would be required. */





/* PART 2 */


/* TASK 1 */

/* Show the top 3 employees by total revenue generated in 2017
and identify the store associated with each employee's latest
paid rental during that year. */


/* Verification of payment.staff_id and rental.staff_id */

SELECT
    COUNT(*) AS total_payments,
    COUNT(*) FILTER (
        WHERE p.staff_id = r.staff_id
    ) AS matching_staff_ids,
    COUNT(*) FILTER (
        WHERE p.staff_id IS DISTINCT FROM r.staff_id
    ) AS different_staff_ids
FROM public.payment AS p
INNER JOIN public.rental AS r
    ON p.rental_id = r.rental_id;

/* I checked whether payment.staff_id and rental.staff_id
always match in the current database.

The results were:
Total matched payment records: 14596
Matching staff IDs: 7271
Different staff IDs: 7325

This shows that payment.staff_id and rental.staff_id are
not interchangeable.

payment.staff_id identifies the employee who processed
the payment, while rental.staff_id identifies the employee
responsible for the rental.

I use rental.staff_id in all three solutions to follow
the reference logic.

When two payments have the same payment_date, payment_id
is used as an additional sorting condition.

This makes the selection deterministic without assuming
that payment_id alone represents the payment time. */


/* Task 1 with joins */

SELECT
    s.first_name,
    s.last_name,
    SUM(p.amount) AS total_revenue,
    last_store.store_id AS last_store_id
FROM public.staff AS s
INNER JOIN public.rental AS r ON s.staff_id = r.staff_id
INNER JOIN public.payment AS p ON r.rental_id = p.rental_id
LEFT JOIN LATERAL (
    SELECT
        i2.store_id
    FROM public.payment AS p2
    INNER JOIN public.rental AS r2 ON p2.rental_id = r2.rental_id
    INNER JOIN public.inventory AS i2 ON r2.inventory_id = i2.inventory_id
    WHERE r2.staff_id = s.staff_id
        AND p2.payment_date >= DATE '2017-01-01'
        AND p2.payment_date < DATE '2018-01-01'
    ORDER BY p2.payment_date DESC, p2.payment_id DESC
    LIMIT 1
) AS last_store ON TRUE
WHERE p.payment_date >= DATE '2017-01-01'
    AND p.payment_date < DATE '2018-01-01'
GROUP BY
    s.staff_id,
    s.first_name,
    s.last_name,
    last_store.store_id
ORDER BY total_revenue DESC, s.staff_id
LIMIT 3;

/* LATERAL allows the subquery to access s.staff_id from
the outer query.

Therefore, it can find the latest store separately
for each employee.

LIMIT 1 ensures that the lateral subquery returns at most
one row per employee and does not multiply payment records.

LEFT JOIN LATERAL preserves the outer row even if the
lateral subquery does not return a matching store.

The JOIN solution calculates the total revenue directly.
However, combining revenue calculations and store information
makes the query longer and harder to read. */


/* Task 1 with subquery */

SELECT
    s.first_name,
    s.last_name,
    revenue.total_revenue,
    (
        SELECT i.store_id
        FROM public.payment AS p2
        INNER JOIN public.rental AS r2 ON p2.rental_id = r2.rental_id
        INNER JOIN public.inventory AS i ON r2.inventory_id = i.inventory_id
        WHERE r2.staff_id = s.staff_id
            AND p2.payment_date >= DATE '2017-01-01'
            AND p2.payment_date < DATE '2018-01-01'
        ORDER BY p2.payment_date DESC, p2.payment_id DESC
        LIMIT 1
    ) AS last_store_id
FROM public.staff AS s
INNER JOIN (
    SELECT
        r.staff_id,
        SUM(p.amount) AS total_revenue
    FROM public.payment AS p
    INNER JOIN public.rental AS r ON p.rental_id = r.rental_id
    WHERE p.payment_date >= DATE '2017-01-01' AND p.payment_date < DATE '2018-01-01'
    GROUP BY r.staff_id
) AS revenue
    ON s.staff_id = revenue.staff_id
ORDER BY revenue.total_revenue DESC, s.staff_id
LIMIT 3;

/* The subquery solution separates the revenue calculation
from finding the last store.

I find it easier to understand because each subquery
has a specific purpose.

However, the correlated subquery may require more processing
when there are many employees. */


/* Task 1 with CTE */

WITH employee_payments AS (
    SELECT
        r.staff_id,
        i.store_id,
        p.amount,
        p.payment_date,
        p.payment_id
    FROM public.payment AS p
    INNER JOIN public.rental AS r ON p.rental_id = r.rental_id
    INNER JOIN public.inventory AS i ON r.inventory_id = i.inventory_id
    WHERE p.payment_date >= DATE '2017-01-01' AND p.payment_date < DATE '2018-01-01'
),
employee_revenue AS (
    SELECT
        staff_id,
        SUM(amount) AS total_revenue
    FROM employee_payments
    GROUP BY staff_id
),
employee_last_store AS (
    SELECT DISTINCT ON (staff_id)
        staff_id,
        store_id AS last_store_id
    FROM employee_payments
    ORDER BY staff_id, payment_date DESC, payment_id DESC
)
SELECT
    s.first_name,
    s.last_name,
    er.total_revenue,
    els.last_store_id
FROM public.staff AS s
INNER JOIN employee_revenue AS er ON s.staff_id = er.staff_id
INNER JOIN employee_last_store AS els ON s.staff_id = els.staff_id
ORDER BY er.total_revenue DESC, s.staff_id
LIMIT 3;

/* The CTE solution divides the problem into named parts.

The first part prepares the required payment information,
the second calculates employee revenue, and the third
finds the last store.

DISTINCT ON keeps the first row for each employee according
to the specified ordering.

This allows us to select the latest payment and its
corresponding store. */


/* I would choose the CTE solution because this task has
two separate calculations: finding total revenue and
identifying the last store.

Using CTEs makes these steps clearer and easier to maintain.

If fewer than three employees have qualifying payments,
the queries return only the available employees.

If there are no payments during 2017, the queries return
zero rows. */



/* TASK 2 */

/* Show the five most popular movies based on the number
of rentals.

Include the movie title, number of rentals, rating and
expected audience age.

The audience age descriptions are based on the Motion
Picture Association (MPA, formerly MPAA) film rating system.

Source: https://www.filmratings.com/

They describe audience suitability and parental guidance,
rather than the actual ages of customers. */


/* Task 2 with joins */

SELECT
    f.title,
    COUNT(r.rental_id) AS number_of_rentals,
    f.rating,
    CASE
        WHEN f.rating = 'G'
            THEN 'All ages'
        WHEN f.rating = 'PG'
            THEN 'Parental guidance suggested'
        WHEN f.rating = 'PG-13'
            THEN 'Parents strongly cautioned for children under 13'
        WHEN f.rating = 'R'
            THEN 'Under 17 requires accompanying parent or adult guardian'
        WHEN f.rating = 'NC-17'
            THEN '18+ only'
        ELSE 'Unknown'
    END AS expected_audience_age
FROM public.film AS f
INNER JOIN public.inventory AS i ON f.film_id = i.film_id
INNER JOIN public.rental AS r ON i.inventory_id = r.inventory_id
GROUP BY f.film_id, f.title, f.rating
ORDER BY number_of_rentals DESC, f.film_id
LIMIT 5;

/* The JOIN solution is the most direct approach.

It connects films, inventory and rentals, then counts
the rentals for each movie.

I think it is easy to understand because everything
is calculated in one query.

However, joining and grouping large amounts of data
may require more resources. */


/* Task 2 with subquery */

SELECT
    movie_data.title,
    movie_data.number_of_rentals,
    movie_data.rating,
    CASE
        WHEN movie_data.rating = 'G'
            THEN 'All ages'
        WHEN movie_data.rating = 'PG'
            THEN 'Parental guidance suggested'
        WHEN movie_data.rating = 'PG-13'
            THEN 'Parents strongly cautioned for children under 13'
        WHEN movie_data.rating = 'R'
            THEN 'Under 17 requires accompanying parent or adult guardian'
        WHEN movie_data.rating = 'NC-17'
            THEN '18+ only'
        ELSE 'Unknown'
    END AS expected_audience_age
FROM (
    SELECT
        f.film_id,
        f.title,
        f.rating,
        (
            SELECT COUNT(*)
            FROM public.inventory AS i
            INNER JOIN public.rental AS r ON i.inventory_id = r.inventory_id
            WHERE i.film_id = f.film_id
        ) AS number_of_rentals
    FROM public.film AS f
) AS movie_data
WHERE movie_data.number_of_rentals > 0
ORDER BY
    movie_data.number_of_rentals DESC,
    movie_data.film_id
LIMIT 5;

/* Unlike the CTE solution, this version uses a correlated
scalar subquery to calculate the number of rentals separately
for each film.

The condition number_of_rentals > 0 excludes films without
rentals, making the output consistent with the JOIN solution.

However, calculating rental counts for each film separately
may require more processing. */


/* Task 2 with CTE */

WITH rental_counts AS (
    SELECT
        i.film_id,
        COUNT(r.rental_id) AS number_of_rentals
    FROM public.inventory AS i
    INNER JOIN public.rental AS r ON i.inventory_id = r.inventory_id
    GROUP BY i.film_id
)
SELECT
    f.title,
    rc.number_of_rentals,
    f.rating,
    CASE
        WHEN f.rating = 'G'
            THEN 'All ages'
        WHEN f.rating = 'PG'
            THEN 'Parental guidance suggested'
        WHEN f.rating = 'PG-13'
            THEN 'Parents strongly cautioned for children under 13'
        WHEN f.rating = 'R'
            THEN 'Under 17 requires accompanying parent or adult guardian'
        WHEN f.rating = 'NC-17'
            THEN '18+ only'
        ELSE 'Unknown'
    END AS expected_audience_age
FROM public.film AS f
INNER JOIN rental_counts AS rc ON f.film_id = rc.film_id
ORDER BY rc.number_of_rentals DESC, f.film_id
LIMIT 5;

/* The CTE solution uses a named section to calculate rental
counts before selecting the movie information.

I find it readable because the two steps are clearly
separated.

It would also be easier to expand the query if management
requests additional movie statistics.

However, a CTE does not automatically make the query faster. */


/* I would choose the CTE solution because it separates
the rental counting from the movie information and audience
age calculation.

This makes the query easier to read and maintain.

film_id is used as a tiebreaker when two films have
the same number of rentals.

If the rating is missing or unknown, the expected
audience age is shown as Unknown. */





/* PART 3 */


/* V1 */

/* Find the period of inactivity for each actor between
their latest movie release year and the current year.

Return the actor's first name, last name, latest release
year and gap_period.

Sort by gap_period in descending order. */


/* V1 with joins */

SELECT
    a.first_name,
    a.last_name,
    MAX(f.release_year) AS latest_release_year,
    EXTRACT(YEAR FROM CURRENT_DATE)::integer
        - MAX(f.release_year) AS gap_period
FROM public.actor AS a
INNER JOIN public.film_actor AS fa ON a.actor_id = fa.actor_id
INNER JOIN public.film AS f ON fa.film_id = f.film_id
WHERE f.release_year IS NOT NULL
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY gap_period DESC, a.actor_id;

/* The JOIN solution connects actors to their films and
uses MAX to find the latest release year for each actor.

The inactivity period is calculated by subtracting
the latest release year from the current year.

This approach is direct and does not require additional
query structures. */


/* V1 with subquery */

SELECT
    actor_data.first_name,
    actor_data.last_name,
    actor_data.latest_release_year,
    EXTRACT(YEAR FROM CURRENT_DATE)::integer
        - actor_data.latest_release_year AS gap_period
FROM (
    SELECT
        a.actor_id,
        a.first_name,
        a.last_name,
        (
            SELECT MAX(f.release_year)
            FROM public.film_actor AS fa
            INNER JOIN public.film AS f ON fa.film_id = f.film_id
            WHERE fa.actor_id = a.actor_id
        ) AS latest_release_year
    FROM public.actor AS a
) AS actor_data
WHERE actor_data.latest_release_year IS NOT NULL
ORDER BY gap_period DESC, actor_data.actor_id;

/* The subquery calculates the latest release
year separately for each actor.

The outer query calculates the inactivity period.

This separates the two calculations, but subqueries may require more processing for large datasets. */


/* V1 with CTE */

WITH latest_movies AS (
    SELECT
        fa.actor_id,
        MAX(f.release_year) AS latest_release_year
    FROM public.film_actor AS fa
    INNER JOIN public.film AS f ON fa.film_id = f.film_id
    WHERE f.release_year IS NOT NULL
    GROUP BY fa.actor_id
)
SELECT
    a.first_name,
    a.last_name,
    lm.latest_release_year,
    EXTRACT(YEAR FROM CURRENT_DATE)::integer
        - lm.latest_release_year AS gap_period
FROM public.actor AS a
INNER JOIN latest_movies AS lm
    ON a.actor_id = lm.actor_id
ORDER BY gap_period DESC, a.actor_id;

/* The CTE first calculates the latest release year
for each actor.

The main query connects the result to the actor information
and calculates the inactivity period.

This makes the query organized and easier to modify,
but it requires an additional query structure. */


/* The current year is calculated dynamically using CURRENT_DATE.

The gap_period column represents the difference between the
current year and the latest known movie release year.

Actors without a known release year are excluded because
their inactivity period cannot be calculated.

All three solutions return the same columns.

I would choose the JOIN solution because the calculation
is simple and can be done directly using MAX and GROUP BY. */



/* V2 */

/* Find the longest inactivity gap between consecutive
movie release years for each actor.

Return first_name, last_name, longest_gap_years,
gap_start_year and gap_end_year.

Sort by longest_gap_years in descending order. */


/* Actors with fewer than two different known release years
are excluded because there is no gap between consecutive
release years to calculate.

If an actor has multiple gaps of the same maximum length,
the earliest gap is selected.

The start year, end year and gap length must describe
the same period.
 */


/* V2 with joins */

SELECT
    a.first_name,
    a.last_name,
    longest_gap.gap_end_year
        - longest_gap.gap_start_year AS longest_gap_years,
    longest_gap.gap_start_year,
    longest_gap.gap_end_year
FROM public.actor AS a
INNER JOIN (
    SELECT DISTINCT ON (fa1.actor_id)
        fa1.actor_id,
        f1.release_year AS gap_start_year,
        MIN(f2.release_year) AS gap_end_year
    FROM public.film_actor AS fa1
    INNER JOIN public.film AS f1 ON fa1.film_id = f1.film_id
    INNER JOIN public.film_actor AS fa2 ON fa1.actor_id = fa2.actor_id
    INNER JOIN public.film AS f2 ON fa2.film_id = f2.film_id
        AND f2.release_year > f1.release_year
    GROUP BY fa1.actor_id, f1.release_year
    ORDER BY
        fa1.actor_id,
        MIN(f2.release_year) - f1.release_year DESC,
        f1.release_year
) AS longest_gap
    ON a.actor_id = longest_gap.actor_id
ORDER BY longest_gap_years DESC, a.actor_id;

/* The JOIN solution uses self-joins to find later release
years for each actor.

The start year is used as an additional sorting condition
when multiple gaps have the same length.

Both gap boundaries are selected from the same result row.

The disadvantage is that self-joins can create many
intermediate rows when an actor has many films. */


/* V2 with subquery */

SELECT
    a.first_name,
    a.last_name,
    longest_gap.gap_end_year
        - longest_gap.gap_start_year AS longest_gap_years,
    longest_gap.gap_start_year,
    longest_gap.gap_end_year
FROM public.actor AS a
INNER JOIN (
    SELECT DISTINCT ON (actor_gaps.actor_id)
        actor_gaps.actor_id,
        actor_gaps.gap_start_year,
        actor_gaps.gap_end_year
    FROM (
        SELECT DISTINCT
            fa.actor_id,
            f.release_year AS gap_end_year,
            (
                SELECT MAX(f2.release_year)
                FROM public.film_actor AS fa2
                INNER JOIN public.film AS f2 ON fa2.film_id = f2.film_id
                WHERE fa2.actor_id = fa.actor_id AND f2.release_year < f.release_year
            ) AS gap_start_year
        FROM public.film_actor AS fa
        INNER JOIN public.film AS f ON fa.film_id = f.film_id
        WHERE f.release_year IS NOT NULL
    ) AS actor_gaps
    WHERE actor_gaps.gap_start_year IS NOT NULL
    ORDER BY
        actor_gaps.actor_id,
        actor_gaps.gap_end_year
            - actor_gaps.gap_start_year DESC,
        actor_gaps.gap_start_year
) AS longest_gap
    ON a.actor_id = longest_gap.actor_id
ORDER BY longest_gap_years DESC, a.actor_id;

/* The correlated subquery finds the closest previous
release year for each actor and release year.

The previous year is defined once in the query structure
and is then used to calculate the gap.

DISTINCT ON selects the complete row describing the
longest gap.

However, correlated subqueries may require more processing
when the dataset contains many actors and films. */


/* V2 with CTE */

WITH actor_years AS (
    SELECT DISTINCT
        fa.actor_id,
        f.release_year
    FROM public.film_actor AS fa
    INNER JOIN public.film AS f ON fa.film_id = f.film_id
    WHERE f.release_year IS NOT NULL
),
actor_gaps AS (
    SELECT
        y1.actor_id,
        y1.release_year AS gap_start_year,
        MIN(y2.release_year) AS gap_end_year
    FROM actor_years AS y1
    INNER JOIN actor_years AS y2 ON y1.actor_id = y2.actor_id
        AND y2.release_year > y1.release_year
    GROUP BY y1.actor_id, y1.release_year
)
SELECT
    a.first_name,
    a.last_name,
    lg.gap_end_year - lg.gap_start_year AS longest_gap_years,
    lg.gap_start_year,
    lg.gap_end_year
FROM public.actor AS a
INNER JOIN (
    SELECT DISTINCT ON (actor_id)
        actor_id,
        gap_start_year,
        gap_end_year
    FROM actor_gaps
    ORDER BY
        actor_id,
        gap_end_year - gap_start_year DESC,
        gap_start_year
) AS lg
    ON a.actor_id = lg.actor_id
ORDER BY longest_gap_years DESC, a.actor_id;

/* The first CTE selects distinct release years because one actor can
appear in several movies in the same year. The second CTE finds the
next release year using MIN, and DISTINCT ON helps us select the
longest gap. If two gaps are equal, I select the earlier one.
I decided to exclude actors with only one release year because
in their case there is no gap to calculate. */


/* The JOIN solution for V1 is quite simple, but for V2 it becomes
more complicated because of the self-joins.

The subquery solution is also easy to understand, but calculating
the release years separately for each actor may require more processing.

The CTE solution separates the calculations into different parts,
which I find easier to read, even though it requires more code.

For V1, I would choose the JOIN solution because the task is quite
simple and there is no need for additional query structures.

For V2, I would choose the CTE solution because the calculation is
more complicated, and I find it easier to work with each step separately. */
