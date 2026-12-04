
-- TASK 2
-- DELETE, VACUUM FULL and TRUNCATE

-- PostgreSQL 14
-- Experiment performed on 04.12.2026.

-- Execute each numbered section separately
-- in the same pgAdmin query tab.
-- Auto commit must be enabled.
-- VACUUM FULL must be executed separately.


-- 1. Creating and populating the table.

DROP TABLE IF EXISTS public.table_to_delete;

CREATE TABLE public.table_to_delete AS
SELECT 'veeeeeeery_long_string' || x AS col
FROM generate_series(1, (10^7)::int) AS x;


-- Disabling autovacuum temporarily to prevent
-- background vacuuming from affecting the measurements.

ALTER TABLE public.table_to_delete
SET (autovacuum_enabled = false);


SELECT COUNT(*) AS total_rows
FROM public.table_to_delete;


-- Creating a temporary table to store the actual results.

DROP TABLE IF EXISTS pg_temp.task2_results;

CREATE TEMP TABLE task2_results (
    step_id integer PRIMARY KEY,
    operation varchar(50),
    remaining_rows bigint,
    size_in_bytes bigint,
    execution_time_ms numeric
);


-- 2. Checking the initial table size.

SELECT
    COUNT(*) AS total_rows,
    pg_size_pretty(
        pg_total_relation_size('public.table_to_delete')
    ) AS total_size,
    pg_total_relation_size('public.table_to_delete')
        AS size_in_bytes
FROM public.table_to_delete;


INSERT INTO task2_results (
    step_id,
    operation,
    remaining_rows,
    size_in_bytes
)
SELECT
    1,
    'Before DELETE',
    COUNT(*),
    pg_total_relation_size('public.table_to_delete')
FROM public.table_to_delete;


-- Actual observed results:
-- Total rows: 10000000
-- Total size: 574 MB
-- Size in bytes: 602365952

-- pg_total_relation_size includes the table,
-- indexes and associated TOAST storage.


-- 3a. Deleting every third row.

-- REPLACE extracts the numeric part of col.
-- The modulo operator identifies every third row.
-- clock_timestamp measures the actual execution time.


DO $$
DECLARE
    start_time timestamptz;
    end_time timestamptz;
    deleted_rows bigint;
    elapsed_ms numeric;
BEGIN
    start_time := clock_timestamp();

    DELETE FROM public.table_to_delete
    WHERE REPLACE(
        col,
        'veeeeeeery_long_string',
        ''
    )::int % 3 = 0;

    GET DIAGNOSTICS deleted_rows = ROW_COUNT;

    end_time := clock_timestamp();

    elapsed_ms := ROUND(
        EXTRACT(EPOCH FROM (end_time - start_time))
        * 1000,
        3
    );

    INSERT INTO task2_results (
        step_id,
        operation,
        remaining_rows,
        size_in_bytes,
        execution_time_ms
    )
    SELECT
        2,
        'After DELETE',
        COUNT(*),
        pg_total_relation_size('public.table_to_delete'),
        elapsed_ms
    FROM public.table_to_delete;

    RAISE NOTICE 'Deleted rows: %', deleted_rows;
    RAISE NOTICE 'DELETE execution time: % ms', elapsed_ms;

END $$;


-- Actual observed results:
-- Deleted rows: 3333333
-- DELETE execution time: 36119.985 ms
-- DELETE execution time: approximately 36.120 seconds
-- Entire DO block execution time: 38.221 seconds

-- The internally measured DELETE time excludes
-- the subsequent COUNT, result recording and
-- transaction commit.


-- 3b. Checking the table after DELETE.

SELECT
    COUNT(*) AS remaining_rows,
    pg_size_pretty(
        pg_total_relation_size('public.table_to_delete')
    ) AS size_after_delete,
    pg_total_relation_size('public.table_to_delete')
        AS size_in_bytes
FROM public.table_to_delete;


SELECT
    operation,
    remaining_rows,
    pg_size_pretty(size_in_bytes) AS table_size,
    execution_time_ms
FROM task2_results
WHERE step_id = 2;


-- Actual observed results:
-- Deleted rows: 3333333
-- Remaining rows: 6666667
-- Table size: 574 MB
-- Size in bytes: 602365952


