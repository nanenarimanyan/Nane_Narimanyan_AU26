-- DDL Healthcare Clinic
-- Nane Narimanyan
-- Database: healthcare_clinic_db
-- Schema: healthcare_clinic

-- STEP 1:
-- Connect to postgres and execute the following command separately
-- only if the database does not already exist.

-- CREATE DATABASE healthcare_clinic_db;

-- STEP 2:
-- Connect to healthcare_clinic_db and execute the script below.
-- Database creation is commented out to allow safe reruns.

DO $$
BEGIN
    IF current_database() <> 'healthcare_clinic_db' THEN
        RAISE EXCEPTION 'Connect to healthcare_clinic_db first';
    END IF;
END $$;

BEGIN;

CREATE SCHEMA IF NOT EXISTS healthcare_clinic;

SET search_path TO healthcare_clinic;


-- DATA TYPES

-- INTEGER is used for primary and foreign keys because it provides
-- efficient storage and is sufficient for the expected database size.
-- BIGINT may be required for larger production databases.

-- GENERATED ALWAYS AS IDENTITY automatically generates identifiers
-- and prevents the need to manually assign primary key values.

-- VARCHAR(20) is used for patients.phone because phone numbers
-- may contain leading zeros and the + symbol.
-- INTEGER would remove leading zeros and reject special characters.

-- VARCHAR is used for medical_record_number and diagnosis_code
-- because these identifiers can contain letters and numbers.

-- VARCHAR is used for names, emails, roles and statuses to limit
-- their maximum length and prevent unnecessarily long values.

-- DATE is used for date_of_birth and hired_at because these
-- columns do not require information about the time of day.

-- TIMESTAMP is used for appointments, visits and payments because
-- both the date and the exact time are important.
-- Using DATE would result in the loss of time information.
-- TIMESTAMPTZ could be considered for a multi-time-zone system.

-- NUMERIC(12, 2) is used for invoice totals and payment amounts
-- because financial calculations require exact decimal precision.
-- FLOAT could introduce rounding errors and incorrect balances.

-- CHAR(3) is used for currency_code because standard currency
-- codes such as AMD, USD and EUR contain exactly three characters.

-- TEXT is used for clinical notes, descriptions and instructions
-- because their lengths may vary significantly.

-- Incorrect data types may cause data loss, rounding errors,
-- overflow, invalid comparisons and incorrect calculations.


-- THIRD NORMAL FORM

-- The database follows the approved relational model.
-- Patients, staff, diagnoses and medications are stored separately.
-- The visit_diagnoses table resolves the many-to-many relationship
-- between visits and diagnoses.

-- History tables intentionally store historical snapshots.

-- duration_minutes is an additional generated physical column.
-- It is calculated from scheduled_start and scheduled_end and
-- cannot be modified independently.
-- This derived column must also be included in the updated model.


-- FOREIGN KEYS AND DDL ORDER

-- Parent tables must be created before their child tables.
-- Otherwise PostgreSQL may return:
-- ERROR: relation "table_name" does not exist.

-- Foreign keys preserve referential integrity.
-- Without foreign keys, a visit could reference a nonexistent
-- appointment or a payment could reference a nonexistent invoice.

-- The default ON DELETE NO ACTION behavior prevents deletion
-- of parent records that are still referenced by child records.


-- REQUIRED CONSTRAINTS

-- 1. DATE CHECK
-- scheduled_start > TIMESTAMP '2000-01-01 00:00:00'
-- prevents appointments from being registered before the
-- supported operating period of the clinic.
-- Without it, incorrect historical appointment dates could be stored.

-- date_of_birth <= CURRENT_DATE prevents future birth dates.
-- Patients born before 2000 can now be registered correctly.

-- 2. NON-NEGATIVE VALUE
-- total_amount >= 0 prevents negative invoice totals.
-- Without this constraint, invalid financial balances could occur.
-- amount > 0 prevents zero or negative payments.

-- 3. SPECIFIC ALLOWED VALUES
-- The role CHECK allows only supported staff roles.
-- Without it, incorrect values such as 'docter' could be stored.
-- Similar CHECK constraints protect statuses and payment methods.

-- 4. UNIQUE
-- UNIQUE on medical_record_number prevents different patients
-- from receiving the same medical record number.
-- Without it, patient identification could become ambiguous.
-- UNIQUE also prevents duplicate diagnosis codes and transaction
-- references and enforces one-to-one relationships.

-- 5. NOT NULL
-- NOT NULL on required columns prevents incomplete records.
-- Without it, a patient could be registered without a name,
-- or an appointment could exist without an assigned doctor.

-- CHECK constraints alone do not reject NULL values.
-- NOT NULL is applied separately where values are mandatory.


-- 1. PATIENTS

CREATE TABLE IF NOT EXISTS healthcare_clinic.patients (
    patient_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    medical_record_number VARCHAR(30) NOT NULL UNIQUE,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    date_of_birth DATE NOT NULL,
    phone VARCHAR(20),
    email VARCHAR(255),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_patient_birth_date
        CHECK (date_of_birth <= CURRENT_DATE)
);


-- 2. STAFF

