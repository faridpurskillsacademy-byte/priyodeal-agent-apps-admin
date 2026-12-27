<?php
declare(strict_types=1);
// Admin: ক্রয় (purchases) — list + item detail, search/filter by agent/date.
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

head('ক্রয়', 'purchases'); flash();
echo '<h1>ক্রয় <span class="orange">• Purchases</span></h1>';

if (!pd_table_exists($pdo, 'purchases')) {
  pd_not_migrated('ক্রয়', 'purchases');
  foot(); exit;
}
$hasAgent = pd_has_col($pdo, 'purchases', 'agent_id');
$hasItems = pd_table_exists($pdo, 'purchase_items');

/* ---------- Detail (?id=) ---------- */
$detailId = (int)($_GET['id'] ?? 0);
if ($detailId > 0) {
  $sql = "SELECT p.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, ag.shop_name agent_shop" : "")
       . " FROM purchases p"
       . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=p.agent_id" : "")
       . " WHERE p.id=?";
  $st = $pdo->prepare($sql); $st->execute([$detailId]); $p = $st->fetch();
  if (!$p) {
    echo '<div class="card">ক্রয় পাওয়া যায়নি। <a href="purchases.php">তালিকায় ফিরুন</a></div>';
    foot(); exit;
  }
  $total = (float)pd_first($p, ['total', 'grand_total'], 0);
  $paid  = (float)pd_first($p, ['paid', 'paid_amount'], 0);
  $due   = pd_first($p, ['due', 'due_amount']);
  $due   = $due === null ? max(0, $total - $paid) : (float)$due;

  echo '<p><a class="btn ghost" href="purchases.php">← সব ক্রয়</a></p>';
  echo '<div class="card"><h2>ক্রয় #'.e($p['id']).'</h2>';
  echo '<p>সরবরাহকারী: <b>'.pd_show($p, ['supplier_name', 'supplier']).'</b>'
     . ($hasAgent ? '<br>মার্চেন্ট: <b>'.e($p['agent_name'] ?? '—').'</b>'
        . (!empty($p['agent_shop']) ? ' ('.e($p['agent_shop']).')' : '')
        . (!empty($p['agent_id']) ? ' <a href="agent-detail.php?id='.e($p['agent_id']).'">মার্চেন্ট বিস্তারিত</a>' : '') : '')
     . '<br>তারিখ: '.pd_show($p, ['created_at', 'purchase_date', 'date'])
     . (!empty($p['note']) ? '<br>নোট: '.e($p['note']) : '')
     . '</p>';
  echo '<div class="grid">'
     . '<div class="card"><div class="muted">মোট</div><div class="stat">'.taka($total).'</div></div>'
     . '<div class="card"><div class="muted">পরিশোধিত</div><div class="stat">'.taka($paid).'</div></div>'
     . '<div class="card"><div class="muted">বাকি</div><div class="stat">'.taka($due).'</div></div>'
     . '</div>';

  echo '<h2 style="margin-top:18px">আইটেম</h2>';
  if (!$hasItems) {
    echo '<p class="muted">আইটেমের টেবিল (purchase_items) এখনো তৈরি হয়নি — শুধু মোট হিসাব দেখানো হচ্ছে।</p>';
  } else {
    $st = $pdo->prepare("SELECT * FROM purchase_items WHERE purchase_id=? ORDER BY id");
    $st->execute([$detailId]); $items = $st->fetchAll();
    echo '<div class="tbl"><table><tr><th>পণ্য</th><th>পরিমাণ</th><th>কেনা দাম</th><th>সাবটোটাল</th></tr>';
    foreach ($items as $it) {
      $qty = (float)pd_first($it, ['qty', 'quantity'], 0);
      $cost = (float)pd_first($it, ['cost', 'price', 'unit_cost'], 0);
      $sub = pd_first($it, ['subtotal', 'total']);
      echo '<tr><td><b>'.pd_show($it, ['product_name', 'name']).'</b></td>'
         . '<td>'.e($qty).'</td><td>'.taka($cost).'</td>'
         . '<td>'.taka($sub === null ? $qty * $cost : $sub).'</td></tr>';
    }
    if (!$items) echo '<tr><td colspan="4">এই ক্রয়ে কোনো আইটেম রেকর্ড নেই।</td></tr>';
    echo '</table></div>';
  }
  echo '</div>';
  foot(); exit;
}

/* ---------- List + filters ---------- */
$q = trim((string)($_GET['q'] ?? ''));
$agentId = (int)($_GET['agent_id'] ?? 0);
[$from,$to]=pd_date_range();
$dateCol = pd_has_col($pdo, 'purchases', 'created_at') ? 'p.created_at'
  : (pd_has_col($pdo, 'purchases', 'purchase_date') ? 'p.purchase_date' : null);

