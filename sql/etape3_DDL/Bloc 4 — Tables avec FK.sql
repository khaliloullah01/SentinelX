-- ============================================================
-- BLOC 4 : TABLES AVEC DÉPENDANCES FK
-- Ordre : ALERTES → INCIDENTS → INVESTIGATIONS → RAPPORTS
--         → JOURNAL_AUDIT
-- ============================================================


-- ────────────────────────────────────────────────────────────
-- TABLE : alertes
-- Point d'entrée du SOC — événement de sécurité détecté
-- ────────────────────────────────────────────────────────────
CREATE TABLE alertes (
    id_alerte               UUID                PRIMARY KEY DEFAULT gen_random_uuid(),
    titre                   VARCHAR(200)        NOT NULL,
    description             TEXT,
    severite                severite_enum       NOT NULL,
    statut                  statut_alerte_enum  NOT NULL DEFAULT 'nouvelle',
    date_creation           TIMESTAMPTZ         NOT NULL DEFAULT NOW(),
    date_traitement         TIMESTAMPTZ,        -- NULL tant que non traitée

    -- FK : source qui a généré l'alerte (obligatoire)
    source_id               UUID                NOT NULL,
    -- FK : actif concerné par l'alerte (obligatoire)
    actif_id                UUID                NOT NULL,
    -- FK : catégorie de menace (nullable — parfois inconnue à la détection)
    categorie_id            UUID,
    -- FK : analyste owner courant (nullable — non assignée au départ)
    analyste_assigne_id     UUID,

    -- Contraintes référentielles
    CONSTRAINT fk_alerte_source
        FOREIGN KEY (source_id)
        REFERENCES sources_alerte(id_source)
        ON DELETE RESTRICT,  -- ne pas supprimer une source qui a des alertes

    CONSTRAINT fk_alerte_actif
        FOREIGN KEY (actif_id)
        REFERENCES actifs(id_actif)
        ON DELETE RESTRICT,

    CONSTRAINT fk_alerte_categorie
        FOREIGN KEY (categorie_id)
        REFERENCES categories(id_categorie)
        ON DELETE SET NULL,  -- si catégorie supprimée, l'alerte devient non catégorisée

    CONSTRAINT fk_alerte_analyste
        FOREIGN KEY (analyste_assigne_id)
        REFERENCES analystes(id_analyste)
        ON DELETE SET NULL,  -- si analyste supprimé, alerte devient non assignée

    -- Une alerte ne peut pas être traitée avant d'être créée
    CONSTRAINT chk_alerte_dates CHECK (
        date_traitement IS NULL OR date_traitement >= date_creation
    )
);

COMMENT ON TABLE alertes IS
    'Événements de sécurité détectés — point d entrée principal du SOC';
COMMENT ON COLUMN alertes.analyste_assigne_id IS
    'Owner courant de l alerte. Différent de TRAITEMENT_ALERTE qui est l historique complet';
COMMENT ON COLUMN alertes.date_creation IS
    'TIMESTAMPTZ (avec fuseau horaire) — crucial pour la corrélation temporelle dans un SOC';


-- ────────────────────────────────────────────────────────────
-- TABLE : incidents
-- Regroupement d'alertes corrélées — niveau supérieur à l'alerte
-- Pas de FK vers ALERTES ici — la liaison passe par ALERTE_INCIDENT
-- ────────────────────────────────────────────────────────────
CREATE TABLE incidents (
    id_incident     UUID                    PRIMARY KEY DEFAULT gen_random_uuid(),
    titre           VARCHAR(200)            NOT NULL,
    description     TEXT,
    priorite        severite_enum           NOT NULL,
    statut          statut_incident_enum    NOT NULL DEFAULT 'ouvert',
    date_ouverture  TIMESTAMPTZ             NOT NULL DEFAULT NOW(),
    date_resolution TIMESTAMPTZ,
    date_cloture    TIMESTAMPTZ,
    impact          TEXT,

    -- Un incident ne peut pas être résolu avant d'être ouvert
    CONSTRAINT chk_incident_dates CHECK (
        (date_resolution IS NULL OR date_resolution >= date_ouverture) AND
        (date_cloture IS NULL OR date_cloture >= date_ouverture) AND
        (date_cloture IS NULL OR date_resolution IS NULL OR date_cloture >= date_resolution)
    ),

    -- Un incident clos doit avoir une date de clôture
    CONSTRAINT chk_cloture_coherente CHECK (
        statut != 'clos' OR date_cloture IS NOT NULL
    )
);

COMMENT ON TABLE incidents IS
    'Incident de sécurité regroupant une ou plusieurs alertes corrélées';
COMMENT ON COLUMN incidents.date_cloture IS
    'NULL tant que non résolu. Utilisé pour calculer le MTTR (Mean Time To Resolve)';