CREATE TABLE IF NOT EXISTS healthcare_clinic.staff (
    staff_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    role VARCHAR(50) NOT NULL,
    specialization VARCHAR(100),
    email VARCHAR(255) UNIQUE,
    hired_at DATE NOT NULL,
    CONSTRAINT chk_staff_role
        CHECK (role IN (
            'doctor',
            'nurse',
            'receptionist',
            'administrator'
        ))
);


-- 3. DIAGNOSES

CREATE TABLE IF NOT EXISTS healthcare_clinic.diagnoses (
    diagnosis_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    diagnosis_code VARCHAR(20) NOT NULL UNIQUE,
    diagnosis_name VARCHAR(255) NOT NULL,
    description TEXT
);


-- 4. MEDICATIONS

CREATE TABLE IF NOT EXISTS healthcare_clinic.medications (
    medication_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    medication_name VARCHAR(150) NOT NULL,
    strength VARCHAR(50),
    dosage_form VARCHAR(50)
);


-- 5. PATIENT HISTORY

CREATE TABLE IF NOT EXISTS healthcare_clinic.patient_history (
    history_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.patients(patient_id),
    phone VARCHAR(20),
    email VARCHAR(255),
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id)
);


-- 6. STAFF HISTORY

CREATE TABLE IF NOT EXISTS healthcare_clinic.staff_history (
    history_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    staff_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    role VARCHAR(50) NOT NULL,
    specialization VARCHAR(100),
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    CONSTRAINT chk_staff_history_role
        CHECK (role IN (
            'doctor',
            'nurse',
            'receptionist',
            'administrator'
        ))
);


-- 7. STAFF SCHEDULES

CREATE TABLE IF NOT EXISTS healthcare_clinic.staff_schedules (
    schedule_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    staff_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    start_time TIMESTAMP NOT NULL,
    end_time TIMESTAMP NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_schedule_order
        CHECK (end_time > start_time)
);


-- 8. APPOINTMENTS

CREATE TABLE IF NOT EXISTS healthcare_clinic.appointments (
    appointment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    patient_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.patients(patient_id),
    doctor_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    scheduled_start TIMESTAMP NOT NULL,
    scheduled_end TIMESTAMP NOT NULL,
    reason TEXT,
    status VARCHAR(30) NOT NULL DEFAULT 'scheduled',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_appointment_start_after_2000
        CHECK (scheduled_start > TIMESTAMP '2000-01-01 00:00:00'),
    CONSTRAINT chk_appointment_order
        CHECK (scheduled_end > scheduled_start),
    CONSTRAINT chk_appointment_status
        CHECK (status IN (
            'scheduled',
            'completed',
            'cancelled',
            'missed'
        ))
);


-- 9. APPOINTMENT HISTORY

CREATE TABLE IF NOT EXISTS healthcare_clinic.appointment_history (
    history_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    appointment_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.appointments(appointment_id),
    status VARCHAR(30) NOT NULL,
    scheduled_start TIMESTAMP NOT NULL,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    doctor_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    scheduled_end TIMESTAMP NOT NULL,
    reason TEXT,
    changed_by INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    CONSTRAINT chk_appointment_history_order
        CHECK (scheduled_end > scheduled_start),
    CONSTRAINT chk_appointment_history_status
        CHECK (status IN (
            'scheduled',
            'completed',
            'cancelled',
            'missed'
        ))
);


-- 10. VISITS

CREATE TABLE IF NOT EXISTS healthcare_clinic.visits (
    visit_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    appointment_id INTEGER NOT NULL UNIQUE
        REFERENCES healthcare_clinic.appointments(appointment_id),
    visit_date TIMESTAMP NOT NULL,
    clinical_notes TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);


-- 11. VISIT HISTORY

CREATE TABLE IF NOT EXISTS healthcare_clinic.visit_history (
    visit_history_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.visits(visit_id),
    clinical_notes TEXT,
    recorded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    recorded_by INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    change_reason TEXT NOT NULL
);


-- 12. VISIT DIAGNOSES

CREATE TABLE IF NOT EXISTS healthcare_clinic.visit_diagnoses (
    visit_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.visits(visit_id),
    diagnosis_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.diagnoses(diagnosis_id),
    diagnosed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    PRIMARY KEY (visit_id, diagnosis_id)
);


-- 13. TREATMENTS

CREATE TABLE IF NOT EXISTS healthcare_clinic.treatments (
    treatment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.visits(visit_id),
    treatment_name VARCHAR(150) NOT NULL,
    description TEXT,
    performed_at TIMESTAMP,
    status VARCHAR(30) NOT NULL DEFAULT 'planned',
    CONSTRAINT chk_treatment_status
        CHECK (status IN (
            'planned',
            'in_progress',
            'completed',
            'cancelled'
        )),
    CONSTRAINT chk_treatment_completed
        CHECK (status <> 'completed' OR performed_at IS NOT NULL)
);


-- 14. TREATMENT HISTORY

