<?php
declare(strict_types=1);
// Admin: দেনা-পাওনা (parties) — due list + payments when those tables exist.
// Until the parties migration lands, shows an honest interim view derived
// from order dues (customers) and purchase dues (suppliers).
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

head('দেনা-পাওনা', 'parties'); flash();
echo '<h1>দেনা-পাওনা <span class="orange">• Parties</span></h1>';

if (!pd_table_exists($pdo, 'parties')) {
  pd_not_migrated('দেনা-পাওনা', 'parties');
  echo '<h2 style="margin-top:18px">আপাতত হিসাব (অর্ডার/ক্রয়ের বাকি থেকে)</h2>';

  echo '<div class="card" style="margin-bottom:14px"><h2>কাস্টমারের কাছে পাওনা (অর্ডারের বাকি)</h2>';
  if (pd_table_exists($pdo, 'orders')) {
    $hasAgent = pd_has_col($pdo, 'orders', 'agent_id');
    $rows = $pdo->query("SELECT o.customer_name, o.customer_mobile, SUM(o.due) due, COUNT(*) orders"
      . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
      . " FROM orders o" . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=o.agent_id" : "")
      . " WHERE o.due>0 AND o.status<>'cancelled'"
      . " GROUP BY o.customer_name, o.customer_mobile" . ($hasAgent ? ", ag.name" : "")
      . " ORDER BY due DESC LIMIT 100")->fetchAll();
    echo '<div class="tbl"><table><tr><th>কাস্টমার</th>' . ($hasAgent ? '<th>মার্চেন্ট</th>' : '')
       . '<th>অর্ডার</th><th>পাওনা</th></tr>';
    foreach ($rows as $r) {
      echo '<tr><td><b>'.pd_show($r, ['customer_name']).'</b><br><small class="muted">'
         . pd_show($r, ['customer_mobile']).'</small></td>'
         . ($hasAgent ? '<td>'.e($r['agent_name'] ?? '—').'</td>' : '')
         . '<td>'.e($r['orders']).'</td><td><b>'.taka($r['due']).'</b></td></tr>';
    }
    if (!$rows) echo '<tr><td colspan="4">কারো কাছে পাওনা নেই।</td></tr>';
    echo '</table></div>';
  } else {
    echo '<p class="muted">অর্ডারের টেবিল এখনো তৈরি হয়নি।</p>';
  }
  echo '</div>';

  echo '<div class="card"><h2>সরবরাহকারীকে দেনা (ক্রয়ের বাকি)</h2>';
  if (pd_table_exists($pdo, 'purchases') && pd_has_col($pdo, 'purchases', 'due')) {
    $hasAgent = pd_has_col($pdo, 'purchases', 'agent_id');
    $rows = $pdo->query("SELECT p.supplier_name, SUM(p.due) due, COUNT(*) purchases"
      . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
      . " FROM purchases p" . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=p.agent_id" : "")
      . " WHERE p.due>0 GROUP BY p.supplier_name" . ($hasAgent ? ", ag.name" : "")
      . " ORDER BY due DESC LIMIT 100")->fetchAll();
    echo '<div class="tbl"><table><tr><th>সরবরাহকারী</th>' . ($hasAgent ? '<th>মার্চেন্ট</th>' : '')
       . '<th>ক্রয়</th><th>দেনা</th></tr>';
    foreach ($rows as $r) {
      echo '<tr><td><b>'.pd_show($r, ['supplier_name']).'</b></td>'
         . ($hasAgent ? '<td>'.e($r['agent_name'] ?? '—').'</td>' : '')
         . '<td>'.e($r['purchases']).'</td><td><b>'.taka($r['due']).'</b></td></tr>';
    }
    if (!$rows) echo '<tr><td colspan="4">কারো কাছে দেনা নেই।</td></tr>';
    echo '</table></div>';
  } else {
    echo '<p class="muted">ক্রয়ের টেবিল/বাকি কলাম এখনো তৈরি হয়নি।</p>';
  }
  echo '</div>';
  foot(); exit;
}

/* ---------- parties table exists ---------- */
$cols = pd_columns($pdo, 'parties');
$has = function (string $c) use ($cols): bool { return in_array($c, $cols, true); };
$hasAgent = $has('agent_id');
$typeCol = $has('type') ? 'type' : ($has('party_type') ? 'party_type' : null);
$dueKeys = ['due_amount', 'current_balance', 'balance', 'due', 'opening_balance'];

$q = trim((string)($_GET['q'] ?? ''));
$agentId = (int)($_GET['agent_id'] ?? 0);
$type = trim((string)($_GET['type'] ?? ''));

