-- ============================================================
-- BLOC 5 : TABLES D'ASSOCIATION N:N
-- ============================================================


-- ────────────────────────────────────────────────────────────
-- TABLE : traitement_alerte
-- Worklog : historique de toutes les interactions analyste/alerte
-- Différent de analyste_assigne_id qui est l'owner courant
-- ────────────────────────────────────────────────────────────
CREATE TABLE traitement_alerte (
    id_analyste             UUID        NOT NULL,
    id_alerte               UUID        NOT NULL,
    date_prise_en_charge    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    commentaire             TEXT,

    -- Clé primaire composite — un analyste ne peut avoir qu'une
    -- entrée par alerte (s'il commente plusieurs fois, il UPDATE)
    CONSTRAINT pk_traitement PRIMARY KEY (id_analyste, id_alerte),

    CONSTRAINT fk_traitement_analyste
        FOREIGN KEY (id_analyste)
        REFERENCES analystes(id_analyste)
        ON DELETE CASCADE,

    CONSTRAINT fk_traitement_alerte
        FOREIGN KEY (id_alerte)
        REFERENCES alertes(id_alerte)
        ON DELETE CASCADE
);

COMMENT ON TABLE traitement_alerte IS
    'Worklog N:N — historique des interventions des analystes sur les alertes';


-- ────────────────────────────────────────────────────────────
-- TABLE : alerte_incident
-- Corrélation N:N entre alertes et incidents
-- C'est ici que se joue la transaction complexe principale
-- ────────────────────────────────────────────────────────────
CREATE TABLE alerte_incident (
    id_alerte       UUID        NOT NULL,
    id_incident     UUID        NOT NULL,
    date_liaison    TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_alerte_incident PRIMARY KEY (id_alerte, id_incident),

    CONSTRAINT fk_ai_alerte
        FOREIGN KEY (id_alerte)
        REFERENCES alertes(id_alerte)
        ON DELETE CASCADE,

    CONSTRAINT fk_ai_incident
        FOREIGN KEY (id_incident)
        REFERENCES incidents(id_incident)
        ON DELETE CASCADE
);

COMMENT ON TABLE alerte_incident IS
    'Corrélation N:N — un incident regroupe N alertes, une alerte peut déclencher N incidents';


-- ────────────────────────────────────────────────────────────
-- TABLE : assignation
-- Collaboration N:N entre analystes et incidents
-- Avec attribut role_dans_incident propre à la relation
-- ────────────────────────────────────────────────────────────
CREATE TABLE assignation (
    id_analyste         UUID                NOT NULL,
    id_incident         UUID                NOT NULL,
    role_dans_incident  role_incident_enum  NOT NULL DEFAULT 'support',
    date_assignation    TIMESTAMPTZ         NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_assignation PRIMARY KEY (id_analyste, id_incident),

    CONSTRAINT fk_assignation_analyste
        FOREIGN KEY (id_analyste)
        REFERENCES analystes(id_analyste)
        ON DELETE CASCADE,

    CONSTRAINT fk_assignation_incident
        FOREIGN KEY (id_incident)
        REFERENCES incidents(id_incident)
        ON DELETE CASCADE
);

COMMENT ON TABLE assignation IS
    'Collaboration N:N — plusieurs analystes sur un incident avec des rôles distincts';
COMMENT ON COLUMN assignation.role_dans_incident IS
    'Attribut propre à la relation — décrit le rôle de CET analyste sur CET incident';