-- ────────────────────────────────────────────────────────────
-- TABLE : investigations
-- Tâches d'analyse approfondie sur un incident
-- ────────────────────────────────────────────────────────────
CREATE TABLE investigations (
    id_investigation    UUID                        PRIMARY KEY DEFAULT gen_random_uuid(),
    id_incident         UUID                        NOT NULL,
    id_analyste         UUID                        NOT NULL,
    titre               VARCHAR(200)                NOT NULL,
    notes               TEXT,
    statut              statut_investigation_enum   NOT NULL DEFAULT 'ouverte',
    date_debut          TIMESTAMPTZ                 NOT NULL DEFAULT NOW(),
    date_fin            TIMESTAMPTZ,
    conclusion          TEXT,

    CONSTRAINT fk_investigation_incident
        FOREIGN KEY (id_incident)
        REFERENCES incidents(id_incident)
        ON DELETE CASCADE,  -- supprimer un incident supprime ses investigations

    CONSTRAINT fk_investigation_analyste
        FOREIGN KEY (id_analyste)
        REFERENCES analystes(id_analyste)
        ON DELETE RESTRICT,  -- ne pas supprimer un analyste qui a des investigations

    -- date_fin doit être après date_debut
    CONSTRAINT chk_investigation_dates CHECK (
        date_fin IS NULL OR date_fin >= date_debut
    ),

    -- Une investigation clôturée doit avoir une conclusion
    CONSTRAINT chk_conclusion_si_cloturee CHECK (
        statut != 'cloturee' OR conclusion IS NOT NULL
    )
);

COMMENT ON TABLE investigations IS
    'Tâches d analyse : ANALYSE, CONTAINMENT, ERADICATION, RECOVERY, RAPPORT';
COMMENT ON COLUMN investigations.id_analyste IS
    'FK directe (pas N:N) — une tâche a un responsable unique. La collaboration au niveau incident passe par ASSIGNATION';


-- ────────────────────────────────────────────────────────────
-- TABLE : rapports
-- Métadonnées des rapports générés — contenu produit par PL/pgSQL
-- ────────────────────────────────────────────────────────────
CREATE TABLE rapports (
    id_rapport          UUID                PRIMARY KEY DEFAULT gen_random_uuid(),
    titre               VARCHAR(200)        NOT NULL,
    type_rapport        type_rapport_enum   NOT NULL,
    date_generation     TIMESTAMPTZ         NOT NULL DEFAULT NOW(),
    id_analyste         UUID                NOT NULL,
    id_incident         UUID,               -- nullable : rapports périodiques sans incident

    CONSTRAINT fk_rapport_analyste
        FOREIGN KEY (id_analyste)
        REFERENCES analystes(id_analyste)
        ON DELETE RESTRICT,

    CONSTRAINT fk_rapport_incident
        FOREIGN KEY (id_incident)
        REFERENCES incidents(id_incident)
        ON DELETE SET NULL   -- supprimer un incident ne détruit pas le rapport post-mortem
);

COMMENT ON TABLE rapports IS
    'Métadonnées des rapports. Contenu généré dynamiquement par fonctions PL/pgSQL et vues';
COMMENT ON COLUMN rapports.id_incident IS
    'Nullable : un rapport journalier/hebdo/mensuel n a pas forcément d incident lié';


-- ────────────────────────────────────────────────────────────
-- TABLE : journal_audit
-- Trace technique automatique via triggers PostgreSQL
-- Alimentée uniquement par les triggers — jamais par PHP
-- ────────────────────────────────────────────────────────────
CREATE TABLE journal_audit (
    id_audit            UUID                    PRIMARY KEY DEFAULT gen_random_uuid(),
    id_analyste         UUID,                   -- nullable : actions système automatiques
    action              VARCHAR(100)            NOT NULL,
    ressource           VARCHAR(100),           -- nom de la table concernée
    id_ressource        UUID,                   -- UUID de la ligne touchée
    operation           operation_audit_enum,
    resultat            resultat_audit_enum,
    ancienne_valeur     JSONB,                  -- état AVANT (NULL pour INSERT)
    nouvelle_valeur     JSONB,                  -- état APRÈS (NULL pour DELETE)
    ip_client           INET,
    date_action         TIMESTAMPTZ             NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_audit_analyste
        FOREIGN KEY (id_analyste)
        REFERENCES analystes(id_analyste)
        ON DELETE SET NULL   -- conserver l'historique même si l'analyste est supprimé
);

COMMENT ON TABLE journal_audit IS
    'Audit trail technique — alimenté uniquement par les triggers PostgreSQL, jamais par PHP';
COMMENT ON COLUMN journal_audit.ancienne_valeur IS
    'JSONB : état complet de la ligne AVANT modification. NULL pour INSERT';
COMMENT ON COLUMN journal_audit.nouvelle_valeur IS
    'JSONB : état complet de la ligne APRÈS modification. NULL pour DELETE';
COMMENT ON COLUMN journal_audit.id_analyste IS
    'Nullable : certaines actions sont déclenchées par des triggers système sans session analyste';