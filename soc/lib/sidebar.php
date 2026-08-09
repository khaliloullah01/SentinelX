<?php
$s = getSession();
$page = basename($_SERVER['PHP_SELF']);

$links = [
    ['dashboard.php', 'dashboard', 'Dashboard'],
    ['alertes.php', 'alertes', 'Alertes'],
    ['incidents.php', 'incidents', 'Incidents'],
    ['statistiques.php', 'stats', 'Statistiques'],
];

function sidebarIcon(string $name): string {
    $icons = [
        'dashboard' => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 13h6V4H4v9Zm0 7h6v-5H4v5Zm10 0h6v-9h-6v9Zm0-16v5h6V4h-6Z"/></svg>',
        'alertes' => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3 2.5 20h19L12 3Zm1 14h-2v-2h2v2Zm0-4h-2V9h2v4Z"/></svg>',
        'incidents' => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M13 2 4 14h7l-1 8 10-13h-7l0-7Z"/></svg>',
        'stats' => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 19h16v2H4v-2Zm1-8h3v6H5v-6Zm5-6h3v12h-3V5Zm5 4h3v8h-3V9Z"/></svg>',
        'audit' => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 3h9l3 3v15H6V3Zm8 1.5V7h2.5L14 4.5ZM8 10h8v2H8v-2Zm0 4h8v2H8v-2Z"/></svg>',
    ];

    return $icons[$name] ?? '';
}
?>
<aside class="sidebar">
    <button class="sidebar-toggle" type="button" data-sidebar-toggle title="Reduire le menu" aria-label="Reduire le menu">
        <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15.5 5 8.5 12l7 7-1.8 1.8L4.9 12l8.8-8.8L15.5 5Zm4.5-1v16h-2.4V4H20Z"/></svg>
    </button>

    <div class="sidebar-logo">
        <div>
            <h1>SentinelX</h1>
            <span>L3 TDSI - Sujet 13</span>
        </div>
    </div>

    <div class="sidebar-user">
        <div class="avatar"><?= htmlspecialchars(getInitiales()) ?></div>
        <div class="user-info">
            <div class="name"><?= htmlspecialchars($s['prenom'] . ' ' . $s['nom']) ?></div>
            <div class="role"><?= htmlspecialchars($s['role']) ?> - niveau <?= htmlspecialchars((string) $s['niveau']) ?></div>
        </div>
    </div>

    <nav class="sidebar-nav">
        <div class="nav-section">Navigation</div>
        <?php foreach ($links as [$file, $icon, $label]): ?>
            <a href="/soc/pages/<?= $file ?>" class="nav-link <?= $page === $file ? 'active' : '' ?>">
                <span class="icon"><?= sidebarIcon($icon) ?></span>
                <span class="nav-label"><?= htmlspecialchars($label) ?></span>
            </a>
        <?php endforeach; ?>

        <?php if ($s['role'] === 'admin'): ?>
            <div class="nav-section">Administration</div>
            <a href="/soc/pages/audit.php" class="nav-link <?= $page === 'audit.php' ? 'active' : '' ?>">
                <span class="icon"><?= sidebarIcon('audit') ?></span>
                <span class="nav-label">Journal d'audit</span>
            </a>
        <?php endif; ?>
    </nav>

    <div class="sidebar-footer">
        <a href="/soc/pages/logout.php" class="logout-link">
            <span class="icon"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 3h8v2H7v14h6v2H5V3Zm11.6 5.4L20.2 12l-3.6 3.6-1.4-1.4 1.2-1.2H11v-2h5.4l-1.2-1.2 1.4-1.4Z"/></svg></span>
            <span class="nav-label">Deconnexion</span>
        </a>
    </div>
</aside>
