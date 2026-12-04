
-- TASK 2



-- Point 1

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rentaluser') THEN
        CREATE ROLE rentaluser LOGIN PASSWORD 'rentalpassword';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rental') THEN
        CREATE ROLE rental NOLOGIN;
    END IF;
END $$;

ALTER ROLE rentaluser LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD 'rentalpassword';

ALTER ROLE rental NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;

DO $$
BEGIN
    IF pg_has_role('rentaluser', 'rental', 'MEMBER') THEN
        REVOKE rental FROM rentaluser;
    END IF;
END $$;


-- Removing previous homework policies for rerunnability.

DROP POLICY IF EXISTS hw_client_rental ON public.rental;
DROP POLICY IF EXISTS hw_client_payment ON public.payment;
DROP POLICY IF EXISTS hw_client_rental_limit ON public.rental;
DROP POLICY IF EXISTS hw_client_payment_limit ON public.payment;
DROP POLICY IF EXISTS hw_rental_group_select ON public.rental;
DROP POLICY IF EXISTS hw_rental_group_update ON public.rental;

ALTER TABLE public.rental DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment DISABLE ROW LEVEL SECURITY;


-- PUBLIC permissions apply to every role.
-- I remove them in this training database.

REVOKE ALL ON DATABASE dvdrental FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

REVOKE ALL ON DATABASE dvdrental FROM rentaluser, rental;
REVOKE ALL ON SCHEMA public FROM rentaluser, rental;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM rentaluser, rental;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM rentaluser, rental;

REVOKE SELECT (rental_id) ON public.rental FROM rentaluser, rental;

GRANT CONNECT ON DATABASE dvdrental TO rentaluser;


-- Checking database connection permission.

SELECT has_database_privilege(
    'rentaluser', 'dvdrental', 'CONNECT'
) AS can_connect;


-- Checking restricted access before granting SELECT.

SET ROLE rentaluser;

SELECT current_user, current_database();

DO $$
BEGIN
    EXECUTE 'SELECT * FROM public.customer';
    RAISE EXCEPTION 'Unexpected access';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
END $$;

RESET ROLE;


--------------------------------------------------------------------------------

-- Point 2

GRANT USAGE ON SCHEMA public TO rentaluser;
GRANT SELECT ON public.customer TO rentaluser;


-- Checking SELECT permission.

SET ROLE rentaluser;

SELECT * FROM public.customer;

DO $$
DECLARE
    v_count bigint;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM public.customer;

    RAISE NOTICE 'Allowed: SELECT customer, % rows', v_count;
END $$;


-- Checking that UPDATE is still denied.

DO $$
BEGIN
    EXECUTE 'UPDATE public.customer SET first_name = first_name WHERE false';
    RAISE EXCEPTION 'Unexpected access';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
END $$;

RESET ROLE;


--------------------------------------------------------------------------------

-- Point 3

GRANT rental TO rentaluser;


-- Checking role membership.

SELECT pg_has_role(
    'rentaluser', 'rental', 'MEMBER'
) AS is_member;

SET ROLE rentaluser;

SELECT current_user,
       pg_has_role(current_user, 'rental', 'USAGE') AS inherits_group;


-- Group membership does not yet provide INSERT permission.

DO $$
BEGIN
    EXECUTE 'INSERT INTO public.rental DEFAULT VALUES';
    RAISE EXCEPTION 'Unexpected access';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
END $$;

RESET ROLE;


--------------------------------------------------------------------------------

-- Point 4

GRANT USAGE ON SCHEMA public TO rental;
GRANT INSERT, UPDATE ON public.rental TO rental;

-- SELECT on rental_id is needed for the UPDATE condition.

GRANT SELECT (rental_id) ON public.rental TO rental;

-- USAGE is needed to generate a new rental_id.

GRANT USAGE ON SEQUENCE public.rental_rental_id_seq TO rental;


-- Selecting valid IDs without granting access to inventory or staff.

SELECT set_config('hw.inventory_id', i.inventory_id::text, false),
       set_config('hw.staff_id', s.staff_id::text, false),
       set_config('hw.customer_id', (SELECT MIN(customer_id)::text FROM public.customer), false),
       set_config('hw.rental_id', (SELECT MIN(rental_id)::text FROM public.rental), false)
FROM public.inventory AS i
INNER JOIN public.staff AS s ON i.store_id = s.store_id
ORDER BY i.inventory_id, s.staff_id
LIMIT 1;


-- Checking INSERT and UPDATE through the rental group.

SET ROLE rentaluser;

/* I roll back only the test data changes using an exception
block. The roles and granted permissions remain unchanged. */

DO $$
DECLARE
    v_count bigint;
