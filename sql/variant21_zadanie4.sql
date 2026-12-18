-- Вариант 21: Салон красоты
-- Миграция: добавление push-напоминаний для клиентов (PostgreSQL 15+)

SET search_path TO salon;

-- Устройства клиентов для отправки push-уведомлений
CREATE TABLE client_devices (
    device_id SERIAL PRIMARY KEY,
    client_id INT NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
    device_token VARCHAR(255) NOT NULL,
    platform VARCHAR(20) NOT NULL CHECK (platform IN ('ios', 'android', 'web')),
    is_active BOOLEAN NOT NULL DEFAULT true,
    last_used_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (client_id, device_token)
);

-- История и статусы отправки уведомлений
CREATE TABLE notification_log (
    notification_id SERIAL PRIMARY KEY,
    client_id INT NOT NULL REFERENCES clients(client_id),
    appointment_id INT REFERENCES appointments(appointment_id),
    device_id INT REFERENCES client_devices(device_id),
    title VARCHAR(200) NOT NULL,
    body TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'sent', 'failed', 'read')),
    sent_at TIMESTAMPTZ,
    error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_notification_log_client ON notification_log (client_id);
CREATE INDEX idx_notification_log_status ON notification_log (status);

-- Отметки об отправке напоминания в таблице записей
ALTER TABLE appointments
    ADD COLUMN reminder_sent BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN reminder_sent_at TIMESTAMPTZ;

-- Представление для поиска записей, о которых пора напомнить (ближайшие 24 часа)
CREATE OR REPLACE VIEW appointments_for_reminder AS
SELECT a.appointment_id,
       a.client_id,
       a.master_id,
       a.start_at,
       c.full_name AS client_name,
       m.full_name AS master_name
FROM appointments a
JOIN clients c ON c.client_id = a.client_id
JOIN masters m ON m.master_id = a.master_id
WHERE a.status = 'scheduled'
  AND a.reminder_sent = false
  AND a.start_at BETWEEN now() AND now() + interval '24 hours';
