
-- TASK 1

-- Points 1, 2

-- Movies:
-- The Prestige (2006) - Drama
-- The Matrix (1999) - Science Fiction
-- Se7en (1995) - Thriller

-- Rental rates: 4.99, 9.99, 19.99
-- Rental durations: 7, 14, 21 days

/* A separate transaction is used to insert the three films
together without mixing this step with later operations.
If one film insert fails, I can roll back the transaction.
None of the newly inserted films would be saved, while
previously committed films would remain.

INSERT ... SELECT allows me to find the English language ID
directly from the language table and check for existing films.
With VALUES, I would need to provide the ID or use a separate
lookup.

Referential integrity is preserved by selecting an existing
language_id instead of hardcoding it.

NOT EXISTS checks the title and release year to avoid
inserting the same movies again when rerunning the script. */

BEGIN;

WITH inserted_films AS (
    INSERT INTO public.film (
        title,
        release_year,
        language_id,
        rental_duration,
        rental_rate,
        length,
        replacement_cost,
        rating,
        last_update
    )
    SELECT
        m.title,
        m.release_year,
        l.language_id,
        m.rental_duration,
        m.rental_rate,
        m.length,
        19.99,
        m.rating::public.mpaa_rating,
        CURRENT_DATE
    FROM (
        SELECT 'The Prestige' AS title,
               2006 AS release_year,
               7 AS rental_duration,
               4.99 AS rental_rate,
               130 AS length,
               'PG-13' AS rating
        UNION ALL
        SELECT 'The Matrix', 1999, 14, 9.99, 136, 'R'
        UNION ALL
        SELECT 'Se7en', 1995, 21, 19.99, 127, 'R'
    ) AS m
    CROSS JOIN public.language AS l
    WHERE LOWER(l.name) = 'english'
      AND NOT EXISTS (
          SELECT 1
          FROM public.film AS f
          WHERE LOWER(f.title) = LOWER(m.title)
            AND f.release_year = m.release_year
      )
    RETURNING
        film_id,
        title,
        release_year,
        rental_duration,
        rental_rate
)
SELECT *
FROM inserted_films;

COMMIT;


-- Checking the inserted films.

SELECT
    film_id,
    title,
    release_year,
    rental_duration,
    rental_rate,
    last_update
FROM public.film
WHERE (LOWER(title), release_year) IN (
    ('the prestige', 2006),
    ('the matrix', 1999),
    ('se7en', 1995)
)
ORDER BY release_year;


-- Checking whether the selected actors already exist.

SELECT
    actor_id,
    first_name,
    last_name
FROM public.actor
WHERE (LOWER(first_name), LOWER(last_name)) IN (
    ('hugh', 'jackman'),
    ('christian', 'bale'),
    ('michael', 'caine'),
    ('keanu', 'reeves'),
    ('laurence', 'fishburne'),
    ('carrie-anne', 'moss'),
    ('brad', 'pitt'),
    ('morgan', 'freeman'),
    ('kevin', 'spacey')
)
ORDER BY last_name, first_name;


--------------------------------------------------------------------------------

-- Point 3

-- I selected three leading actors for each movie:
-- The Prestige: Hugh Jackman, Christian Bale, Michael Caine
-- The Matrix: Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss
-- Se7en: Brad Pitt, Morgan Freeman, Kevin Spacey

/* A separate transaction is used because adding actors
and connecting them to films is one related operation.

If connecting one of the actors to a movie fails,
ROLLBACK would remove the newly inserted actors and
their film_actor relationships. The three films inserted
in the previous transaction would remain.

INSERT ... SELECT allows me to find actor_id and film_id
using the actors' names and the movies' titles and release
years instead of entering the IDs manually.

NOT EXISTS prevents duplicate actors and actor-film
pairs when the script is executed again. */

BEGIN;

