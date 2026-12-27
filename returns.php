<?php
declare(strict_types=1);
// Admin: রিটার্ন (returns) — list when the returns table exists.
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

head('রিটার্ন', 'returns'); flash();
echo '<h1>রিটার্ন <span class="orange">• Returns</span></h1>';

$table = null;
foreach (['returns', 'order_returns', 'product_returns', 'sale_returns'] as $t) {
  if (pd_table_exists($pdo, $t)) { $table = $t; break; }
}
if (!$table) {
  pd_not_migrated('রিটার্ন', 'returns');
  foot(); exit;
}
$cols = pd_columns($pdo, $table);
$has = function (string $c) use ($cols): bool { return in_array($c, $cols, true); };
$hasAgent = $has('agent_id');

$q = trim((string)($_GET['q'] ?? ''));
$agentId = (int)($_GET['agent_id'] ?? 0);
$status = trim((string)($_GET['status'] ?? ''));

$where = []; $vals = [];
if ($hasAgent && $agentId > 0) { $where[] = 'r.agent_id=?'; $vals[] = $agentId; }
if ($has('status') && $status !== '') { $where[] = 'r.status=?'; $vals[] = $status; }
if ($q !== '') {
  $like = pd_like($q); $parts = ["CAST(r.id AS CHAR) LIKE ? ESCAPE '\\\\'"]; $vals[] = $like;
  foreach (['product_name', 'customer_name', 'reason', 'note'] as $c) {
    if ($has($c)) { $parts[] = "r.$c LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  }
  if ($hasAgent) { $parts[] = "ag.name LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  $where[] = '(' . implode(' OR ', $parts) . ')';
}
$whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';
$joinSql = $hasAgent ? " LEFT JOIN agents ag ON ag.id=r.agent_id" : '';

echo '<form class="card filter-bar" method="get">';
echo '<label>খুঁজুন<input name="q" value="'.e($q).'"></label>';
if ($hasAgent) { echo '<label>মার্চেন্ট<select name="agent_id">'; pd_agent_options($pdo, $agentId); echo '</select></label>'; }
if ($has('status')) echo '<label>স্ট্যাটাস<input name="status" value="'.e($status).'" placeholder="pending / approved / rejected"></label>';
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="returns.php">Clear</a></div></form>';

$st = $pdo->prepare("SELECT r.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
  . " FROM `$table` r$joinSql$whereSql ORDER BY r.id DESC LIMIT 300");
$st->execute($vals); $rows = $st->fetchAll();

$refundTotal = 0.0;
foreach ($rows as $r) $refundTotal += (float)pd_first($r, ['refund_amount', 'amount', 'total', 'refund'], 0);
echo '<div class="grid" style="margin-bottom:14px">'
   . '<div class="card"><div class="muted">রিটার্ন সংখ্যা</div><div class="stat">'.count($rows).'</div></div>'
   . '<div class="card"><div class="muted">রিফান্ড/পরিমাণ মোট</div><div class="stat">'.taka($refundTotal).'</div></div>'
   . '</div>';

echo '<div class="tbl"><table><tr><th>#</th><th>অর্ডার</th><th>পণ্য / কাস্টমার</th>'
   . ($hasAgent ? '<th>মার্চেন্ট</th>' : '')
   . '<th>পরিমাণ (qty)</th><th>রিফান্ড</th><th>কারণ</th><th>স্ট্যাটাস</th><th>তারিখ</th></tr>';
foreach ($rows as $r) {
  $orderId = pd_first($r, ['order_id']);
  echo '<tr><td>'.e($r['id'] ?? '—').'</td>'
     . '<td>' . ($orderId ? '<a href="order-detail.php?id='.e($orderId).'">অর্ডার #'.e($orderId).'</a>' : '—') . '</td>'
     . '<td><b>'.pd_show($r, ['product_name', 'name']).'</b>'
     . (pd_first($r, ['customer_name']) ? '<br><small class="muted">'.e($r['customer_name']).'</small>' : '')
     . '</td>';
  if ($hasAgent) {
    echo '<td>' . (!empty($r['agent_id'])
      ? '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>'
      : '—') . '</td>';
  }
  echo '<td>'.pd_show($r, ['qty', 'quantity']).'</td>'
     . '<td><b>'.pd_money_first($r, ['refund_amount', 'amount', 'total', 'refund']).'</b></td>'
     . '<td>'.pd_show($r, ['reason', 'note']).'</td>'
     . '<td><span class="badge">'.pd_show($r, ['status']).'</span></td>'
     . '<td>'.pd_show($r, ['created_at', 'return_date', 'date']).'</td></tr>';
}
if (!$rows) echo '<tr><td colspan="9">কোনো রিটার্ন পাওয়া যায়নি।</td></tr>';
echo '</table></div>';
foot();

