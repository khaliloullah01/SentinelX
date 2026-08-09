-- ============================================================
-- ÉTAPE 4C — TRIGGERS
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================


-- ============================================================
-- TRIGGER 1 : Audit générique (fonction réutilisable)
-- Capture INSERT / UPDATE / DELETE avec état avant/après
-- en JSONB — attaché à 3 tables sensibles
-- ============================================================

CREATE OR REPLACE FUNCTION fn_trig_audit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_ancienne  JSONB;
    v_nouvelle  JSONB;
    v_id_ligne  UUID;
    v_colonne_pk VARCHAR(50);
BEGIN
    -- Mapping explicite table -> nom de la colonne PK
    -- (le nom de table est au pluriel, la PK au singulier)
    v_colonne_pk := CASE TG_TABLE_NAME
        WHEN 'alertes'        THEN 'id_alerte'
        WHEN 'incidents'      THEN 'id_incident'
        WHEN 'investigations' THEN 'id_investigation'
        ELSE 'id_' || TG_TABLE_NAME
    END;

    IF TG_OP = 'INSERT' THEN
        v_ancienne := NULL;
        v_nouvelle := to_jsonb(NEW);
        v_id_ligne := (to_jsonb(NEW)->>v_colonne_pk)::UUID;

    ELSIF TG_OP = 'UPDATE' THEN
        v_ancienne := to_jsonb(OLD);
        v_nouvelle := to_jsonb(NEW);
        v_id_ligne := (to_jsonb(NEW)->>v_colonne_pk)::UUID;

    ELSIF TG_OP = 'DELETE' THEN
        v_ancienne := to_jsonb(OLD);
        v_nouvelle := NULL;
        v_id_ligne := (to_jsonb(OLD)->>v_colonne_pk)::UUID;
    END IF;

    INSERT INTO journal_audit (
        id_analyste, action, ressource, id_ressource,
        operation, resultat, ancienne_valeur, nouvelle_valeur, date_action
    )
    VALUES (
        NULL,
        TG_OP || '_' || UPPER(TG_TABLE_NAME),
        TG_TABLE_NAME,
        v_id_ligne,
        TG_OP::operation_audit_enum,
        'succes',
        v_ancienne,
        v_nouvelle,
        NOW()
    );

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION fn_trig_audit IS
    'Fonction trigger générique d''audit — capture INSERT/UPDATE/DELETE sur n''importe quelle table';

-- Attache du trigger d'audit aux 3 tables sensibles

CREATE TRIGGER trg_audit_alertes
AFTER INSERT OR UPDATE OR DELETE ON alertes
FOR EACH ROW
EXECUTE FUNCTION fn_trig_audit();

CREATE TRIGGER trg_audit_incidents
AFTER INSERT OR UPDATE OR DELETE ON incidents
FOR EACH ROW
EXECUTE FUNCTION fn_trig_audit();

CREATE TRIGGER trg_audit_investigations
AFTER INSERT OR UPDATE OR DELETE ON investigations
FOR EACH ROW
EXECUTE FUNCTION fn_trig_audit();


-- ============================================================
-- TRIGGER 2 : Blocage de clôture si investigations ouvertes
-- Empêche le passage au statut 'clos' d'un incident
-- si des investigations liées sont encore ouvertes
-- ============================================================

CREATE OR REPLACE FUNCTION fn_trig_bloquer_cloture()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_nb_ouvertes INTEGER;
BEGIN
    -- On ne vérifie que si on PASSE au statut 'clos'
    IF NEW.statut = 'clos' AND (OLD.statut IS DISTINCT FROM 'clos') THEN

        SELECT COUNT(*)
        INTO v_nb_ouvertes
        FROM investigations
        WHERE id_incident = NEW.id_incident
        AND statut != 'cloturee';

        IF v_nb_ouvertes > 0 THEN
            RAISE EXCEPTION
                'Clôture refusée : % investigation(s) encore ouverte(s) sur l''incident %',
                v_nb_ouvertes, NEW.id_incident;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_bloquer_cloture
BEFORE UPDATE ON incidents
FOR EACH ROW
EXECUTE FUNCTION fn_trig_bloquer_cloture();

COMMENT ON FUNCTION fn_trig_bloquer_cloture IS
    'Empêche la clôture d''un incident si des investigations liées sont encore ouvertes';


-- ============================================================
-- TRIGGER 3 : Vérification de l'habilitation de l'analyste
-- Empêche d'assigner une alerte CRITIQUE à un analyste
-- de niveau d'habilitation insuffisant
-- ============================================================

CREATE OR REPLACE FUNCTION fn_trig_verifier_habilitation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_habilitation INTEGER;
BEGIN
    -- On ne vérifie que si une assignation est faite ou modifiée
    IF NEW.analyste_assigne_id IS NOT NULL
       AND (OLD.analyste_assigne_id IS DISTINCT FROM NEW.analyste_assigne_id) THEN

        SELECT niveau_habilitation
        INTO v_habilitation
        FROM analystes
        WHERE id_analyste = NEW.analyste_assigne_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Analyste % introuvable', NEW.analyste_assigne_id;
        END IF;

        IF NEW.severite = 'critique' AND v_habilitation < 2 THEN
            RAISE EXCEPTION
                'Habilitation insuffisante (niveau %) pour assigner une alerte critique — niveau 2 minimum requis',
                v_habilitation;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_verifier_habilitation
BEFORE INSERT OR UPDATE ON alertes
FOR EACH ROW
EXECUTE FUNCTION fn_trig_verifier_habilitation();

COMMENT ON FUNCTION fn_trig_verifier_habilitation IS
    'Empêche l''assignation d''une alerte critique à un analyste de niveau d''habilitation insuffisant';


-- ============================================================
-- VÉRIFICATION
-- ============================================================

SELECT trigger_name, event_object_table, action_timing, event_manipulation
FROM information_schema.triggers
WHERE trigger_schema = 'public'
ORDER BY event_object_table, trigger_name;