/*
DELETE removes matching rows logically under
PostgreSQL MVCC (Multi-Version Concurrency Control).

The deleted row versions initially remain physically
stored in the table pages as dead tuples.

They cannot be removed while they are still needed
by another active transaction.

When the dead tuples are no longer needed, VACUUM
or page pruning can make their storage available
for reuse by future INSERT and UPDATE operations.

However, making space reusable inside the table
does not necessarily return that space to the
operating system.

In this experiment, DELETE removed 3333333 rows,
which is approximately one third of the original
number of rows.

However, the physical table size remained exactly
602365952 bytes, or 574 MB.

This demonstrates that DELETE does not immediately
reduce the physical size of the table.
*/


-- 3c. Performing VACUUM FULL.

-- Execute the following statement separately.
-- Auto commit must be enabled.
-- Record its execution time and VERBOSE output
-- from the Messages tab in pgAdmin.

VACUUM FULL VERBOSE public.table_to_delete;


/*
Plain VACUUM removes reclaimable dead row versions
and marks their storage as available for reuse.

It normally does not return unused space to the
operating system, so the physical table size
usually remains unchanged.

An exception is when completely empty pages
at the end of the table can be released.

Plain VACUUM generally allows normal SELECT,
INSERT, UPDATE and DELETE operations to continue.

VACUUM FULL rewrites the table into a new compact
physical file containing the row versions that
must be retained.

After the rewrite, the old file is replaced,
allowing unused disk space to be returned to
the operating system.

VACUUM FULL requires temporary additional disk
space because the old and new files coexist
during the rewrite.

It requires an ACCESS EXCLUSIVE lock, which
blocks concurrent access to the table.

The VERBOSE option provides information about
removable and nonremovable row versions,
table pages and the vacuum operation.

VACUUM FULL cannot execute inside an explicit
transaction block.
*/


-- Actual VACUUM FULL VERBOSE output:

-- INFO: vacuuming "public.table_to_delete"
-- INFO: "table_to_delete": found 18 removable,
-- 6666667 nonremovable row versions in 73530 pages
-- VACUUM

-- Query returned successfully in 17 secs 83 msec.

-- Actual execution time: 17083 ms
-- Actual execution time: 17.083 seconds
-- Removable row versions: 18
-- Nonremovable row versions: 6666667
-- Pages scanned: 73530


/*
Conclusions from the VERBOSE output:

1. VACUUM FULL reported 6666667 nonremovable row
versions. This matches the number of remaining
live rows after DELETE in this experiment.

2. VACUUM FULL reported 18 removable row versions
during its scan of 73530 pages.

Although DELETE removed 3333333 rows, the VERBOSE
output reported only 18 removable row versions.

This difference may be explained by earlier page
pruning during table access, which can remove
dead row versions before VACUUM FULL is executed.

The VERBOSE output alone does not establish exactly
when all previously deleted row versions were
removed from the pages.

Therefore, 18 is the actual number reported as
removable by VACUUM FULL, not the total number
of rows deleted during the experiment.

VACUUM FULL still compacts the table and reclaims
unused physical storage, including space already
made reusable within existing table pages.
*/


-- 3d. Checking the table after VACUUM FULL.

SELECT
    COUNT(*) AS remaining_rows,
    pg_size_pretty(
        pg_total_relation_size('public.table_to_delete')
    ) AS size_after_vacuum,
    pg_total_relation_size('public.table_to_delete')
        AS size_in_bytes
FROM public.table_to_delete;


INSERT INTO task2_results (
    step_id,
    operation,
    remaining_rows,
    size_in_bytes
)
SELECT
    3,
    'After VACUUM FULL',
    COUNT(*),
    pg_total_relation_size('public.table_to_delete')
FROM public.table_to_delete;


-- Actual observed results:
-- Remaining rows: 6666667
-- Table size: 383 MB
-- Size in bytes: 401580032
-- VACUUM FULL execution time: 17083 ms


-- Calculating the amount of reclaimed storage.

SELECT
    pg_size_pretty(
        d.size_in_bytes - v.size_in_bytes
    ) AS reclaimed_space,
    ROUND(
        100.0 * (d.size_in_bytes - v.size_in_bytes)
        / NULLIF(d.size_in_bytes, 0),
        2
    ) AS size_reduction_percent
FROM task2_results AS d
INNER JOIN task2_results AS v ON v.step_id = 3
WHERE d.step_id = 2;


-- Comparing row counts before and after the operations.

