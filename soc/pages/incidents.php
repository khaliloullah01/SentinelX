<?php
require_once __DIR__ . '/../lib/auth.php';
requireLogin();

$s = getSession();
$pdo = Connexion::getInstance();
$message = '';
$erreur = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = $_POST['action'] ?? '';

    if ($action === 'cloturer') {
        try {
            $stmt = $pdo->prepare('CALL proc_cloturer_incident(:id_incident, :id_analyste)');
            $stmt->execute([
                ':id_incident' => $_POST['id_incident'] ?? '',
                ':id_analyste' => $s['id'],
            ]);
            $message = 'Incident cloture avec succes.';
        } catch (PDOException $e) {
            $erreur = $e->getMessage();
        }
    }

    if ($action === 'assigner') {
        try {
            $stmt = $pdo->prepare("
                INSERT INTO assignation (id_analyste, id_incident, role_dans_incident)
                VALUES (:analyste, :incident, :role)
                ON CONFLICT (id_analyste, id_incident) DO UPDATE
                SET role_dans_incident = :role
            ");
            $stmt->execute([
                ':analyste' => $_POST['id_analyste'] ?? '',
                ':incident' => $_POST['id_incident'] ?? '',
                ':role' => $_POST['role_incident'] ?? 'support',
            ]);
            $message = 'Analyste assigne a lincident.';
        } catch (PDOException $e) {
            $erreur = $e->getMessage();
        }
    }
}

