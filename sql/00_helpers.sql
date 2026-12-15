-- =============================================================================
-- 00_helpers.sql
-- Helper macros used only to generate the synthetic demo data.
-- =============================================================================
--
-- rnd(a, b, c, d) returns a pseudo-random number in [0, 1).
-- It uses integer arithmetic only, so the same inputs always give the same
-- output on any machine and DuckDB version. That keeps the generated data,
-- and therefore the CSV files committed to the repository, reproducible:
-- CI rebuilds everything and fails if the result differs from what is committed.

CREATE OR REPLACE MACRO seed4(a, b, c, d) AS
    (a::BIGINT * 7919 + b::BIGINT * 104729 + c::BIGINT * 1299709 + d::BIGINT * 15485863 + 97) % 2147483647;

CREATE OR REPLACE MACRO rnd(a, b, c, d) AS
    ((seed4(a, b, c, d) * seed4(a, b, c, d)) % 2147483647) / 2147483647.0;

-- Bell-shaped noise around 1.0, between (1 - spread) and (1 + spread).
CREATE OR REPLACE MACRO noise(a, b, c, d, spread) AS
    1 + spread * ((rnd(a, b, c, d) + rnd(a, b, c, d + 101) + rnd(a, b, c, d + 202)) / 1.5 - 1);
