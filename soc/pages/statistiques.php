<?php
require_once __DIR__ . '/../lib/auth.php';
requireLogin();

$s = getSession();
$pdo = Connexion::getInstance();

$resume = $pdo->query("
    SELECT
        (SELECT COUNT(*) FROM analystes WHERE actif = TRUE) AS analystes_actifs,
        (SELECT COUNT(*) FROM actifs) AS actifs_surveilles,
        (SELECT COUNT(*) FROM alertes) AS total_alertes,
        (SELECT COUNT(*) FROM alertes WHERE statut NOT IN ('fermee','faux_positif')) AS alertes_actives,
        (SELECT COUNT(*) FROM incidents) AS total_incidents,
        (SELECT COUNT(*) FROM incidents WHERE statut NOT IN ('resolu','clos')) AS incidents_ouverts,
        (SELECT COUNT(*) FROM investigations) AS total_investigations,
        (SELECT COUNT(*) FROM journal_audit) AS entrees_audit
")->fetch();

$mttr = $pdo->query("SELECT * FROM fn_calculer_mttr()")->fetchAll();

$actifs = $pdo->query("
    SELECT
        ac.nom AS actif,
        ac.type_actif,
        ac.criticite,
        COUNT(a.id_alerte) AS nb_alertes,
        COUNT(DISTINCT ai.id_incident) AS nb_incidents_associes,
        COUNT(*) FILTER (WHERE a.severite = 'critique') AS alertes_critiques,
        COUNT(*) FILTER (WHERE a.severite = 'haute') AS alertes_hautes,
        COUNT(*) FILTER (WHERE a.severite = 'moyenne') AS alertes_moyennes,
        COUNT(*) FILTER (WHERE a.severite = 'faible') AS alertes_faibles
    FROM actifs ac
    LEFT JOIN alertes a ON a.actif_id = ac.id_actif
    LEFT JOIN alerte_incident ai ON ai.id_alerte = a.id_alerte
    GROUP BY ac.id_actif, ac.nom, ac.type_actif, ac.criticite
    ORDER BY nb_alertes DESC
")->fetchAll();

$fauxPositifs = $pdo->query("
    SELECT
        an.nom || ' ' || an.prenom AS analyste,
        an.role_soc,
        COUNT(a.id_alerte) AS total_alertes_traitees,
        COUNT(a.id_alerte) FILTER (WHERE a.statut = 'faux_positif') AS nb_faux_positifs,
        ROUND(
            COUNT(a.id_alerte) FILTER (WHERE a.statut = 'faux_positif')::NUMERIC
            / NULLIF(COUNT(a.id_alerte), 0) * 100,
            1
        ) AS taux_faux_positifs_pct
    FROM analystes an
    LEFT JOIN alertes a ON a.analyste_assigne_id = an.id_analyste
    WHERE an.actif = TRUE
    GROUP BY an.id_analyste, an.nom, an.prenom, an.role_soc
    ORDER BY taux_faux_positifs_pct DESC NULLS LAST
")->fetchAll();

$charge = $pdo->query("SELECT * FROM vue_charge_analystes")->fetchAll();
$incidentsSeverite = $pdo->query("SELECT * FROM vue_incidents_par_severite")->fetchAll();

$evolution = $pdo->query("
    SELECT
        DATE_TRUNC('day', date_creation)::DATE AS jour,
        COUNT(*) AS nb_alertes,
        COUNT(*) FILTER (WHERE severite = 'critique') AS critiques,
        COUNT(*) FILTER (WHERE severite = 'haute') AS hautes,
        COUNT(*) FILTER (WHERE severite = 'moyenne') AS moyennes,
        COUNT(*) FILTER (WHERE statut = 'faux_positif') AS faux_positifs
    FROM alertes
    WHERE date_creation >= NOW() - INTERVAL '30 days'
    GROUP BY DATE_TRUNC('day', date_creation)
    ORDER BY jour DESC
")->fetchAll();
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SentinelX - Statistiques</title>
    <link rel="stylesheet" href="/soc/public/style.css?v=sentinelx2">
</head>
<body>
<?php include __DIR__ . '/../lib/sidebar.php'; ?>

<main class="main">
    <header class="topbar">
        <div>
            <h2>Statistiques et reporting</h2>
            <div class="breadcrumb">Les 7 requetes statistiques attendues pour le sujet 13</div>
        </div>
        <div class="topbar-right">
            <span class="live-pill"><span class="live-dot"></span><span data-live-clock></span></span>
            <span class="badge-role <?= htmlspecialchars($s['role']) ?>"><?= htmlspecialchars($s['role']) ?></span>
        </div>
    </header>

    <section class="content">
        <div class="cards-grid">
            <article class="card-kpi blue"><div class="kpi-label">Alertes totales</div><div class="kpi-value"><?= (int) $resume['total_alertes'] ?></div><div class="kpi-sub"><?= (int) $resume['alertes_actives'] ?> actives</div></article>
            <article class="card-kpi orange"><div class="kpi-label">Incidents</div><div class="kpi-value"><?= (int) $resume['total_incidents'] ?></div><div class="kpi-sub"><?= (int) $resume['incidents_ouverts'] ?> ouverts</div></article>
            <article class="card-kpi green"><div class="kpi-label">Investigations</div><div class="kpi-value"><?= (int) $resume['total_investigations'] ?></div><div class="kpi-sub">Taches d'analyse</div></article>
            <article class="card-kpi blue"><div class="kpi-label">Audit</div><div class="kpi-value"><?= (int) $resume['entrees_audit'] ?></div><div class="kpi-sub">Actions tracees</div></article>
        </div>

        <div class="layout-2">
            <section class="panel">
                <div class="panel-header"><div><h3>STAT 1 - MTTR par priorite</h3><p>Fonction PostgreSQL `fn_calculer_mttr()`</p></div></div>
                <div class="table-wrap">
                    <?php if (empty($mttr)): ?>
                        <div class="empty-state"><strong>Aucun incident clos</strong>Le MTTR apparaitra apres cloture d'incidents.</div>
                    <?php else: ?>
                        <table><thead><tr><th>Priorite</th><th>Incidents clos</th><th>MTTR heures</th><th>MTTR jours</th></tr></thead><tbody>
                        <?php foreach ($mttr as $row): ?>
                            <tr><td><span class="badge badge-<?= htmlspecialchars($row['priorite']) ?>"><?= htmlspecialchars($row['priorite']) ?></span></td><td><?= (int) $row['nb_incidents_clos'] ?></td><td><?= htmlspecialchars($row['mttr_heures']) ?></td><td><?= htmlspecialchars($row['mttr_jours']) ?></td></tr>
                        <?php endforeach; ?>
                        </tbody></table>
                    <?php endif; ?>
                </div>
            </section>

            <section class="panel">
                <div class="panel-header"><div><h3>STAT 4 - Charge analystes</h3><p>Vue `vue_charge_analystes`</p></div></div>
                <div class="panel-body stat-bars">
                    <?php foreach ($charge as $c): ?>
                        <?php $width = min(100, max(6, ((int) $c['charge_totale']) * 18)); ?>
                        <div class="bar-row"><div class="bar-label"><span><?= htmlspecialchars($c['analyste']) ?></span><span><?= (int) $c['charge_totale'] ?></span></div><div class="bar-track"><span class="bar-fill" style="width:<?= $width ?>%"></span></div></div>
                    <?php endforeach; ?>
                </div>
            </section>
        </div>

        <section class="panel">
            <div class="panel-header">
                <div><h3>STAT 2 - Actifs les plus cibles</h3><p>Agregations sur actifs, alertes et incidents correles</p></div>
                <input type="search" class="form-control search-input" placeholder="Rechercher..." data-table-search="#actifs-table">
            </div>
            <div class="table-wrap" id="actifs-table">
                <table><thead><tr><th>Actif</th><th>Type</th><th>Criticite</th><th>Alertes</th><th>Incidents</th><th>Critiques</th><th>Hautes</th><th>Moyennes</th><th>Faibles</th></tr></thead><tbody>
                <?php foreach ($actifs as $a): ?>
                    <tr><td><?= htmlspecialchars($a['actif']) ?></td><td><?= htmlspecialchars($a['type_actif']) ?></td><td><span class="badge badge-<?= htmlspecialchars($a['criticite']) ?>"><?= htmlspecialchars($a['criticite']) ?></span></td><td><?= (int) $a['nb_alertes'] ?></td><td><?= (int) $a['nb_incidents_associes'] ?></td><td><?= (int) $a['alertes_critiques'] ?></td><td><?= (int) $a['alertes_hautes'] ?></td><td><?= (int) $a['alertes_moyennes'] ?></td><td><?= (int) $a['alertes_faibles'] ?></td></tr>
                <?php endforeach; ?>
                </tbody></table>
            </div>
        </section>

        <div class="layout-2">
            <section class="panel">
                <div class="panel-header"><div><h3>STAT 3 - Faux positifs par analyste</h3><p>Taux calcule avec FILTER et NULLIF</p></div></div>
                <div class="table-wrap"><table><thead><tr><th>Analyste</th><th>Role</th><th>Traitees</th><th>Faux positifs</th><th>Taux</th></tr></thead><tbody>
                <?php foreach ($fauxPositifs as $fp): ?>
                    <tr><td><?= htmlspecialchars($fp['analyste']) ?></td><td><?= htmlspecialchars($fp['role_soc']) ?></td><td><?= (int) $fp['total_alertes_traitees'] ?></td><td><?= (int) $fp['nb_faux_positifs'] ?></td><td><?= $fp['taux_faux_positifs_pct'] !== null ? htmlspecialchars($fp['taux_faux_positifs_pct']) . '%' : '-' ?></td></tr>
                <?php endforeach; ?>
                </tbody></table></div>
            </section>

            <section class="panel">
                <div class="panel-header"><div><h3>STAT 5 - Incidents par severite</h3><p>Vue `vue_incidents_par_severite`</p></div></div>
                <div class="table-wrap"><table><thead><tr><th>Priorite</th><th>Total</th><th>Ouverts</th><th>Clos</th><th>Alertes</th></tr></thead><tbody>
                <?php foreach ($incidentsSeverite as $i): ?>
                    <tr><td><span class="badge badge-<?= htmlspecialchars($i['priorite']) ?>"><?= htmlspecialchars($i['priorite']) ?></span></td><td><?= (int) $i['total_incidents'] ?></td><td><?= (int) $i['incidents_ouverts'] ?></td><td><?= (int) $i['incidents_clos'] ?></td><td><?= (int) $i['alertes_correlees'] ?></td></tr>
                <?php endforeach; ?>
                </tbody></table></div>
            </section>
        </div>

        <section class="panel">
            <div class="panel-header"><div><h3>STAT 6 - Evolution des alertes sur 30 jours</h3><p>Utilisation de DATE_TRUNC pour le reporting temporel</p></div></div>
            <div class="table-wrap"><table><thead><tr><th>Jour</th><th>Total</th><th>Critiques</th><th>Hautes</th><th>Moyennes</th><th>Faux positifs</th></tr></thead><tbody>
            <?php foreach ($evolution as $e): ?>
                <tr><td><?= date('d/m/Y', strtotime($e['jour'])) ?></td><td><?= (int) $e['nb_alertes'] ?></td><td><?= (int) $e['critiques'] ?></td><td><?= (int) $e['hautes'] ?></td><td><?= (int) $e['moyennes'] ?></td><td><?= (int) $e['faux_positifs'] ?></td></tr>
            <?php endforeach; ?>
            </tbody></table></div>
        </section>
    </section>
</main>
<script src="/soc/public/app.js?v=dynamic1"></script>
</body>
</html>