SELECT
    b.remaining_rows AS initial_rows,
    b.remaining_rows - d.remaining_rows AS deleted_rows,
    d.remaining_rows AS rows_after_delete,
    v.remaining_rows AS rows_after_vacuum,
    d.remaining_rows - v.remaining_rows
        AS additional_live_rows_removed
FROM task2_results AS b
INNER JOIN task2_results AS d ON d.step_id = 2
INNER JOIN task2_results AS v ON v.step_id = 3
WHERE b.step_id = 1;


/*
In the actual experiment, the table size decreased
from 574 MB to 383 MB after VACUUM FULL.

Reclaimed storage:

602365952 - 401580032 = 200785920 bytes.

Approximately 191 MB of storage was reclaimed.

The physical table size decreased by approximately
33.33 percent.

The number of remaining live rows stayed unchanged
at 6666667.

This demonstrates that VACUUM FULL reclaims unused
physical storage without deleting additional
live records.
*/


-- Recording the actual VACUUM FULL execution time
-- measured in pgAdmin on 04.12.2026.

-- Unlike DELETE and TRUNCATE, VACUUM FULL cannot
-- be executed inside a DO block.

-- Therefore, its execution time was obtained from
-- the pgAdmin Messages tab.

-- If the experiment is repeated, replace 17083
-- with the newly observed execution time in ms
-- before executing this UPDATE.

UPDATE task2_results
SET execution_time_ms = 17083
WHERE step_id = 3;


-- 3e. Recreating the original table.

DROP TABLE IF EXISTS public.table_to_delete;

CREATE TABLE public.table_to_delete AS
SELECT 'veeeeeeery_long_string' || x AS col
FROM generate_series(1, (10^7)::int) AS x;


ALTER TABLE public.table_to_delete
SET (autovacuum_enabled = false);


SELECT
    COUNT(*) AS rows_before_truncate,
    pg_size_pretty(
        pg_total_relation_size('public.table_to_delete')
    ) AS size_before_truncate,
    pg_total_relation_size('public.table_to_delete')
        AS size_in_bytes
FROM public.table_to_delete;


INSERT INTO task2_results (
    step_id,
    operation,
    remaining_rows,
    size_in_bytes
)
SELECT
    4,
    'Before TRUNCATE',
    COUNT(*),
    pg_total_relation_size('public.table_to_delete')
FROM public.table_to_delete;


-- Actual observed results:
-- Recreated table rows: 10000000
-- Recreated table size: 574 MB
-- Size in bytes: 602365952

-- The recreated table was measured directly.
-- Its actual row count and physical size were
-- identical to the original table.

-- This provides the same initial table size
-- and row count for the TRUNCATE experiment.


-- 4a. Truncating the table.

DO $$
DECLARE
    start_time timestamptz;
    end_time timestamptz;
    elapsed_ms numeric;
BEGIN
    start_time := clock_timestamp();

    TRUNCATE TABLE public.table_to_delete;

    end_time := clock_timestamp();

    elapsed_ms := ROUND(
        EXTRACT(EPOCH FROM (end_time - start_time))
        * 1000,
        3
    );

    INSERT INTO task2_results (
        step_id,
        operation,
        remaining_rows,
        size_in_bytes,
        execution_time_ms
    )
    SELECT
        5,
        'After TRUNCATE',
        COUNT(*),
        pg_total_relation_size('public.table_to_delete'),
        elapsed_ms
    FROM public.table_to_delete;

    RAISE NOTICE 'TRUNCATE execution time: % ms',
        elapsed_ms;

END $$;


-- Actual observed results:
-- TRUNCATE execution time: 9.953 ms
-- TRUNCATE execution time: 0.009953 seconds
-- Entire DO block execution time: 227 ms

-- The internally measured TRUNCATE time excludes
-- the subsequent COUNT, result recording and
-- transaction commit.


-- 4b. Checking the remaining rows.

SELECT COUNT(*) AS remaining_rows
FROM public.table_to_delete;


-- Actual observed result:
-- Remaining rows: 0

-- TRUNCATE successfully removed all 10000000 rows.


-- 4c. Checking the table size after TRUNCATE.

SELECT
    pg_size_pretty(
        pg_total_relation_size('public.table_to_delete')
    ) AS size_after_truncate,
    pg_total_relation_size('public.table_to_delete')
        AS size_in_bytes;


-- Updating the measurements after TRUNCATE
-- has been committed.

