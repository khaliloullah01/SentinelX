-- ============================================================
-- BLOC 2 : TYPES ENUM PERSONNALISÉS
-- ============================================================
-- Pourquoi des ENUM plutôt que VARCHAR + CHECK ?
-- Un type ENUM est stocké en 4 octets (entier), plus compact
-- qu'un VARCHAR. Il garantit aussi l'intégrité au niveau du
-- moteur, pas seulement au niveau de la contrainte CHECK.
-- Avantage supplémentaire : PostgreSQL détecte à la compilation
-- d'une fonction PL/pgSQL si on passe une valeur invalide.
-- ============================================================

-- Niveaux de sévérité (alertes) et priorité (incidents)
CREATE TYPE severite_enum AS ENUM (
    'faible',
    'moyenne',
    'haute',
    'critique'
);

-- Statut d'une alerte dans son cycle de vie
CREATE TYPE statut_alerte_enum AS ENUM (
    'nouvelle',
    'en_cours',
    'escaladee',
    'fermee',
    'faux_positif'
);

-- Statut d'un incident
CREATE TYPE statut_incident_enum AS ENUM (
    'ouvert',
    'en_cours',
    'resolu',
    'clos'
);

-- Statut d'une investigation
CREATE TYPE statut_investigation_enum AS ENUM (
    'ouverte',
    'en_cours',
    'cloturee'
);

-- Types de sources d'alerte
CREATE TYPE type_source_enum AS ENUM (
    'IDS',
    'SIEM',
    'firewall',
    'endpoint',
    'manuel'
);

-- Types d'actifs surveillés
CREATE TYPE type_actif_enum AS ENUM (
    'SERVEUR',
    'ROUTEUR',
    'POSTE',
    'FIREWALL',
    'IDS',
    'SWITCH',
    'APPLICATION'
);

-- Criticité d'un actif
CREATE TYPE criticite_enum AS ENUM (
    'faible',
    'moyenne',
    'haute',
    'critique'
);

-- Rôles métier des analystes dans le SOC
CREATE TYPE role_soc_enum AS ENUM (
    'admin',
    'analyste',
    'superviseur'
);

-- Types de rapports générés
CREATE TYPE type_rapport_enum AS ENUM (
    'journalier',
    'hebdo',
    'mensuel',
    'incident'
);

-- Résultat d'une action dans le journal d'audit
CREATE TYPE resultat_audit_enum AS ENUM (
    'succes',
    'echec',
    'interdit'
);

-- Opérations auditées
CREATE TYPE operation_audit_enum AS ENUM (
    'INSERT',
    'UPDATE',
    'DELETE',
    'LOGIN',
    'LOGOUT',
    'ACCESS_DENIED'
);

-- Rôles dans un incident ou une investigation
CREATE TYPE role_incident_enum AS ENUM (
    'lead',
    'support',
    'expert',
    'forensics',
    'observateur'
);