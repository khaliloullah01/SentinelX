<?php
require_once __DIR__ . '/../lib/auth.php';
requireLogin();

$s = getSession();
$pdo = Connexion::getInstance();
$isAdmin = $s['role'] === 'admin';
$erreur = '';
$audit = [];
$stats = ['total' => 0, 'succes' => 0, 'echec' => 0, 'interdit' => 0];

if ($isAdmin) {
    $filtreRessource = $_GET['ressource'] ?? '';
    $filtreOperation = $_GET['operation'] ?? '';
    $where = [];
    $params = [];

    if ($filtreRessource !== '') {
        $where[] = 'ressource = :ressource';
        $params[':ressource'] = $filtreRessource;
    }

    if ($filtreOperation !== '') {
        $where[] = 'operation = :operation';
        $params[':operation'] = $filtreOperation;
    }

    try {
        $stats = $pdo->query("
            SELECT
                COUNT(*) AS total,
                COUNT(*) FILTER (WHERE resultat = 'succes') AS succes,
                COUNT(*) FILTER (WHERE resultat = 'echec') AS echec,
                COUNT(*) FILTER (WHERE resultat = 'interdit') AS interdit
            FROM journal_audit
        ")->fetch();

        $sql = 'SELECT * FROM vue_journal_audit';
        if ($where) {
            $sql .= ' WHERE ' . implode(' AND ', $where);
        }
        $sql .= ' ORDER BY date_action DESC LIMIT 100';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $audit = $stmt->fetchAll();
    } catch (PDOException $e) {
        $erreur = $e->getMessage();
    }
}
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SentinelX - Audit</title>
    <link rel="stylesheet" href="/soc/public/style.css?v=sentinelx2">
</head>
<body>
<?php include __DIR__ . '/../lib/sidebar.php'; ?>

<main class="main">
    <header class="topbar">
        <div>
            <h2>Journal d'audit</h2>
            <div class="breadcrumb">Tracabilite des operations sensibles et modifications PostgreSQL</div>
        </div>
        <div class="topbar-right">
            <span class="live-pill"><span class="live-dot"></span><span data-live-clock></span></span>
            <span class="badge-role <?= htmlspecialchars($s['role']) ?>"><?= htmlspecialchars($s['role']) ?></span>
        </div>
    </header>

    <section class="content">
        <?php if (!$isAdmin): ?>
            <div class="access-denied">
                <div class="icon">403</div>
                <h3>Acces reserve RSSI</h3>
                <p class="muted">Cette page expose le journal d'audit. Seul le profil admin/RSSI peut y acceder.</p>
            </div>
        <?php else: ?>
            <?php if ($erreur): ?><div class="alert alert-error"><?= htmlspecialchars($erreur) ?></div><?php endif; ?>

            <div class="cards-grid">
                <article class="card-kpi blue"><div class="kpi-label">Entrees audit</div><div class="kpi-value"><?= (int) $stats['total'] ?></div><div class="kpi-sub">Journal complet</div></article>
                <article class="card-kpi green"><div class="kpi-label">Succes</div><div class="kpi-value"><?= (int) $stats['succes'] ?></div><div class="kpi-sub">Operations valides</div></article>
                <article class="card-kpi red"><div class="kpi-label">Echecs</div><div class="kpi-value"><?= (int) $stats['echec'] ?></div><div class="kpi-sub">Exceptions tracees</div></article>
                <article class="card-kpi orange"><div class="kpi-label">Interdits</div><div class="kpi-value"><?= (int) $stats['interdit'] ?></div><div class="kpi-sub">Acces refuses</div></article>
            </div>

            <section class="panel filter-panel">
                <div class="panel-body">
                    <form method="GET" class="form-inline">
                        <div class="form-group">
                            <label class="form-label">Ressource</label>
                            <select name="ressource" class="form-control">
                                <option value="">Toutes</option>
                                <?php foreach (['alertes', 'incidents', 'investigations', 'session'] as $ressource): ?>
                                    <option value="<?= $ressource ?>" <?= ($_GET['ressource'] ?? '') === $ressource ? 'selected' : '' ?>><?= $ressource ?></option>
                                <?php endforeach; ?>
                            </select>
                        </div>
                        <div class="form-group">
                            <label class="form-label">Operation</label>
                            <select name="operation" class="form-control">
                                <option value="">Toutes</option>
                                <?php foreach (['INSERT', 'UPDATE', 'DELETE', 'LOGIN', 'LOGOUT', 'ACCESS_DENIED'] as $operation): ?>
                                    <option value="<?= $operation ?>" <?= ($_GET['operation'] ?? '') === $operation ? 'selected' : '' ?>><?= $operation ?></option>
                                <?php endforeach; ?>
                            </select>
                        </div>
                        <div class="form-group search-input">
                            <label class="form-label">Recherche rapide</label>
                            <input type="search" class="form-control" placeholder="Auteur, ressource..." data-table-search="#audit-table">
                        </div>
                        <button type="submit" class="btn btn-primary">Filtrer</button>
                        <a href="/soc/pages/audit.php" class="btn btn-ghost">Reinitialiser</a>
                    </form>
                </div>
            </section>

            <section class="panel">
                <div class="panel-header">
                    <div>
                        <h3>Dernieres operations auditees</h3>
                        <p>Vue `vue_journal_audit`, limitee aux 100 dernieres lignes</p>
                    </div>
                </div>
                <div class="table-wrap table-scroll" id="audit-table">
                    <?php if (empty($audit)): ?>
                        <div class="empty-state"><strong>Aucune entree trouvee</strong>Essayez de retirer les filtres.</div>
                    <?php else: ?>
                        <table>
                            <thead>
                                <tr>
                                    <th>Date</th>
                                    <th>Auteur</th>
                                    <th>Operation</th>
                                    <th>Ressource</th>
                                    <th>Resultat</th>
                                    <th>Action</th>
                                    <th>Avant</th>
                                    <th>Apres</th>
                                </tr>
                            </thead>
                            <tbody>
                            <?php foreach ($audit as $row): ?>
                                <tr>
                                    <td><?= date('d/m/Y H:i:s', strtotime($row['date_action'])) ?></td>
                                    <td>
                                        <strong><?= htmlspecialchars($row['auteur']) ?></strong>
                                        <?php if ($row['auteur_email']): ?><div class="small-muted"><?= htmlspecialchars($row['auteur_email']) ?></div><?php endif; ?>
                                    </td>
                                    <td><span class="badge badge-<?= htmlspecialchars($row['operation']) ?>"><?= htmlspecialchars($row['operation']) ?></span></td>
                                    <td><?= htmlspecialchars($row['ressource'] ?? '-') ?></td>
                                    <td><span class="badge badge-<?= htmlspecialchars($row['resultat']) ?>"><?= htmlspecialchars($row['resultat']) ?></span></td>
                                    <td><?= htmlspecialchars($row['action']) ?></td>
                                    <td><div class="json-preview"><?= htmlspecialchars((string) $row['ancienne_valeur']) ?></div></td>
                                    <td><div class="json-preview"><?= htmlspecialchars((string) $row['nouvelle_valeur']) ?></div></td>
                                </tr>
                            <?php endforeach; ?>
                            </tbody>
                        </table>
                    <?php endif; ?>
                </div>
            </section>
        <?php endif; ?>
    </section>
</main>
<script src="/soc/public/app.js?v=dynamic1"></script>
</body>
</html>
