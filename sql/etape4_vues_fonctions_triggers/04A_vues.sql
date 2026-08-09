-- ============================================================
-- ÉTAPE 4A — VUES SQL
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================


-- ============================================================
-- VUE 1 : vue_alertes_actives
-- Toutes les alertes non fermées et non faux-positif
-- avec les informations de leur source, actif, catégorie
-- et analyste assigné
-- ============================================================

CREATE OR REPLACE VIEW vue_alertes_actives AS
SELECT
    a.id_alerte,
    a.titre                         AS alerte_titre,
    a.severite,
    a.statut,
    a.date_creation,
    a.date_traitement,

    -- Source qui a généré l'alerte
    s.nom_source,
    s.type_source,

    -- Actif concerné
    ac.nom                          AS actif_nom,
    ac.type_actif,
    ac.criticite                    AS actif_criticite,
    ac.adresse_ip                   AS actif_ip,

    -- Catégorie de la menace (peut être NULL)
    c.libelle                       AS categorie,

    -- Analyste assigné (peut être NULL)
    an.nom || ' ' || an.prenom      AS analyste_assigne,
    an.niveau_habilitation,

    -- Durée depuis la détection (en heures)
    EXTRACT(EPOCH FROM (NOW() - a.date_creation)) / 3600
                                    AS heures_depuis_detection

FROM alertes a
JOIN sources_alerte s   ON a.source_id              = s.id_source
JOIN actifs ac          ON a.actif_id               = ac.id_actif
LEFT JOIN categories c  ON a.categorie_id           = c.id_categorie
LEFT JOIN analystes an  ON a.analyste_assigne_id    = an.id_analyste

-- Filtre : on exclut les alertes fermées et les faux positifs
WHERE a.statut NOT IN ('fermee', 'faux_positif')

-- Tri : les plus critiques et les plus anciennes en premier
ORDER BY
    CASE a.severite
        WHEN 'critique' THEN 1
        WHEN 'haute'    THEN 2
        WHEN 'moyenne'  THEN 3
        WHEN 'faible'   THEN 4
    END,
    a.date_creation ASC;

COMMENT ON VIEW vue_alertes_actives IS
    'Tableau de bord principal — toutes les alertes actives avec leur contexte complet';


-- ============================================================
-- VUE 2 : vue_charge_analystes
-- Charge de travail actuelle par analyste :
-- nombre d'alertes assignées + nombre d'incidents actifs
-- ============================================================

CREATE OR REPLACE VIEW vue_charge_analystes AS
SELECT
    an.id_analyste,
    an.nom || ' ' || an.prenom          AS analyste,
    an.role_soc,
    an.niveau_habilitation,

    -- Alertes actives assignées à cet analyste
    COUNT(DISTINCT a.id_alerte)         AS alertes_actives,

    -- Incidents actifs où l'analyste est assigné
    COUNT(DISTINCT asg.id_incident)     AS incidents_actifs,

    -- Charge totale combinée
    COUNT(DISTINCT a.id_alerte) +
    COUNT(DISTINCT asg.id_incident)     AS charge_totale,

    -- Alertes critiques spécifiquement
    COUNT(DISTINCT CASE
        WHEN a.severite = 'critique' THEN a.id_alerte
    END)                                AS alertes_critiques

FROM analystes an

-- Alertes assignées à cet analyste (actives seulement)
LEFT JOIN alertes a
    ON  a.analyste_assigne_id = an.id_analyste
    AND a.statut NOT IN ('fermee', 'faux_positif')

-- Incidents actifs où l'analyste est assigné
LEFT JOIN assignation asg
    ON asg.id_analyste = an.id_analyste
LEFT JOIN incidents i
    ON  i.id_incident = asg.id_incident
    AND i.statut NOT IN ('resolu', 'clos')

-- On n'affiche que les analystes actifs
WHERE an.actif = TRUE

GROUP BY
    an.id_analyste,
    an.nom,
    an.prenom,
    an.role_soc,
    an.niveau_habilitation

-- Les plus chargés en premier
ORDER BY charge_totale DESC;

COMMENT ON VIEW vue_charge_analystes IS
    'Charge de travail en temps réel par analyste — alertes et incidents actifs combinés';


-- ============================================================
-- VUE 3 : vue_incidents_par_severite
-- Statistiques des incidents groupés par priorité :
-- nombre total, ouverts, résolus, MTTR moyen
-- ============================================================

CREATE OR REPLACE VIEW vue_incidents_par_severite AS
SELECT
    i.priorite,

    -- Comptages par statut
    COUNT(*)                                        AS total_incidents,

    COUNT(*) FILTER (WHERE i.statut = 'ouvert')     AS incidents_ouverts,
    COUNT(*) FILTER (WHERE i.statut = 'en_cours')   AS incidents_en_cours,
    COUNT(*) FILTER (WHERE i.statut = 'resolu')     AS incidents_resolus,
    COUNT(*) FILTER (WHERE i.statut = 'clos')       AS incidents_clos,

    -- MTTR : temps moyen de résolution en heures
    -- Calculé uniquement sur les incidents clôturés
    ROUND(
        AVG(
            EXTRACT(EPOCH FROM (i.date_cloture - i.date_ouverture)) / 3600
        ) FILTER (WHERE i.date_cloture IS NOT NULL),
        2
    )                                               AS mttr_moyen_heures,

    -- Incident le plus récent de cette priorité
    MAX(i.date_ouverture)                           AS dernier_incident,

    -- Nombre d'alertes liées à ces incidents
    COUNT(DISTINCT ai.id_alerte)                    AS alertes_correlees

FROM incidents i
LEFT JOIN alerte_incident ai ON ai.id_incident = i.id_incident

GROUP BY i.priorite

-- Tri par priorité décroissante
ORDER BY
    CASE i.priorite
        WHEN 'critique' THEN 1
        WHEN 'haute'    THEN 2
        WHEN 'moyenne'  THEN 3
        WHEN 'faible'   THEN 4
    END;

COMMENT ON VIEW vue_incidents_par_severite IS
    'Statistiques et MTTR des incidents groupés par niveau de priorité';


-- ============================================================
-- VÉRIFICATION
-- ============================================================

SELECT table_name, table_type
FROM information_schema.tables
WHERE table_schema = 'public'
AND table_type = 'VIEW';
