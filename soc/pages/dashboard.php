<?php
require_once __DIR__ . '/../lib/auth.php';
requireLogin();

$s = getSession();
$pdo = Connexion::getInstance();

$kpis = $pdo->query("
    SELECT
        (SELECT COUNT(*) FROM analystes WHERE actif = TRUE) AS analystes_actifs,
        (SELECT COUNT(*) FROM actifs) AS actifs_surveilles,
        (SELECT COUNT(*) FROM alertes WHERE statut NOT IN ('fermee','faux_positif')) AS alertes_actives,
        (SELECT COUNT(*) FROM incidents WHERE statut NOT IN ('resolu','clos')) AS incidents_ouverts,
        (SELECT COUNT(*) FROM journal_audit) AS entrees_audit
")->fetch();

$alertes = $pdo->query("SELECT * FROM vue_alertes_actives LIMIT 8")->fetchAll();
$charge = $pdo->query("SELECT * FROM vue_charge_analystes LIMIT 6")->fetchAll();
$severites = $pdo->query("SELECT * FROM vue_incidents_par_severite")->fetchAll();
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SentinelX - Dashboard</title>
    <link rel="stylesheet" href="/soc/public/style.css?v=sentinelx2">
</head>
<body>
<?php include __DIR__ . '/../lib/sidebar.php'; ?>

<main class="main">
    <header class="topbar">
        <div>
            <h2>Tableau de bord</h2>
            <div class="breadcrumb">Vue operationnelle du SOC, alimentee par PostgreSQL</div>
        </div>
        <div class="topbar-right">
            <span class="live-pill"><span class="live-dot"></span><span data-live-clock></span></span>
            <span class="badge-role <?= htmlspecialchars($s['role']) ?>"><?= htmlspecialchars($s['role']) ?></span>
            <span class="muted"><?= htmlspecialchars($s['prenom'] . ' ' . $s['nom']) ?></span>
        </div>
    </header>

    <section class="content">
        <div class="cards-grid">
            <article class="card-kpi blue">
                <div class="kpi-label">Analystes actifs</div>
                <div class="kpi-value"><?= (int) $kpis['analystes_actifs'] ?></div>
                <div class="kpi-sub">Equipe SOC disponible</div>
            </article>
            <article class="card-kpi orange">
                <div class="kpi-label">Alertes actives</div>
                <div class="kpi-value"><?= (int) $kpis['alertes_actives'] ?></div>
                <div class="kpi-sub">Hors fermees et faux positifs</div>
            </article>
            <article class="card-kpi red">
                <div class="kpi-label">Incidents ouverts</div>
                <div class="kpi-value"><?= (int) $kpis['incidents_ouverts'] ?></div>
                <div class="kpi-sub">A suivre en priorite</div>
            </article>
            <article class="card-kpi green">
                <div class="kpi-label">Actifs surveilles</div>
                <div class="kpi-value"><?= (int) $kpis['actifs_surveilles'] ?></div>
                <div class="kpi-sub"><?= (int) $kpis['entrees_audit'] ?> actions auditees</div>
            </article>
        </div>

        <div class="layout-2">
            <section class="panel">
                <div class="panel-header">
                    <div>
                        <h3>Alertes prioritaires</h3>
                        <p>Vue `vue_alertes_actives`, filtree par RLS</p>
                    </div>
                    <a href="/soc/pages/alertes.php" class="btn btn-ghost btn-sm">Voir alertes</a>
                </div>
                <div class="table-wrap">
                    <?php if (empty($alertes)): ?>
                        <div class="empty-state">
                            <strong>Aucune alerte active</strong>
                            Le SOC est calme pour ce profil.
                        </div>
                    <?php else: ?>
                        <table>
                            <thead>
                                <tr>
                                    <th>Titre</th>
                                    <th>Severite</th>
                                    <th>Actif</th>
                                    <th>Source</th>
                                    <th>Statut</th>
                                </tr>
                            </thead>
                            <tbody>
                            <?php foreach ($alertes as $a): ?>
                                <tr>
                                    <td><?= htmlspecialchars($a['alerte_titre']) ?></td>
                                    <td><span class="badge badge-<?= htmlspecialchars($a['severite']) ?>"><?= htmlspecialchars($a['severite']) ?></span></td>
                                    <td><?= htmlspecialchars($a['actif_nom']) ?></td>
                                    <td><?= htmlspecialchars($a['nom_source']) ?></td>
                                    <td><span class="badge badge-<?= htmlspecialchars($a['statut']) ?>"><?= htmlspecialchars($a['statut']) ?></span></td>
                                </tr>
                            <?php endforeach; ?>
                            </tbody>
                        </table>
                    <?php endif; ?>
                </div>
            </section>

            <aside class="panel">
                <div class="panel-header">
                    <div>
                        <h3>Charge analystes</h3>
                        <p>Alertes + incidents actifs</p>
                    </div>
                </div>
                <div class="panel-body">
                    <div class="stat-bars">
                        <?php foreach ($charge as $c): ?>
                            <?php $width = min(100, max(6, ((int) $c['charge_totale']) * 18)); ?>
                            <div class="bar-row">
                                <div class="bar-label">
                                    <span><?= htmlspecialchars($c['analyste']) ?></span>
                                    <span><?= (int) $c['charge_totale'] ?></span>
                                </div>
                                <div class="bar-track"><span class="bar-fill" style="width: <?= $width ?>%"></span></div>
                            </div>
                        <?php endforeach; ?>
                    </div>
                </div>
            </aside>
        </div>

        <section class="panel">
            <div class="panel-header">
                <div>
                    <h3>Incidents par priorite</h3>
                    <p>Statistiques issues de `vue_incidents_par_severite`</p>
                </div>
            </div>
            <div class="table-wrap">
                <table>
                    <thead>
                        <tr>
                            <th>Priorite</th>
                            <th>Total</th>
                            <th>Ouverts</th>
                            <th>En cours</th>
                            <th>Resolus</th>
                            <th>Clos</th>
                            <th>MTTR moyen</th>
                        </tr>
                    </thead>
                    <tbody>
                    <?php foreach ($severites as $row): ?>
                        <tr>
                            <td><span class="badge badge-<?= htmlspecialchars($row['priorite']) ?>"><?= htmlspecialchars($row['priorite']) ?></span></td>
                            <td><?= (int) $row['total_incidents'] ?></td>
                            <td><?= (int) $row['incidents_ouverts'] ?></td>
                            <td><?= (int) $row['incidents_en_cours'] ?></td>
                            <td><?= (int) $row['incidents_resolus'] ?></td>
                            <td><?= (int) $row['incidents_clos'] ?></td>
                            <td><?= $row['mttr_moyen_heures'] !== null ? htmlspecialchars($row['mttr_moyen_heures']) . ' h' : '-' ?></td>
                        </tr>
                    <?php endforeach; ?>
                    </tbody>
                </table>
            </div>
        </section>
    </section>
</main>
<script src="/soc/public/app.js?v=dynamic1"></script>
</body>
</html>
