-- ============================================================
-- ÉTAPE 8 — REPORTING ET STATISTIQUES
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================
-- Objectif : Requêtes SQL générant des statistiques et rapports
-- Démontrer la maîtrise du SQL d'agrégation PostgreSQL avancé
-- ============================================================


-- ── STAT 1 : MTTR par priorité (temps moyen de résolution) ──
-- MTTR = Mean Time To Resolve
-- Utilise la fonction fn_calculer_mttr() créée à l'étape 4B

SELECT * FROM fn_calculer_mttr();
-- Appel sans filtre = toutes priorités, toute période
-- ✓ Résultat : 0 lignes tant qu'aucun incident n'est clôturé
-- Dès qu'un incident est clôturé, retourne :
--   priorite | nb_incidents_clos | mttr_heures | mttr_jours

-- Appel filtré sur les incidents critiques uniquement
SELECT * FROM fn_calculer_mttr('critique');
-- Appel sur les 7 derniers jours
SELECT * FROM fn_calculer_mttr(NULL, NOW() - INTERVAL '7 days', NOW());


-- ── STAT 2 : Top des actifs les plus ciblés ──
SELECT
    ac.nom                                                          AS actif,
    ac.type_actif,
    ac.criticite,
    COUNT(a.id_alerte)                                             AS nb_alertes,
    COUNT(DISTINCT ai.id_incident)                                 AS nb_incidents_associes,
    COUNT(*) FILTER (WHERE a.severite = 'critique')                AS alertes_critiques,
    COUNT(*) FILTER (WHERE a.severite = 'haute')                   AS alertes_hautes,
    COUNT(*) FILTER (WHERE a.severite = 'moyenne')                 AS alertes_moyennes,
    COUNT(*) FILTER (WHERE a.severite = 'faible')                  AS alertes_faibles
FROM actifs ac
LEFT JOIN alertes a          ON a.actif_id     = ac.id_actif
LEFT JOIN alerte_incident ai ON ai.id_alerte   = a.id_alerte
GROUP BY ac.id_actif, ac.nom, ac.type_actif, ac.criticite
ORDER BY nb_alertes DESC;

-- ✓ Résultat attendu : 3 lignes
--   FW-DMZ-01  (FIREWALL/haute)    — 1 alerte, 1 incident, 0 critique, 1 haute
--   PC-RH-042  (POSTE/faible)      — 1 alerte, 0 incident, 0 critique, 1 moyenne
--   SRV-WEB-01 (SERVEUR/critique)  — 1 alerte, 1 incident, 1 critique, 0 haute


-- ── STAT 3 : Taux de faux positifs par analyste ──
SELECT
    an.nom || ' ' || an.prenom                                     AS analyste,
    an.role_soc,
    COUNT(*)                                                       AS total_alertes_traitees,
    COUNT(*) FILTER (WHERE a.statut = 'faux_positif')              AS nb_faux_positifs,
    ROUND(
        COUNT(*) FILTER (WHERE a.statut = 'faux_positif')::NUMERIC
        / NULLIF(COUNT(*), 0) * 100,
        1
    )                                                              AS taux_faux_positifs_pct
FROM analystes an
LEFT JOIN alertes a ON a.analyste_assigne_id = an.id_analyste
WHERE an.actif = TRUE
GROUP BY an.id_analyste, an.nom, an.prenom, an.role_soc
ORDER BY taux_faux_positifs_pct DESC NULLS LAST;

-- ✓ Résultat attendu :
--   Diop Amadou    | analyste    | 1 alerte | 0 faux positif | 0.0%
--   Ndiaye Fatou   | analyste    | 1 alerte | 0 faux positif | 0.0%
--   Fall Moussa    | superviseur | 0 alerte | 0 faux positif | NULL
--   Sow Aida       | admin       | 0 alerte | 0 faux positif | NULL


-- ── STAT 4 : Charge de travail par analyste ──
SELECT * FROM vue_charge_analystes;

-- ✓ Résultat attendu :
--   Vue déjà créée à l'étape 4A
--   Affiche alertes_actives + incidents_actifs + charge_totale par analyste


-- ── STAT 5 : Statistiques incidents par sévérité avec MTTR ──
SELECT * FROM vue_incidents_par_severite;

-- ✓ Résultat attendu :
--   Vue déjà créée à l'étape 4A
--   Affiche total/ouverts/résolus/clos + mttr_moyen_heures + alertes_correlees


-- ── STAT 6 : Évolution des alertes par jour (30 derniers jours) ──
SELECT
    DATE_TRUNC('day', date_creation)::DATE                         AS jour,
    COUNT(*)                                                       AS nb_alertes,
    COUNT(*) FILTER (WHERE severite = 'critique')                  AS critiques,
    COUNT(*) FILTER (WHERE severite = 'haute')                     AS hautes,
    COUNT(*) FILTER (WHERE severite = 'moyenne')                   AS moyennes,
    COUNT(*) FILTER (WHERE statut = 'faux_positif')                AS faux_positifs
FROM alertes
WHERE date_creation >= NOW() - INTERVAL '30 days'
GROUP BY DATE_TRUNC('day', date_creation)
ORDER BY jour DESC;

-- ✓ Point technique : DATE_TRUNC est une fonction PostgreSQL avancée
-- qui tronque un timestamp à l'unité choisie (day, week, month, year)
-- Permet les rapports hebdomadaires et mensuels sans calcul manuel


-- ── STAT 7 : Résumé global du SOC (tableau de bord KPI) ──
SELECT
    (SELECT COUNT(*) FROM analystes WHERE actif = TRUE)            AS analystes_actifs,
    (SELECT COUNT(*) FROM actifs)                                  AS actifs_surveilles,
    (SELECT COUNT(*) FROM alertes)                                 AS total_alertes,
    (SELECT COUNT(*) FROM alertes
     WHERE statut NOT IN ('fermee','faux_positif'))                AS alertes_actives,
    (SELECT COUNT(*) FROM incidents)                               AS total_incidents,
    (SELECT COUNT(*) FROM incidents
     WHERE statut NOT IN ('resolu','clos'))                        AS incidents_ouverts,
    (SELECT COUNT(*) FROM investigations)                          AS total_investigations,
    (SELECT COUNT(*) FROM journal_audit)                           AS entrees_audit;

-- ✓ Résultat obtenu :
--   analystes_actifs    = 4
--   actifs_surveilles   = 3
--   total_alertes       = 3
--   alertes_actives     = 3
--   total_incidents     = 3
--   incidents_ouverts   = 1
--   total_investigations = 1
--   entrees_audit       = 7
