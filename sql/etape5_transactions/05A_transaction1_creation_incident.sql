-- ============================================================
-- TRANSACTION 1 : Création d'un incident depuis alertes corrélées
-- Scénario : SUCCÈS complet
-- Mécanismes : BEGIN + SAVEPOINT + COMMIT
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- ÉTAPE 0 : Vérification de l'état AVANT la transaction
-- ────────────────────────────────────────────────────────────

-- Vérifier les alertes disponibles (doit montrer 3 alertes en statut 'nouvelle')
SELECT titre, severite, statut, analyste_assigne_id
FROM alertes
ORDER BY severite;

-- Vérifier qu'aucun incident n'existe encore
SELECT COUNT(*) AS nb_incidents FROM incidents;
-- Résultat attendu : 0


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 1 : Créer la table temporaire pour partager les UUID
-- ────────────────────────────────────────────────────────────
-- Nécessaire car les blocs DO $$ ne peuvent pas contenir
-- SAVEPOINT/COMMIT/ROLLBACK en PostgreSQL.
-- La table temporaire joue le rôle de variables partagées.

CREATE TEMP TABLE IF NOT EXISTS tmp_ids (
    cle    TEXT PRIMARY KEY,
    valeur UUID
);


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 2 : OUVERTURE DE LA TRANSACTION
-- ────────────────────────────────────────────────────────────

BEGIN;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 3 : Stocker les UUID des deux alertes à corréler
-- ────────────────────────────────────────────────────────────

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte1', id_alerte
FROM alertes
WHERE titre = 'Tentative intrusion SSH répétée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte2', id_alerte
FROM alertes
WHERE titre = 'Trafic suspect détecté sur le firewall'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 4 : Créer l'incident
-- ────────────────────────────────────────────────────────────

INSERT INTO incidents (titre, priorite, statut, description)
VALUES (
    'Campagne d''intrusion DMZ corrélée',
    'critique',
    'ouvert',
    'Regroupe plusieurs alertes liées à une tentative d''intrusion sur la zone DMZ'
);

-- Stocker l'UUID du nouvel incident dans tmp_ids
INSERT INTO tmp_ids (cle, valeur)
SELECT 'incident1', id_incident
FROM incidents
WHERE titre = 'Campagne d''intrusion DMZ corrélée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 5 : SAVEPOINT avant les liaisons N:N
-- ────────────────────────────────────────────────────────────
-- Si les insertions dans alerte_incident échouent,
-- on peut revenir ici sans annuler la création de l'incident

SAVEPOINT avant_liaisons;


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 6 : Lier les deux alertes à l'incident (table N:N)
-- ────────────────────────────────────────────────────────────

INSERT INTO alerte_incident (id_alerte, id_incident)
SELECT a.valeur, i.valeur
FROM tmp_ids a, tmp_ids i
WHERE a.cle = 'alerte1' AND i.cle = 'incident1'
UNION ALL
SELECT a.valeur, i.valeur
FROM tmp_ids a, tmp_ids i
WHERE a.cle = 'alerte2' AND i.cle = 'incident1';


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 7 : Mettre à jour le statut des alertes escaladées
-- ────────────────────────────────────────────────────────────

UPDATE alertes
SET statut          = 'escaladee',
    date_traitement = NOW()
WHERE id_alerte IN (
    SELECT valeur FROM tmp_ids WHERE cle IN ('alerte1', 'alerte2')
);


-- ────────────────────────────────────────────────────────────
-- ÉTAPE 8 : COMMIT — validation définitive
-- ────────────────────────────────────────────────────────────

COMMIT;


-- ────────────────────────────────────────────────────────────
-- VÉRIFICATION APRÈS COMMIT
-- ────────────────────────────────────────────────────────────

-- Vérifier que l'incident a été créé avec les 2 alertes liées
SELECT
    i.titre,
    i.priorite,
    i.statut,
    COUNT(ai.id_alerte) AS nb_alertes_liees
FROM incidents i
LEFT JOIN alerte_incident ai ON ai.id_incident = i.id_incident
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée'
GROUP BY i.titre, i.priorite, i.statut;

-- ✓ Résultat attendu :
--   titre                           | priorite | statut | nb_alertes_liees
--   Campagne d'intrusion DMZ corrélée | critique | ouvert | 2


-- Vérifier que les deux alertes sont bien passées en statut 'escaladee'
SELECT titre, severite, statut
FROM alertes
WHERE titre IN (
    'Tentative intrusion SSH répétée',
    'Trafic suspect détecté sur le firewall'
);

-- ✓ Résultat attendu :
--   Les deux alertes doivent avoir statut = 'escaladee'


-- Vérifier dans le journal d'audit que les opérations ont bien été tracées
SELECT action, ressource, operation, resultat, date_action
FROM journal_audit
ORDER BY date_action DESC
LIMIT 10;

-- ✓ Résultat attendu :
--   Des entrées INSERT_INCIDENTS, UPDATE_ALERTES,
--   INSERT_ALERTE_INCIDENT doivent apparaître
