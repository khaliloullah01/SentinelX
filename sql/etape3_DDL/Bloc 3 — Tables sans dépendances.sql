-- ============================================================
-- BLOC 3 : TABLES SANS DÉPENDANCES FK
-- Ordre : CATEGORIES → SOURCES_ALERTE → ACTIFS → ANALYSTES
-- ============================================================


-- ────────────────────────────────────────────────────────────
-- TABLE : categories
-- Taxonomie des menaces : phishing, DDoS, malware, brute-force
-- Pas de FK entrante ici — elle est référencée par ALERTES
-- ────────────────────────────────────────────────────────────
CREATE TABLE categories (
    id_categorie    UUID            PRIMARY KEY DEFAULT gen_random_uuid(),
    libelle         VARCHAR(80)     NOT NULL,
    description     TEXT,

    -- Deux catégories ne peuvent pas avoir le même libellé
    CONSTRAINT uq_categorie_libelle UNIQUE (libelle)
);

COMMENT ON TABLE categories IS
    'Taxonomie des menaces détectées par le SOC (phishing, DDoS, malware...)';
COMMENT ON COLUMN categories.libelle IS
    'Ex : Malware, DDoS, Phishing, Brute-force, Intrusion, Ransomware';


-- ────────────────────────────────────────────────────────────
-- TABLE : sources_alerte
-- Origines des alertes : IDS Snort, firewall Palo Alto, SIEM...
-- ────────────────────────────────────────────────────────────
CREATE TABLE sources_alerte (
    id_source       UUID            PRIMARY KEY DEFAULT gen_random_uuid(),
    nom_source      VARCHAR(100)    NOT NULL,
    type_source     type_source_enum NOT NULL,
    ip_source       INET,           -- type natif PostgreSQL, valide IPv4 et IPv6
    description     TEXT,

    -- Le nom de la source doit être unique dans le SOC
    CONSTRAINT uq_source_nom UNIQUE (nom_source)
);

COMMENT ON TABLE sources_alerte IS
    'Équipements ou systèmes qui génèrent les alertes (IDS, SIEM, firewall...)';
COMMENT ON COLUMN sources_alerte.ip_source IS
    'Type INET natif PostgreSQL — valide automatiquement le format IPv4/IPv6';


-- ────────────────────────────────────────────────────────────
-- TABLE : actifs
-- Équipements surveillés par le SOC
-- ────────────────────────────────────────────────────────────
CREATE TABLE actifs (
    id_actif        UUID            PRIMARY KEY DEFAULT gen_random_uuid(),
    nom             VARCHAR(100)    NOT NULL,
    type_actif      type_actif_enum NOT NULL,
    adresse_ip      VARCHAR(45),    -- nullable : certains actifs n'ont pas d'IP fixe
    criticite       criticite_enum  NOT NULL,
    proprietaire    VARCHAR(100),

    -- Deux actifs ne peuvent pas avoir la même IP
    CONSTRAINT uq_actif_ip UNIQUE (adresse_ip),
    -- Le nom de l'actif doit être unique
    CONSTRAINT uq_actif_nom UNIQUE (nom)
);

COMMENT ON TABLE actifs IS
    'Équipements du SI surveillés par le SOC (serveurs, routeurs, postes...)';
COMMENT ON COLUMN actifs.criticite IS
    'Criticite de l actif — conditionne la priorité de traitement des alertes';


-- ────────────────────────────────────────────────────────────
-- TABLE : analystes
-- Utilisateurs du système SOC
-- ────────────────────────────────────────────────────────────
CREATE TABLE analystes (
    id_analyste         UUID            PRIMARY KEY DEFAULT gen_random_uuid(),
    email               VARCHAR(150)    NOT NULL,
    nom                 VARCHAR(100)    NOT NULL,
    prenom              VARCHAR(100)    NOT NULL,
    role_soc            role_soc_enum   NOT NULL DEFAULT 'analyste',
    niveau_habilitation INTEGER         NOT NULL DEFAULT 1,
    mot_de_passe_hash   VARCHAR(255)    NOT NULL,
    actif               BOOLEAN         NOT NULL DEFAULT TRUE,
    date_creation       TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    -- Email unique — identifiant de connexion
    CONSTRAINT uq_analyste_email UNIQUE (email),

    -- Le niveau d'habilitation est entre 1 et 3
    -- 1 = N1 (analyste junior), 2 = N2, 3 = Senior/RSSI
    CONSTRAINT chk_habilitation CHECK (
        niveau_habilitation BETWEEN 1 AND 3
    ),

    -- Un admin ou superviseur doit avoir au moins le niveau 2
    CONSTRAINT chk_role_habilitation CHECK (
        (role_soc = 'analyste') OR
        (role_soc IN ('superviseur', 'admin') AND niveau_habilitation >= 2)
    )
);

COMMENT ON TABLE analystes IS
    'Utilisateurs du SOC — analystes N1/N2, superviseurs, admins';
COMMENT ON COLUMN analystes.mot_de_passe_hash IS
    'Hash bcrypt généré côté PHP avec password_hash() — jamais stocker en clair';
COMMENT ON COLUMN analystes.niveau_habilitation IS
    '1=N1 (junior), 2=N2 (confirmé), 3=Senior/RSSI — conditionne les accès RLS';
COMMENT ON COLUMN analystes.actif IS
    'FALSE = compte désactivé sans suppression — préserve l historique des actions';