UPDATE task2_results
SET
    remaining_rows = (
        SELECT COUNT(*)
        FROM public.table_to_delete
    ),
    size_in_bytes = pg_total_relation_size(
        'public.table_to_delete'
    )
WHERE step_id = 5;


-- Actual observed results:
-- Remaining rows: 0
-- Table size: 8192 bytes (8 KB)
-- TRUNCATE execution time: 9.953 ms

-- Reclaimed storage:
-- 602365952 - 8192 = 602357760 bytes.


/*
TRUNCATE removes all rows without scanning
and deleting each row individually.

Unlike DELETE, TRUNCATE replaces the physical
storage of the table instead of creating dead
tuples for each removed row.

The previous storage is released when the
transaction commits.

Therefore, VACUUM is not required to reclaim
the storage occupied by the truncated rows.

The table structure remains unchanged.

Some storage overhead may remain even when
the table contains zero rows.

TRUNCATE requires an ACCESS EXCLUSIVE lock.

In this experiment, TRUNCATE removed all
10000000 rows and reduced the physical table
size from 602365952 bytes to 8192 bytes.

Almost all physical storage was reclaimed.

The remaining 8192 bytes represent storage
overhead rather than remaining data rows.
*/


-- 5. Summary table.

SELECT
    operation,
    remaining_rows,
    pg_size_pretty(size_in_bytes) AS table_size,
    size_in_bytes,
    execution_time_ms
FROM task2_results
ORDER BY step_id;


/*
ACTUAL EXPERIMENTAL RESULTS
Experiment date: 04.12.2026

---------------------------------------------------------------------------
Operation          | Remaining | Table size | Size in     | Execution
                   | rows      |            | bytes       | time (ms)
---------------------------------------------------------------------------
Before DELETE      | 10000000  | 574 MB     | 602365952   | N/A
After DELETE       | 6666667   | 574 MB     | 602365952   | 36119.985
After VACUUM FULL  | 6666667   | 383 MB     | 401580032   | 17083
Before TRUNCATE    | 10000000  | 574 MB     | 602365952   | N/A
After TRUNCATE     | 0         | 8192 bytes | 8192        | 9.953
---------------------------------------------------------------------------

All row counts, table sizes and execution times
were obtained from the actual experiment in pgAdmin.

The execution times for DELETE and TRUNCATE were
measured using clock_timestamp inside DO blocks.

These measurements exclude the subsequent COUNT,
result recording and transaction commit.

The execution time for VACUUM FULL was obtained
from the pgAdmin Messages tab because VACUUM FULL
must be executed outside a transaction block.

Therefore, the VACUUM FULL timing uses a different
measurement method and may include additional
client-side and transaction completion overhead.

N/A indicates that the row represents an initial
table state rather than a timed DELETE, VACUUM FULL
or TRUNCATE operation.
*/


-- Comparing DELETE and TRUNCATE execution times.

SELECT
    d.execution_time_ms AS delete_time_ms,
    t.execution_time_ms AS truncate_time_ms,
    ROUND(
        d.execution_time_ms /
        NULLIF(t.execution_time_ms, 0),
        2
    ) AS delete_to_truncate_time_ratio
FROM task2_results AS d
INNER JOIN task2_results AS t ON t.step_id = 5
WHERE d.step_id = 2;


/*
Performance comparison based on actual measurements:

DELETE execution time: 36119.985 ms.
TRUNCATE execution time: 9.953 ms.

36119.985 / 9.953 = approximately 3629.06.

In this experiment, the DELETE statement took
approximately 3629 times as long as the TRUNCATE
statement.

TRUNCATE was substantially faster because it
replaced the table storage instead of scanning
the table and deleting individual rows.

However, DELETE removed every third row, while
TRUNCATE removed all rows.

The operations have different purposes and
the comparison is not an identical workload
benchmark.

The measured statement execution times exclude
transaction commit for both operations.
*/


-- Comparing storage before and after TRUNCATE.

SELECT
    pg_size_pretty(b.size_in_bytes)
        AS size_before_truncate,
    pg_size_pretty(t.size_in_bytes)
        AS size_after_truncate,
    pg_size_pretty(
        b.size_in_bytes - t.size_in_bytes
    ) AS reclaimed_space,
    ROUND(
        100.0 * (b.size_in_bytes - t.size_in_bytes)
        / NULLIF(b.size_in_bytes, 0),
        2
    ) AS size_reduction_percent
