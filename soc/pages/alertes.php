<?php
require_once __DIR__ . '/../lib/auth.php';
requireLogin();

$s = getSession();
$pdo = Connexion::getInstance();
$message = '';
$erreur = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['action'])) {
    $idAlerte = $_POST['id_alerte'] ?? '';

    if ($_POST['action'] === 'escalader') {
        $titre = trim($_POST['titre_incident'] ?? '');
        $idIncidentExistant = $_POST['id_incident_existant'] ?? '';

        if ($idAlerte === '' || $titre === '') {
            $erreur = "Veuillez renseigner l'alerte et le titre de l'incident.";
        } else {
            try {
                $stmt = $pdo->prepare("
                    SELECT fn_escalader_alerte(
                        :id_alerte,
                        :titre,
                        CAST(NULLIF(:id_incident_existant, '') AS uuid)
                    ) AS id_incident
                ");
                $stmt->execute([
                    ':id_alerte' => $idAlerte,
                    ':titre' => $titre,
                    ':id_incident_existant' => $idIncidentExistant,
                ]);
                $result = $stmt->fetch();
                $message = 'Incident cree ou relie avec succes : ' . $result['id_incident'];
            } catch (PDOException $e) {
                $erreur = $e->getMessage();
            }
        }
    }

    if ($_POST['action'] === 'fermer' || $_POST['action'] === 'faux_positif') {
        $statut = $_POST['action'] === 'fermer' ? 'fermee' : 'faux_positif';

        try {
            $stmt = $pdo->prepare("
                UPDATE alertes
                SET statut = :statut, date_traitement = NOW()
                WHERE id_alerte = :id
            ");
            $stmt->execute([':statut' => $statut, ':id' => $idAlerte]);
            $message = $statut === 'fermee' ? 'Alerte fermee.' : 'Alerte marquee comme faux positif.';
        } catch (PDOException $e) {
            $erreur = $e->getMessage();
        }
    }
}

$filtreStatut = $_GET['statut'] ?? '';
$filtreSeverite = $_GET['severite'] ?? '';
$where = [];
$params = [];

if ($filtreStatut !== '') {
    $where[] = 'statut = :statut';
    $params[':statut'] = $filtreStatut;
}

if ($filtreSeverite !== '') {
    $where[] = 'severite = :severite';
    $params[':severite'] = $filtreSeverite;
}

$sql = 'SELECT * FROM vue_alertes_actives';
if ($where) {
    $sql .= ' WHERE ' . implode(' AND ', $where);
}

$stmt = $pdo->prepare($sql);
$stmt->execute($params);
$alertes = $stmt->fetchAll();

$incidents = $pdo->query("
    SELECT id_incident, titre
    FROM incidents
    WHERE statut NOT IN ('resolu','clos')
    ORDER BY date_ouverture DESC
")->fetchAll();
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SentinelX - Alertes</title>
    <link rel="stylesheet" href="/soc/public/style.css?v=sentinelx2">
</head>
<body>
<?php include __DIR__ . '/../lib/sidebar.php'; ?>

<main class="main">
    <header class="topbar">
        <div>
            <h2>Gestion des alertes</h2>
            <div class="breadcrumb">Traitement, fermeture et escalade vers incident</div>
        </div>
        <div class="topbar-right">
            <span class="live-pill"><span class="live-dot"></span><span data-live-clock></span></span>
            <span class="badge-role <?= htmlspecialchars($s['role']) ?>"><?= htmlspecialchars($s['role']) ?></span>
        </div>
    </header>

    <section class="content">
        <?php if ($message): ?><div class="alert alert-success"><?= htmlspecialchars($message) ?></div><?php endif; ?>
        <?php if ($erreur): ?><div class="alert alert-error"><?= htmlspecialchars($erreur) ?></div><?php endif; ?>

        <div class="alert alert-info">
            Connecte en tant que <strong><?= htmlspecialchars($s['prenom'] . ' ' . $s['nom']) ?></strong>.
            <?php if ($s['role'] === 'analyste' && (int) $s['niveau'] < 2): ?>
                La RLS limite automatiquement les alertes a votre perimetre.
            <?php else: ?>
                Votre profil peut consulter le perimetre complet des alertes.
            <?php endif; ?>
        </div>

        <section class="panel filter-panel">
            <div class="panel-body">
                <form method="GET" class="form-inline">
                    <div class="form-group">
                        <label class="form-label">Statut</label>
                        <select name="statut" class="form-control">
                            <option value="">Tous</option>
                            <option value="nouvelle" <?= $filtreStatut === 'nouvelle' ? 'selected' : '' ?>>Nouvelle</option>
                            <option value="en_cours" <?= $filtreStatut === 'en_cours' ? 'selected' : '' ?>>En cours</option>
                            <option value="escaladee" <?= $filtreStatut === 'escaladee' ? 'selected' : '' ?>>Escaladee</option>
                        </select>
                    </div>
                    <div class="form-group">
                        <label class="form-label">Severite</label>
                        <select name="severite" class="form-control">
                            <option value="">Toutes</option>
                            <option value="critique" <?= $filtreSeverite === 'critique' ? 'selected' : '' ?>>Critique</option>
                            <option value="haute" <?= $filtreSeverite === 'haute' ? 'selected' : '' ?>>Haute</option>
                            <option value="moyenne" <?= $filtreSeverite === 'moyenne' ? 'selected' : '' ?>>Moyenne</option>
                            <option value="faible" <?= $filtreSeverite === 'faible' ? 'selected' : '' ?>>Faible</option>
                        </select>
                    </div>
                    <div class="form-group search-input">
                        <label class="form-label">Recherche rapide</label>
                        <input type="search" class="form-control" placeholder="Titre, actif, source..." data-table-search="#alertes-table">
                    </div>
                    <button type="submit" class="btn btn-primary">Filtrer</button>
                    <a href="/soc/pages/alertes.php" class="btn btn-ghost">Reinitialiser</a>
                </form>
            </div>
        </section>

        <section class="panel">
            <div class="panel-header">
                <div>
                    <h3>Alertes actives (<?= count($alertes) ?>)</h3>
                    <p>Vue `vue_alertes_actives` avec contexte source, actif, categorie et analyste</p>
                </div>
            </div>

            <div class="table-wrap" id="alertes-table">
                <?php if (empty($alertes)): ?>
                    <div class="empty-state">
                        <strong>Aucune alerte trouvee</strong>
                        Modifiez les filtres ou verifiez les droits RLS.
                    </div>
                <?php else: ?>
                    <table>
                        <thead>
                            <tr>
                                <th>Alerte</th>
                                <th>Severite</th>
                                <th>Statut</th>
                                <th>Actif</th>
                                <th>Assignation</th>
                                <th>Actions</th>
                            </tr>
                        </thead>
                        <tbody>
                        <?php foreach ($alertes as $a): ?>
                            <tr>
                                <td>
                                    <strong><?= htmlspecialchars($a['alerte_titre']) ?></strong>
                                    <div class="small-muted">
                                        <?= htmlspecialchars($a['nom_source']) ?>
                                        <?php if ($a['categorie']): ?>
                                            - <?= htmlspecialchars($a['categorie']) ?>
                                        <?php endif; ?>
                                    </div>
                                </td>
                                <td><span class="badge badge-<?= htmlspecialchars($a['severite']) ?>"><?= htmlspecialchars($a['severite']) ?></span></td>
                                <td><span class="badge badge-<?= htmlspecialchars($a['statut']) ?>"><?= htmlspecialchars($a['statut']) ?></span></td>
                                <td>
                                    <strong><?= htmlspecialchars($a['actif_nom']) ?></strong>
                                    <div class="small-muted"><?= htmlspecialchars($a['actif_ip']) ?></div>
                                </td>
                                <td>
                                    <?= $a['analyste_assigne'] ? htmlspecialchars($a['analyste_assigne']) : '<span class="muted">Non assignee</span>' ?>
                                    <div class="small-muted"><?= date('d/m/Y H:i', strtotime($a['date_creation'])) ?></div>
                                </td>
                                <td>
                                    <div class="actions-row">
                                        <?php if ($a['statut'] !== 'escaladee'): ?>
                                            <button
                                                class="btn btn-primary btn-sm"
                                                type="button"
                                                data-modal-open="#modal-escalade"
                                                data-modal-value-id="<?= htmlspecialchars($a['id_alerte']) ?>"
                                                data-modal-value-title="<?= htmlspecialchars($a['alerte_titre']) ?>"
                                            >Escalader</button>
                                        <?php endif; ?>
                                        <form method="POST">
                                            <input type="hidden" name="action" value="fermer">
                                            <input type="hidden" name="id_alerte" value="<?= htmlspecialchars($a['id_alerte']) ?>">
                                            <button type="submit" class="btn btn-ghost btn-sm" onclick="return confirm('Fermer cette alerte ?')">Fermer</button>
                                        </form>
                                        <form method="POST">
                                            <input type="hidden" name="action" value="faux_positif">
                                            <input type="hidden" name="id_alerte" value="<?= htmlspecialchars($a['id_alerte']) ?>">
                                            <button type="submit" class="btn btn-ghost btn-sm" onclick="return confirm('Marquer comme faux positif ?')">Faux positif</button>
                                        </form>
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

<div class="modal-backdrop" id="modal-escalade">
    <div class="modal-card">
        <h3>Escalader en incident</h3>
        <p class="muted" style="margin:6px 0 20px;">Alerte : <strong data-modal-text="title"></strong></p>
        <form method="POST">
            <input type="hidden" name="action" value="escalader">
            <input type="hidden" name="id_alerte" data-modal-field="id">

            <div class="form-group">
                <label class="form-label">Titre de l'incident</label>
                <input type="text" name="titre_incident" class="form-control" placeholder="Ex : Intrusion detectee sur serveur web" required>
            </div>

            <div class="form-group">
                <label class="form-label">Incident existant optionnel</label>
                <select name="id_incident_existant" class="form-control">
                    <option value="">Creer un nouvel incident</option>
                    <?php foreach ($incidents as $inc): ?>
                        <option value="<?= htmlspecialchars($inc['id_incident']) ?>"><?= htmlspecialchars($inc['titre']) ?></option>
                    <?php endforeach; ?>
                </select>
            </div>

            <div class="actions-row" style="justify-content:flex-end;">
                <button type="button" class="btn btn-ghost" data-modal-close>Annuler</button>
                <button type="submit" class="btn btn-primary">Valider l'escalade</button>
            </div>
        </form>
    </div>
</div>

<script src="/soc/public/app.js?v=dynamic1"></script>
</body>
</html>
