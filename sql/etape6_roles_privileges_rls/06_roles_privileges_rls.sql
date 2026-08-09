-- ============================================================
-- ÉTAPE 6 — RÔLES, PRIVILÈGES ET ROW-LEVEL SECURITY
-- Projet SOC — Sujet 13 — L3 TDSI
-- ============================================================
-- Ordre d'exécution :
-- 6A : Création des rôles et utilisateurs
-- 6B : GRANT / REVOKE par rôle
-- 6C : Row-Level Security (RLS)
-- 6D : Tests de validation
-- ============================================================


-- ============================================================
-- ÉTAPE 6A : CRÉATION DES RÔLES ET UTILISATEURS
-- ============================================================

-- ── Rôle 1 : Analyste N1 (junior) ──
CREATE ROLE role_analyste_n1
    NOLOGIN
    NOINHERIT;

-- ── Rôle 2 : Analyste Senior (confirmé) ──
CREATE ROLE role_analyste_senior
    NOLOGIN
    NOINHERIT;

-- ── Rôle 3 : RSSI (Responsable Sécurité SI) ──
CREATE ROLE role_rssi
    NOLOGIN
    NOINHERIT;

-- ── Utilisateurs avec LOGIN ──
CREATE ROLE amadou_diop
    LOGIN PASSWORD 'N1@Soc2026!'
    IN ROLE role_analyste_n1;

CREATE ROLE fatou_ndiaye
    LOGIN PASSWORD 'Senior@Soc2026!'
    IN ROLE role_analyste_senior;

CREATE ROLE aida_sow
    LOGIN PASSWORD 'Rssi@Soc2026!'
    IN ROLE role_rssi;

-- Vérification
SELECT rolname, rolcanlogin, rolsuper
FROM pg_roles
WHERE rolname IN (
    'role_analyste_n1','role_analyste_senior','role_rssi',
    'amadou_diop','fatou_ndiaye','aida_sow'
)
ORDER BY rolcanlogin, rolname;
-- ✓ Résultat attendu : 6 lignes
--   3 rôles groupe (rolcanlogin = false)
--   3 utilisateurs (rolcanlogin = true)


-- ============================================================
-- ÉTAPE 6B : GRANT / REVOKE PAR RÔLE
-- Principe du moindre privilège
-- ============================================================

-- ── Droits sur le schéma (obligatoire pour accéder aux tables) ──
GRANT USAGE ON SCHEMA public TO role_analyste_n1;
GRANT USAGE ON SCHEMA public TO role_analyste_senior;
GRANT USAGE ON SCHEMA public TO role_rssi;


-- ── role_analyste_n1 : droits minimaux ──
GRANT SELECT ON alertes TO role_analyste_n1;
GRANT SELECT, INSERT, UPDATE ON traitement_alerte TO role_analyste_n1;
GRANT SELECT ON vue_alertes_actives TO role_analyste_n1;
GRANT SELECT ON actifs TO role_analyste_n1;
GRANT SELECT ON sources_alerte TO role_analyste_n1;
GRANT SELECT ON categories TO role_analyste_n1;
-- PAS accès aux incidents, investigations, audit, rapports


-- ── role_analyste_senior : droits étendus ──
-- Héritage des droits N1
GRANT role_analyste_n1 TO role_analyste_senior;
-- Droits supplémentaires directs (NOINHERIT oblige à les redéfinir)
GRANT SELECT ON alertes TO role_analyste_senior;
GRANT UPDATE ON alertes TO role_analyste_senior;
GRANT SELECT, INSERT, UPDATE ON incidents TO role_analyste_senior;
GRANT SELECT, INSERT ON alerte_incident TO role_analyste_senior;
GRANT SELECT, INSERT ON assignation TO role_analyste_senior;
GRANT SELECT, INSERT, UPDATE ON investigations TO role_analyste_senior;
GRANT SELECT, INSERT ON rapports TO role_analyste_senior;
GRANT SELECT ON vue_charge_analystes TO role_analyste_senior;
GRANT SELECT ON vue_incidents_par_severite TO role_analyste_senior;
GRANT EXECUTE ON FUNCTION fn_escalader_alerte TO role_analyste_senior;
GRANT EXECUTE ON FUNCTION fn_calculer_mttr TO role_analyste_senior;
GRANT EXECUTE ON PROCEDURE proc_cloturer_incident TO role_analyste_senior;


-- ── role_rssi : accès complet ──
GRANT role_analyste_senior TO role_rssi;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO role_rssi;
GRANT SELECT ON journal_audit TO role_rssi;
GRANT SELECT, INSERT, UPDATE ON analystes TO role_rssi;
GRANT SELECT ON alertes TO role_rssi;
GRANT UPDATE ON alertes TO role_rssi;
GRANT EXECUTE ON FUNCTION fn_calculer_mttr TO role_rssi;
-- PAS de DELETE sur les données opérationnelles (séparation des pouvoirs)

