-- ============================================================
-- TRANSACTION 2 : Réassignation d'alerte critique à un analyste N1
-- Scénario : ÉCHEC VOLONTAIRE — ROLLBACK déclenché par trigger
-- Mécanismes : BEGIN + SAVEPOINT + ROLLBACK par trigger
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- ÉTAPE 0 : Vérification de l'état AVANT la transaction
-- ────────────────────────────────────────────────────────────

-- Vérifier l'alerte critique et son analyste actuel (doit être NULL)
SELECT titre, severite, statut, analyste_assigne_id
FROM alertes
WHERE titre = 'Tentative intrusion SSH répétée';

-- ✓ Résultat attendu :
--   titre                           | severite | statut    | analyste_assigne_id
--   Tentative intrusion SSH répétée | critique | escaladee | NULL (non assignée)


-- Vérifier le niveau d'habilitation de l'analyste N1 (doit être 1)
SELECT nom, prenom, email, role_soc, niveau_habilitation
FROM analystes
WHERE email = 'amadou.diop@soc.local';

-- ✓ Résultat attendu :
--   nom  | prenom | role_soc  | niveau_habilitation
--   Diop | Amadou | analyste  | 1


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 1 : Table temporaire (déjà créée à la T1, mais au cas où)
-- ────────────────────────────────────────────────────────────

CREATE TEMP TABLE IF NOT EXISTS tmp_ids (
    cle    TEXT PRIMARY KEY,
    valeur UUID
);


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 2 : Stocker les UUID nécessaires dans tmp_ids
-- ────────────────────────────────────────────────────────────

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte_critique', id_alerte
FROM alertes
WHERE titre = 'Tentative intrusion SSH répétée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'analyste_n1', id_analyste
FROM analystes
WHERE email = 'amadou.diop@soc.local'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 3 : OUVERTURE DE LA TRANSACTION
-- ────────────────────────────────────────────────────────────

BEGIN;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 4 : SAVEPOINT avant la tentative de réassignation
-- ────────────────────────────────────────────────────────────

SAVEPOINT avant_reassignation;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 5 : Tentative d'assignation — va être bloquée
-- ────────────────────────────────────────────────────────────
-- Le trigger BEFORE UPDATE trg_verifier_habilitation
-- va détecter que l'analyste N1 ne peut pas traiter
-- une alerte de sévérité 'critique' et lever une exception.
-- PostgreSQL va mettre la session en état d'erreur.

UPDATE alertes
SET analyste_assigne_id = (SELECT valeur FROM tmp_ids WHERE cle = 'analyste_n1')
WHERE id_alerte         = (SELECT valeur FROM tmp_ids WHERE cle = 'alerte_critique');

-- ────────────────────────────────────────────────────────────
-- !! ATTENTION : ARRÊT ICI !!
-- Après l'exécution du UPDATE ci-dessus, pgAdmin affiche
-- l'erreur suivante dans l'onglet Messages :
--
-- ERROR: Habilitation insuffisante (niveau 1) pour assigner
--        une alerte critique — niveau 2 minimum requis
-- CONTEXT: fonction PL/pgSQL fn_trig_verifier_habilitation(),
--          ligne 19 à RAISE
--
-- La transaction est en état d'ERREUR.
-- Il faut impérativement exécuter ROLLBACK avant toute chose.
-- ────────────────────────────────────────────────────────────


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 6 : ROLLBACK — nettoyage de la session en erreur
-- ────────────────────────────────────────────────────────────
-- À exécuter SEUL dans le Query Tool après avoir vu l'erreur

ROLLBACK;


-- ────────────────────────────────────────────────────────────
-- VÉRIFICATION APRÈS ROLLBACK
-- ────────────────────────────────────────────────────────────

-- Vérifier que l'alerte n'a PAS été réassignée
-- analyste_assigne_id doit rester NULL
SELECT titre, severite, statut, analyste_assigne_id
FROM alertes
WHERE titre = 'Tentative intrusion SSH répétée';

-- ✓ Résultat attendu :
--   titre                           | severite | statut    | analyste_assigne_id
--   Tentative intrusion SSH répétée | critique | escaladee | NULL
--
-- La colonne analyste_assigne_id doit être vide (NULL).
-- Si elle contient un UUID, le ROLLBACK n'a pas fonctionné.


-- Vérifier dans le journal d'audit qu'aucune modification n'a été tracée
-- (le trigger a bloqué avant l'écriture, donc rien ne doit apparaître
-- pour cette tentative dans journal_audit)
SELECT action, ressource, resultat, date_action
FROM journal_audit
WHERE ressource = 'alertes'
ORDER BY date_action DESC
LIMIT 5;

-- ✓ Résultat attendu :
--   Les entrées récentes concernent la T1 (escaladee).
--   Aucune nouvelle entrée UPDATE_ALERTES ne doit apparaître
--   pour la tentative de réassignation bloquée par le trigger.
