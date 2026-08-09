-- ============================================================
-- TRANSACTION 3 : Clôture en cascade d'un incident
-- Scénario : ÉCHEC VOLONTAIRE — ROLLBACK déclenché par trigger
-- Mécanismes : BEGIN + SAVEPOINT + ROLLBACK par trigger
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- ÉTAPE 0 : Vérification de l'état AVANT tout
-- ────────────────────────────────────────────────────────────

-- Vérifier l'incident et son statut actuel
SELECT titre, priorite, statut, date_cloture
FROM incidents
WHERE titre = 'Campagne d''intrusion DMZ corrélée';

-- ✓ Résultat attendu :
--   titre                           | priorite | statut | date_cloture
--   Campagne d'intrusion DMZ corrélée | critique | ouvert | NULL


-- Vérifier les alertes liées à l'incident
SELECT a.titre, a.statut
FROM alertes a
JOIN alerte_incident ai ON ai.id_alerte = a.id_alerte
JOIN incidents i ON i.id_incident = ai.id_incident
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée';

-- ✓ Résultat attendu :
--   Les deux alertes doivent être en statut 'escaladee'


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 1 : Insérer une investigation OUVERTE
-- (pour provoquer le blocage de la clôture par le trigger)
-- ────────────────────────────────────────────────────────────
-- Cette étape simule le cas réel où un analyste
-- a commencé une investigation mais ne l'a pas encore terminée.

INSERT INTO investigations (id_incident, id_analyste, titre, statut)
SELECT
    i.id_incident,
    a.id_analyste,
    'Analyse forensique en cours',
    'en_cours'
FROM incidents i, analystes a
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée'
AND   a.email = 'fatou.ndiaye@soc.local';


-- Vérifier que l'investigation a bien été créée
SELECT titre, statut FROM investigations;

-- ✓ Résultat attendu :
--   titre                      | statut
--   Analyse forensique en cours | en_cours


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 2 : OUVERTURE DE LA TRANSACTION
-- ────────────────────────────────────────────────────────────

BEGIN;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 3 : SAVEPOINT avant la cascade
-- ────────────────────────────────────────────────────────────

SAVEPOINT avant_cascade;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 4 : Fermer toutes les alertes liées à l'incident
-- ────────────────────────────────────────────────────────────
-- Cette opération RÉUSSIT — les alertes passent en statut 'fermee'

UPDATE alertes
SET statut          = 'fermee',
    date_traitement = NOW()
WHERE id_alerte IN (
    SELECT ai.id_alerte
    FROM alerte_incident ai
    JOIN incidents i ON i.id_incident = ai.id_incident
    WHERE i.titre = 'Campagne d''intrusion DMZ corrélée'
);


-- ────────────────────────────────────────────────────────────
-- VÉRIFICATION INTERMÉDIAIRE (dans la transaction, avant COMMIT)
-- ────────────────────────────────────────────────────────────
-- Vérifier que les alertes ont bien été fermées dans la transaction

SELECT a.titre, a.statut
FROM alertes a
JOIN alerte_incident ai ON ai.id_alerte = a.id_alerte
JOIN incidents i ON i.id_incident = ai.id_incident
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée';

-- ✓ Résultat attendu DANS LA TRANSACTION :
--   Les deux alertes doivent être en statut 'fermee'
--   (mais rien n'est encore validé en base — on est dans BEGIN)


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 5 : Tentative de clôture de l'incident — va être bloquée
-- ────────────────────────────────────────────────────────────
-- Le trigger BEFORE UPDATE trg_bloquer_cloture va détecter
-- que l'investigation 'Analyse forensique en cours' est encore
-- en statut 'en_cours' et va lever une exception.

UPDATE incidents
SET statut          = 'clos',
    date_cloture    = NOW(),
    date_resolution = NOW()
WHERE titre = 'Campagne d''intrusion DMZ corrélée';

-- ────────────────────────────────────────────────────────────
-- !! ATTENTION : ARRÊT ICI !!
-- Après l'exécution du UPDATE ci-dessus, pgAdmin affiche
-- l'erreur suivante dans l'onglet Messages :
--
-- ERROR: Clôture refusée : 1 investigation(s) encore ouverte(s)
--        sur l'incident [UUID de l'incident]
-- CONTEXT: fonction PL/pgSQL fn_trig_bloquer_cloture(),
--          ligne 15 à RAISE
--
-- La transaction est en état d'ERREUR.
-- Toutes les opérations depuis BEGIN sont annulées
-- (y compris la fermeture des alertes en étape 4).
-- Il faut impérativement exécuter ROLLBACK avant toute chose.
-- ────────────────────────────────────────────────────────────


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 6 : ROLLBACK — nettoyage complet
-- ────────────────────────────────────────────────────────────
-- À exécuter SEUL dans le Query Tool après avoir vu l'erreur
-- Annule TOUT depuis le BEGIN :
-- - la fermeture des alertes (étape 4) est annulée
-- - la tentative de clôture de l'incident (étape 5) est annulée

ROLLBACK;


-- ────────────────────────────────────────────────────────────
-- VÉRIFICATIONS FINALES APRÈS ROLLBACK
-- ────────────────────────────────────────────────────────────

-- 1. Vérifier que l'incident est resté OUVERT (non clôturé)
SELECT titre, statut, date_cloture
FROM incidents
WHERE titre = 'Campagne d''intrusion DMZ corrélée';

-- ✓ Résultat attendu :
--   titre                           | statut | date_cloture
--   Campagne d'intrusion DMZ corrélée | ouvert | NULL
--
-- Si date_cloture contient une valeur, le ROLLBACK n'a pas fonctionné.


-- 2. Vérifier que les alertes sont revenues à leur statut précédent
--    (le ROLLBACK a annulé la fermeture de l'étape 4)
SELECT a.titre, a.statut
FROM alertes a
JOIN alerte_incident ai ON ai.id_alerte = a.id_alerte
JOIN incidents i ON i.id_incident = ai.id_incident
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée';

-- ✓ Résultat attendu :
--   Les alertes doivent être en statut 'escaladee' (pas 'fermee')
--   Le ROLLBACK a bien annulé la fermeture des alertes également.


-- 3. Vérifier que l'investigation est toujours ouverte
SELECT titre, statut FROM investigations;

-- ✓ Résultat attendu :
--   titre                      | statut
--   Analyse forensique en cours | en_cours
--   L'investigation est inchangée — elle existe toujours.


-- ────────────────────────────────────────────────────────────
-- BONUS : Comment clôturer correctement l'incident
-- ────────────────────────────────────────────────────────────
-- Pour clôturer l'incident sans blocage, il faut d'abord
-- clôturer toutes les investigations liées :

-- UPDATE investigations
-- SET statut = 'cloturee', conclusion = 'Investigation terminée', date_fin = NOW()
-- WHERE id_incident = (
--     SELECT id_incident FROM incidents
--     WHERE titre = 'Campagne d''intrusion DMZ corrélée'
-- );
--
-- Ensuite seulement, la clôture de l'incident sera autorisée.
-- Ce bloc est commenté volontairement pour démontrer le blocage.
