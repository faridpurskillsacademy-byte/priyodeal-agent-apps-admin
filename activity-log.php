<?php
declare(strict_types=1);
// Admin: অ্যাক্টিভিটি লগ — activity_log table when present, otherwise a feed
// derived from recent orders / purchases / cashbook entries.
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

head('অ্যাক্টিভিটি লগ', 'activity-log'); flash();
echo '<h1>অ্যাক্টিভিটি লগ <span class="orange">• Activity Log</span></h1>';

if (pd_table_exists($pdo, 'activity_log')) {
  $cols = pd_columns($pdo, 'activity_log');
  $has = function (string $c) use ($cols): bool { return in_array($c, $cols, true); };

  $q = trim((string)($_GET['q'] ?? ''));
  $actorType = trim((string)($_GET['actor_type'] ?? ''));

  $where = []; $vals = [];
  if ($has('actor_type') && in_array($actorType, ['admin', 'agent'], true)) {
    $where[] = 'l.actor_type=?'; $vals[] = $actorType;
  }
  if ($q !== '') {
    $like = pd_like($q); $parts = [];
    foreach (['action', 'details'] as $c) {
      if ($has($c)) { $parts[] = "l.$c LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
    }
    if ($parts) $where[] = '(' . implode(' OR ', $parts) . ')';
  }
  if ($has('created_at')) { [$dFrom,$dTo]=pd_date_range(); if($dFrom){$where[]='DATE(l.created_at)>=?';$vals[]=$dFrom;} if($dTo){$where[]='DATE(l.created_at)<=?';$vals[]=$dTo;} }
  $whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';

  echo '<form class="card filter-bar" method="get">';
  echo '<label>খুঁজুন (action/details)<input name="q" value="'.e($q).'"></label>';
  if ($has('actor_type')) {
    echo '<label>কে করেছে<select name="actor_type"><option value="">সবাই</option>'
       . '<option value="admin"'.($actorType === 'admin' ? ' selected' : '').'>Admin</option>'
       . '<option value="agent"'.($actorType === 'agent' ? ' selected' : '').'>Agent</option></select></label>';
  }
  pd_preset_field(); echo '<label>তারিখ থেকে<input type="date" name="from" value="'.e($_GET['from']??'').'"></label><label>তারিখ পর্যন্ত<input type="date" name="to" value="'.e($_GET['to']??'').'"></label>';
  echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="activity-log.php">Clear</a>'; pd_export_buttons('activity'); echo '</div></form>';

  // Resolve actor names when possible (admins / agents tables).
  $nameSql = "NULL actor_name";
  $joins = '';
  if ($has('actor_type') && $has('actor_id')) {
    if (pd_table_exists($pdo, 'admins')) {
      $joins .= " LEFT JOIN admins ad ON l.actor_type='admin' AND ad.id=l.actor_id";
    }
    if (pd_table_exists($pdo, 'agents')) {
      $joins .= " LEFT JOIN agents ag ON l.actor_type='agent' AND ag.id=l.actor_id";
    }
    $parts = [];
    if (pd_table_exists($pdo, 'admins')) $parts[] = 'ad.name';
    if (pd_table_exists($pdo, 'agents')) $parts[] = 'ag.name';
    if ($parts) $nameSql = 'COALESCE(' . implode(',', $parts) . ') actor_name';
  }

  $st = $pdo->prepare("SELECT l.*, $nameSql FROM activity_log l$joins$whereSql ORDER BY l.id DESC LIMIT 300");
  $st->execute($vals); $rows = $st->fetchAll();

  echo '<div class="tbl"><table><tr><th>#</th><th>কে</th><th>কাজ (action)</th><th>বিস্তারিত</th>'
     . ($has('ip') ? '<th>IP</th>' : '') . '<th>সময়</th></tr>';
  foreach ($rows as $r) {
    $who = trim((string)pd_first($r, ['actor_type'], '')) ;
    $name = pd_first($r, ['actor_name']);
    echo '<tr><td>'.e($r['id'] ?? '—').'</td>'
       . '<td><span class="badge">'.e($who !== '' ? $who : '—').'</span>'
       . ($name ? '<br>'.e($name) : (pd_first($r, ['actor_id']) ? '<br><small class="muted">#'.e($r['actor_id']).'</small>' : ''))
       . '</td>'
       . '<td><b>'.pd_show($r, ['action']).'</b></td>'
       . '<td>'.pd_show($r, ['details']).'</td>'
       . ($has('ip') ? '<td>'.pd_show($r, ['ip']).'</td>' : '')
       . '<td>'.pd_show($r, ['created_at']).'</td></tr>';
  }
  if (!$rows) echo '<tr><td colspan="6">এখনো কোনো অ্যাক্টিভিটি লগ নেই।</td></tr>';
  echo '</table></div>';
  foot(); exit;
}

/* ---------- No activity_log table: derived feed ---------- */
echo '<p class="muted">activity_log টেবিল এখনো তৈরি হয়নি — নিচে সাম্প্রতিক অর্ডার / ক্রয় / ক্যাশবুক থেকে তৈরি ফিড দেখানো হচ্ছে।</p>';
$feed = [];
if (pd_table_exists($pdo, 'orders')) {
  $hasAgent = pd_has_col($pdo, 'orders', 'agent_id');
  $rows = $pdo->query("SELECT o.id, o.total, o.status, o.customer_name, o.created_at"
    . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, o.agent_id" : ", NULL agent_name, NULL agent_id")
    . " FROM orders o" . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=o.agent_id" : "")
    . " ORDER BY o.id DESC LIMIT 50")->fetchAll();
  foreach ($rows as $r) {
    $feed[] = [
      'time' => (string)($r['created_at'] ?? ''),
      'kind' => 'অর্ডার',
      'text' => 'অর্ডার #'.$r['id'].' — '.taka($r['total']).' ('.$r['status'].')'
        . (!empty($r['customer_name']) ? ' • '.$r['customer_name'] : ''),
      'agent' => $r['agent_name'], 'agent_id' => $r['agent_id'],
      'link' => 'order-detail.php?id='.(int)$r['id'],
    ];
  }
}
if (pd_table_exists($pdo, 'purchases')) {
  $hasAgent = pd_has_col($pdo, 'purchases', 'agent_id');
  $rows = $pdo->query("SELECT p.id, p.total, p.supplier_name, p.created_at"
    . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, p.agent_id" : ", NULL agent_name, NULL agent_id")
    . " FROM purchases p" . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=p.agent_id" : "")
    . " ORDER BY p.id DESC LIMIT 50")->fetchAll();
  foreach ($rows as $r) {
    $feed[] = [
      'time' => (string)($r['created_at'] ?? ''),
      'kind' => 'ক্রয়',
      'text' => 'ক্রয় #'.$r['id'].' — '.taka($r['total'])
        . (!empty($r['supplier_name']) ? ' • '.$r['supplier_name'] : ''),
      'agent' => $r['agent_name'], 'agent_id' => $r['agent_id'],
      'link' => 'purchases.php?id='.(int)$r['id'],
    ];
  }
}
if (pd_table_exists($pdo, 'cashbook')) {
  $hasAgent = pd_has_col($pdo, 'cashbook', 'agent_id');
  $rows = $pdo->query("SELECT c.id, c.type, c.category, c.amount, c.entry_date, c.created_at"
    . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, c.agent_id" : ", NULL agent_name, NULL agent_id")
    . " FROM cashbook c" . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=c.agent_id" : "")
    . " ORDER BY c.id DESC LIMIT 50")->fetchAll();
  foreach ($rows as $r) {
    $feed[] = [
      'time' => (string)($r['created_at'] ?? $r['entry_date'] ?? ''),
      'kind' => 'ক্যাশবুক',
      'text' => ($r['type'] === 'income' ? 'আয়' : 'ব্যয়').' '.taka($r['amount'])
        . (!empty($r['category']) ? ' • '.$r['category'] : ''),
      'agent' => $r['agent_name'], 'agent_id' => $r['agent_id'],
      'link' => 'index.php?page=cashbook',
    ];
  }
}
usort($feed, function ($x, $y) { return strcmp($y['time'], $x['time']); });
$feed = array_slice($feed, 0, 100);

echo '<div class="tbl"><table><tr><th>ধরন</th><th>বিস্তারিত</th><th>মার্চেন্ট</th><th>সময়</th></tr>';
foreach ($feed as $f) {
  echo '<tr><td><span class="badge">'.e($f['kind']).'</span></td>'
     . '<td><a href="'.e($f['link']).'">'.e($f['text']).'</a></td>'
     . '<td>' . (!empty($f['agent_id'])
        ? '<a href="agent-detail.php?id='.e($f['agent_id']).'">'.e($f['agent'] ?? ('#'.$f['agent_id'])).'</a>'
        : e($f['agent'] ?? '—')) . '</td>'
     . '<td>'.e($f['time']).'</td></tr>';
}
if (!$feed) echo '<tr><td colspan="4">এখনো কোনো অ্যাক্টিভিটি নেই।</td></tr>';
echo '</table></div>';
foot();