CREATE TABLE IF NOT EXISTS healthcare_clinic.treatment_history (
    history_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    treatment_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.treatments(treatment_id),
    status VARCHAR(30) NOT NULL,
    description TEXT,
    performed_at TIMESTAMP,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    CONSTRAINT chk_treatment_history_status
        CHECK (status IN (
            'planned',
            'in_progress',
            'completed',
            'cancelled'
        ))
);


-- 15. PRESCRIPTIONS

CREATE TABLE IF NOT EXISTS healthcare_clinic.prescriptions (
    prescription_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.visits(visit_id),
    medication_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.medications(medication_id),
    dosage_instructions TEXT NOT NULL,
    prescribed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    start_date DATE,
    end_date DATE,
    CONSTRAINT chk_prescription_dates
        CHECK (
            end_date IS NULL
            OR start_date IS NULL
            OR end_date >= start_date
        )
);


-- 16. DIAGNOSTIC TESTS

CREATE TABLE IF NOT EXISTS healthcare_clinic.diagnostic_tests (
    test_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.visits(visit_id),
    test_name VARCHAR(150) NOT NULL,
    ordered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    result TEXT,
    result_recorded_at TIMESTAMP,
    status VARCHAR(30) NOT NULL DEFAULT 'ordered',
    CONSTRAINT chk_test_status
        CHECK (status IN (
            'ordered',
            'in_progress',
            'completed',
            'cancelled'
        )),
    CONSTRAINT chk_test_result_time
        CHECK (
            result_recorded_at IS NULL
            OR result_recorded_at >= ordered_at
        )
);


-- 17. DIAGNOSTIC TEST HISTORY

CREATE TABLE IF NOT EXISTS healthcare_clinic.diagnostic_test_history (
    history_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    test_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.diagnostic_tests(test_id),
    status VARCHAR(30) NOT NULL,
    result TEXT,
    result_recorded_at TIMESTAMP,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by INTEGER NOT NULL
        REFERENCES healthcare_clinic.staff(staff_id),
    CONSTRAINT chk_test_history_status
        CHECK (status IN (
            'ordered',
            'in_progress',
            'completed',
            'cancelled'
        ))
);


-- 18. INVOICES

CREATE TABLE IF NOT EXISTS healthcare_clinic.invoices (
    invoice_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    visit_id INTEGER NOT NULL UNIQUE
        REFERENCES healthcare_clinic.visits(visit_id),
    issued_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount NUMERIC(12, 2) NOT NULL,
    currency_code CHAR(3) NOT NULL DEFAULT 'AMD',
    CONSTRAINT chk_invoice_amount
        CHECK (total_amount >= 0)
);


-- 19. PAYMENTS

CREATE TABLE IF NOT EXISTS healthcare_clinic.payments (
    payment_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    invoice_id INTEGER NOT NULL
        REFERENCES healthcare_clinic.invoices(invoice_id),
    amount NUMERIC(12, 2) NOT NULL,
    paid_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    payment_method VARCHAR(30) NOT NULL,
    transaction_reference VARCHAR(100) UNIQUE,
    CONSTRAINT chk_payment_positive
        CHECK (amount > 0),
    CONSTRAINT chk_payment_method
        CHECK (payment_method IN (
            'cash',
            'card',
            'bank_transfer'
        ))
);


-- CORRECTIONS TO THE EXISTING PHYSICAL DATABASE

-- CREATE TABLE IF NOT EXISTS does not modify existing tables.
-- ALTER TABLE is therefore used to apply the mentor's corrections
-- to both the existing database and a newly created database.

ALTER TABLE healthcare_clinic.patients
DROP CONSTRAINT IF EXISTS chk_patient_birth_after_2000;

ALTER TABLE healthcare_clinic.patients
DROP CONSTRAINT IF EXISTS chk_patient_birth_date;

ALTER TABLE healthcare_clinic.patients
ADD CONSTRAINT chk_patient_birth_date
CHECK (date_of_birth <= CURRENT_DATE);

ALTER TABLE healthcare_clinic.appointments
DROP CONSTRAINT IF EXISTS chk_appointment_start_after_2000;

ALTER TABLE healthcare_clinic.appointments
ADD CONSTRAINT chk_appointment_start_after_2000
CHECK (scheduled_start > TIMESTAMP '2000-01-01 00:00:00');


-- GENERATED COLUMN

-- The appointment duration is calculated automatically in minutes.
-- EXTRACT(EPOCH) returns the difference in seconds.
-- Dividing by 60 converts seconds into minutes.
-- The generated value changes automatically when the appointment
-- start or end time is modified.

ALTER TABLE healthcare_clinic.appointments
ADD COLUMN IF NOT EXISTS duration_minutes NUMERIC(12, 2)
GENERATED ALWAYS AS (
    EXTRACT(EPOCH FROM (scheduled_end - scheduled_start)) / 60
) STORED;


-- INDEXES

-- PostgreSQL automatically creates indexes for primary keys
-- and UNIQUE constraints, but not for every foreign key.
-- The following indexes improve JOIN performance and FK lookups.

CREATE INDEX IF NOT EXISTS ix_patient_history_patient
ON healthcare_clinic.patient_history(patient_id);

