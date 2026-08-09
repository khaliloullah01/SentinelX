-- ============================================================
-- BLOC 5 — REFUS DE PRIVILÈGE (GRANT/REVOKE)
-- Mécanisme démontré : principe du moindre privilège
-- ============================================================

RESET ROLE;
GRANT SELECT, INSERT ON tmp_ids TO PUBLIC;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'moi_amadou', id_analyste FROM analystes
WHERE email = 'amadou.diop@soc.local'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;

INSERT INTO tmp_ids (cle, valeur)
SELECT 'alerte_malware', id_alerte FROM alertes
WHERE titre = 'Signature malware détectée'
ON CONFLICT (cle) DO UPDATE SET valeur = EXCLUDED.valeur;


-- --- N1 : accès interdit au journal d'audit ---
SET ROLE amadou_diop;
SELECT * FROM journal_audit;
-- ✓ Attendu : ERROR: permission denied for table journal_audit
RESET ROLE;


-- --- N1 : impossible de créer un incident ---
SET ROLE amadou_diop;
INSERT INTO incidents (titre, priorite, statut)
VALUES ('Test refus N1', 'faible', 'ouvert');
-- ✓ Attendu : ERROR: permission denied for table incidents
RESET ROLE;


-- --- N1 : action AUTORISÉE pour contraste (noter un suivi) ---
SET ROLE amadou_diop;
INSERT INTO traitement_alerte (id_analyste, id_alerte, commentaire)
SELECT
    (SELECT valeur FROM tmp_ids WHERE cle = 'moi_amadou'),
    (SELECT valeur FROM tmp_ids WHERE cle = 'alerte_malware'),
    'Analyse en cours, rien d''anormal détecté pour le moment';
-- ✓ Attendu : succès
RESET ROLE;


-- --- Correction nécessaire avant le test RSSI ---
GRANT SELECT ON vue_journal_audit TO role_rssi;


-- --- RSSI : accès autorisé à l'audit, refus de suppression ---
SET ROLE aida_sow;

SELECT auteur, operation, ressource, resultat, date_action
FROM vue_journal_audit LIMIT 5;
-- ✓ Attendu : succès

DELETE FROM incidents WHERE titre = 'Campagne d''intrusion DMZ corrélée';
-- ✓ Attendu : ERROR: permission denied for table incidents

RESET ROLE;