$where = []; $vals = [];
if ($hasAgent && $agentId > 0) { $where[] = 'p.agent_id=?'; $vals[] = $agentId; }
if ($typeCol && $type !== '') { $where[] = "p.$typeCol=?"; $vals[] = $type; }
if ($q !== '') {
  $like = pd_like($q); $parts = [];
  foreach (['name', 'mobile', 'phone', 'address'] as $c) {
    if ($has($c)) { $parts[] = "p.$c LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  }
  if ($hasAgent) { $parts[] = "ag.name LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  if ($parts) $where[] = '(' . implode(' OR ', $parts) . ')';
}
$whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';
$joinSql = $hasAgent ? " LEFT JOIN agents ag ON ag.id=p.agent_id" : '';

echo '<form class="card filter-bar" method="get">';
echo '<label>খুঁজুন (নাম/মোবাইল)<input name="q" value="'.e($q).'"></label>';
if ($hasAgent) { echo '<label>মার্চেন্ট<select name="agent_id">'; pd_agent_options($pdo, $agentId); echo '</select></label>'; }
if ($typeCol) {
  echo '<label>ধরন<select name="type"><option value="">সব</option>';
  foreach (['customer' => 'কাস্টমার (পাওনা)', 'supplier' => 'সরবরাহকারী (দেনা)'] as $v => $label) {
    echo '<option value="'.$v.'"'.($type === $v ? ' selected' : '').'>'.$label.'</option>';
  }
  echo '</select></label>';
}
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="parties.php">Clear</a></div></form>';

$st = $pdo->prepare("SELECT p.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
  . " FROM parties p$joinSql$whereSql ORDER BY p.id DESC LIMIT 500");
$st->execute($vals); $rows = $st->fetchAll();

$receivable = 0.0; $payable = 0.0;
foreach ($rows as $r) {
  $amt = (float)pd_first($r, $dueKeys, 0);
  $t = strtolower((string)pd_first($r, ['type', 'party_type'], ''));
  if ($t === 'supplier' || $t === 'payable') $payable += abs($amt);
  elseif ($t === 'customer' || $t === 'receivable') $receivable += abs($amt);
  elseif ($amt >= 0) $receivable += $amt; else $payable += abs($amt);
}
echo '<div class="grid" style="margin-bottom:14px">'
   . '<div class="card"><div class="muted">পার্টি সংখ্যা</div><div class="stat">'.count($rows).'</div></div>'
   . '<div class="card"><div class="muted">মোট পাওনা</div><div class="stat">'.taka($receivable).'</div></div>'
   . '<div class="card"><div class="muted">মোট দেনা</div><div class="stat">'.taka($payable).'</div></div>'
   . '</div>';

echo '<div class="tbl"><table><tr><th>নাম</th><th>ধরন</th>'
   . ($hasAgent ? '<th>মার্চেন্ট</th>' : '')
   . '<th>মোবাইল</th><th>বাকি / ব্যালান্স</th><th>তারিখ</th></tr>';
foreach ($rows as $r) {
  echo '<tr><td><b>'.pd_show($r, ['name', 'party_name']).'</b>'
     . (!empty($r['address']) ? '<br><small class="muted">'.e($r['address']).'</small>' : '') . '</td>'
     . '<td><span class="badge">'.pd_show($r, ['type', 'party_type']).'</span></td>';
  if ($hasAgent) {
    echo '<td>' . (!empty($r['agent_id'])
      ? '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>'
      : '—') . '</td>';
  }
  echo '<td>'.pd_show($r, ['mobile', 'phone']).'</td>'
     . '<td><b>'.pd_money_first($r, $dueKeys).'</b></td>'
     . '<td>'.pd_show($r, ['created_at', 'updated_at']).'</td></tr>';
}
if (!$rows) echo '<tr><td colspan="6">কোনো পার্টি পাওয়া যায়নি।</td></tr>';
echo '</table></div>';

/* ---------- Payments (when a payments table exists) ---------- */
$payTable = null;
foreach (['party_payments', 'party_transactions', 'payments'] as $t) {
  if (pd_table_exists($pdo, $t)) { $payTable = $t; break; }
}
echo '<div class="card" style="margin-top:14px"><h2>সাম্প্রতিক পেমেন্ট</h2>';
if (!$payTable) {
  echo '<p class="muted">পেমেন্টের টেবিল (party_payments) এখনো তৈরি হয়নি — মাইগ্রেশন হলে এখানে পেমেন্টের হিসাব দেখাবে।</p>';
} else {
  $hasParty = pd_has_col($pdo, $payTable, 'party_id');
  $sql = "SELECT pay.*" . ($hasParty ? ", pt.name party_name" : "")
       . " FROM `$payTable` pay"
       . ($hasParty ? " LEFT JOIN parties pt ON pt.id=pay.party_id" : "")
       . " ORDER BY pay.id DESC LIMIT 50";
  try {
    $pays = $pdo->query($sql)->fetchAll();
    echo '<div class="tbl"><table><tr><th>#</th><th>পার্টি</th><th>পরিমাণ</th><th>ধরন/মাধ্যম</th><th>নোট</th><th>তারিখ</th></tr>';
    foreach ($pays as $r) {
      echo '<tr><td>'.e($r['id'] ?? '—').'</td>'
         . '<td>'.e(pd_first($r, ['party_name'], '—')).'</td>'
         . '<td><b>'.pd_money_first($r, ['amount', 'paid', 'paid_amount']).'</b></td>'
         . '<td>'.pd_show($r, ['type', 'payment_type', 'method', 'payment_method']).'</td>'
         . '<td>'.pd_show($r, ['note', 'details']).'</td>'
         . '<td>'.pd_show($r, ['created_at', 'payment_date', 'date']).'</td></tr>';
    }
    if (!$pays) echo '<tr><td colspan="6">এখনো পেমেন্ট নেই।</td></tr>';
    echo '</table></div>';
  } catch (Throwable $ex) {
    echo '<p class="muted">পেমেন্ট পড়া যায়নি: '.e($ex->getMessage()).'</p>';
  }
}
echo '</div>';
foot();