CREATE INDEX IF NOT EXISTS ix_patient_history_staff
ON healthcare_clinic.patient_history(changed_by);

CREATE INDEX IF NOT EXISTS ix_staff_history_staff
ON healthcare_clinic.staff_history(staff_id);

CREATE INDEX IF NOT EXISTS ix_staff_history_editor
ON healthcare_clinic.staff_history(changed_by);

CREATE INDEX IF NOT EXISTS ix_schedule_staff
ON healthcare_clinic.staff_schedules(staff_id);

CREATE INDEX IF NOT EXISTS ix_appointment_patient
ON healthcare_clinic.appointments(patient_id);

CREATE INDEX IF NOT EXISTS ix_appointment_doctor
ON healthcare_clinic.appointments(doctor_id);

CREATE INDEX IF NOT EXISTS ix_appointment_history_appointment
ON healthcare_clinic.appointment_history(appointment_id);

CREATE INDEX IF NOT EXISTS ix_appointment_history_doctor
ON healthcare_clinic.appointment_history(doctor_id);

CREATE INDEX IF NOT EXISTS ix_appointment_history_editor
ON healthcare_clinic.appointment_history(changed_by);

CREATE INDEX IF NOT EXISTS ix_visit_history_visit
ON healthcare_clinic.visit_history(visit_id);

CREATE INDEX IF NOT EXISTS ix_visit_history_staff
ON healthcare_clinic.visit_history(recorded_by);

CREATE INDEX IF NOT EXISTS ix_visit_diagnoses_diagnosis
ON healthcare_clinic.visit_diagnoses(diagnosis_id);

CREATE INDEX IF NOT EXISTS ix_treatments_visit
ON healthcare_clinic.treatments(visit_id);

CREATE INDEX IF NOT EXISTS ix_treatment_history_treatment
ON healthcare_clinic.treatment_history(treatment_id);

CREATE INDEX IF NOT EXISTS ix_treatment_history_staff
ON healthcare_clinic.treatment_history(changed_by);

CREATE INDEX IF NOT EXISTS ix_prescriptions_visit
ON healthcare_clinic.prescriptions(visit_id);

CREATE INDEX IF NOT EXISTS ix_prescriptions_medication
ON healthcare_clinic.prescriptions(medication_id);

CREATE INDEX IF NOT EXISTS ix_tests_visit
ON healthcare_clinic.diagnostic_tests(visit_id);

CREATE INDEX IF NOT EXISTS ix_test_history_test
ON healthcare_clinic.diagnostic_test_history(test_id);

CREATE INDEX IF NOT EXISTS ix_test_history_staff
ON healthcare_clinic.diagnostic_test_history(changed_by);

CREATE INDEX IF NOT EXISTS ix_payments_invoice
ON healthcare_clinic.payments(invoice_id);


-- SAMPLE DATA

-- Parent records are inserted before dependent records.

-- Foreign key values are retrieved dynamically using existing
-- medical record numbers, email addresses and diagnosis codes.
-- This avoids hardcoding identifiers and preserves relationships.

-- LOWER() is used for string comparisons to make lookups
-- case-insensitive without changing the stored values.

-- WHERE NOT EXISTS prevents repeated insertion of sample records
-- that do not have a suitable UNIQUE constraint.

-- ON CONFLICT DO NOTHING skips rows that would violate a UNIQUE
-- or primary key constraint. It does not ignore foreign key,
-- CHECK or NOT NULL violations.

-- Related timestamps are derived from existing schedules,
-- appointments, visits, diagnostic tests and invoices.

-- Fixed initial timestamps are retained as sample-data anchors
-- so that rerunning the script does not create new sample events.

-- All schema changes and inserts are performed in one transaction.
-- If an operation fails, the transaction cannot be committed
-- partially.


-- 1. INSERT PATIENTS

INSERT INTO healthcare_clinic.patients (
    medical_record_number,
    first_name,
    last_name,
    date_of_birth,
    phone,
    email
)
SELECT
    v.mrn,
    v.first_name,
    v.last_name,
    v.birth_date,
    v.phone,
    v.email
FROM (
    VALUES
        (
            'MRN-DEMO-001',
            'Anna',
            'Smith',
            DATE '2001-03-14',
            '011288888',
            'anna.demo@example.com'
        ),
        (
            'MRN-DEMO-002',
            'Aram',
            'Petrosyan',
            DATE '2002-07-19',
            '011299999',
            'aram.demo@example.com'
        )
) AS v(mrn, first_name, last_name, birth_date, phone, email)
WHERE NOT EXISTS (
    SELECT 1
    FROM healthcare_clinic.patients AS p
    WHERE LOWER(p.medical_record_number) = LOWER(v.mrn)
)
ON CONFLICT DO NOTHING;


-- 2. INSERT STAFF

INSERT INTO healthcare_clinic.staff (
    first_name,
    last_name,
    role,
    specialization,
    email,
    hired_at
)
SELECT
    v.first_name,
    v.last_name,
    v.role,
    v.specialization,
    v.email,
    v.hired_at