WITH new_actors (first_name, last_name) AS (
    SELECT 'Hugh', 'Jackman'
    UNION ALL SELECT 'Christian', 'Bale'
    UNION ALL SELECT 'Michael', 'Caine'
    UNION ALL SELECT 'Keanu', 'Reeves'
    UNION ALL SELECT 'Laurence', 'Fishburne'
    UNION ALL SELECT 'Carrie-Anne', 'Moss'
    UNION ALL SELECT 'Brad', 'Pitt'
    UNION ALL SELECT 'Morgan', 'Freeman'
    UNION ALL SELECT 'Kevin', 'Spacey'
)
INSERT INTO public.actor (
    first_name,
    last_name,
    last_update
)
SELECT
    na.first_name,
    na.last_name,
    CURRENT_DATE
FROM new_actors AS na
WHERE NOT EXISTS (
    SELECT 1
    FROM public.actor AS a
    WHERE LOWER(a.first_name) = LOWER(na.first_name)
      AND LOWER(a.last_name) = LOWER(na.last_name)
)
RETURNING actor_id, first_name, last_name;


-- Connecting actors to their movies.

WITH movie_actors (
    title,
    release_year,
    first_name,
    last_name
) AS (
    SELECT 'The Prestige', 2006, 'Hugh', 'Jackman'
    UNION ALL SELECT 'The Prestige', 2006, 'Christian', 'Bale'
    UNION ALL SELECT 'The Prestige', 2006, 'Michael', 'Caine'
    UNION ALL SELECT 'The Matrix', 1999, 'Keanu', 'Reeves'
    UNION ALL SELECT 'The Matrix', 1999, 'Laurence', 'Fishburne'
    UNION ALL SELECT 'The Matrix', 1999, 'Carrie-Anne', 'Moss'
    UNION ALL SELECT 'Se7en', 1995, 'Brad', 'Pitt'
    UNION ALL SELECT 'Se7en', 1995, 'Morgan', 'Freeman'
    UNION ALL SELECT 'Se7en', 1995, 'Kevin', 'Spacey'
)
INSERT INTO public.film_actor (
    actor_id,
    film_id,
    last_update
)
SELECT
    a.actor_id,
    f.film_id,
    CURRENT_DATE
FROM movie_actors AS ma
INNER JOIN public.actor AS a ON LOWER(a.first_name) = LOWER(ma.first_name) AND LOWER(a.last_name) = LOWER(ma.last_name)
INNER JOIN public.film AS f ON LOWER(f.title) = LOWER(ma.title) AND f.release_year = ma.release_year
WHERE NOT EXISTS (
    SELECT 1
    FROM public.film_actor AS fa
    WHERE fa.actor_id = a.actor_id
      AND fa.film_id = f.film_id
)
RETURNING actor_id, film_id;

COMMIT;


-- Checking the actors connected to each movie.

SELECT
    f.title AS movie,
    a.first_name,
    a.last_name
FROM public.film_actor AS fa
INNER JOIN public.film AS f ON fa.film_id = f.film_id
INNER JOIN public.actor AS a ON fa.actor_id = a.actor_id
WHERE (LOWER(f.title), f.release_year) IN (
    ('the prestige', 2006),
    ('the matrix', 1999),
    ('se7en', 1995)
)
ORDER BY f.title, a.last_name;


--------------------------------------------------------------------------------

-- Point 4

SELECT
    s.store_id,
    COUNT(i.inventory_id) AS inventory_count
FROM public.store AS s
LEFT JOIN public.inventory AS i ON s.store_id = i.store_id
GROUP BY s.store_id
ORDER BY s.store_id;


/* I chose the store with the smallest store_id
(Store 1 in my database) to add one copy of each movie.

A separate transaction is used because adding inventory
is a separate step from inserting movies and actors.

If one inventory insert fails, ROLLBACK would remove
the newly inserted copies of The Prestige, The Matrix
and Se7en. The films and actors would remain.

INSERT ... SELECT allows me to find the film and store
IDs and check existing inventory in the same statement.

NOT EXISTS prevents adding another copy of the same
movie to the selected store when rerunning the script. */

BEGIN;

INSERT INTO public.inventory (
    film_id,
    store_id,
    last_update
)
SELECT
    f.film_id,
    s.store_id,
    CURRENT_DATE
