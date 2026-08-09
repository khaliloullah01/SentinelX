-- ============================================================
-- ÉTAPE 4B — FONCTIONS ET PROCÉDURES PL/pgSQL
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================


-- ============================================================
-- FONCTION 1 : fn_escalader_alerte
-- Transforme une alerte en incident (ou l'associe à un
-- incident existant si déjà créé pour corrélation)
-- Retourne l'UUID de l'incident créé ou utilisé
-- ============================================================

CREATE OR REPLACE FUNCTION fn_escalader_alerte(
    p_id_alerte         UUID,
    p_titre_incident    VARCHAR(200),
    p_id_incident_existant UUID DEFAULT NULL  -- NULL = créer un nouvel incident
)
RETURNS UUID
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_incident       UUID;
    v_severite_alerte   severite_enum;
    v_statut_alerte     statut_alerte_enum;
BEGIN
    -- Vérifier que l'alerte existe et récupérer sa sévérité
    SELECT severite, statut
    INTO v_severite_alerte, v_statut_alerte
    FROM alertes
    WHERE id_alerte = p_id_alerte;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alerte % introuvable', p_id_alerte;
    END IF;

    IF v_statut_alerte IN ('fermee', 'faux_positif') THEN
        RAISE EXCEPTION 'Impossible d''escalader une alerte fermée ou faux positif (statut actuel: %)', v_statut_alerte;
    END IF;

    -- Cas 1 : on rattache à un incident existant
    IF p_id_incident_existant IS NOT NULL THEN

        IF NOT EXISTS (SELECT 1 FROM incidents WHERE id_incident = p_id_incident_existant) THEN
            RAISE EXCEPTION 'Incident % introuvable', p_id_incident_existant;
        END IF;

        v_id_incident := p_id_incident_existant;

    -- Cas 2 : on crée un nouvel incident
    ELSE
        INSERT INTO incidents (titre, priorite, statut, description)
        VALUES (
            p_titre_incident,
            v_severite_alerte,   -- la priorité hérite de la sévérité de l'alerte
            'ouvert',
            'Incident créé automatiquement depuis l''alerte ' || p_id_alerte
        )
        RETURNING id_incident INTO v_id_incident;
    END IF;

    -- Lier l'alerte à l'incident (table N:N)
    INSERT INTO alerte_incident (id_alerte, id_incident)
    VALUES (p_id_alerte, v_id_incident)
    ON CONFLICT DO NOTHING;  -- évite l'erreur si déjà liée

    -- Mettre à jour le statut de l'alerte
    UPDATE alertes
    SET statut = 'escaladee',
        date_traitement = NOW()
    WHERE id_alerte = p_id_alerte;

    RETURN v_id_incident;
END;
$$;

COMMENT ON FUNCTION fn_escalader_alerte IS
    'Transforme une alerte en incident, ou la rattache à un incident existant pour corrélation';


-- ============================================================
-- FONCTION 2 : fn_calculer_mttr
-- Calcule le MTTR (Mean Time To Resolve) global ou filtré
-- par priorité, sur une période donnée
-- ============================================================