FROM (
    VALUES
        (
            'Mariam',
            'Hakobyan',
            'doctor',
            'Cardiology',
            'mariam.demo@clinic.example',
            DATE '2022-04-01'
        ),
        (
            'Lilit',
            'Sargsyan',
            'doctor',
            'General Medicine',
            'lilit.demo@clinic.example',
            DATE '2021-09-10'
        )
) AS v(first_name, last_name, role, specialization, email, hired_at)
WHERE NOT EXISTS (
    SELECT 1
    FROM healthcare_clinic.staff AS s
    WHERE LOWER(s.email) = LOWER(v.email)
)
ON CONFLICT DO NOTHING;


-- 3. INSERT DIAGNOSES

INSERT INTO healthcare_clinic.diagnoses (
    diagnosis_code,
    diagnosis_name,
    description
)
SELECT
    v.code,
    v.name,
    v.description
FROM (
    VALUES
        ('I10', 'Hypertension', 'High blood pressure'),
        ('J00', 'Common cold', 'Acute nasopharyngitis')
) AS v(code, name, description)
WHERE NOT EXISTS (
    SELECT 1
    FROM healthcare_clinic.diagnoses AS d
    WHERE LOWER(d.diagnosis_code) = LOWER(v.code)
)
ON CONFLICT DO NOTHING;


-- 4. INSERT MEDICATIONS

INSERT INTO healthcare_clinic.medications (
    medication_name,
    strength,
    dosage_form
)
SELECT
    v.name,
    v.strength,
    v.form
FROM (
    VALUES
        ('Paracetamol', '500 mg', 'tablet'),
        ('Ibuprofen', '200 mg', 'tablet')
) AS v(name, strength, form)
WHERE NOT EXISTS (
    SELECT 1
    FROM healthcare_clinic.medications AS m
    WHERE LOWER(m.medication_name) = LOWER(v.name)
        AND LOWER(m.strength) = LOWER(v.strength)
        AND LOWER(m.dosage_form) = LOWER(v.form)
)
ON CONFLICT DO NOTHING;


-- 5. INSERT PATIENT HISTORY

INSERT INTO healthcare_clinic.patient_history (
    patient_id,
    phone,
    email,
    changed_at,
    changed_by
)
SELECT
    p.patient_id,
    p.phone,
    p.email,
    TIMESTAMP '2026-10-20 09:00',
    s.staff_id
FROM healthcare_clinic.patients AS p
INNER JOIN healthcare_clinic.staff AS s ON LOWER(s.email) = CASE LOWER(p.medical_record_number)
    WHEN 'mrn-demo-001' THEN 'mariam.demo@clinic.example'
    WHEN 'mrn-demo-002' THEN 'lilit.demo@clinic.example'
END
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.patient_history AS h
        WHERE h.patient_id = p.patient_id
            AND h.changed_at = TIMESTAMP '2026-10-20 09:00'
    )
ON CONFLICT DO NOTHING;


-- 6. INSERT STAFF HISTORY

INSERT INTO healthcare_clinic.staff_history (
    staff_id,
    role,
    specialization,
    changed_at,
    changed_by
)
SELECT
    s.staff_id,
    s.role,
    s.specialization,
    TIMESTAMP '2026-10-20 09:00' + INTERVAL '10 minutes',
    s.staff_id
FROM healthcare_clinic.staff AS s
WHERE LOWER(s.email) IN (
    'mariam.demo@clinic.example',
    'lilit.demo@clinic.example'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.staff_history AS h
        WHERE h.staff_id = s.staff_id
            AND h.changed_at =
                TIMESTAMP '2026-10-20 09:00'
                + INTERVAL '10 minutes'
    )
ON CONFLICT DO NOTHING;


-- 7. INSERT STAFF SCHEDULES

INSERT INTO healthcare_clinic.staff_schedules (
    staff_id,
    start_time,
    end_time
)
SELECT
    s.staff_id,
    v.start_time,
    v.start_time + INTERVAL '8 hours'
FROM (
    VALUES
        (
            'mariam.demo@clinic.example',
            TIMESTAMP '2026-10-25 09:00'
        ),
        (
            'lilit.demo@clinic.example',
            TIMESTAMP '2026-10-26 09:00'
        )
) AS v(email, start_time)
INNER JOIN healthcare_clinic.staff AS s ON LOWER(s.email) = LOWER(v.email)
WHERE NOT EXISTS (
    SELECT 1
    FROM healthcare_clinic.staff_schedules AS sc
    WHERE sc.staff_id = s.staff_id
        AND sc.start_time = v.start_time
)
ON CONFLICT DO NOTHING;


-- 8. INSERT APPOINTMENTS

-- Appointment start and end times are derived from the
-- corresponding staff schedule instead of repeating timestamps.

INSERT INTO healthcare_clinic.appointments (
    patient_id,
    doctor_id,
    scheduled_start,
    scheduled_end,
    reason,
    status
)
SELECT
    p.patient_id,
    s.staff_id,
    sc.start_time + v.start_offset,
    sc.start_time + v.start_offset + INTERVAL '30 minutes',
    v.reason,
    'completed'