FROM task2_results AS b
INNER JOIN task2_results AS t ON t.step_id = 5
WHERE b.step_id = 4;


-- Calculated storage comparison:
-- Size before TRUNCATE: 602365952 bytes.
-- Size after TRUNCATE: 8192 bytes.
-- Reclaimed storage: 602357760 bytes.
-- Size reduction: approximately 99.9986 percent.


-- 6. Final conclusions.

/*
1. DELETE

DELETE removes matching rows individually.

It supports a WHERE clause and is suitable
for selective row removal.

Under MVCC, deleted row versions initially remain
physically stored as dead tuples.

Once these row versions are no longer needed by
active transactions, VACUUM or page pruning can
make their storage available for reuse.

DELETE does not immediately reclaim physical
disk space for the operating system.

It fires DELETE triggers where defined.

DELETE can be rolled back before COMMIT.

In this experiment, DELETE removed 3333333 rows
in 36119.985 ms.

The remaining number of rows was 6666667,
while the table size remained 574 MB.


2. Plain VACUUM

Plain VACUUM removes reclaimable dead row
versions and makes their space reusable.

It normally does not return unused storage
to the operating system, except when empty
pages at the end can be released.

It generally allows normal SELECT, INSERT,
UPDATE and DELETE operations to continue.

Plain VACUUM is useful for regular database
maintenance because it prevents the unnecessary
accumulation of dead tuples and allows existing
storage to be reused.

Plain VACUUM is explained here for comparison;
it was not executed as a separate operation
during this experiment.


3. VACUUM FULL

VACUUM FULL rewrites the table into a new
compact physical file.

It returns unused storage to the operating
system without deleting additional live rows.

It requires temporary additional disk space
because the old and new physical files coexist
during the rewrite.

It also requires an ACCESS EXCLUSIVE lock,
which blocks concurrent access to the table.

It cannot execute inside an explicit
transaction block.

In this experiment, VACUUM FULL took 17083 ms
and reduced the table size from 574 MB to 383 MB.

Approximately 191 MB of storage was reclaimed,
representing a reduction of approximately 33.33
percent.

The number of remaining live rows stayed
unchanged at 6666667.

The VERBOSE output reported 18 removable row
versions and 6666667 nonremovable row versions
in 73530 pages.


4. TRUNCATE

TRUNCATE removes all rows without a WHERE
clause or an individual row scan.

It replaces the physical storage instead
of creating dead tuples for individual rows.

It releases the previous storage after COMMIT.

It requires an ACCESS EXCLUSIVE lock.

It does not fire DELETE triggers, but it can
fire TRUNCATE triggers where defined.

TRUNCATE can be rolled back before COMMIT.

In this experiment, TRUNCATE removed all
10000000 rows in 9.953 ms.

The table size decreased from 574 MB to
8192 bytes, and the remaining row count was 0.

VACUUM was not required after TRUNCATE.


5. Transaction behavior

Both DELETE and TRUNCATE are transactional
in PostgreSQL.

Both operations support ROLLBACK before COMMIT.

If DELETE is rolled back, the deleted rows
become visible again according to MVCC rules.

If TRUNCATE is rolled back, the original
table contents are restored.

With Auto commit enabled, successful standalone
statements are committed automatically.

VACUUM and VACUUM FULL cannot be executed
inside an explicit transaction block.


6. Performance

DELETE is suitable when only selected rows
need to be removed.

TRUNCATE is suitable when the entire table
needs to be emptied.

Plain VACUUM is suitable for regular maintenance
and making unused space reusable.

VACUUM FULL is useful when substantial unused
physical storage needs to be reclaimed.

The actual execution times were:

DELETE:      36119.985 ms.
VACUUM FULL: 17083 ms.
TRUNCATE:    9.953 ms.

The DELETE statement took approximately
3629 times as long as the TRUNCATE statement
in this experiment.

DELETE removes every third row, while
TRUNCATE removes all rows from the
recreated table.

Therefore, the comparison demonstrates
the performance of the assigned operations,
rather than an identical workload benchmark.

The DELETE and TRUNCATE measurements exclude
transaction commit, while the VACUUM FULL
measurement was obtained from pgAdmin.

Execution times may vary depending on
hardware, caching, disk activity and
concurrent operations.
*/


-- Restoring the default autovacuum behavior.

ALTER TABLE public.table_to_delete
RESET (autovacuum_enabled);
