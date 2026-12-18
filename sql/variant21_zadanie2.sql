-- Вариант 21: Салон красоты (полная схема БД)
-- PostgreSQL 15+

DROP SCHEMA IF EXISTS salon CASCADE;
CREATE SCHEMA salon;
SET search_path TO salon;

-- Клиенты и контакты
CREATE TABLE clients (
    client_id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    birth_date DATE,
    email VARCHAR(150),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE client_phones (
    phone_id SERIAL PRIMARY KEY,
    client_id INT NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
    phone VARCHAR(20) NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT false,
    UNIQUE (client_id, phone)
);

-- Мастера и специализации
CREATE TABLE specializations (
    specialization_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE masters (
    master_id SERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    phone VARCHAR(20),
    is_active BOOLEAN NOT NULL DEFAULT true,
    hired_at DATE DEFAULT CURRENT_DATE
);

CREATE TABLE master_specializations (
    master_id INT NOT NULL REFERENCES masters(master_id) ON DELETE CASCADE,
    specialization_id INT NOT NULL REFERENCES specializations(specialization_id),
    PRIMARY KEY (master_id, specialization_id)
);

-- Услуги и расходники
CREATE TABLE services (
    service_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    base_price NUMERIC(10,2) NOT NULL CHECK (base_price >= 0),
    duration_minutes INT NOT NULL CHECK (duration_minutes > 0),
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE materials (
    material_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL UNIQUE,
    unit VARCHAR(20) NOT NULL, -- мл, шт, г
    quantity_in_stock NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (quantity_in_stock >= 0),
    min_stock NUMERIC(12,2) NOT NULL DEFAULT 0
);

CREATE TABLE service_materials (
    service_id INT NOT NULL REFERENCES services(service_id) ON DELETE CASCADE,
    material_id INT NOT NULL REFERENCES materials(material_id),
    quantity NUMERIC(10,2) NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (service_id, material_id)
);

-- Поставщики и склад
CREATE TABLE suppliers (
    supplier_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    contact_phone VARCHAR(20),
    contact_email VARCHAR(150),
    notes TEXT
);

CREATE TABLE material_supplies (
    supply_id SERIAL PRIMARY KEY,
    supplier_id INT NOT NULL REFERENCES suppliers(supplier_id),
    material_id INT NOT NULL REFERENCES materials(material_id),
    quantity NUMERIC(12,2) NOT NULL CHECK (quantity > 0),
    price_per_unit NUMERIC(10,2) NOT NULL CHECK (price_per_unit >= 0),
    supplied_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    invoice_number VARCHAR(50)
);

-- Записи на приём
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

CREATE INDEX idx_appointments_master_time ON appointments (master_id, start_at, end_at);
CREATE INDEX idx_appointments_client ON appointments (client_id);
CREATE INDEX idx_appointments_status ON appointments (status);

CREATE TABLE appointment_services (
    appointment_service_id SERIAL PRIMARY KEY,
    appointment_id INT NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
    service_id INT NOT NULL REFERENCES services(service_id),
    price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
    UNIQUE (appointment_id, service_id)
);

CREATE TABLE appointment_materials (
    appointment_id INT NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
    material_id INT NOT NULL REFERENCES materials(material_id),
    quantity NUMERIC(10,2) NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (appointment_id, material_id)
);

-- График работы (смены)
CREATE TABLE shifts (
    shift_id SERIAL PRIMARY KEY,
    master_id INT NOT NULL REFERENCES masters(master_id),
    start_at TIMESTAMPTZ NOT NULL,
    end_at TIMESTAMPTZ NOT NULL,
    CHECK (end_at > start_at)
);

CREATE INDEX idx_shifts_master ON shifts (master_id, start_at);

-- Оплата, сертификаты и абонементы
CREATE TABLE payments (
    payment_id SERIAL PRIMARY KEY,
    appointment_id INT REFERENCES appointments(appointment_id),
    client_id INT NOT NULL REFERENCES clients(client_id),
    amount NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    method VARCHAR(20) NOT NULL
        CHECK (method IN ('cash', 'card', 'certificate', 'subscription', 'transfer')),
    paid_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    notes TEXT
);

CREATE TABLE certificates (
    certificate_id SERIAL PRIMARY KEY,
    code VARCHAR(30) NOT NULL UNIQUE,
    initial_amount NUMERIC(10,2) NOT NULL CHECK (initial_amount > 0),
    remaining_amount NUMERIC(10,2) NOT NULL CHECK (remaining_amount >= 0),
    client_id INT REFERENCES clients(client_id), -- если NULL, сертификат еще не активирован
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at DATE,
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE subscriptions (
    subscription_id SERIAL PRIMARY KEY,
    client_id INT NOT NULL REFERENCES clients(client_id),
    name VARCHAR(100) NOT NULL, -- например: "10 процедур" или "Безлимит на месяц"
    total_visits INT, -- NULL для безлимитных абонементов
    used_visits INT NOT NULL DEFAULT 0,
    start_date DATE NOT NULL,
    end_date DATE,
    is_active BOOLEAN NOT NULL DEFAULT true,
    CHECK (used_visits >= 0),
    CHECK (total_visits IS NULL OR used_visits <= total_visits)
);

-- Отзывы клиентов
CREATE TABLE reviews (
    review_id SERIAL PRIMARY KEY,
    appointment_id INT NOT NULL REFERENCES appointments(appointment_id),
    client_id INT NOT NULL REFERENCES clients(client_id),
    master_id INT NOT NULL REFERENCES masters(master_id),
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Лог изменения цен на услуги (для триггеров в 3 задании)
CREATE TABLE service_price_audit (
    audit_id SERIAL PRIMARY KEY,
    service_id INT NOT NULL REFERENCES services(service_id),
    old_price NUMERIC(10,2),
    new_price NUMERIC(10,2),
    changed_by VARCHAR(100),
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