FROM (
    VALUES
        (
            'MRN-DEMO-001',
            'mariam.demo@clinic.example',
            TIMESTAMP '2026-10-25 09:00',
            INTERVAL '1 hour',
            'Routine check-up'
        ),
        (
            'MRN-DEMO-002',
            'lilit.demo@clinic.example',
            TIMESTAMP '2026-10-26 09:00',
            INTERVAL '2 hours',
            'Cold symptoms'
        )
) AS v(mrn, doctor_email, schedule_start, start_offset, reason)
INNER JOIN healthcare_clinic.patients AS p ON LOWER(p.medical_record_number) = LOWER(v.mrn)
INNER JOIN healthcare_clinic.staff AS s ON LOWER(s.email) = LOWER(v.doctor_email)
INNER JOIN healthcare_clinic.staff_schedules AS sc ON sc.staff_id = s.staff_id AND sc.start_time = v.schedule_start
WHERE NOT EXISTS (
    SELECT 1
    FROM healthcare_clinic.appointments AS a
    WHERE a.patient_id = p.patient_id
        AND a.scheduled_start = sc.start_time + v.start_offset
)
ON CONFLICT DO NOTHING;


-- 9. INSERT APPOINTMENT HISTORY

INSERT INTO healthcare_clinic.appointment_history (
    appointment_id,
    status,
    scheduled_start,
    doctor_id,
    scheduled_end,
    reason,
    changed_by,
    changed_at
)
SELECT
    a.appointment_id,
    'scheduled',
    a.scheduled_start,
    a.doctor_id,
    a.scheduled_end,
    a.reason,
    a.doctor_id,
    TIMESTAMP '2026-10-20 09:00' + INTERVAL '30 minutes'
FROM healthcare_clinic.appointments AS a
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.appointment_history AS h
        WHERE h.appointment_id = a.appointment_id
            AND h.changed_at =
                TIMESTAMP '2026-10-20 09:00'
                + INTERVAL '30 minutes'
    )
ON CONFLICT DO NOTHING;


-- 10. INSERT VISITS

-- The visit date is retrieved directly from the appointment.
-- UNIQUE on appointment_id ensures one visit per appointment.

INSERT INTO healthcare_clinic.visits (
    appointment_id,
    visit_date,
    clinical_notes
)
SELECT
    a.appointment_id,
    a.scheduled_start,
    v.notes
FROM healthcare_clinic.appointments AS a
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
INNER JOIN (
    VALUES
        ('MRN-DEMO-001', 'Routine consultation'),
        ('MRN-DEMO-002', 'Respiratory consultation')
) AS v(mrn, notes) ON LOWER(p.medical_record_number) = LOWER(v.mrn)
ON CONFLICT DO NOTHING;


-- 11. INSERT VISIT HISTORY

INSERT INTO healthcare_clinic.visit_history (
    visit_id,
    clinical_notes,
    recorded_at,
    recorded_by,
    change_reason
)
SELECT
    v.visit_id,
    v.clinical_notes,
    v.visit_date,
    a.doctor_id,
    'Initial clinical notes recorded'
FROM healthcare_clinic.visits AS v
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.visit_history AS h
        WHERE h.visit_id = v.visit_id
            AND h.recorded_at = v.visit_date
    )
ON CONFLICT DO NOTHING;


-- 12. INSERT VISIT DIAGNOSES

-- The composite primary key prevents the same diagnosis
-- from being assigned twice to the same visit.

INSERT INTO healthcare_clinic.visit_diagnoses (
    visit_id,
    diagnosis_id,
    diagnosed_at,
    notes
)
SELECT
    v.visit_id,
    d.diagnosis_id,
    v.visit_date,
    'Demo diagnosis'
FROM healthcare_clinic.visits AS v
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
INNER JOIN healthcare_clinic.diagnoses AS d ON LOWER(d.diagnosis_code) = CASE LOWER(p.medical_record_number)
    WHEN 'mrn-demo-001' THEN 'i10'
    WHEN 'mrn-demo-002' THEN 'j00'
END
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
ON CONFLICT DO NOTHING;


-- 13. INSERT TREATMENTS

INSERT INTO healthcare_clinic.treatments (
    visit_id,
    treatment_name,
    description,
    performed_at,
    status
)
SELECT
    v.visit_id,
    CASE LOWER(p.medical_record_number)
        WHEN 'mrn-demo-001' THEN 'Blood pressure monitoring'
        ELSE 'Symptom assessment'
    END,
    'Demo treatment',
    v.visit_date,
    'completed'
FROM healthcare_clinic.visits AS v
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.treatments AS t
        WHERE t.visit_id = v.visit_id
            AND LOWER(t.treatment_name) =
                CASE LOWER(p.medical_record_number)
                    WHEN 'mrn-demo-001' THEN 'blood pressure monitoring'
                    ELSE 'symptom assessment'
                END
    )
ON CONFLICT DO NOTHING;


-- 14. INSERT TREATMENT HISTORY

INSERT INTO healthcare_clinic.treatment_history (
    treatment_id,
    status,
    description,
    performed_at,
    changed_at,
    changed_by
)
SELECT
    t.treatment_id,
    'planned',
    t.description,
    NULL,
    v.visit_date,
    a.doctor_id