$incidents = $pdo->query("
    SELECT
        i.id_incident,
        i.titre,
        i.description,
        i.priorite,
        i.statut,
        i.date_ouverture,
        i.date_cloture,
        COUNT(DISTINCT ai.id_alerte) AS nb_alertes,
        COUNT(DISTINCT inv.id_investigation) AS nb_investigations,
        STRING_AGG(DISTINCT an.prenom || ' ' || an.nom, ', ') AS analystes_assignes
    FROM incidents i
    LEFT JOIN alerte_incident ai ON ai.id_incident = i.id_incident
    LEFT JOIN investigations inv ON inv.id_incident = i.id_incident
    LEFT JOIN assignation asg ON asg.id_incident = i.id_incident
    LEFT JOIN analystes an ON an.id_analyste = asg.id_analyste
    GROUP BY i.id_incident, i.titre, i.description, i.priorite, i.statut, i.date_ouverture, i.date_cloture
    ORDER BY i.date_ouverture DESC
")->fetchAll();

$analystes = $pdo->query("
    SELECT id_analyste, prenom || ' ' || nom AS nom_complet, role_soc
    FROM analystes
    WHERE actif = TRUE
    ORDER BY nom
")->fetchAll();
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SentinelX - Incidents</title>
    <link rel="stylesheet" href="/soc/public/style.css?v=sentinelx2">
</head>
<body>
<?php include __DIR__ . '/../lib/sidebar.php'; ?>

<main class="main">
    <header class="topbar">
        <div>
            <h2>Gestion des incidents</h2>
            <div class="breadcrumb">Correlation d'alertes, assignations et cloture controlee</div>
        </div>
        <div class="topbar-right">
            <span class="live-pill"><span class="live-dot"></span><span data-live-clock></span></span>
            <span class="badge-role <?= htmlspecialchars($s['role']) ?>"><?= htmlspecialchars($s['role']) ?></span>
        </div>
    </header>

    <section class="content">
        <?php if ($message): ?><div class="alert alert-success"><?= htmlspecialchars($message) ?></div><?php endif; ?>
        <?php if ($erreur): ?><div class="alert alert-error"><?= htmlspecialchars($erreur) ?></div><?php endif; ?>

        <section class="panel filter-panel">
            <div class="panel-body form-inline">
                <div class="form-group search-input">
                    <label class="form-label">Recherche rapide</label>
                    <input type="search" class="form-control" placeholder="Titre, statut, analyste..." data-table-search="#incidents-table">
                </div>
                <a href="/soc/pages/alertes.php" class="btn btn-ghost">Escalader une alerte</a>
            </div>
        </section>

        <section class="panel">
            <div class="panel-header">
                <div>
                    <h3>Incidents (<?= count($incidents) ?>)</h3>
                    <p>Procedure de cloture : `proc_cloturer_incident`</p>
                </div>
            </div>

            <div class="table-wrap" id="incidents-table">
                <?php if (empty($incidents)): ?>
                    <div class="empty-state">
                        <strong>Aucun incident enregistre</strong>
                        Les escalades depuis les alertes apparaitront ici.
                    </div>
                <?php else: ?>
                    <table>
                        <thead>
                            <tr>
                                <th>Incident</th>
                                <th>Priorite</th>
                                <th>Statut</th>
                                <th>Suivi</th>
                                <th>Analystes</th>
                                <th>Actions</th>
                            </tr>
                        </thead>
                        <tbody>
                        <?php foreach ($incidents as $inc): ?>
                            <tr>
                                <td>
                                    <strong><?= htmlspecialchars($inc['titre']) ?></strong>
                                    <?php if ($inc['description']): ?><div class="small-muted"><?= htmlspecialchars($inc['description']) ?></div><?php endif; ?>
                                </td>
                                <td><span class="badge badge-<?= htmlspecialchars($inc['priorite']) ?>"><?= htmlspecialchars($inc['priorite']) ?></span></td>
                                <td><span class="badge badge-<?= htmlspecialchars($inc['statut']) ?>"><?= htmlspecialchars($inc['statut']) ?></span></td>
                                <td>
                                    <strong><?= (int) $inc['nb_alertes'] ?></strong> alertes
                                    <div class="small-muted"><?= (int) $inc['nb_investigations'] ?> investigations</div>
                                </td>
                                <td>
                                    <?= $inc['analystes_assignes'] ? htmlspecialchars($inc['analystes_assignes']) : '<span class="muted">Non assigne</span>' ?>
                                    <div class="small-muted">Ouvert le <?= date('d/m/Y H:i', strtotime($inc['date_ouverture'])) ?></div>
                                </td>
                                <td>
                                    <div class="actions-row">
                                        <?php if (!in_array($inc['statut'], ['resolu', 'clos'], true)): ?>
                                            <button
                                                type="button"
                                                class="btn btn-primary btn-sm"
                                                data-modal-open="#modal-assignation"
                                                data-modal-value-id="<?= htmlspecialchars($inc['id_incident']) ?>"
                                                data-modal-value-title="<?= htmlspecialchars($inc['titre']) ?>"
                                            >Assigner</button>
                                            <form method="POST">
                                                <input type="hidden" name="action" value="cloturer">
                                                <input type="hidden" name="id_incident" value="<?= htmlspecialchars($inc['id_incident']) ?>">
                                                <button type="submit" class="btn btn-ghost btn-sm" onclick="return confirm('Cloturer cet incident ?')">Cloturer</button>
                                            </form>
                                        <?php else: ?>
                                            <span class="badge badge-clos">Termine</span>
                                        <?php endif; ?>
                                    </div>
                                </td>
                            </tr>
                        <?php endforeach; ?>
                        </tbody>
                    </table>
                <?php endif; ?>
            </div>
        </section>
    </section>
</main>

<div class="modal-backdrop" id="modal-assignation">
    <div class="modal-card">
        <h3>Assigner un analyste</h3>
        <p class="muted" style="margin:6px 0 20px;">Incident : <strong data-modal-text="title"></strong></p>
        <form method="POST">
            <input type="hidden" name="action" value="assigner">
            <input type="hidden" name="id_incident" data-modal-field="id">

            <div class="form-group">
                <label class="form-label">Analyste</label>
                <select name="id_analyste" class="form-control" required>
                    <option value="">Choisir un analyste</option>
                    <?php foreach ($analystes as $an): ?>
                        <option value="<?= htmlspecialchars($an['id_analyste']) ?>">
                            <?= htmlspecialchars($an['nom_complet']) ?> (<?= htmlspecialchars($an['role_soc']) ?>)
                        </option>
                    <?php endforeach; ?>
                </select>
            </div>

            <div class="form-group">
                <label class="form-label">Role dans l'incident</label>
                <select name="role_incident" class="form-control">
                    <option value="lead">Lead</option>
                    <option value="support" selected>Support</option>
                    <option value="expert">Expert</option>
                    <option value="forensics">Forensics</option>
                    <option value="observateur">Observateur</option>
                </select>
            </div>

            <div class="actions-row" style="justify-content:flex-end;">
                <button type="button" class="btn btn-ghost" data-modal-close>Annuler</button>
                <button type="submit" class="btn btn-primary">Assigner</button>
            </div>
        </form>
    </div>
</div>

<script src="/soc/public/app.js?v=dynamic1"></script>
</body>
</html>