CREATE OR REPLACE FUNCTION fn_calculer_mttr(
    p_priorite      severite_enum DEFAULT NULL,  -- NULL = toutes priorités
    p_date_debut    TIMESTAMPTZ   DEFAULT NULL,  -- NULL = depuis le début
    p_date_fin      TIMESTAMPTZ   DEFAULT NOW()
)
RETURNS TABLE (
    priorite            severite_enum,
    nb_incidents_clos   BIGINT,
    mttr_heures         NUMERIC,
    mttr_jours          NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        i.priorite,
        COUNT(*)::BIGINT                                       AS nb_incidents_clos,
        ROUND(
            AVG(EXTRACT(EPOCH FROM (i.date_cloture - i.date_ouverture)) / 3600)::NUMERIC,
            2
        )                                                       AS mttr_heures,
        ROUND(
            AVG(EXTRACT(EPOCH FROM (i.date_cloture - i.date_ouverture)) / 86400)::NUMERIC,
            2
        )                                                       AS mttr_jours
    FROM incidents i
    WHERE i.date_cloture IS NOT NULL
        AND (p_priorite IS NULL OR i.priorite = p_priorite)
        AND (p_date_debut IS NULL OR i.date_ouverture >= p_date_debut)
        AND i.date_ouverture <= p_date_fin
    GROUP BY i.priorite
    ORDER BY
        CASE i.priorite
            WHEN 'critique' THEN 1
            WHEN 'haute'    THEN 2
            WHEN 'moyenne'  THEN 3
            WHEN 'faible'   THEN 4
        END;
END;
$$;

COMMENT ON FUNCTION fn_calculer_mttr IS
    'Calcule le temps moyen de résolution des incidents, filtrable par priorité et période';


-- ============================================================
-- PROCÉDURE 3 : proc_cloturer_incident
-- Clôture un incident après vérification que toutes les
-- investigations liées sont terminées
-- Gère sa propre transaction avec COMMIT/ROLLBACK
-- ============================================================

CREATE OR REPLACE PROCEDURE proc_cloturer_incident(
    p_id_incident   UUID,
    p_id_analyste   UUID   -- analyste qui demande la clôture
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nb_investigations_ouvertes   INTEGER;
    v_statut_actuel                statut_incident_enum;
    v_habilitation_analyste        INTEGER;
    v_priorite_incident            severite_enum;
BEGIN
    -- Vérifier que l'incident existe
    SELECT statut, priorite
    INTO v_statut_actuel, v_priorite_incident
    FROM incidents
    WHERE id_incident = p_id_incident;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Incident % introuvable', p_id_incident;
    END IF;

    IF v_statut_actuel = 'clos' THEN
        RAISE EXCEPTION 'Incident % déjà clos', p_id_incident;
    END IF;

    -- Vérifier l'habilitation de l'analyste pour les incidents critiques
    SELECT niveau_habilitation
    INTO v_habilitation_analyste
    FROM analystes
    WHERE id_analyste = p_id_analyste;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Analyste % introuvable', p_id_analyste;
    END IF;

    IF v_priorite_incident = 'critique' AND v_habilitation_analyste < 2 THEN
        RAISE EXCEPTION 'Habilitation insuffisante (niveau %) pour clôturer un incident critique — niveau 2 minimum requis', v_habilitation_analyste;
    END IF;

    -- Vérifier qu'aucune investigation liée n'est encore ouverte
    SELECT COUNT(*)
    INTO v_nb_investigations_ouvertes
    FROM investigations
    WHERE id_incident = p_id_incident
        AND statut != 'cloturee';

    IF v_nb_investigations_ouvertes > 0 THEN
        RAISE EXCEPTION 'Impossible de clôturer : % investigation(s) encore ouverte(s) sur cet incident', v_nb_investigations_ouvertes;
    END IF;

    -- Tout est validé : on clôture
    UPDATE incidents
    SET statut          = 'clos',
        date_cloture    = NOW(),
        date_resolution = COALESCE(date_resolution, NOW())
    WHERE id_incident = p_id_incident;

    -- Valider la transaction
    COMMIT;

    RAISE NOTICE 'Incident % clôturé avec succès par l''analyste %', p_id_incident, p_id_analyste;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;  -- on relance l'erreur après rollback pour que l'appelant la voie
END;
$$;

COMMENT ON PROCEDURE proc_cloturer_incident IS
    'Clôture un incident après vérification des investigations ouvertes et de l''habilitation de l''analyste';


-- ============================================================
-- VÉRIFICATION
-- ============================================================

SELECT routine_name, routine_type
FROM information_schema.routines
WHERE routine_schema = 'public'
AND routine_name IN ('fn_escalader_alerte', 'fn_calculer_mttr', 'proc_cloturer_incident');