BEGIN
    INSERT INTO public.rental (
        rental_date,
        inventory_id,
        customer_id,
        staff_id
    )
    VALUES (
        clock_timestamp(),
        current_setting('hw.inventory_id')::int,
        current_setting('hw.customer_id')::int,
        current_setting('hw.staff_id')::int
    );

    GET DIAGNOSTICS v_count = ROW_COUNT;

    IF v_count <> 1 THEN
        RAISE EXCEPTION 'INSERT test failed';
    END IF;

    RAISE NOTICE 'Allowed: INSERT rental, % row inserted', v_count;


    UPDATE public.rental
    SET return_date = CURRENT_TIMESTAMP
    WHERE rental_id = current_setting('hw.rental_id')::int;

    GET DIAGNOSTICS v_count = ROW_COUNT;

    IF v_count <> 1 THEN
        RAISE EXCEPTION 'UPDATE test failed';
    END IF;

    RAISE NOTICE 'Allowed: UPDATE rental, % row updated', v_count;


    RAISE EXCEPTION USING
        ERRCODE = 'P1001',
        MESSAGE = 'Rollback test data';

EXCEPTION
    WHEN SQLSTATE 'P1001' THEN
        RAISE NOTICE 'Test INSERT and UPDATE rolled back successfully';
END $$;


-- Checking that DELETE is denied.

DO $$
BEGIN
    EXECUTE 'DELETE FROM public.rental WHERE false';
    RAISE EXCEPTION 'Unexpected access';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
END $$;

RESET ROLE;


--------------------------------------------------------------------------------

-- Point 5

REVOKE INSERT ON public.rental FROM rental;

-- Sequence access is no longer required after revoking INSERT.

REVOKE USAGE ON SEQUENCE public.rental_rental_id_seq FROM rental;


-- Checking that INSERT is denied after REVOKE.

SET ROLE rentaluser;

DO $$
BEGIN
    INSERT INTO public.rental (
        rental_date,
        inventory_id,
        customer_id,
        staff_id
    )
    VALUES (
        clock_timestamp(),
        current_setting('hw.inventory_id')::int,
        current_setting('hw.customer_id')::int,
        current_setting('hw.staff_id')::int
    );

    RAISE EXCEPTION 'Unexpected access';

EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
END $$;


-- Checking that UPDATE is still allowed.

DO $$
DECLARE
    v_count bigint;
BEGIN
    UPDATE public.rental
    SET return_date = CURRENT_TIMESTAMP
    WHERE rental_id = current_setting('hw.rental_id')::int;

    GET DIAGNOSTICS v_count = ROW_COUNT;

    IF v_count <> 1 THEN
        RAISE EXCEPTION 'UPDATE test failed';
    END IF;

    RAISE NOTICE 'Allowed: UPDATE after REVOKE, % row updated', v_count;

    RAISE EXCEPTION USING
        ERRCODE = 'P1001',
        MESSAGE = 'Rollback test data';

EXCEPTION
    WHEN SQLSTATE 'P1001' THEN
        RAISE NOTICE 'Test UPDATE rolled back successfully';
END $$;

RESET ROLE;


-- Checking final permissions of rentaluser.

SELECT
    has_database_privilege('rentaluser', 'dvdrental', 'CONNECT') AS can_connect,
    has_table_privilege('rentaluser', 'public.customer', 'SELECT') AS can_read_customer,
    has_table_privilege('rentaluser', 'public.rental', 'INSERT') AS can_insert_rental,
    has_table_privilege('rentaluser', 'public.rental', 'UPDATE') AS can_update_rental,
    has_table_privilege('rentaluser', 'public.rental', 'DELETE') AS can_delete_rental,
    has_table_privilege('rentaluser', 'public.payment', 'SELECT') AS can_read_payment;


--------------------------------------------------------------------------------

-- Point 6

-- Selecting an existing customer with rental and payment history.

DO $$
DECLARE
    v_customer record;
    v_role text;
BEGIN
    SELECT c.customer_id, c.first_name, c.last_name
    INTO STRICT v_customer
    FROM public.customer AS c
    WHERE EXISTS (
        SELECT 1
        FROM public.rental AS r
        WHERE r.customer_id = c.customer_id
    )
    AND EXISTS (
        SELECT 1
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    )
    AND (
        SELECT COUNT(*)
        FROM public.customer AS x
        WHERE LOWER(x.first_name) = LOWER(c.first_name)
          AND LOWER(x.last_name) = LOWER(c.last_name)
    ) = 1
    ORDER BY c.customer_id
    LIMIT 1;

    v_role := LOWER(
        'client_' || v_customer.first_name || '_' || v_customer.last_name
    );

    IF NOT EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = v_role
    ) THEN
        EXECUTE format('CREATE ROLE %I NOLOGIN', v_role);
    END IF;

    EXECUTE format(
        'ALTER ROLE %I NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS',
        v_role
    );

    PERFORM set_config('hw.client_role', v_role, false);

    PERFORM set_config(
        'hw.client_id',
        v_customer.customer_id::text,
        false
    );

    RAISE NOTICE 'Customer role: %, customer_id: %',
        v_role, v_customer.customer_id;