-- Vérification des privilèges
SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee IN ('role_analyste_n1','role_analyste_senior','role_rssi')
ORDER BY grantee, table_name;
-- ✓ Résultat attendu : 40 lignes de privilèges répartis entre les 3 rôles


-- ============================================================
-- ÉTAPE 6C : ROW-LEVEL SECURITY (RLS)
-- ============================================================

-- Activer la RLS sur la table alertes
ALTER TABLE alertes ENABLE ROW LEVEL SECURITY;

-- ── Fonction SECURITY DEFINER pour identifier l'analyste connecté ──
-- Utilise une variable de session (app.analyste_id) définie par PHP
-- SECURITY DEFINER = s'exécute avec les droits de postgres (créateur)
-- SET search_path = public évite les attaques de substitution de schéma

CREATE OR REPLACE FUNCTION fn_current_analyste_id()
RETURNS UUID
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
    SELECT current_setting('app.analyste_id', true)::UUID;
$$;

-- ── Politique 1 : N1 ne voit que ses alertes assignées ──
CREATE POLICY politique_n1_ses_alertes
ON alertes
FOR ALL
TO role_analyste_n1
USING (
    analyste_assigne_id = fn_current_analyste_id()
);

-- ── Politique 2 : Senior voit toutes les alertes ──
CREATE POLICY politique_senior_toutes_alertes
ON alertes
FOR ALL
TO role_analyste_senior
USING (TRUE);

-- ── Politique 3 : RSSI voit toutes les alertes ──
CREATE POLICY politique_rssi_toutes_alertes
ON alertes
FOR ALL
TO role_rssi
USING (TRUE);

-- Vérification des politiques RLS
SELECT policyname, roles, cmd, qual
FROM pg_policies
WHERE tablename = 'alertes';
-- ✓ Résultat attendu : 3 politiques
--   politique_n1_ses_alertes    → {role_analyste_n1}  → filtre par UUID
--   politique_senior_toutes_alertes → {role_analyste_seni...} → true
--   politique_rssi_toutes_alertes   → {role_rssi}         → true


-- ============================================================
-- ÉTAPE 6D : TESTS DE VALIDATION
-- Exécuter chaque bloc séparément (F5 sur chaque)
-- ============================================================

-- ── TEST N1 : amadou_diop ne voit qu'une alerte ──

-- Étape 1 : Simuler la connexion (PHP fait ceci automatiquement)
SELECT set_config('app.analyste_id',
    (SELECT id_analyste::text FROM analystes
     WHERE email = 'amadou.diop@soc.local'),
    false);
-- ✓ Résultat attendu : l'UUID d'Amadou Diop

-- Étape 2 : Basculer vers le rôle N1
-- SET ROLE amadou_diop;

-- Étape 3 : Vérifier le filtre RLS (exécuter séparément après SET ROLE)
-- SELECT titre, severite, statut FROM alertes;
-- ✓ Résultat attendu : 1 ligne — Signature malware détectée (moyenne)

-- Étape 4 : Vérifier le refus d'accès à journal_audit
-- SELECT * FROM journal_audit;
-- ✓ Résultat attendu : ERROR: permission denied for table journal_audit

-- Étape 5 : Vérifier le refus de création d'incident
-- INSERT INTO incidents (titre, priorite, statut) VALUES ('Test', 'faible', 'ouvert');
-- ✓ Résultat attendu : ERROR: permission denied for table incidents

-- Étape 6 : Revenir au superutilisateur
-- RESET ROLE;


-- ── TEST SENIOR : fatou_ndiaye voit toutes les alertes ──

-- SET ROLE fatou_ndiaye;
-- SELECT titre, severite, statut FROM alertes;
-- ✓ Résultat attendu : 3 alertes visibles (pas de filtre RLS)

-- SELECT * FROM journal_audit;
-- ✓ Résultat attendu : ERROR: permission denied for table journal_audit

-- RESET ROLE;


-- ── TEST RSSI : aida_sow voit tout y compris l'audit ──

-- SET ROLE aida_sow;
-- SELECT titre, severite, statut FROM alertes;
-- ✓ Résultat attendu : 3 alertes visibles

-- SELECT action, ressource, operation, date_action
-- FROM journal_audit ORDER BY date_action DESC LIMIT 5;
-- ✓ Résultat attendu : entrées d'audit visibles

-- DELETE FROM incidents WHERE titre = 'Campagne d''intrusion DMZ corrélée';
-- ✓ Résultat attendu : ERROR: permission denied for table incidents

-- RESET ROLE;