FROM public.film AS f
CROSS JOIN public.store AS s
WHERE s.store_id = (
    SELECT MIN(store_id)
    FROM public.store
)
AND (LOWER(f.title), f.release_year) IN (
    ('the prestige', 2006),
    ('the matrix', 1999),
    ('se7en', 1995)
)
AND NOT EXISTS (
    SELECT 1
    FROM public.inventory AS i
    WHERE i.film_id = f.film_id
      AND i.store_id = s.store_id
)
RETURNING inventory_id, film_id, store_id;

COMMIT;


-- Verifying that all three movies are available in Store 1.

SELECT
    i.inventory_id,
    f.title AS movie,
    f.release_year,
    i.store_id,
    i.last_update
FROM public.inventory AS i
INNER JOIN public.film AS f ON i.film_id = f.film_id
WHERE (LOWER(f.title), f.release_year) IN (
    ('the prestige', 2006),
    ('the matrix', 1999),
    ('se7en', 1995)
)
AND i.store_id = (
    SELECT MIN(store_id)
    FROM public.store
)
ORDER BY f.title;


--------------------------------------------------------------------------------

-- Point 5

-- Finding customers with at least 43 rentals and 43 payments.

SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    r.rental_count,
    p.payment_count
FROM public.customer AS c
INNER JOIN (SELECT customer_id, COUNT(*) AS rental_count FROM public.rental GROUP BY customer_id) AS r ON c.customer_id = r.customer_id
INNER JOIN (SELECT customer_id, COUNT(*) AS payment_count FROM public.payment GROUP BY customer_id) AS p ON c.customer_id = p.customer_id
WHERE r.rental_count >= 43
  AND p.payment_count >= 43
ORDER BY
    r.rental_count DESC,
    p.payment_count DESC,
    c.customer_id
LIMIT 10;


/* I selected Eleanor Hunt because she has at least
43 rentals and 43 payments. I will change her personal
information to mine without changing the address table.

A separate transaction is used to keep the customer
update independent from the previous subtasks.

If the UPDATE fails, ROLLBACK would restore Eleanor Hunt's
previous name, email and address ID. The inserted films,
actors and inventory would not be affected.

I select an existing address_id to preserve referential
integrity.

The second condition in the WHERE clause allows me to
find the same customer when the script is executed again,
even after the original name has been changed. */


-- Checking the customer before making changes.

SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    c.email,
    c.address_id,
    COUNT(DISTINCT r.rental_id) AS rental_count,
    COUNT(DISTINCT p.payment_id) AS payment_count
FROM public.customer AS c
LEFT JOIN public.rental AS r ON c.customer_id = r.customer_id
LEFT JOIN public.payment AS p ON c.customer_id = p.customer_id
WHERE (
    LOWER(c.first_name) = 'eleanor'
    AND LOWER(c.last_name) = 'hunt'
)
OR (
    LOWER(c.first_name) = 'nane'
    AND LOWER(c.last_name) = 'narimanyan'
    AND LOWER(c.email) = 'nane.narimanyan@example.com'
)
GROUP BY c.customer_id;


BEGIN;

UPDATE public.customer AS c
SET
    first_name = 'Nane',
    last_name = 'Narimanyan',
    email = 'nane.narimanyan@example.com',
    address_id = (
        SELECT MIN(address_id)
        FROM public.address
    ),
    last_update = CURRENT_DATE
WHERE (
    (
        LOWER(c.first_name) = 'eleanor'
        AND LOWER(c.last_name) = 'hunt'
        AND (
            SELECT COUNT(*)
            FROM public.rental AS r
            WHERE r.customer_id = c.customer_id
        ) >= 43
        AND (
            SELECT COUNT(*)
            FROM public.payment AS p
            WHERE p.customer_id = c.customer_id
        ) >= 43
    )
    OR
    (
        LOWER(c.first_name) = 'nane'
        AND LOWER(c.last_name) = 'narimanyan'
        AND LOWER(c.email) = 'nane.narimanyan@example.com'
    )
)
RETURNING
    customer_id,
    first_name,
    last_name,
    email,
    address_id,
    last_update;


-- Checking the customer after the UPDATE.

SELECT
    customer_id,
    first_name,
    last_name,
    email,
    address_id,
    last_update
