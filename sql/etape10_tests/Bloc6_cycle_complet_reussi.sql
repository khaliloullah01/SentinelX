-- ============================================================
-- BLOC 6 — CYCLE COMPLET RÉUSSI
-- Mécanisme démontré : proc_cloturer_incident() (chemin nominal)
-- ============================================================

-- Si l'incident a été supprimé accidentellement pendant le Bloc 5
-- (ex. via un RESET ROLE avant le DELETE), le recréer ici :
INSERT INTO incidents (titre, priorite, statut, description)
VALUES (
    'Campagne d''intrusion DMZ corrélée',
    'critique', 'ouvert',
    'Incident recréé après suppression accidentelle lors du test RSSI'
);

INSERT INTO alerte_incident (id_alerte, id_incident)
SELECT a.id_alerte, i.id_incident
FROM alertes a, incidents i
WHERE a.titre IN (
    'Tentative intrusion SSH répétée',
    'Trafic suspect détecté sur le firewall',
    'Signature malware détectée'
)
AND i.titre = 'Campagne d''intrusion DMZ corrélée';

INSERT INTO investigations (id_incident, id_analyste, titre, statut, conclusion, date_fin)
SELECT i.id_incident, a.id_analyste,
       'Analyse forensique en cours', 'cloturee',
       'Analyse forensique terminée — confirmée comme intrusion réelle', NOW()
FROM incidents i, analystes a
WHERE i.titre = 'Campagne d''intrusion DMZ corrélée'
AND   a.email = 'fatou.ndiaye@soc.local';


-- Clôture officielle via la procédure
-- (CALL n'accepte pas de sous-requête en argument : on passe par un DO $$)
DO $$
DECLARE
    v_id_incident UUID;
    v_id_analyste UUID;
BEGIN
    SELECT id_incident INTO v_id_incident
    FROM incidents WHERE titre = 'Campagne d''intrusion DMZ corrélée';

    SELECT id_analyste INTO v_id_analyste
    FROM analystes WHERE email = 'fatou.ndiaye@soc.local';

    CALL proc_cloturer_incident(v_id_incident, v_id_analyste);
END $$;
-- ✓ Attendu : NOTICE "Incident ... clôturé avec succès par l'analyste ..."


-- ✓ Vérification finale
SELECT titre, statut, date_cloture FROM incidents
WHERE titre = 'Campagne d''intrusion DMZ corrélée';

SELECT * FROM fn_calculer_mttr('critique');
