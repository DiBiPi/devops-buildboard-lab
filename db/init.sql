CREATE TABLE builds (
    build_id text PRIMARY KEY,
    platform text NOT NULL,
    status text NOT NULL CHECK (status IN ('queued', 'passed', 'failed'))
);

INSERT INTO builds (build_id, platform, status) VALUES
    ('demo-linux-001', 'Linux', 'passed'),
    ('demo-win-001', 'Windows', 'queued');
