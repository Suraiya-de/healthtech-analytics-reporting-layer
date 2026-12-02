-- Follow-ups on patterns that looked wrong in the first pass.

-- Same-day stays are normal for outpatient care; this shows whether the
-- 90,986 same-day records follow visit type or cut across it.
SELECT
    visit_type,
    count(*) AS encounters,
    count(*) FILTER (WHERE discharge_date = admission_date) AS same_day,
    round(100.0 * count(*) FILTER (WHERE discharge_date = admission_date) / count(*), 1) AS pct_same_day,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY discharge_date - admission_date) AS median_days
FROM clinical.encounters
WHERE discharge_date IS NOT NULL
GROUP BY
    visit_type
ORDER BY
    encounters DESC;

-- Encounters with no discharge date still carry a disposition.
SELECT
    discharge_disposition,
    count(*) AS open_encounters
FROM clinical.encounters
WHERE discharge_date IS NULL
GROUP BY
    discharge_disposition
ORDER BY
    open_encounters DESC;

SELECT
    count(*) AS procedures_after_window_end
FROM clinical.procedures
WHERE performed_at > DATE '2026-08-31';

-- A patient recorded as dying, then seen again afterwards.
SELECT
    count(DISTINCT d.patient_id) AS patients_discharged_expired,
    count(*) AS later_encounters
FROM clinical.encounters AS d
JOIN clinical.encounters AS later
    ON later.patient_id = d.patient_id
   AND later.encounter_id <> d.encounter_id
   AND later.admission_date > d.discharge_date
WHERE d.discharge_disposition = 'expired';

-- Candidate duplicate patients, tightened by city as well as name and birth.
SELECT
    count(*) AS patient_groups,
    (coalesce(sum(rows_in_group), 0) - count(*)) AS extra_rows
FROM (
    SELECT
        lower(btrim(first_name)) AS first_name,
        lower(btrim(last_name)) AS last_name,
        date_of_birth,
        btrim(city) AS city,
        count(*) AS rows_in_group
    FROM clinical.patients
    GROUP BY
        1, 2, 3, 4
    HAVING count(*) > 1
) AS candidates;

-- What the repeated billing rows look like on one encounter.
SELECT
    b.encounter_id,
    b.billing_id,
    b.charge_amount,
    b.paid_amount,
    b.payment_status,
    b.billed_at
FROM clinical.billing AS b
WHERE b.encounter_id = (
    SELECT encounter_id
    FROM clinical.billing
    GROUP BY encounter_id
    HAVING count(*) > 1
    ORDER BY encounter_id
    LIMIT 1
)
ORDER BY
    b.billing_id;

SELECT
    count(*) AS encounters_with_repeat_billing,
    sum(rows_per_encounter) AS billing_rows_involved,
    sum(charge_amount) AS charge_involved
FROM (
    SELECT
        b.encounter_id,
        count(*) AS rows_per_encounter,
        sum(b.charge_amount) AS charge_amount
    FROM clinical.billing AS b
    GROUP BY
        b.encounter_id
    HAVING count(*) > 1
) AS repeats;

-- Negative charges, by status and payer.
SELECT
    payment_status,
    payer_type,
    count(*) AS rows_affected,
    coalesce(sum(charge_amount), 0) AS amount
FROM clinical.billing
WHERE charge_amount < 0
GROUP BY
    payment_status,
    payer_type
ORDER BY
    rows_affected DESC;
