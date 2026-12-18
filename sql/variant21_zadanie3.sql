-- Вариант 21. Салон красоты
-- Задание 3. Бизнес-логика: триггеры, отчёты, приватность
-- PostgreSQL 15+

SET search_path TO salon;

-- 1. Триггер: нельзя записать клиента к мастеру на пересекающееся время

CREATE OR REPLACE FUNCTION check_master_availability()
RETURNS trigger AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM appointments a
        WHERE a.master_id = NEW.master_id
          AND a.appointment_id IS DISTINCT FROM NEW.appointment_id
          AND a.status NOT IN ('cancelled', 'no_show')
          AND tstzrange(a.start_at, a.end_at) && tstzrange(NEW.start_at, NEW.end_at)
    ) THEN
        RAISE EXCEPTION 'Мастер уже занят в это время';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_check_master_availability
BEFORE INSERT OR UPDATE ON appointments
FOR EACH ROW
EXECUTE FUNCTION check_master_availability();


-- 2. Триггер аудита: при изменении цены услуги пишем старую и новую цену

CREATE OR REPLACE FUNCTION log_service_price_change()
RETURNS trigger AS $$
BEGIN
    IF OLD.base_price IS DISTINCT FROM NEW.base_price THEN
        INSERT INTO service_price_audit (service_id, old_price, new_price, changed_by)
        VALUES (NEW.service_id, OLD.base_price, NEW.base_price, current_user);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_service_price_audit
AFTER UPDATE ON services
FOR EACH ROW
EXECUTE FUNCTION log_service_price_change();


-- 3. View с маскированием: мастер видит только имя и телефон клиента,
--    без истории трат и заметок

CREATE OR REPLACE VIEW master_client_view AS
SELECT
    c.client_id,
    c.full_name,
    (
        SELECT phone
        FROM client_phones cp
        WHERE cp.client_id = c.client_id AND cp.is_primary
        LIMIT 1
    ) AS phone
FROM clients c;

-- Обычный мастер должен работать через это представление,
-- а не напрямую с таблицей clients.


-- 4. Отчёт: загрузка мастеров и средний чек

-- Загрузка мастеров за период (сколько часов занято)
CREATE OR REPLACE VIEW report_master_workload AS
SELECT
    m.master_id,
    m.full_name,
    COUNT(a.appointment_id) AS appointments_count,
    ROUND(SUM(EXTRACT(EPOCH FROM (a.end_at - a.start_at)) / 3600)::numeric, 1) AS hours_worked
FROM masters m
LEFT JOIN appointments a ON a.master_id = m.master_id
    AND a.status = 'completed'
GROUP BY m.master_id, m.full_name;

-- Средний чек по мастерам
CREATE OR REPLACE VIEW report_avg_check_by_master AS
SELECT
    m.master_id,
    m.full_name,
    COUNT(DISTINCT a.appointment_id) AS completed_appointments,
    ROUND(AVG(total.amount)::numeric, 2) AS avg_check
FROM masters m
JOIN appointments a ON a.master_id = m.master_id AND a.status = 'completed'
JOIN (
    SELECT appointment_id, SUM(price) AS amount
    FROM appointment_services
    GROUP BY appointment_id
) total ON total.appointment_id = a.appointment_id
GROUP BY m.master_id, m.full_name;

-- 5. функция для удобного получения свободных слотов мастера

CREATE OR REPLACE FUNCTION get_master_busy_slots(p_master_id INT, p_date DATE)
RETURNS TABLE(start_at TIMESTAMPTZ, end_at TIMESTAMPTZ) AS $$
BEGIN
    RETURN QUERY
    SELECT a.start_at, a.end_at
    FROM appointments a
    WHERE a.master_id = p_master_id
      AND a.start_at::date = p_date
      AND a.status NOT IN ('cancelled', 'no_show')
    ORDER BY a.start_at;
END;
$$ LANGUAGE plpgsql;