END $$;


-- Checking the selected customer.

SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    current_setting('hw.client_role') AS role_name,
    (
        SELECT COUNT(*)
        FROM public.rental AS r
        WHERE r.customer_id = c.customer_id
    ) AS rental_count,
    (
        SELECT COUNT(*)
        FROM public.payment AS p
        WHERE p.customer_id = c.customer_id
    ) AS payment_count
FROM public.customer AS c
WHERE c.customer_id = current_setting('hw.client_id')::int;


-- Checking the created roles.

SELECT
    rolname,
    rolcanlogin,
    rolsuper,
    rolcreatedb,
    rolcreaterole,
    rolbypassrls
FROM pg_roles
WHERE rolname IN (
    'rentaluser',
    'rental',
    current_setting('hw.client_role')
)
ORDER BY rolname;


--------------------------------------------------------------------------------

-- TASK 3

/* The personalized customer role is a NOLOGIN role.
I use SET ROLE to check its permissions.

The policies use a fixed customer_id so the customer
cannot change the ID to access another customer's records. */


ALTER TABLE public.rental ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment ENABLE ROW LEVEL SECURITY;


-- Granting access and creating customer-specific policies.

DO $$
DECLARE
    v_role text := current_setting('hw.client_role');
    v_id int := current_setting('hw.client_id')::int;
    v_partition record;
BEGIN
    EXECUTE format(
        'REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I',
        v_role
    );

    EXECUTE format(
        'GRANT USAGE ON SCHEMA public TO %I',
        v_role
    );

    EXECUTE format(
        'GRANT SELECT ON public.rental, public.payment TO %I',
        v_role
    );


    -- Preventing direct access to payment partitions.

    FOR v_partition IN
        SELECT relid
        FROM pg_partition_tree('public.payment')
        WHERE relid <> 'public.payment'::regclass
    LOOP
        EXECUTE format(
            'REVOKE ALL ON %s FROM %I',
            v_partition.relid,
            v_role
        );
    END LOOP;


    -- Allowing customers to read only their own records.

    DROP POLICY IF EXISTS hw_client_rental ON public.rental;
    DROP POLICY IF EXISTS hw_client_payment ON public.payment;

    EXECUTE format(
        'CREATE POLICY hw_client_rental ON public.rental
         FOR SELECT TO %I
         USING (customer_id = %s)',
        v_role, v_id
    );

    EXECUTE format(
        'CREATE POLICY hw_client_payment ON public.payment
         FOR SELECT TO %I
         USING (customer_id = %s)',
        v_role, v_id
    );


    -- Restrictive policies prevent other permissive policies
    -- from allowing access to other customers' records.

    DROP POLICY IF EXISTS hw_client_rental_limit ON public.rental;
    DROP POLICY IF EXISTS hw_client_payment_limit ON public.payment;

    EXECUTE format(
        'CREATE POLICY hw_client_rental_limit ON public.rental
         AS RESTRICTIVE FOR SELECT TO %I
         USING (customer_id = %s)',
        v_role, v_id
    );

    EXECUTE format(
        'CREATE POLICY hw_client_payment_limit ON public.payment
         AS RESTRICTIVE FOR SELECT TO %I
         USING (customer_id = %s)',
        v_role, v_id
    );
END $$;


-- Preserving the rental group's UPDATE permission after enabling RLS.

DROP POLICY IF EXISTS hw_rental_group_select ON public.rental;

CREATE POLICY hw_rental_group_select
ON public.rental
FOR SELECT
TO rental
USING (true);


DROP POLICY IF EXISTS hw_rental_group_update ON public.rental;

CREATE POLICY hw_rental_group_update
ON public.rental
FOR UPDATE
TO rental
USING (true)
WITH CHECK (true);


--------------------------------------------------------------------------------

-- Checking allowed and restricted records under the customer role.

DO $$
DECLARE
    v_role text := current_setting('hw.client_role');
    v_id int := current_setting('hw.client_id')::int;
    v_expected_rentals bigint;
    v_expected_payments bigint;
    v_count bigint;
    v_row record;
