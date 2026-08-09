-- ============================================================
-- ÉTAPE 7 — AUDIT ET TRAÇABILITÉ
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================
-- Objectif : Répondre formellement à l'exigence d'audit
-- et la rendre consultable, pas juste stockée.
-- ============================================================


-- ============================================================
-- PARTIE A : VÉRIFICATION DES TRIGGERS D'AUDIT
-- S'assurer que chaque INSERT/UPDATE/DELETE est bien tracé
-- ============================================================

-- Vérifier que les 3 triggers d'audit sont bien en place
SELECT
    trigger_name,
    event_object_table  AS table_concernee,
    action_timing       AS timing,
    event_manipulation  AS evenement
FROM information_schema.triggers
WHERE trigger_schema = 'public'
AND trigger_name LIKE 'trg_audit%'
ORDER BY event_object_table, trigger_name;

-- ✓ Résultat attendu : 9 lignes
--   trg_audit_alertes        × 3 (INSERT / UPDATE / DELETE)
--   trg_audit_incidents      × 3 (INSERT / UPDATE / DELETE)
--   trg_audit_investigations × 3 (INSERT / UPDATE / DELETE)


-- Vérifier le contenu brut de la table journal_audit
SELECT
    id_audit,
    operation,
    action,
    ressource,
    id_ressource,
    resultat,
    date_action
FROM journal_audit
ORDER BY date_action DESC;

-- ✓ Résultat attendu : au moins 7 entrées
--   3 × INSERT alertes (insertion des données de test)
--   1 × INSERT incidents (création à la T1)
--   2 × UPDATE alertes (escalade à la T1)
--   1 × INSERT investigations (préparation T3)


-- ============================================================
-- PARTIE B : VUE CONSULTABLE DU JOURNAL D'AUDIT
-- ============================================================

CREATE OR REPLACE VIEW vue_journal_audit AS
SELECT
    ja.id_audit,
    ja.date_action,
    ja.operation,
    ja.action,
    ja.ressource,
    ja.resultat,

    -- Analyste identifié ou action système automatique
    COALESCE(
        an.nom || ' ' || an.prenom,
        'Système automatique'
    )                           AS auteur,
    an.email                    AS auteur_email,

    -- Valeurs avant modification (NULL pour INSERT)
    ja.ancienne_valeur,

    -- Valeurs après modification (NULL pour DELETE)
    ja.nouvelle_valeur,

    ja.ip_client

FROM journal_audit ja
LEFT JOIN analystes an ON an.id_analyste = ja.id_analyste

ORDER BY ja.date_action DESC;

COMMENT ON VIEW vue_journal_audit IS
    'Journal d''audit consultable — seul role_rssi a accès à cette vue';


-- ============================================================
-- PARTIE C : TESTS DE CONSULTATION DE L'AUDIT
-- ============================================================

-- Test 1 : Consulter la vue d'audit (vue lisible et filtrée)
SELECT
    auteur,
    operation,
    ressource,
    resultat,
    date_action
FROM vue_journal_audit;

-- ✓ Résultat attendu : 7 lignes
--   Auteur = 'Système automatique' (triggers sans session analyste)
--   Opérations : INSERT, UPDATE tracées
--   Résultat : succes pour toutes


-- Test 2 : Filtrer l'audit par table (uniquement les alertes)
SELECT
    auteur,
    operation,
    resultat,
    ancienne_valeur,
    nouvelle_valeur,
    date_action
FROM vue_journal_audit
WHERE ressource = 'alertes'
ORDER BY date_action DESC;

-- ✓ Résultat attendu : 5 lignes
--   3 INSERT (insertion initiale)
--   2 UPDATE (passage en statut 'escaladee')


-- Test 3 : Filtrer l'audit par type d'opération (uniquement les UPDATE)
SELECT
    auteur,
    ressource,
    ancienne_valeur->>'statut'  AS statut_avant,
    nouvelle_valeur->>'statut'  AS statut_apres,
    date_action
FROM vue_journal_audit
WHERE operation = 'UPDATE'
ORDER BY date_action DESC;

-- ✓ Résultat attendu :
--   Les UPDATE sur alertes doivent montrer le changement de statut
--   ancienne_valeur statut = 'nouvelle' / nouvelle_valeur statut = 'escaladee'
--   Preuve que le JSONB avant/après fonctionne correctement


-- Test 4 : Vérifier les valeurs JSONB (lecture avant/après)
SELECT
    ressource,
    operation,
    ancienne_valeur,
    nouvelle_valeur
FROM journal_audit
WHERE operation = 'UPDATE'
LIMIT 3;

-- ✓ Résultat attendu :
--   ancienne_valeur : JSON complet de la ligne AVANT modification
--   nouvelle_valeur : JSON complet de la ligne APRÈS modification


-- ============================================================
-- PARTIE D : ACCÈS RESTREINT À L'AUDIT
-- Démonstration que seul role_rssi peut lire journal_audit
-- ============================================================

-- Tester sous role_analyste_n1 (doit être refusé)
-- SET ROLE amadou_diop;
-- SELECT * FROM journal_audit;
-- ✓ Résultat attendu : ERROR: permission denied for table journal_audit
-- RESET ROLE;

-- Tester sous role_analyste_senior (doit être refusé)
-- SET ROLE fatou_ndiaye;
-- SELECT * FROM journal_audit;
-- ✓ Résultat attendu : ERROR: permission denied for table journal_audit
-- RESET ROLE;

-- Tester sous role_rssi (doit réussir)
-- SET ROLE aida_sow;
-- SELECT auteur, operation, ressource, date_action FROM vue_journal_audit LIMIT 5;
-- ✓ Résultat attendu : les entrées d'audit visibles
-- RESET ROLE;
