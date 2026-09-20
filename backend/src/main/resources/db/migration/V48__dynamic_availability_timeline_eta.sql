-- Flyway Migration V48: Dynamic Availability, Appointment Timeline & Real-Time ETA System

ALTER TABLE services
    ADD COLUMN IF NOT EXISTS buffer_minutes INT NOT NULL DEFAULT 5;

ALTER TABLE appointments
    ADD COLUMN IF NOT EXISTS actual_arrival TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS actual_start TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS actual_end TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS buffer_minutes INT NOT NULL DEFAULT 5;

CREATE TABLE IF NOT EXISTS barber_schedule_exceptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    exception_date DATE NOT NULL,
    exception_type VARCHAR(32) NOT NULL DEFAULT 'TEMPORARY_CHANGE',
    start_time TIME,
    end_time TIME,
    is_available BOOLEAN NOT NULL DEFAULT FALSE,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_barber_schedule_exceptions_date ON barber_schedule_exceptions(barber_id, exception_date);

CREATE TABLE IF NOT EXISTS barber_service_stats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    service_id UUID NOT NULL REFERENCES services(id) ON DELETE CASCADE,
    sample_count INT NOT NULL DEFAULT 0,
    avg_duration_minutes INT NOT NULL DEFAULT 30,
    median_duration_minutes INT NOT NULL DEFAULT 30,
    p90_duration_minutes INT NOT NULL DEFAULT 40,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_barber_service_stats UNIQUE (barber_id, service_id)
);

CREATE INDEX IF NOT EXISTS idx_barber_service_stats_lookup ON barber_service_stats(barber_id, service_id);
