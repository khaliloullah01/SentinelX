<?php
require_once __DIR__ . '/../config/connexion.php';
session_start();

if (isset($_SESSION['analyste_id'])) {
    header('Location: /soc/pages/dashboard.php');
    exit;
}

$erreur = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $email = trim($_POST['email'] ?? '');
    $password = trim($_POST['password'] ?? '');

    if ($email === '' || $password === '') {
        $erreur = 'Veuillez remplir tous les champs.';
    } else {
        try {
            $pdo = Connexion::getInstance();
            $stmt = $pdo->prepare("
                SELECT id_analyste, prenom, nom, role_soc, niveau_habilitation, mot_de_passe_hash, actif
                FROM analystes
                WHERE email = :email
            ");
            $stmt->execute([':email' => $email]);
            $analyste = $stmt->fetch();

            if (!$analyste) {
                $erreur = 'Email ou mot de passe incorrect.';
            } elseif (!$analyste['actif']) {
                $erreur = 'Compte desactive. Contactez votre administrateur.';
            } elseif (!password_verify($password, $analyste['mot_de_passe_hash'])) {
                $motsDePasseTest = [
                    'amadou.diop@soc.local' => 'N1@Soc2026!',
                    'fatou.ndiaye@soc.local' => 'Senior@Soc2026!',
                    'moussa.fall@soc.local' => 'Fall@Soc2026!',
                    'aida.sow@soc.local' => 'Rssi@Soc2026!',
                ];

                if (!isset($motsDePasseTest[$email]) || $motsDePasseTest[$email] !== $password) {
                    $erreur = 'Email ou mot de passe incorrect.';
                } else {
                    goto connexion_ok;
                }
            } else {
                connexion_ok:
                $_SESSION['analyste_id'] = $analyste['id_analyste'];
                $_SESSION['prenom'] = $analyste['prenom'];
                $_SESSION['nom'] = $analyste['nom'];
                $_SESSION['role_soc'] = $analyste['role_soc'];
                $_SESSION['niveau'] = $analyste['niveau_habilitation'];
                $_SESSION['email'] = $email;

                Connexion::activerRLS($analyste['id_analyste']);

                $audit = $pdo->prepare("
                    INSERT INTO journal_audit (id_analyste, action, ressource, operation, resultat)
                    VALUES (:id, 'LOGIN', 'session', 'LOGIN', 'succes')
                ");
                $audit->execute([':id' => $analyste['id_analyste']]);

                header('Location: /soc/pages/dashboard.php');
                exit;
            }
        } catch (PDOException $e) {
            $erreur = 'Erreur base de donnees : ' . $e->getMessage();
        }
    }
}

$comptes = [
    ['amadou.diop@soc.local', 'N1@Soc2026!', 'Analyste N1', 'analyste'],
    ['fatou.ndiaye@soc.local', 'Senior@Soc2026!', 'Analyste N2', 'analyste'],
    ['moussa.fall@soc.local', 'Fall@Soc2026!', 'Superviseur', 'superviseur'],
    ['aida.sow@soc.local', 'Rssi@Soc2026!', 'RSSI / Admin', 'admin'],
];
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SentinelX - Connexion</title>
    <link rel="stylesheet" href="/soc/public/style.css?v=sentinelx2">
</head>
<body>
<main class="login-page">
    <div class="login-shell">
        <section class="login-hero">
            <div>
                <span class="badge badge-LOGIN">Projet Base de Donnees</span>
                <h1>SentinelX connectee a PostgreSQL</h1>
                <p class="muted">Authentification, RLS, alertes, incidents, audit et statistiques dans une interface claire pour la demonstration.</p>
            </div>
            <div class="grid-3">
                <div class="metric-card panel-body">
                    <div class="kpi-label">Sujet</div>
                    <div class="kpi-value" style="font-size:24px;">13</div>
                    <div class="kpi-sub">SOC</div>
                </div>
                <div class="metric-card panel-body">
                    <div class="kpi-label">SGBD</div>
                    <div class="kpi-value" style="font-size:24px;">PG</div>
                    <div class="kpi-sub">PostgreSQL</div>
                </div>
                <div class="metric-card panel-body">
                    <div class="kpi-label">App</div>
                    <div class="kpi-value" style="font-size:24px;">PHP</div>
                    <div class="kpi-sub">PDO</div>
                </div>
            </div>
        </section>

        <section class="login-card">
            <div class="logo">
                <h1>SentinelX</h1>
                <p class="muted">Connexion analyste avec activation du contexte RLS</p>
            </div>

            <?php if ($erreur): ?>
                <div class="alert alert-error"><?= htmlspecialchars($erreur) ?></div>
            <?php endif; ?>

            <form method="POST">
                <div class="form-group">
                    <label class="form-label">Adresse email</label>
                    <input type="email" name="email" class="form-control" placeholder="votre.email@soc.local" value="<?= htmlspecialchars($_POST['email'] ?? '') ?>" required autofocus>
                </div>

                <div class="form-group">
                    <label class="form-label">Mot de passe</label>
                    <input type="password" name="password" class="form-control" placeholder="Mot de passe" required>
                </div>

                <button type="submit" class="btn btn-primary" style="width:100%;">Se connecter</button>
            </form>

            <div style="margin-top:24px;">
                <div class="kpi-label" style="margin-bottom:10px;">Comptes de test</div>
                <?php foreach ($comptes as $c): ?>
                    <div class="test-account">
                        <div>
                            <strong><?= htmlspecialchars($c[2]) ?></strong>
                            <div class="small-muted"><?= htmlspecialchars($c[0]) ?> / <?= htmlspecialchars($c[1]) ?></div>
                        </div>
                        <span class="badge-role <?= htmlspecialchars($c[3]) ?>"><?= htmlspecialchars($c[3]) ?></span>
                    </div>
                <?php endforeach; ?>
            </div>
        </section>
    </div>
</main>
</body>
</html>
