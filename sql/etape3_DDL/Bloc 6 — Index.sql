-- ============================================================
-- BLOC 6 : INDEX
-- Pourquoi des index ?
-- PostgreSQL crée automatiquement un index sur chaque PK et UK.
-- On ajoute des index manuellement sur :
-- 1. Les colonnes FK (jointures fréquentes)
-- 2. Les colonnes de filtrage fréquent (statut, severite, dates)
-- ============================================================

-- Index sur les FK de ALERTES
CREATE INDEX idx_alertes_source_id         ON alertes(source_id);
CREATE INDEX idx_alertes_actif_id          ON alertes(actif_id);
CREATE INDEX idx_alertes_categorie_id      ON alertes(categorie_id);
CREATE INDEX idx_alertes_analyste_assigne  ON alertes(analyste_assigne_id);

-- Index sur les colonnes de filtrage fréquent dans ALERTES
CREATE INDEX idx_alertes_statut            ON alertes(statut);
CREATE INDEX idx_alertes_severite          ON alertes(severite);
CREATE INDEX idx_alertes_date_creation     ON alertes(date_creation DESC);

-- Index sur les FK et filtres de INCIDENTS
CREATE INDEX idx_incidents_statut          ON incidents(statut);
CREATE INDEX idx_incidents_priorite        ON incidents(priorite);
CREATE INDEX idx_incidents_date_ouverture  ON incidents(date_ouverture DESC);

-- Index sur les FK de INVESTIGATIONS
CREATE INDEX idx_investigations_incident   ON investigations(id_incident);
CREATE INDEX idx_investigations_analyste   ON investigations(id_analyste);
CREATE INDEX idx_investigations_statut     ON investigations(statut);

-- Index sur JOURNAL_AUDIT — requêtes de consultation fréquentes
CREATE INDEX idx_audit_analyste            ON journal_audit(id_analyste);
CREATE INDEX idx_audit_ressource           ON journal_audit(ressource);
CREATE INDEX idx_audit_date_action         ON journal_audit(date_action DESC);
CREATE INDEX idx_audit_operation           ON journal_audit(operation);

-- Index sur RAPPORTS
CREATE INDEX idx_rapports_analyste         ON rapports(id_analyste);
CREATE INDEX idx_rapports_incident         ON rapports(id_incident);
CREATE INDEX idx_rapports_type             ON rapports(type_rapport);

-- Index sur les tables N:N (FK côté droit non couverte par la PK composite)
-- La PK (id_analyste, id_alerte) couvre les recherches par analyste.
-- On ajoute un index par id_alerte pour les recherches inverses.
CREATE INDEX idx_traitement_alerte         ON traitement_alerte(id_alerte);
CREATE INDEX idx_alerte_incident_incident  ON alerte_incident(id_incident);
CREATE INDEX idx_assignation_incident      ON assignation(id_incident);