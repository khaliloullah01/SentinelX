-- ============================================================
-- DONNÉES DE TEST — À exécuter EN PREMIER, une seule fois
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================
-- Ce fichier insère les données nécessaires pour tester
-- les 3 transactions complexes de l'étape 5.
-- Exécuter ce fichier AVANT les fichiers 05A, 05B, 05C.
-- ============================================================


-- ────────────────────────────────────────────────────────────
-- 4 analystes avec différents niveaux d'habilitation
-- ────────────────────────────────────────────────────────────

INSERT INTO analystes (email, nom, prenom, role_soc, niveau_habilitation, mot_de_passe_hash, actif)
VALUES
    ('amadou.diop@soc.local',  'Diop',   'Amadou', 'analyste',    1, '$2y$10$placeholder1', TRUE),
    ('fatou.ndiaye@soc.local', 'Ndiaye', 'Fatou',  'analyste',    2, '$2y$10$placeholder2', TRUE),
    ('moussa.fall@soc.local',  'Fall',   'Moussa', 'superviseur', 2, '$2y$10$placeholder3', TRUE),
    ('aida.sow@soc.local',     'Sow',    'Aida',   'admin',       3, '$2y$10$placeholder4', TRUE);


-- ────────────────────────────────────────────────────────────
-- 3 actifs surveillés
-- ────────────────────────────────────────────────────────────

INSERT INTO actifs (nom, type_actif, adresse_ip, criticite, proprietaire)
VALUES
    ('SRV-WEB-01', 'SERVEUR',  '10.0.1.10', 'critique', 'Service IT'),
    ('FW-DMZ-01',  'FIREWALL', '10.0.0.1',  'haute',    'Service Réseau'),
    ('PC-RH-042',  'POSTE',    '10.0.5.42', 'faible',   'Service RH');


-- ────────────────────────────────────────────────────────────
-- 2 sources d'alerte
-- ────────────────────────────────────────────────────────────

INSERT INTO sources_alerte (nom_source, type_source, ip_source, description)
VALUES
    ('Snort IDS DMZ',      'IDS',      '10.0.0.5', 'Sonde de détection d intrusion en zone DMZ'),
    ('Palo Alto Firewall', 'firewall', '10.0.0.1', 'Firewall périmétrique');


-- ────────────────────────────────────────────────────────────
-- 2 catégories de menace
-- ────────────────────────────────────────────────────────────

INSERT INTO categories (libelle, description)
VALUES
    ('Intrusion', 'Tentative d accès non autorisé à un système'),
    ('Malware',   'Logiciel malveillant détecté');


-- ────────────────────────────────────────────────────────────
-- 3 alertes liées aux données ci-dessus
-- ────────────────────────────────────────────────────────────

INSERT INTO alertes (titre, description, severite, statut, source_id, actif_id, categorie_id, analyste_assigne_id)
SELECT
    'Tentative intrusion SSH répétée',
    'Multiples échecs de connexion SSH depuis IP externe',
    'critique', 'nouvelle',
    s.id_source, a.id_actif, c.id_categorie, NULL
FROM sources_alerte s, actifs a, categories c
WHERE s.nom_source = 'Snort IDS DMZ'
  AND a.nom        = 'SRV-WEB-01'
  AND c.libelle    = 'Intrusion';

INSERT INTO alertes (titre, description, severite, statut, source_id, actif_id, categorie_id, analyste_assigne_id)
SELECT
    'Trafic suspect détecté sur le firewall',
    'Pic de trafic anormal en provenance d une IP non répertoriée',
    'haute', 'nouvelle',
    s.id_source, a.id_actif, c.id_categorie, an.id_analyste
FROM sources_alerte s, actifs a, categories c, analystes an
WHERE s.nom_source = 'Palo Alto Firewall'
  AND a.nom        = 'FW-DMZ-01'
  AND c.libelle    = 'Intrusion'
  AND an.email     = 'fatou.ndiaye@soc.local';

INSERT INTO alertes (titre, description, severite, statut, source_id, actif_id, categorie_id, analyste_assigne_id)
SELECT
    'Signature malware détectée',
    'Fichier suspect identifié sur poste utilisateur',
    'moyenne', 'nouvelle',
    s.id_source, a.id_actif, c.id_categorie, an.id_analyste
FROM sources_alerte s, actifs a, categories c, analystes an
WHERE s.nom_source = 'Snort IDS DMZ'
  AND a.nom        = 'PC-RH-042'
  AND c.libelle    = 'Malware'
  AND an.email     = 'amadou.diop@soc.local';


-- ────────────────────────────────────────────────────────────
-- VÉRIFICATION FINALE — doit afficher 4 / 3 / 2 / 2 / 3
-- ────────────────────────────────────────────────────────────

SELECT 'analystes'      AS table_nom, COUNT(*) FROM analystes
UNION ALL
SELECT 'actifs',         COUNT(*) FROM actifs
UNION ALL
SELECT 'sources_alerte', COUNT(*) FROM sources_alerte
UNION ALL
SELECT 'categories',     COUNT(*) FROM categories
UNION ALL
SELECT 'alertes',        COUNT(*) FROM alertes;

-- ✓ Résultat attendu :
--   analystes      | 4
--   actifs         | 3
--   sources_alerte | 2
--   categories     | 2
--   alertes        | 3
