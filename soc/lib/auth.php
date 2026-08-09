<?php
require_once __DIR__ . '/../config/connexion.php';

session_start();

function requireLogin(): void {
    if (!isset($_SESSION['analyste_id'])) {
        header('Location: /soc/pages/login.php');
        exit;
    }

    Connexion::activerRLS($_SESSION['analyste_id']);
}

function requireRole(string $roleMinimum): void {
    requireLogin();

    $ordre = ['analyste' => 1, 'superviseur' => 2, 'admin' => 3];
    $roleActuel = $_SESSION['role_soc'] ?? 'analyste';

    if (($ordre[$roleActuel] ?? 0) < ($ordre[$roleMinimum] ?? 0)) {
        afficherAccesRefuse($roleMinimum);
        exit;
    }
}

function afficherAccesRefuse(string $roleRequis): void {
    echo '<div class="access-denied">';
    echo '<div class="icon">403</div>';
    echo '<h3>Acces refuse</h3>';
    echo '<p>Votre role <strong>' . htmlspecialchars($_SESSION['role_soc'] ?? '?') . '</strong>';
    echo ' ne dispose pas des droits necessaires pour cette page.</p>';
    echo '<p style="margin-top:8px">Role requis : <strong>' . htmlspecialchars($roleRequis) . '</strong></p>';
    echo '</div>';
}

function getSession(): array {
    return [
        'id'     => $_SESSION['analyste_id'] ?? '',
        'prenom' => $_SESSION['prenom'] ?? '',
        'nom'    => $_SESSION['nom'] ?? '',
        'role'   => $_SESSION['role_soc'] ?? '',
        'niveau' => $_SESSION['niveau'] ?? 1,
    ];
}

function getInitiales(): string {
    $p = strtoupper(substr($_SESSION['prenom'] ?? 'A', 0, 1));
    $n = strtoupper(substr($_SESSION['nom'] ?? 'A', 0, 1));
    return $p . $n;
}