BEGIN
    SELECT COUNT(*) INTO v_expected_rentals
    FROM public.rental
    WHERE customer_id = v_id;

    SELECT COUNT(*) INTO v_expected_payments
    FROM public.payment
    WHERE customer_id = v_id;


    EXECUTE format('SET LOCAL ROLE %I', v_role);

    RAISE NOTICE 'Current role: %', current_user;


    -- Checking access to own rental history.

    SELECT COUNT(*) INTO v_count
    FROM public.rental;

    RAISE NOTICE 'Allowed rental records: %', v_count;

    IF v_count <> v_expected_rentals OR v_count = 0 THEN
        RAISE EXCEPTION 'Rental RLS test failed';
    END IF;

    FOR v_row IN
        SELECT rental_id, customer_id, rental_date
        FROM public.rental
    LOOP
        RAISE NOTICE 'Allowed rental: %', row_to_json(v_row);
    END LOOP;


    -- Checking access to own payment history.

    SELECT COUNT(*) INTO v_count
    FROM public.payment;

    RAISE NOTICE 'Allowed payment records: %', v_count;

    IF v_count <> v_expected_payments OR v_count = 0 THEN
        RAISE EXCEPTION 'Payment RLS test failed';
    END IF;

    FOR v_row IN
        SELECT payment_id, customer_id, amount
        FROM public.payment
    LOOP
        RAISE NOTICE 'Allowed payment: %', row_to_json(v_row);
    END LOOP;


    -- Checking access to other customers' rentals.

    SELECT COUNT(*) INTO v_count
    FROM public.rental
    WHERE customer_id <> v_id;

    RAISE NOTICE 'Other customers rentals: %', v_count;

    IF v_count <> 0 THEN
        RAISE EXCEPTION 'Rental RLS failed';
    END IF;


    -- Checking access to other customers' payments.

    SELECT COUNT(*) INTO v_count
    FROM public.payment
    WHERE customer_id <> v_id;

    RAISE NOTICE 'Other customers payments: %', v_count;

    IF v_count <> 0 THEN
        RAISE EXCEPTION 'Payment RLS failed';
    END IF;


    -- Checking that UPDATE is denied.

    BEGIN
        EXECUTE 'UPDATE public.payment SET amount = 0 WHERE false';

        RAISE EXCEPTION 'Unexpected access';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
    END;


    -- Checking that DELETE is denied.

    BEGIN
        EXECUTE 'DELETE FROM public.rental WHERE false';

        RAISE EXCEPTION 'Unexpected access';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'Denied: % (SQLSTATE %)', SQLERRM, SQLSTATE;
    END;

    RESET ROLE;

    RAISE NOTICE 'Customer RLS tests passed';
END $$;


--------------------------------------------------------------------------------

-- Checking rental group UPDATE access after enabling RLS.

SET ROLE rentaluser;

DO $$
DECLARE
    v_count bigint;
BEGIN
    UPDATE public.rental
    SET return_date = CURRENT_TIMESTAMP
    WHERE rental_id = current_setting('hw.rental_id')::int;

    GET DIAGNOSTICS v_count = ROW_COUNT;

    IF v_count <> 1 THEN
        RAISE EXCEPTION 'Rental group UPDATE test failed';
    END IF;

    RAISE NOTICE 'Allowed: rental group UPDATE after enabling RLS, % row updated', v_count;

    RAISE EXCEPTION USING
        ERRCODE = 'P1001',
        MESSAGE = 'Rollback test data';

EXCEPTION
    WHEN SQLSTATE 'P1001' THEN
        RAISE NOTICE 'Test UPDATE rolled back successfully';
END $$;

RESET ROLE;


--------------------------------------------------------------------------------

-- Final verification.

SELECT
    has_database_privilege('rentaluser', 'dvdrental', 'CONNECT') AS can_connect,
    pg_has_role('rentaluser', 'rental', 'MEMBER') AS is_member,
    has_table_privilege('rentaluser', 'public.customer', 'SELECT') AS can_read_customer,
    has_table_privilege('rentaluser', 'public.rental', 'INSERT') AS can_insert_rental,
    has_table_privilege('rentaluser', 'public.rental', 'UPDATE') AS can_update_rental,
    has_table_privilege('rentaluser', 'public.rental', 'DELETE') AS can_delete_rental,
    has_table_privilege('rentaluser', 'public.payment', 'SELECT') AS can_read_payment;


-- Checking whether RLS is enabled.

SELECT
    n.nspname AS schema_name,
    c.relname AS table_name,
    c.relrowsecurity AS rls_enabled
FROM pg_class AS c
INNER JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname IN ('rental', 'payment')
ORDER BY c.relname;


-- Checking the created RLS policies.

SELECT
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('rental', 'payment')
ORDER BY tablename, policyname;
