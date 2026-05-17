ALTER TABLE plans
    ADD COLUMN description text NOT NULL DEFAULT '',
    ADD COLUMN currency varchar NOT NULL DEFAULT 'USD',
    ADD COLUMN display_order integer NOT NULL DEFAULT 0,
    ADD COLUMN highlight_badge varchar NOT NULL DEFAULT '',
    ADD COLUMN is_active boolean NOT NULL DEFAULT true;

CREATE INDEX idx_plans_active_display_order
    ON plans(is_active, display_order, id);