FROM public.customer
WHERE LOWER(first_name) = 'nane'
  AND LOWER(last_name) = 'narimanyan'
  AND LOWER(email) = 'nane.narimanyan@example.com';

COMMIT;


--------------------------------------------------------------------------------

-- Point 6

-- Checking foreign keys referencing customer, rental and payment.

SELECT
    tc.table_name AS referencing_table,
    kcu.column_name AS referencing_column,
    ccu.table_name AS referenced_table,
    ccu.column_name AS referenced_column
FROM information_schema.table_constraints AS tc
INNER JOIN information_schema.key_column_usage AS kcu ON tc.constraint_name = kcu.constraint_name AND tc.constraint_schema = kcu.constraint_schema
INNER JOIN information_schema.constraint_column_usage AS ccu ON tc.constraint_name = ccu.constraint_name AND tc.constraint_schema = ccu.constraint_schema
WHERE tc.constraint_type = 'FOREIGN KEY'
  AND tc.table_schema = 'public'
  AND ccu.table_schema = 'public'
  AND ccu.table_name IN ('customer', 'rental', 'payment')
ORDER BY referenced_table, referencing_table;


-- Checking the customer's existing rentals.

SELECT
    r.rental_id,
    r.customer_id,
    r.inventory_id,
    r.rental_date,
    r.return_date
FROM public.rental AS r
INNER JOIN public.customer AS c ON r.customer_id = c.customer_id
WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
  AND LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan'
ORDER BY r.rental_id;


/* I remove my customer's old rental and payment records
while keeping the customer and inventory records.

Both DELETE statements are in the same transaction
because I do not want to remove the payments and leave
the rentals if the second DELETE fails.

ROLLBACK before COMMIT would restore the deleted
payments and rentals.

I delete payments first because payment references rental.
The WHERE conditions limit both deletions to my customer.

If I execute the DELETE statements again after the records
have already been removed, no additional records will
be deleted. */

BEGIN;


-- Checking the number of payments and rentals before deletion.

SELECT
    c.customer_id,
    (
        SELECT COUNT(*)
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    ) AS payments_before,
    (
        SELECT COUNT(*)
        FROM public.rental AS r
        WHERE r.customer_id = c.customer_id
    ) AS rentals_before
FROM public.customer AS c
WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
  AND LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan';


-- Deleting the customer's payments first.

DELETE FROM public.payment AS p
WHERE p.customer_id IN (
    SELECT c.customer_id
    FROM public.customer AS c
    WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
      AND LOWER(c.first_name) = 'nane'
      AND LOWER(c.last_name) = 'narimanyan'
)
RETURNING
    p.payment_id,
    p.customer_id,
    p.rental_id;


-- Deleting the customer's rentals.

DELETE FROM public.rental AS r
WHERE r.customer_id IN (
    SELECT c.customer_id
    FROM public.customer AS c
    WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
      AND LOWER(c.first_name) = 'nane'
      AND LOWER(c.last_name) = 'narimanyan'
)
RETURNING
    r.rental_id,
    r.customer_id,
    r.inventory_id;


-- Verifying that all previous payments and rentals were removed.

SELECT
    c.customer_id,
    (
        SELECT COUNT(*)
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    ) AS payments_after,
    (
        SELECT COUNT(*)
        FROM public.rental AS r
        WHERE r.customer_id = c.customer_id
    ) AS rentals_after
FROM public.customer AS c
WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
  AND LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan';

COMMIT;


-- Checking after COMMIT.

SELECT
    c.customer_id,
    (
        SELECT COUNT(*)
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    ) AS payments_after,
    (
        SELECT COUNT(*)
        FROM public.rental AS r
        WHERE r.customer_id = c.customer_id
    ) AS rentals_after
FROM public.customer AS c
WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
  AND LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan';


--------------------------------------------------------------------------------

-- Point 7

-- Checking the structure of rental and payment tables.

SELECT
    table_name,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('rental', 'payment')
ORDER BY table_name, ordinal_position;


-- Checking which payment partitions exist and their date ranges.