FROM healthcare_clinic.treatments AS t
INNER JOIN healthcare_clinic.visits AS v ON v.visit_id = t.visit_id
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.treatment_history AS h
        WHERE h.treatment_id = t.treatment_id
            AND h.changed_at = v.visit_date
    )
ON CONFLICT DO NOTHING;


-- 15. INSERT PRESCRIPTIONS

-- Prescription dates are derived from the visit date.
-- The end date is calculated by adding three days.

INSERT INTO healthcare_clinic.prescriptions (
    visit_id,
    medication_id,
    dosage_instructions,
    prescribed_at,
    start_date,
    end_date
)
SELECT
    v.visit_id,
    m.medication_id,
    'One tablet as directed',
    v.visit_date,
    v.visit_date::DATE,
    v.visit_date::DATE + 3
FROM healthcare_clinic.visits AS v
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
INNER JOIN healthcare_clinic.medications AS m ON LOWER(m.medication_name) = CASE LOWER(p.medical_record_number)
    WHEN 'mrn-demo-001' THEN 'paracetamol'
    ELSE 'ibuprofen'
END
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND LOWER(m.dosage_form) = 'tablet'
    AND LOWER(m.strength) =
        CASE LOWER(p.medical_record_number)
            WHEN 'mrn-demo-001' THEN '500 mg'
            ELSE '200 mg'
        END
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.prescriptions AS rx
        WHERE rx.visit_id = v.visit_id
            AND rx.medication_id = m.medication_id
    )
ON CONFLICT DO NOTHING;


-- 16. INSERT DIAGNOSTIC TESTS

-- The test is ordered at the visit time.
-- Its result is recorded four hours later.

INSERT INTO healthcare_clinic.diagnostic_tests (
    visit_id,
    test_name,
    ordered_at,
    result,
    result_recorded_at,
    status
)
SELECT
    v.visit_id,
    CASE LOWER(p.medical_record_number)
        WHEN 'mrn-demo-001' THEN 'Complete blood count'
        ELSE 'Rapid antigen test'
    END,
    v.visit_date,
    'Within reference range',
    v.visit_date + INTERVAL '4 hours',
    'completed'
FROM healthcare_clinic.visits AS v
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.diagnostic_tests AS t
        WHERE t.visit_id = v.visit_id
            AND LOWER(t.test_name) =
                CASE LOWER(p.medical_record_number)
                    WHEN 'mrn-demo-001' THEN 'complete blood count'
                    ELSE 'rapid antigen test'
                END
    )
ON CONFLICT DO NOTHING;


-- 17. INSERT DIAGNOSTIC TEST HISTORY

INSERT INTO healthcare_clinic.diagnostic_test_history (
    test_id,
    status,
    result,
    result_recorded_at,
    changed_at,
    changed_by
)
SELECT
    t.test_id,
    'ordered',
    NULL,
    NULL,
    t.ordered_at,
    a.doctor_id
FROM healthcare_clinic.diagnostic_tests AS t
INNER JOIN healthcare_clinic.visits AS v ON v.visit_id = t.visit_id
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.diagnostic_test_history AS h
        WHERE h.test_id = t.test_id
            AND h.changed_at = t.ordered_at
    )
ON CONFLICT DO NOTHING;


-- 18. INSERT INVOICES

-- The invoice is issued one hour after the visit.
-- UNIQUE on visit_id ensures one invoice per visit.

INSERT INTO healthcare_clinic.invoices (
    visit_id,
    issued_at,
    total_amount,
    currency_code
)
SELECT
    v.visit_id,
    v.visit_date + INTERVAL '1 hour',
    15000.00,
    'AMD'
FROM healthcare_clinic.visits AS v
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
ON CONFLICT DO NOTHING;


-- 19. INSERT PAYMENTS

-- Payment time is derived from the invoice issue time.
-- The sample payment represents a partial invoice payment.
-- UNIQUE transaction references prevent duplicate payments.

INSERT INTO healthcare_clinic.payments (
    invoice_id,
    amount,
    paid_at,
    payment_method,
    transaction_reference
)
SELECT
    i.invoice_id,
    10000.00,
    i.issued_at + INTERVAL '5 minutes',
    'card',
    CASE LOWER(p.medical_record_number)
        WHEN 'mrn-demo-001' THEN 'DEMO-PAY-001'
        ELSE 'DEMO-PAY-002'
    END
FROM healthcare_clinic.invoices AS i
INNER JOIN healthcare_clinic.visits AS v ON v.visit_id = i.visit_id
INNER JOIN healthcare_clinic.appointments AS a ON a.appointment_id = v.appointment_id
INNER JOIN healthcare_clinic.patients AS p ON p.patient_id = a.patient_id
WHERE LOWER(p.medical_record_number) IN (
    'mrn-demo-001',
    'mrn-demo-002'
)
    AND NOT EXISTS (
        SELECT 1
        FROM healthcare_clinic.payments AS pay
        WHERE LOWER(pay.transaction_reference) =
            CASE LOWER(p.medical_record_number)
                WHEN 'mrn-demo-001' THEN 'demo-pay-001'
                ELSE 'demo-pay-002'
            END
    )
