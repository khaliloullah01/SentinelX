-- ============================================================
-- BLOC 4 — ROW-LEVEL SECURITY (RLS)
-- Mécanisme démontré : POLICY + fn_current_analyste_id()
-- ============================================================

-- Test N1 : amadou_diop ne doit voir QUE ses propres alertes
SELECT set_config('app.analyste_id',
    (SELECT id_analyste::text FROM analystes WHERE email = 'amadou.diop@soc.local'),
    false);

SET ROLE amadou_diop;

SELECT titre, severite, statut FROM alertes;
-- ✓ Attendu : 1 seule ligne (celle assignée à Amadou)

RESET ROLE;


-- Test Senior : fatou_ndiaye voit TOUTES les alertes
SELECT set_config('app.analyste_id',
    (SELECT id_analyste::text FROM analystes WHERE email = 'fatou.ndiaye@soc.local'),
    false);

SET ROLE fatou_ndiaye;

SELECT titre, severite, statut FROM alertes;
-- ✓ Attendu : 3 lignes (aucun filtre RLS pour le rôle senior)

RESET ROLE;
