<?php
declare(strict_types=1);
// Old profile URL — redirect to profile.php (User/Merchant Profile).
$id = (int)($_GET['id'] ?? 0);
header('Location: profile.php' . ($id > 0 ? '?id=' . $id : ''), true, 301);
exit;