ON CONFLICT DO NOTHING;


-- ADD RECORD_TS TO ALL TABLES

-- record_ts is added after inserting the sample data.
-- DATE is used because CURRENT_DATE returns a calendar date.

-- NOT NULL ensures that every record has a registration date.
-- DEFAULT CURRENT_DATE automatically supplies the date for
-- existing rows when the column is first added and for future
-- inserts that do not explicitly provide a value.

-- IF NOT EXISTS allows the ALTER TABLE statements to be rerun.
-- No additional UPDATE statement is required.

ALTER TABLE healthcare_clinic.patients
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.staff
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.diagnoses
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.medications
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.patient_history
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.staff_history
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.staff_schedules
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.appointments
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.appointment_history
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.visits
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.visit_history
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.visit_diagnoses
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.treatments
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.treatment_history
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.prescriptions
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.diagnostic_tests
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.diagnostic_test_history
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.invoices
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;

ALTER TABLE healthcare_clinic.payments
ADD COLUMN IF NOT EXISTS record_ts DATE NOT NULL DEFAULT CURRENT_DATE;


-- VERIFICATION 1: SAMPLE DATA AND RECORD_TS

-- The following block dynamically checks every table in the schema.
-- Each table must contain at least two rows.
-- No existing row may have a NULL record_ts.
-- An exception is raised if any table fails the verification.

DO $check$
DECLARE
    t RECORD;
    n BIGINT;
    missing BIGINT;
    total_rows BIGINT := 0;
    checked_tables INTEGER := 0;
BEGIN
    FOR t IN
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'healthcare_clinic'
            AND table_type = 'BASE TABLE'
        ORDER BY table_name
    LOOP
        EXECUTE FORMAT(
            'SELECT COUNT(*),
                    COUNT(*) FILTER (WHERE record_ts IS NULL)
             FROM healthcare_clinic.%I',
            t.table_name
        )
        INTO n, missing;

        total_rows := total_rows + n;
        checked_tables := checked_tables + 1;

        RAISE NOTICE '%: % rows, % NULL record_ts',
            t.table_name,
            n,
            missing;

        IF n < 2 OR missing > 0 THEN
            RAISE EXCEPTION 'Validation failed: %',
                t.table_name;
        END IF;
    END LOOP;

    IF checked_tables <> 19 THEN
        RAISE EXCEPTION 'Expected 19 tables, found %',
            checked_tables;
    END IF;

    RAISE NOTICE 'Total rows: %', total_rows;
    RAISE NOTICE 'All tables passed verification.';
END $check$;


-- VERIFICATION 2: DATABASE STRUCTURE

-- Expected:
-- total_tables = 19
-- total_foreign_keys = 25
-- record_ts_columns = 19

SELECT
    (
        SELECT COUNT(*)
        FROM information_schema.tables
        WHERE table_schema = 'healthcare_clinic'
            AND table_type = 'BASE TABLE'
    ) AS total_tables,
    (
        SELECT COUNT(*)
        FROM information_schema.table_constraints
        WHERE table_schema = 'healthcare_clinic'
            AND constraint_type = 'FOREIGN KEY'
    ) AS total_foreign_keys,
    (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'healthcare_clinic'
            AND column_name = 'record_ts'
            AND is_nullable = 'NO'
            AND column_default IS NOT NULL
    ) AS record_ts_columns;


-- VERIFICATION 3: CORRECTED DATE CONSTRAINTS

SELECT
    conrelid::REGCLASS AS table_name,
    conname AS constraint_name,
    pg_get_constraintdef(oid) AS constraint_definition
FROM pg_constraint
WHERE contype = 'c'
    AND conrelid IN (
        'healthcare_clinic.patients'::REGCLASS,
        'healthcare_clinic.appointments'::REGCLASS
    )
ORDER BY table_name, constraint_name;


-- VERIFICATION 4: GENERATED COLUMN DEFINITION

SELECT
    column_name,
    data_type,
    is_generated,
    generation_expression
FROM information_schema.columns
WHERE table_schema = 'healthcare_clinic'
    AND table_name = 'appointments'
    AND column_name = 'duration_minutes';


-- VERIFICATION 5: GENERATED APPOINTMENT DURATIONS

SELECT
    appointment_id,
    scheduled_start,
    scheduled_end,
    duration_minutes
FROM healthcare_clinic.appointments
ORDER BY appointment_id;


-- The physical database contains the original 19 domain tables
-- and 25 foreign keys.

-- The required record_ts column is added to every table.
-- The generated duration_minutes column is added to appointments
-- following the mentor's recommendation.

-- History tables preserve historical snapshots.
-- Application logic or triggers would be required to populate
-- them automatically when actual records change.

-- Additional business rules, such as doctor eligibility,
-- overlapping appointments and invoice overpayment prevention,
-- require further database or application logic.

-- CREATE TABLE IF NOT EXISTS does not reconcile every possible
-- incompatible preexisting table definition.
-- The ALTER TABLE statements specifically address the corrections
-- required for the original healthcare clinic schema.

COMMIT;