# Examen BDD Avancé — Sujet 13 : Centre Opérationnel de Sécurité (SOC)

## L3 TDSI — Module Bases de Données Avancées — Dr. Aminata Ngom

Plateforme SentinelX : gestion des alertes de sécurité, des incidents et des
analystes d'un SOC, avec suivi des investigations et statistiques.
L'ensemble de la logique métier (intégrité, corrélation, sécurité, audit)
est portée par PostgreSQL — l'interface PHP n'est qu'un client passif.

## Stack technique

- PostgreSQL 16.14
- pgAdmin 4
- PHP 8.3 + PDO (pdo_pgsql, pattern Singleton)
- HTML5 / CSS3 / JavaScript natif (sans framework)
- Git / GitHub

## Structure du projet

```
sql/
├── etape3_DDL/
│   ├── Bloc 1 — Extension UUID.sql
│   ├── Bloc 2 — Types ENUM.sql
│   ├── Bloc 3 — Tables sans dépendances.sql
│   ├── Bloc 4 — Tables avec FK.sql
│   ├── Bloc 5 — Tables-max.sql              (tables N:N)
│   └── Bloc 6 — Index.sql
│
├── etape4_vues_fonctions_triggers/
│   ├── 04A_vues.sql
│   ├── 04B_fonctions_procedures.sql
│   └── 04C_triggers.sql
│
├── etape5_transactions/
│   ├── 05_donnees_test.sql
│   ├── 05A_transaction1_creation_incident.sql
│   ├── 05B_transaction2_reassignation_bloquee.sql
│   └── 05C_transaction3_cloture_bloquee.sql
│
├── etape6_roles_privileges/
│   └── 06_roles_privileges_rls.sql
│
├── etape7_audit/
│   └── 07_audit_tracabilite.sql
│
├── etape8_reporting/
│   └── 08_reporting_statistiques.sql
│
└── etape10_tests/
    ├── Bloc1_transaction_reussie.sql
    ├── Bloc2_echec_metier_rollback.sql
    ├── Bloc3_echec_cascade_rollback.sql
    ├── Bloc4_row_level_security.sql
    ├── Bloc5_refus_de_privilege.sql
    └── Bloc6_cycle_complet_reussi.sql

app/                                          (interface SentinelX)
├── config/
│   └── connexion.php                         (Singleton PDO + activerRLS())
├── lib/
│   ├── auth.php                              (sessions, rôles, RLS)
│   └── sidebar.php
├── pages/
│   ├── login.php
│   ├── logout.php
│   ├── dashboard.php
│   ├── alertes.php
│   ├── incidents.php
│   ├── audit.php                             (accès réservé au rôle admin)
│   └── statistiques.php
└── public/
    ├── style.css
    └── app.js

docs/
├── Justification_MCD_SOC.docx
├── Stack_Technique_Projet_SOC.docx
├── Etape4_Complete_SOC.docx
├── Etape5_Transactions_SOC.docx
├── Etape6_Roles_RLS_SOC.docx
├── Etape7_Audit_Tracabilite_SOC.docx
├── Etape8_Reporting_Stats_SOC.docx
├── Scenario_Test_Bout_en_Bout.docx
├── Etape10_Tests_Rapport_Soutenance_SOC.docx
└── Rapport_Projet_SOC_Sujet13.pdf            (rapport final complet)
```

## Ordre d'exécution des scripts SQL

1. `etape3_DDL/` — Blocs 1 à 6, dans l'ordre (extension → ENUM → tables sans
   dépendances → tables avec FK → tables N:N → index)
2. `etape4_vues_fonctions_triggers/04A_vues.sql`
3. `etape4_vues_fonctions_triggers/04B_fonctions_procedures.sql`
4. `etape4_vues_fonctions_triggers/04C_triggers.sql`
5. `etape5_transactions/05_donnees_test.sql`
6. `etape5_transactions/05A`, `05B`, `05C` (transactions complexes)
7. `etape6_roles_privileges/06_roles_privileges_rls.sql`
8. `etape7_audit/07_audit_tracabilite.sql`
9. `etape8_reporting/08_reporting_statistiques.sql`
10. `etape10_tests/Bloc1` à `Bloc6` — scénario de test de bout en bout, à
    exécuter en une seule session pgAdmin (voir `docs/Scenario_Test_Bout_en_Bout.docx`
    pour le détail de chaque cas et les résultats attendus)

## Mécanismes PostgreSQL avancés implémentés

| Exigence de l'énoncé | Réalisé |
|---|---|
| Vues SQL | 3 — `vue_alertes_actives`, `vue_charge_analystes`, `vue_incidents_par_severite` (+ `vue_journal_audit` à l'étape 7) |
| Fonctions / procédures PL/pgSQL | 3 — `fn_escalader_alerte`, `fn_calculer_mttr`, `proc_cloturer_incident` |
| Triggers | 3 — audit générique (`trg_audit_*`), `trg_bloquer_cloture`, `trg_verifier_habilitation` |
| Transactions complexes | 3 scénarios avec BEGIN / SAVEPOINT / COMMIT / ROLLBACK |
| Rôles PostgreSQL | 3 — `role_analyste_n1`, `role_analyste_senior`, `role_rssi` |
| Row-Level Security | Activée sur `alertes`, filtrage via `fn_current_analyste_id()` |
| Audit et traçabilité | `journal_audit` en JSONB (avant/après), alimenté uniquement par triggers |
| Statistiques / rapports | 7 requêtes d'agrégation (MTTR, top actifs, faux positifs, charge, etc.) |
| Interface web | SentinelX — PHP/PDO, aucune logique métier côté application |

## Documentation

Le détail de chaque étape (choix de conception, difficultés rencontrées et
solutions, résultats obtenus) est documenté dans `docs/`. Le rapport final
(`Rapport_Projet_SOC_Sujet13.pdf`) consolide l'ensemble du projet en 13
sections + annexe, pour la remise et la soutenance.