-- ============================================================
-- Вариант 21. Салон красоты
-- Задание 1. Нормализованная схема (3НФ / BCNF)
-- СУБД: PostgreSQL 15+
-- ============================================================

-- Удаляем схему, если существует (для повторного запуска)
DROP SCHEMA IF EXISTS salon_norm CASCADE;
CREATE SCHEMA salon_norm;
SET search_path TO salon_norm;

-- ------------------------------------------------------------
-- 1. Клиенты
-- ------------------------------------------------------------
CREATE TABLE clients (
    client_id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    birth_date DATE,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE clients IS 'Клиенты салона';

-- ------------------------------------------------------------
-- 2. Телефоны клиентов (у клиента может быть несколько)
-- ------------------------------------------------------------
CREATE TABLE client_phones (
    phone_id SERIAL PRIMARY KEY,
    client_id INT NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
    phone VARCHAR(20) NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT false,
    UNIQUE (client_id, phone)
);

COMMENT ON TABLE client_phones IS 'Телефоны клиентов (1:M)';

-- ------------------------------------------------------------
-- 3. Специализации мастеров
-- ------------------------------------------------------------
CREATE TABLE specializations (
    specialization_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
);

-- ------------------------------------------------------------
-- 4. Мастера
-- ------------------------------------------------------------
CREATE TABLE masters (
    master_id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    phone VARCHAR(20),
    is_active BOOLEAN NOT NULL DEFAULT true,
    hired_at DATE
);

COMMENT ON TABLE masters IS 'Мастера салона';

-- ------------------------------------------------------------
-- 5. Связь мастеров и специализаций (M:N)
-- ------------------------------------------------------------
CREATE TABLE master_specializations (
    master_id INT NOT NULL REFERENCES masters(master_id) ON DELETE CASCADE,
    specialization_id INT NOT NULL REFERENCES specializations(specialization_id),
    PRIMARY KEY (master_id, specialization_id)
);

-- ------------------------------------------------------------
-- 6. Услуги
-- ------------------------------------------------------------
CREATE TABLE services (
    service_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    base_price NUMERIC(10,2) NOT NULL CHECK (base_price >= 0),
    duration_minutes INT NOT NULL CHECK (duration_minutes > 0),
    is_active BOOLEAN NOT NULL DEFAULT true
);

COMMENT ON TABLE services IS 'Прайс-лист услуг';

-- ------------------------------------------------------------
-- 7. Материалы
-- ------------------------------------------------------------
CREATE TABLE materials (
    material_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL UNIQUE,
    unit VARCHAR(20) NOT NULL, -- мл, шт, г
    min_stock NUMERIC(10,2) DEFAULT 0
);

-- ------------------------------------------------------------
-- 8. Норма расхода материалов на услугу
-- ------------------------------------------------------------
CREATE TABLE service_materials (
    service_id INT NOT NULL REFERENCES services(service_id) ON DELETE CASCADE,
    material_id INT NOT NULL REFERENCES materials(material_id),
    quantity NUMERIC(10,2) NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (service_id, material_id)
);

COMMENT ON TABLE service_materials IS 'Плановый расход материалов на услугу';

-- ------------------------------------------------------------
-- 9. Записи на приём
-- ------------------------------------------------------------
CREATE TABLE appointments (
    appointment_id SERIAL PRIMARY KEY,
    client_id INT NOT NULL REFERENCES clients(client_id),
    master_id INT NOT NULL REFERENCES masters(master_id),
    start_at TIMESTAMPTZ NOT NULL,
    end_at TIMESTAMPTZ NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'scheduled'
           CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled', 'no_show')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (end_at > start_at)
);

COMMENT ON TABLE appointments IS 'Запись клиента к мастеру';

CREATE INDEX idx_appointments_master_start ON appointments (master_id, start_at);
CREATE INDEX idx_appointments_client ON appointments (client_id);

-- ------------------------------------------------------------
-- 10. Услуги, оказанные в рамках записи
-- -----------------------------------------------------------
CREATE TABLE appointment_services (
    appointment_service_id SERIAL PRIMARY KEY,
    appointment_id INT NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
    service_id INT NOT NULL REFERENCES services(service_id),
    price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
    UNIQUE (appointment_id, service_id)
);

COMMENT ON TABLE appointment_services IS 'Какие услуги были в записи и по какой цене';

-- ----------------------------------------------------------
-- 11. Фактический расход материалов (по записи)
-- ------------------------------------------------------------
CREATE TABLE appointment_materials (
    appointment_id INT NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
    material_id INT NOT NULL REFERENCES materials(material_id),
    quantity NUMERIC(10,2) NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (appointment_id, material_id)
);

-- ============================================================
-- Конец нормализованной схемы (задание 1)
-- Эта схема покрывает исходную «плоскую» таблицу заказчика
-- и находится в 3НФ / BCNF.
-- ==========================================================