SELECT
    child.relname AS partition_name,
    pg_get_expr(child.relpartbound, child.oid) AS date_range
FROM pg_inherits AS inh
INNER JOIN pg_class AS parent ON parent.oid = inh.inhparent
INNER JOIN pg_class AS child ON child.oid = inh.inhrelid
INNER JOIN pg_namespace AS ns ON ns.oid = parent.relnamespace
WHERE ns.nspname = 'public'
  AND parent.relname = 'payment'
ORDER BY child.relname;


/* I rent The Prestige, The Matrix and Se7en from Store 1.

I chose June 1, 2017 as the rental date because the payment
table has a partition for June 2017, and all three payments
will be made during this month.

The Prestige is returned after 7 days.
The Matrix is returned after 16 days (2 days overdue).
Se7en is returned after 29 days (8 days overdue).

I assume that the rental rate covers the allowed rental
duration. For each overdue day, I charge rental_rate
divided by rental_duration.

I also assume that if a movie is more than 7 days overdue,
its replacement cost is added to the payment amount.

The rentals and payments are inserted in the same
transaction. If a payment insert fails, ROLLBACK would
remove the three newly inserted rentals and their payments.
The previously committed deletions would not be affected.

INSERT ... SELECT allows me to find the customer,
inventory and staff IDs and calculate the return dates
and payment amounts without hardcoding IDs.

I select a staff member from the same store as the
inventory copy.

NOT EXISTS prevents duplicate rentals and payments
when Point 7 is executed separately again.

When the whole script is executed again, Point 6 removes
the previous rentals and payments and Point 7 recreates
them. */

BEGIN;


-- Inserting the three rentals.

WITH selected_customer AS (
    SELECT customer_id
    FROM public.customer
    WHERE LOWER(first_name) = 'nane'
      AND LOWER(last_name) = 'narimanyan'
      AND LOWER(email) = 'nane.narimanyan@example.com'
),
selected_movies AS (
    SELECT DISTINCT ON (f.film_id)
        f.film_id,
        f.title,
        f.release_year,
        i.inventory_id,
        i.store_id,
        f.rental_rate,
        f.rental_duration
    FROM public.film AS f
    INNER JOIN public.inventory AS i ON i.film_id = f.film_id
    WHERE (LOWER(f.title), f.release_year) IN (
        ('the prestige', 2006),
        ('the matrix', 1999),
        ('se7en', 1995)
    )
    AND i.store_id = (
        SELECT MIN(store_id)
        FROM public.store
    )
    ORDER BY f.film_id, i.inventory_id
),
selected_staff AS (
    SELECT DISTINCT ON (store_id)
        store_id,
        staff_id
    FROM public.staff
    ORDER BY store_id, staff_id
)
INSERT INTO public.rental (
    rental_date,
    inventory_id,
    customer_id,
    return_date,
    staff_id,
    last_update
)
SELECT
    TIMESTAMPTZ '2017-06-01 12:00:00+04',
    m.inventory_id,
    c.customer_id,
    TIMESTAMPTZ '2017-06-01 12:00:00+04' +
        CASE
            WHEN (LOWER(m.title), m.release_year) = ('the prestige', 2006)
                THEN INTERVAL '7 days'
            WHEN (LOWER(m.title), m.release_year) = ('the matrix', 1999)
                THEN INTERVAL '16 days'
            WHEN (LOWER(m.title), m.release_year) = ('se7en', 1995)
                THEN INTERVAL '29 days'
        END,
    s.staff_id,
    CURRENT_DATE
FROM selected_movies AS m
CROSS JOIN selected_customer AS c
INNER JOIN selected_staff AS s ON s.store_id = m.store_id
WHERE NOT EXISTS (
    SELECT 1
    FROM public.rental AS r
    WHERE r.inventory_id = m.inventory_id
      AND r.customer_id = c.customer_id
      AND r.rental_date = TIMESTAMPTZ '2017-06-01 12:00:00+04'
)
RETURNING
    rental_id,
    inventory_id,
    customer_id,
    rental_date,
    return_date,
    staff_id;


