-- ============================================================================
-- PART 5: SQL DATA VERIFICATION
-- URL Used: https://www.db-fiddle.com (PostgreSQL v16) | Reference "Now": 2026-03-01 00:00
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1: REQUIRED QUERIES
-- ----------------------------------------------------------------------------

-- 1.1: Lists every room with its confirmed booking count and total booked value, defaulting to 0 when none exist.
SELECT 
    r.id AS room_id,
    r.room_number,
    r.room_type,
    COUNT(b.id) AS confirmed_bookings_count,
    COALESCE(SUM(b.totalprice), 0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b 
    ON r.id = b.room_id 
    AND LOWER(b.status) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- 1.2: Identifies guests who have placed more than one booking using GROUP BY and HAVING.
SELECT 
    g.id AS guest_id,
    g.firstname,
    g.lastname,
    g.email,
    COUNT(b.id) AS total_bookings
FROM guests g
JOIN bookings b ON g.id = b.guest_id
GROUP BY g.id, g.firstname, g.lastname, g.email
HAVING COUNT(b.id) > 1;

-- 1.3: Finds rooms completely free for every night from 2026-03-12 to the morning of 2026-03-14 (checkout frees room).
SELECT 
    r.id AS room_id,
    r.room_number,
    r.room_type,
    r.price_per_night
FROM rooms r
WHERE NOT EXISTS (
    SELECT 1
    FROM bookings b
    WHERE b.room_id = r.id
      AND LOWER(b.status) = 'confirmed'
      AND b.checkin < '2026-03-14'
      AND b.checkout > '2026-03-12'
)
ORDER BY r.id;

-- 1.4: Calculates total confirmed nights booked per room within the calendar month of March 2026.
SELECT 
    r.id AS room_id,
    r.room_number,
    r.room_type,
    COALESCE(SUM(
        GREATEST(0, LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01'))
    ), 0) AS march_2026_nights_booked
FROM rooms r
LEFT JOIN bookings b 
    ON r.id = b.room_id 
    AND LOWER(b.status) = 'confirmed'
    AND b.checkin < '2026-04-01'
    AND b.checkout > '2026-03-01'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;


-- ----------------------------------------------------------------------------
-- SECTION 2: DATA INTEGRITY AUDIT
-- ----------------------------------------------------------------------------

-- AUDIT 1: Duplicate room numbers across different room IDs (Room '101' exists twice: ID 1 & ID 6).
-- App Bug: Admin room creation endpoint lacks uniqueness check on room_number before insert.
-- DB Fix: ALTER TABLE rooms ADD CONSTRAINT uq_room_number UNIQUE (room_number);
SELECT room_number, COUNT(*) AS occurrences, ARRAY_AGG(id) AS room_ids
FROM rooms
GROUP BY room_number
HAVING COUNT(*) > 1;

-- AUDIT 2: Invalid room pricing (NULL price on ID 5, zero price on ID 7).
-- App Bug: Admin form/API accepts empty or 0 price values without positive-number validation.
-- DB Fix: ALTER TABLE rooms ALTER COLUMN price_per_night SET NOT NULL, ADD CONSTRAINT chk_positive_price CHECK (price_per_night > 0);
SELECT id, room_number, room_type, price_per_night
FROM rooms
WHERE price_per_night IS NULL OR price_per_night <= 0;

-- AUDIT 3: Duplicate guest profiles caused by case-sensitive email comparison (Rahul Verma: ID 1 & ID 4).
-- App Bug: Guest lookup compares email strings without normalizing to lowercase (LOWER(email)).
-- DB Fix: CREATE UNIQUE INDEX idx_guests_lower_email ON guests (LOWER(email));
SELECT LOWER(email) AS normalized_email, COUNT(*) AS duplicate_count, ARRAY_AGG(id) AS guest_ids
FROM guests
GROUP BY LOWER(email)
HAVING COUNT(*) > 1;

-- AUDIT 4: Malformed guest email address missing '@' domain separator (ID 5: 'fatima.khanexample.com').
-- App Bug: Frontend/API skipped regex or RFC email format validation during guest registration.
-- DB Fix: ALTER TABLE guests ADD CONSTRAINT chk_valid_email CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
SELECT id, firstname, lastname, email
FROM guests
WHERE email !~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$';

-- AUDIT 5: Double-booked / overlapping confirmed reservations on the same room (Room 1: Booking ID 1 & ID 2).
-- App Bug: Race condition or missing date-range overlap check during concurrent booking submission.
-- DB Fix: CREATE EXTENSION IF NOT EXISTS btree_gist; ALTER TABLE bookings ADD CONSTRAINT excl_room_dates EXCLUDE USING gist (room_id WITH =, daterange(checkin, checkout, '[)') WITH &&) WHERE (LOWER(status) = 'confirmed');
SELECT b1.id AS booking_1, b2.id AS booking_2, b1.room_id, b1.checkin AS b1_in, b1.checkout AS b1_out, b2.checkin AS b2_in, b2.checkout AS b2_out
FROM bookings b1
JOIN bookings b2 ON b1.room_id = b2.room_id AND b1.id < b2.id
WHERE LOWER(b1.status) = 'confirmed' AND LOWER(b2.status) = 'confirmed'
  AND b1.checkin < b2.checkout AND b1.checkout > b2.checkin;

-- AUDIT 6: Invalid stay date ranges where checkout is before or equal to checkin (Booking ID 3 & ID 4).
-- App Bug: Booking API/UI fails to enforce checkout > checkin (minimum 1-night stay).
-- DB Fix: ALTER TABLE bookings ADD CONSTRAINT chk_valid_stay_dates CHECK (checkout > checkin);
SELECT id, room_id, checkin, checkout, (checkout - checkin) AS stay_nights
FROM bookings
WHERE checkout <= checkin;

-- AUDIT 7: Orphaned foreign keys referencing non-existent rooms, guests, or bookings.
-- App Bug: No referential integrity checks when deleting parent records or accepting raw IDs via API.
-- DB Fix: Add FOREIGN KEY constraints on bookings(room_id), bookings(guest_id), payments(booking_id), and messages(guest_id).
SELECT 'bookings -> missing room' AS issue, id AS record_id, room_id AS missing_ref_id FROM bookings WHERE room_id NOT IN (SELECT id FROM rooms)
UNION ALL
SELECT 'bookings -> missing guest', id, guest_id FROM bookings WHERE guest_id NOT IN (SELECT id FROM guests)
UNION ALL
SELECT 'payments -> missing booking', id, booking_id FROM payments WHERE booking_id NOT IN (SELECT id FROM bookings)
UNION ALL
SELECT 'messages -> missing guest', id, guest_id FROM messages WHERE guest_id NOT IN (SELECT id FROM guests);

-- AUDIT 8: Inconsistent status casing ('Confirmed' on Booking ID 8 vs 'confirmed' elsewhere).
-- App Bug: Admin/API endpoint accepts raw unnormalized strings instead of an enum/lowercase standard.
-- DB Fix: ALTER TABLE bookings ADD CONSTRAINT chk_booking_status CHECK (status IN ('confirmed', 'cancelled', 'pending'));
SELECT id, status FROM bookings WHERE status <> LOWER(status);

-- AUDIT 9: Backdated booking created after stay already ended (Booking ID 5: stay ended Feb 13, created Feb 20).
-- App Bug: System allowed client-supplied created_at timestamp or retroactive booking without validation.
-- DB Fix: ALTER TABLE bookings ALTER COLUMN created_at SET DEFAULT CURRENT_TIMESTAMP;
SELECT id, checkin, checkout, created_at FROM bookings WHERE created_at::date > checkout;

-- AUDIT 10: Payment & booking financial mismatches (duplicate payment on ID 2, overcharge on ID 8, failed payment marked confirmed on ID 11).
-- App Bug: Missing idempotency keys on payment webhook, price recalculation drift, and premature booking confirmation before payment capture.
-- DB Fix: Add UNIQUE constraint on payment transaction idempotency key and enforce status state-machine trigger.
SELECT 
    b.id AS booking_id,
    b.totalprice AS expected_total,
    b.status AS booking_status,
    COUNT(p.id) AS payment_rows,
    COALESCE(SUM(CASE WHEN p.status = 'captured' THEN p.amount ELSE 0 END), 0) AS captured_amount
FROM bookings b
LEFT JOIN payments p ON b.id = p.booking_id
GROUP BY b.id, b.totalprice, b.status
HAVING b.totalprice <> COALESCE(SUM(CASE WHEN p.status = 'captured' THEN p.amount ELSE 0 END), 0)
    OR COUNT(p.id) > 1;


-- ----------------------------------------------------------------------------
-- SECTION 3: FROM DATA TO API (2 Anomalies Tested Against https://restful-booker.herokuapp.com)
-- ----------------------------------------------------------------------------
/*
1. Invalid Stay Dates (Checkout <= Checkin — Database Audit 6):
   - Request: POST https://restful-booker.herokuapp.com/booking
     Body: {"firstname":"Test","lastname":"User","totalprice":3000,"depositpaid":true,"bookingdates":{"checkin":"2026-03-05","checkout":"2026-03-03"}}
   - Actual API Response: HTTP 200 OK — The API creates the booking and echoes back checkin "2026-03-05" and checkout "2026-03-03" without throwing a 400 Bad Request.

2. Zero or Negative Price Accepted (Database Audit 2):
   - Request: POST https://restful-booker.herokuapp.com/booking
     Body: {"firstname":"Test","lastname":"ZeroPrice","totalprice":0,"depositpaid":false,"bookingdates":{"checkin":"2026-03-10","checkout":"2026-03-12"}}
   - Actual API Response: HTTP 200 OK — The API accepts totalprice: 0 (and even negative values like -500) with no minimum price validation.
*/


-- ----------------------------------------------------------------------------
-- SECTION 4: MOST SERIOUS DATA BUG REPORT
-- ----------------------------------------------------------------------------
/*
BUG ID: DATA-001
Title: Confirmed Booking Allowed Despite Failed Payment & Double-Booking Overlap on Room 101
Severity: Critical | Priority: P0
URL / Environment: https://www.db-fiddle.com (PostgreSQL v16) | Reference Timestamp: 2026-03-01 00:00
Summary:
1. Booking ID 11 (Room 6 / Room '101', Guest 6) is marked as 'confirmed' even though its only associated payment (Payment ID 8 for 4000) has status = 'failed'.
2. Furthermore, Room 1 (also Room '101') has two overlapping confirmed bookings: Booking ID 1 (2026-03-10 to 2026-03-14) and Booking ID 2 (2026-03-12 to 2026-03-15), with Booking ID 2 charged twice (Payment IDs 2 and 3).

Evidence Query & Output:
Query:
  SELECT b.id, b.room_id, b.checkin, b.checkout, b.status, p.id AS payment_id, p.amount, p.status AS payment_status
  FROM bookings b LEFT JOIN payments p ON b.id = p.booking_id
  WHERE b.id IN (1, 2, 11);
Output:
  id=1  | room_id=1 | 2026-03-10 -> 2026-03-14 | confirmed | payment_id=1 | 10000 | captured
  id=2  | room_id=1 | 2026-03-12 -> 2026-03-15 | confirmed | payment_id=2 | 7500  | captured
  id=2  | room_id=1 | 2026-03-12 -> 2026-03-15 | confirmed | payment_id=3 | 7500  | captured
  id=11 | room_id=6 | 2026-03-12 -> 2026-03-13 | confirmed | payment_id=8 | 4000  | failed

Impact: Financial loss from uncollected revenue, customer billing disputes from duplicate charges, and physical room overbooking on March 12–14.
*/
