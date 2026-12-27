CREATE SCHEMA IF NOT EXISTS pr_social;
SET search_path TO pr_social;

CREATE TABLE IF NOT EXISTS accounts (
    id              BIGSERIAL PRIMARY KEY,
    platform        VARCHAR(32) NOT NULL,
    username        VARCHAR(128) NOT NULL,
    warmup_status   VARCHAR(32) NOT NULL DEFAULT 'persiapan',
    daily_limit     INT NOT NULL DEFAULT 5,
    min_delay_sec   INT NOT NULL DEFAULT 180,
    cooldown_until  TIMESTAMPTZ,
    notes           TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (platform, username)
);

CREATE TABLE IF NOT EXISTS orders (
    id                  BIGSERIAL PRIMARY KEY,
    external_order_id   VARCHAR(128) NOT NULL UNIQUE,
    service_id          INT NOT NULL,
    platform            VARCHAR(32) NOT NULL,
    action              VARCHAR(32) NOT NULL,
    account_id          BIGINT REFERENCES accounts(id) ON DELETE SET NULL,
    reward_usd          NUMERIC(12, 6),
    status              VARCHAR(32) NOT NULL DEFAULT 'assigned',
    expires_at          TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS action_logs (
    id              BIGSERIAL PRIMARY KEY,
    run_id          VARCHAR(64),
    account_id      BIGINT REFERENCES accounts(id) ON DELETE SET NULL,
    order_id        BIGINT REFERENCES orders(id) ON DELETE SET NULL,
    endpoint        VARCHAR(128),
    http_status     INT,
    outcome         VARCHAR(32) NOT NULL,
    message         TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE INDEX IF NOT EXISTS idx_action_logs_created ON action_logs(created_at DESC);

INSERT INTO accounts (platform, username, warmup_status, daily_limit, min_delay_sec, cooldown_until, notes)
VALUES
    ('instagram', 'maul_fwc_pr', 'warm_up', 5, 180, NULL, 'Akun IG baru, sudah ada foto profil & 1 postingan'),
    ('instagram', 'maul.pr', 'istirahat', 0, 240, '2027-01-03 23:59:59+00', 'Istirahat/limit hingga 3 Jan 2027'),
    ('tiktok', 'maul_daily_log', 'warm_up', 5, 180, NULL, 'Akun TikTok baru, profil & Reels awal terpasang'),
    ('threads', 'existing_account', 'persiapan', 5, 180, NULL, 'Akun Threads eksisting')
ON CONFLICT (platform, username) DO NOTHING;