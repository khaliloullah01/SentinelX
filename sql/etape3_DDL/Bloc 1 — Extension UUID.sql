-- ============================================================
-- BLOC 1 : EXTENSION
-- ============================================================
-- gen_random_uuid() est natif depuis PostgreSQL 13.
-- Pas besoin d'extension uuid-ossp.
-- On active pgcrypto uniquement si on veut des fonctions
-- cryptographiques supplémentaires plus tard (hash, encrypt).
-- ============================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;