/* I calculate the actual rental duration by subtracting
the rental date from the return date.

GREATEST is used to make sure that the number of overdue
days is not negative when a movie is returned early.

The payment amount consists of the rental rate, overdue
charges and replacement cost if the movie is more than
7 days overdue.

I use ROUND to keep two decimal places and the return
date as the payment date. */


-- Inserting payments for the three rentals.

INSERT INTO public.payment (
    customer_id,
    staff_id,
    rental_id,
    amount,
    payment_date
)
SELECT
    r.customer_id,
    r.staff_id,
    r.rental_id,
    ROUND(
        f.rental_rate
        + GREATEST(
            0,
            r.return_date::date
            - r.rental_date::date
            - f.rental_duration
        ) * f.rental_rate / f.rental_duration
        + CASE
            WHEN r.return_date::date
                 - r.rental_date::date
                 - f.rental_duration > 7
                THEN f.replacement_cost
            ELSE 0
          END,
        2
    ),
    r.return_date
FROM public.rental AS r
INNER JOIN public.inventory AS i ON r.inventory_id = i.inventory_id
INNER JOIN public.film AS f ON i.film_id = f.film_id
INNER JOIN public.customer AS c ON r.customer_id = c.customer_id
WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
  AND LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan'
  AND (LOWER(f.title), f.release_year) IN (
      ('the prestige', 2006),
      ('the matrix', 1999),
      ('se7en', 1995)
  )
  AND r.rental_date = TIMESTAMPTZ '2017-06-01 12:00:00+04'
  AND r.return_date IS NOT NULL
  AND i.store_id = (
      SELECT MIN(store_id)
      FROM public.store
  )
  AND NOT EXISTS (
      SELECT 1
      FROM public.payment AS p
      WHERE p.rental_id = r.rental_id
        AND p.customer_id = r.customer_id
  )
RETURNING
    payment_id,
    customer_id,
    rental_id,
    amount,
    payment_date;



SELECT
    f.title AS movie,
    f.release_year,
    r.rental_id,
    r.rental_date,
    r.return_date,
    f.rental_duration,
    r.return_date::date
        - r.rental_date::date AS actual_duration,
    GREATEST(
        0,
        r.return_date::date
        - r.rental_date::date
        - f.rental_duration
    ) AS overdue_days,
    f.rental_rate,
    ROUND(
        GREATEST(
            0,
            r.return_date::date
            - r.rental_date::date
            - f.rental_duration
        ) * f.rental_rate / f.rental_duration,
        2
    ) AS overdue_charge,
    CASE
        WHEN r.return_date::date
             - r.rental_date::date
             - f.rental_duration > 7
            THEN f.replacement_cost
        ELSE 0
    END AS replacement_charge,
    p.payment_id,
    p.amount,
    p.payment_date
FROM public.rental AS r
INNER JOIN public.inventory AS i ON r.inventory_id = i.inventory_id
INNER JOIN public.film AS f ON i.film_id = f.film_id
INNER JOIN public.customer AS c ON r.customer_id = c.customer_id
LEFT JOIN public.payment AS p ON r.rental_id = p.rental_id AND r.customer_id = p.customer_id
WHERE LOWER(c.email) = 'nane.narimanyan@example.com'
  AND LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan'
  AND (LOWER(f.title), f.release_year) IN (
      ('the prestige', 2006),
      ('the matrix', 1999),
      ('se7en', 1995)
  )
  AND r.rental_date = TIMESTAMPTZ '2017-06-01 12:00:00+04'
  AND i.store_id = (
      SELECT MIN(store_id)
      FROM public.store
  )
ORDER BY f.title;

COMMIT;


-- Final verification.

SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    (
        SELECT COUNT(*)
        FROM public.rental AS r
        WHERE r.customer_id = c.customer_id
    ) AS total_rentals,
    (
        SELECT COUNT(*)
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    ) AS total_payments,
    (
        SELECT SUM(p.amount)
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    ) AS total_amount
FROM public.customer AS c
WHERE LOWER(c.first_name) = 'nane'
  AND LOWER(c.last_name) = 'narimanyan'
  AND LOWER(c.email) = 'nane.narimanyan@example.com';
