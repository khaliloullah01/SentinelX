-- ============================================================
-- BLOC 3 — ÉCHEC CASCADE + ROLLBACK
-- Trigger déclenché : trg_bloquer_cloture
-- ============================================================

INSERT INTO investigations (id_incident, id_analyste, titre, statut)
SELECT i.id_incident, a.id_analyste, 'Analyse forensique en cours', 'en_cours'
FROM incidents i, analystes a
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée'
AND   a.email = 'fatou.ndiaye@soc.local';

BEGIN;
SAVEPOINT avant_cascade;

UPDATE alertes
SET statut = 'fermee', date_traitement = NOW()
WHERE id_alerte IN (
    SELECT ai.id_alerte FROM alerte_incident ai
    JOIN incidents i ON i.id_incident = ai.id_incident
    WHERE i.titre = 'Campagne d''intrusion DMZ corrélée'
);

UPDATE incidents
SET statut = 'clos', date_cloture = NOW(), date_resolution = NOW()
WHERE titre = 'Campagne d''intrusion DMZ corrélée';

-- ⚠ ERREUR ATTENDUE ICI :
-- ERROR: Clôture refusée : 1 investigation(s) encore ouverte(s)
--        sur l'incident [UUID]
-- Exécuter ensuite, SEUL :

ROLLBACK;

-- ✓ Vérification : statut doit être 'ouvert', date_cloture NULL
SELECT titre, statut, date_cloture FROM incidents
WHERE titre = 'Campagne d''intrusion DMZ corrélée';

-- ✓ Vérification : les alertes doivent être revenues à 'escaladee'
SELECT a.titre, a.statut FROM alertes a
JOIN alerte_incident ai ON ai.id_alerte = a.id_alerte
JOIN incidents i ON i.id_incident = ai.id_incident
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée';
