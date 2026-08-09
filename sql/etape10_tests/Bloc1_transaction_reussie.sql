-- ============================================================
-- BLOC 1 — TRANSACTION RÉUSSIE (COMMIT)
-- Mécanismes démontrés : BEGIN, SAVEPOINT, COMMIT
-- ============================================================

CREATE TEMP TABLE IF NOT EXISTS tmp_ids (
    cle    TEXT PRIMARY KEY,
    valeur UUID
);

BEGIN;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte1', id_alerte FROM alertes
WHERE titre = 'Tentative intrusion SSH répétée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte2', id_alerte FROM alertes
WHERE titre = 'Trafic suspect détecté sur le firewall'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

INSERT INTO incidents (titre, priorite, statut, description)
VALUES (
    'Campagne d''intrusion DMZ corrélée',
    'critique', 'ouvert',
    'Regroupe plusieurs alertes liées à une tentative d''intrusion sur la zone DMZ'
);

INSERT INTO tmp_ids (cle, valeur)
SELECT 'incident1', id_incident FROM incidents
WHERE titre = 'Campagne d''intrusion DMZ corrélée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

SAVEPOINT avant_liaisons;

INSERT INTO alerte_incident (id_alerte, id_incident)
SELECT a.valeur, i.valeur FROM tmp_ids a, tmp_ids i
WHERE a.cle = 'alerte1' AND i.cle = 'incident1'
UNION ALL
SELECT a.valeur, i.valeur FROM tmp_ids a, tmp_ids i
WHERE a.cle = 'alerte2' AND i.cle = 'incident1';

UPDATE alertes
SET statut = 'escaladee', date_traitement = NOW()
WHERE id_alerte IN (SELECT valeur FROM tmp_ids WHERE cle IN ('alerte1', 'alerte2'));

COMMIT;

-- ✓ Vérification
SELECT i.titre, i.priorite, i.statut, COUNT(ai.id_alerte) AS nb_alertes_liees
FROM incidents i
LEFT JOIN alerte_incident ai ON ai.id_incident = i.id_incident
GROUP BY i.titre, i.priorite, i.statut;
