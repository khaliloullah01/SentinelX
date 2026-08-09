-- ============================================================
-- BLOC 2 — ÉCHEC MÉTIER + ROLLBACK
-- Trigger déclenché : trg_verifier_habilitation
-- ============================================================

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte_critique', id_alerte FROM alertes
WHERE titre = 'Tentative intrusion SSH répétée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'analyste_n1', id_analyste FROM analystes
WHERE email = 'amadou.diop@soc.local'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

BEGIN;
SAVEPOINT avant_reassignation;

UPDATE alertes
SET analyste_assigne_id = (SELECT valeur FROM tmp_ids WHERE cle = 'analyste_n1')
WHERE id_alerte = (SELECT valeur FROM tmp_ids WHERE cle = 'alerte_critique');

-- ⚠ ERREUR ATTENDUE ICI :
-- ERROR: Habilitation insuffisante (niveau 1) pour assigner une alerte
--        critique — niveau 2 minimum requis
-- Exécuter ensuite, SEUL :

ROLLBACK;

-- ✓ Vérification (analyste_assigne_id doit rester NULL)
SELECT titre, severite, statut, analyste_assigne_id
FROM alertes WHERE titre = 'Tentative intrusion SSH répétée';