$where = []; $vals = [];
if ($hasAgent && $agentId > 0) { $where[] = 'p.agent_id=?'; $vals[] = $agentId; }
if ($q !== '') {
  $like = pd_like($q);
  $parts = ["CAST(p.id AS CHAR) LIKE ? ESCAPE '\\\\'"]; $vals[] = $like;
  if (pd_has_col($pdo, 'purchases', 'supplier_name')) { $parts[] = "p.supplier_name LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  if ($hasAgent) { $parts[] = "ag.name LIKE ? ESCAPE '\\\\'"; $vals[] = $like; }
  $where[] = '(' . implode(' OR ', $parts) . ')';
}
if ($dateCol && $from) { $where[] = "DATE($dateCol) >= ?"; $vals[] = $from; }
if ($dateCol && $to)   { $where[] = "DATE($dateCol) <= ?"; $vals[] = $to; }
$whereSql = $where ? ' WHERE ' . implode(' AND ', $where) : '';
$joinSql = $hasAgent ? " LEFT JOIN agents ag ON ag.id=p.agent_id" : '';

echo '<form class="card filter-bar" method="get">';
echo '<label>খুঁজুন (সরবরাহকারী/মার্চেন্ট/#)<input name="q" value="'.e($q).'"></label>';
if ($hasAgent) { echo '<label>মার্চেন্ট<select name="agent_id">'; pd_agent_options($pdo, $agentId); echo '</select></label>'; }
pd_preset_field(); echo '<label>তারিখ থেকে<input type="date" name="from" value="'.e($from ?? '').'"></label>';
echo '<label>তারিখ পর্যন্ত<input type="date" name="to" value="'.e($to ?? '').'"></label>';
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="purchases.php">Clear</a>'; pd_export_buttons('purchases'); echo '</div></form>';

$st = $pdo->prepare("SELECT COUNT(*) c, COALESCE(SUM(p.total),0) total, COALESCE(SUM(p.paid),0) paid"
  . (pd_has_col($pdo, 'purchases', 'due') ? ", COALESCE(SUM(p.due),0) due" : ", 0 due")
  . " FROM purchases p$joinSql$whereSql");
$st->execute($vals); $sum = $st->fetch();
echo '<div class="grid" style="margin-bottom:14px">'
   . '<div class="card"><div class="muted">ক্রয় সংখ্যা</div><div class="stat">'.e($sum['c']).'</div></div>'
   . '<div class="card"><div class="muted">মোট ক্রয়</div><div class="stat">'.taka($sum['total']).'</div></div>'
   . '<div class="card"><div class="muted">পরিশোধিত</div><div class="stat">'.taka($sum['paid']).'</div></div>'
   . '<div class="card"><div class="muted">বাকি</div><div class="stat">'.taka($sum['due']).'</div></div>'
   . '</div>';

$st = $pdo->prepare("SELECT p.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name" : "")
  . " FROM purchases p$joinSql$whereSql ORDER BY p.id DESC LIMIT 200");
$st->execute($vals); $rows = $st->fetchAll();

echo '<div class="tbl"><table><tr><th>#</th><th>সরবরাহকারী</th>'
   . ($hasAgent ? '<th>মার্চেন্ট</th>' : '')
   . '<th>মোট / পরিশোধিত / বাকি</th><th>তারিখ</th><th></th></tr>';
foreach ($rows as $r) {
  $total = (float)pd_first($r, ['total', 'grand_total'], 0);
  $paid = (float)pd_first($r, ['paid', 'paid_amount'], 0);
  $due = pd_first($r, ['due', 'due_amount']);
  echo '<tr><td>'.e($r['id']).'</td><td><b>'.pd_show($r, ['supplier_name', 'supplier']).'</b>'
     . (!empty($r['note']) ? '<br><small class="muted">'.e($r['note']).'</small>' : '') . '</td>';
  if ($hasAgent) {
    echo '<td>' . (!empty($r['agent_id'])
      ? '<a href="agent-detail.php?id='.e($r['agent_id']).'">'.e($r['agent_name'] ?? ('#'.$r['agent_id'])).'</a>'
      : '—') . '</td>';
  }
  echo '<td>'.taka($total).' / '.taka($paid).' / <b>'.taka($due === null ? max(0, $total - $paid) : $due).'</b></td>'
     . '<td>'.pd_show($r, ['created_at', 'purchase_date', 'date']).'</td>'
     . '<td><a class="btn ghost" href="purchases.php?id='.e($r['id']).'">বিস্তারিত</a></td></tr>';
}
if (!$rows) echo '<tr><td colspan="6">কোনো ক্রয় পাওয়া যায়নি।</td></tr>';
echo '</table></div>';
foot();

