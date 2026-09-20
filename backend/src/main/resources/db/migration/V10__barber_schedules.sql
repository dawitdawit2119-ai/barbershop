CREATE TABLE barber_schedules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (barber_id, day_of_week)
);

-- Default Mon-Sat 08:00-20:00 for Bole barbers
INSERT INTO barber_schedules (barber_id, day_of_week, start_time, end_time)
SELECT b.id, dow, TIME '08:00', TIME '20:00'
FROM barbers b
CROSS JOIN generate_series(1, 6) AS dow
WHERE b.branch_id = '22222222-2222-2222-2222-222222222222';
