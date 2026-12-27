<?php
declare(strict_types=1);
// Admin: অ্যাকাউন্ট (accounts) — list/balances when the table exists.
// Until then, interim per-agent cashbook balances are shown (labelled as such).
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

head('অ্যাকাউন্ট', 'accounts'); flash();
echo '<h1>অ্যাকাউন্ট <span class="orange">• Accounts</span></h1>';

$table = null;
foreach (['accounts', 'agent_accounts', 'bank_accounts'] as $t) {
  if (pd_table_exists($pdo, $t)) { $table = $t; break; }
}

if (!$table) {
  pd_not_migrated('অ্যাকাউন্ট', 'accounts');
  echo '<h2 style="margin-top:18px">আপাতত হিসাব (ক্যাশবুক ব্যালান্স, মার্চেন্ট অনুযায়ী)</h2>';
  if (pd_table_exists($pdo, 'cashbook')) {
    $hasAgent = pd_has_col($pdo, 'cashbook', 'agent_id');
    $rows = $pdo->query("SELECT "
      . ($hasAgent ? "CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, c.agent_id," : "'সবাই' agent_name, NULL agent_id,")
      . " COALESCE(SUM(CASE WHEN c.type='income' THEN c.amount ELSE 0 END),0) income,"
      . " COALESCE(SUM(CASE WHEN c.type='expense' THEN c.amount ELSE 0 END),0) expense"
      . " FROM cashbook c"
      . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=c.agent_id" : "")
      . ($hasAgent ? " GROUP BY c.agent_id, ag.name" : "")
      . " ORDER BY income DESC LIMIT 200")->fetchAll();
    echo '<div class="tbl"><table><tr><th>মার্চেন্ট</th><th>আয়</th><th>ব্যয়</th><th>ব্যালান্স</th></tr>';
    $totBal = 0.0;
    foreach ($rows as $r) {
      $bal = (float)$r['income'] - (float)$r['expense']; $totBal += $bal;
      echo '<tr><td>' . (!empty($r['agent_id'])
          ? '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>'
          : e($r['agent_name'] ?? '— (global)')) . '</td>'
         . '<td>'.taka($r['income']).'</td><td>'.taka($r['expense']).'</td>'
         . '<td><b>'.taka($bal).'</b></td></tr>';
    }
    if (!$rows) echo '<tr><td colspan="4">ক্যাশবুকে এখনো এন্ট্রি নেই।</td></tr>';
    echo '<tr><td><b>মোট</b></td><td></td><td></td><td><b>'.taka($totBal).'</b></td></tr>';
    echo '</table></div>';
  } else {
    echo '<p class="muted">ক্যাশবুকের টেবিলও এখনো তৈরি হয়নি।</p>';
  }
  foot(); exit;
}

$cols = pd_columns($pdo, $table);
$has = function (string $c) use ($cols): bool { return in_array($c, $cols, true); };
$hasAgent = $has('agent_id');
$balanceKeys = ['current_balance', 'balance', 'closing_balance', 'opening_balance'];

$q = trim((string)($_GET['q'] ?? ''));
$agentId = (int)($_GET['agent_id'] ?? 0);

$where = []; $vals = [];
if ($hasAgent && $agentId > 0) { $where[] = 'ac.agent_id=?'; $vals[] = $agentId; }
if ($q !== '') {
  $like = pd_like($q); $parts = [];
  foreach (['name', 'account_name', 'type', 'account_type', 'bank_name', 'account_number'] as $c) {
    if ($has($c)) { $parts[] = "ac.$c LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  }
  if ($hasAgent) { $parts[] = "ag.name LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  if ($parts) $where[] = '(' . implode(' OR ', $parts) . ')';
}
$whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';
$joinSql = $hasAgent ? " LEFT JOIN agents ag ON ag.id=ac.agent_id" : '';

echo '<form class="card filter-bar" method="get">';
echo '<label>খুঁজুন (অ্যাকাউন্ট/ব্যাংক/ধরন)<input name="q" value="'.e($q).'"></label>';
if ($hasAgent) { echo '<label>মার্চেন্ট<select name="agent_id">'; pd_agent_options($pdo, $agentId); echo '</select></label>'; }
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="accounts.php">Clear</a></div></form>';

$st = $pdo->prepare("SELECT ac.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
  . " FROM `$table` ac$joinSql$whereSql ORDER BY ac.id DESC LIMIT 500");
$st->execute($vals); $rows = $st->fetchAll();

$totalBalance = 0.0;
foreach ($rows as $r) $totalBalance += (float)pd_first($r, $balanceKeys, 0);
echo '<div class="grid" style="margin-bottom:14px">'
   . '<div class="card"><div class="muted">অ্যাকাউন্ট সংখ্যা</div><div class="stat">'.count($rows).'</div></div>'
   . '<div class="card"><div class="muted">মোট ব্যালান্স</div><div class="stat">'.taka($totalBalance).'</div></div>'
   . '</div>';

echo '<div class="tbl"><table><tr><th>অ্যাকাউন্ট</th><th>ধরন</th>'
   . ($hasAgent ? '<th>মার্চেন্ট</th>' : '')
   . '<th>নম্বর</th><th>ব্যালান্স</th>'
   . ($has('status') ? '<th>স্ট্যাটাস</th>' : '')
   . '<th>তারিখ</th></tr>';
foreach ($rows as $r) {
  echo '<tr><td><b>'.pd_show($r, ['name', 'account_name', 'bank_name']).'</b></td>'
     . '<td><span class="badge">'.pd_show($r, ['type', 'account_type']).'</span></td>';
  if ($hasAgent) {
    echo '<td>' . (!empty($r['agent_id'])
      ? '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>'
      : '—') . '</td>';
  }
  echo '<td>'.pd_show($r, ['account_number', 'number']).'</td>'
     . '<td><b>'.pd_money_first($r, $balanceKeys).'</b></td>';
  if ($has('status')) echo '<td><span class="badge">'.pd_show($r, ['status']).'</span></td>';
  echo '<td>'.pd_show($r, ['created_at', 'updated_at']).'</td></tr>';
}
if (!$rows) echo '<tr><td colspan="7">কোনো অ্যাকাউন্ট পাওয়া যায়নি।</td></tr>';
echo '</table></div>';
foot();

