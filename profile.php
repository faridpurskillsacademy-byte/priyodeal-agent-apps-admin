<?php
declare(strict_types=1);
// Admin: User/Merchant Profile (?id=) — business=Merchant Profile, personal=User Profile.
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

$id = (int)($_GET['id'] ?? 0);

if (!pd_table_exists($pdo, 'agents') || $id <= 0) {
  head('User Profile', 'super-users'); flash();
  echo '<div class="card">Profile পাওয়া যায়নি। <a href="super-admin.php?tab=users">User তালিকায় ফিরুন</a></div>';
  foot(); exit;
}
$hasBc = pd_table_exists($pdo, 'business_categories') && pd_has_col($pdo, 'agents', 'business_category_id');
$sql = "SELECT ag.*" . ($hasBc ? ", bc.name_bn bc_name_bn, bc.name_en bc_name_en, bc.icon bc_icon" : "")
     . " FROM agents ag" . ($hasBc ? " LEFT JOIN business_categories bc ON bc.id=ag.business_category_id" : "")
     . " WHERE ag.id=?";
$st = $pdo->prepare($sql); $st->execute([$id]); $ag = $st->fetch();
if (!$ag) {
  head('User Profile', 'super-users'); flash();
  echo '<div class="card">Profile #'.e($id).' পাওয়া যায়নি। <a href="super-admin.php?tab=users">User তালিকায় ফিরুন</a></div>';
  foot(); exit;
}
$isMerchant = (($ag['account_type'] ?? '') === 'business');
$profileTitle = $isMerchant ? 'Merchant Profile' : 'User Profile';
$backUrl = $isMerchant ? 'super-admin.php?tab=merchants' : 'super-admin.php?tab=users';
$backLabel = $isMerchant ? '← সব মার্চেন্ট' : '← সব User';
head($profileTitle, $isMerchant ? 'super-merchants' : 'super-users'); flash();

/** Prepared single-value query, 0 when the table/column is not migrated yet. */
$scalar = function (string $table, string $sql) use ($pdo, $id) {
  if (!pd_table_exists($pdo, $table) || !pd_has_col($pdo, $table, 'agent_id')) return 0;
  try {
    $st = $pdo->prepare($sql); $st->execute([$id]);
    return $st->fetchColumn() ?: 0;
  } catch (Throwable $ex) { return 0; }
};

$sales   = $scalar('orders', "SELECT COALESCE(SUM(total),0) FROM orders WHERE agent_id=? AND status<>'cancelled'");
$due     = $scalar('orders', "SELECT COALESCE(SUM(due),0) FROM orders WHERE agent_id=? AND status<>'cancelled'");
$ordOk   = $scalar('orders', "SELECT COUNT(*) FROM orders WHERE agent_id=? AND status<>'cancelled'");
$ordAll  = $scalar('orders', "SELECT COUNT(*) FROM orders WHERE agent_id=?");
$ordCanc = (int)$ordAll - (int)$ordOk;
$products = $scalar('products', "SELECT COUNT(*) FROM products WHERE agent_id=?");
$productsActive = pd_has_col($pdo, 'products', 'status')
  ? $scalar('products', "SELECT COUNT(*) FROM products WHERE agent_id=? AND status='active'") : $products;
$purchases = $scalar('purchases', "SELECT COALESCE(SUM(total),0) FROM purchases WHERE agent_id=?");
$purchaseDue = pd_has_col($pdo, 'purchases', 'due')
  ? $scalar('purchases', "SELECT COALESCE(SUM(due),0) FROM purchases WHERE agent_id=?") : 0;
$staffCount = $scalar('staff', "SELECT COUNT(*) FROM staff WHERE agent_id=?");
$cashIn  = $scalar('cashbook', "SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE agent_id=? AND type='income'");
$cashOut = $scalar('cashbook', "SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE agent_id=? AND type='expense'");

echo '<p><a class="btn ghost" href="'.e($backUrl).'">'.e($backLabel).'</a></p>';
echo '<div class="card"><p class="muted" style="margin:0">'.e($profileTitle).'</p>'
   . '<h1 style="margin-top:0">'.e(pd_person_label($ag))
   . ' <span class="badge">'.pd_show($ag, ['status']).'</span></h1>'
   . '<p>' . ($isMerchant ? 'দোকান: <b>'.pd_show($ag, ['shop_name']).'</b>' : 'Account Type: <b>Personal</b>')
   . ($isMerchant && $hasBc && !empty($ag['bc_name_bn'])
      ? '<br>ব্যবসার ধরন: <span class="badge">'.e(trim(($ag['bc_icon'] ?? '').' '.$ag['bc_name_bn'])).'</span>' : '')
   . '<br>মোবাইল: '.pd_show($ag, ['mobile']) . ' • ইমেইল: '.pd_show($ag, ['email'])
   . (!empty($ag['address']) ? '<br>ঠিকানা: '.e($ag['address']) : '')
   . '<br><small class="muted">রেজিস্ট্রেশন: '.pd_show($ag, ['created_at']).'</small></p></div>';

$cards = [
  ['মোট বিক্রি (cancelled বাদে)', taka($sales)],
  ['বাকি (due)', taka($due)],
  ['অর্ডার', $ordOk . ($ordCanc > 0 ? ' (+'.$ordCanc.' cancelled)' : '')],
  ['নিজের পণ্য', $productsActive . ' active / ' . $products . ' মোট'],
  ['মোট ক্রয়', taka($purchases)],
  ['ক্রয়ের বাকি', taka($purchaseDue)],
  ['স্টাফ', $staffCount],
  ['ক্যাশ ব্যালান্স', taka((float)$cashIn - (float)$cashOut)],
];
echo '<div class="grid" style="margin:14px 0">';
foreach ($cards as $c) {
  echo '<div class="card"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div>';
}
echo '</div>';

echo '<div class="card" style="margin-bottom:14px"><h2>সাম্প্রতিক অর্ডার</h2>';
if (pd_table_exists($pdo, 'orders') && pd_has_col($pdo, 'orders', 'agent_id')) {
  $st = $pdo->prepare("SELECT * FROM orders WHERE agent_id=? ORDER BY id DESC LIMIT 15");
  $st->execute([$id]); $rows = $st->fetchAll();
  echo '<div class="tbl"><table><tr><th>#</th><th>কাস্টমার</th><th>মোট / বাকি</th><th>স্ট্যাটাস</th><th>তারিখ</th><th></th></tr>';
  foreach ($rows as $r) {
    echo '<tr><td>'.e($r['id']).'</td><td>'.pd_show($r, ['customer_name'])
       . '<br><small class="muted">'.pd_show($r, ['customer_mobile']).'</small></td>'
       . '<td>'.taka(pd_first($r, ['total'], 0)).' / বাকি '.taka(pd_first($r, ['due'], 0)).'</td>'
       . '<td><span class="badge">'.pd_show($r, ['status']).'</span></td>'
       . '<td>'.pd_show($r, ['created_at']).'</td>'
       . '<td><a class="btn ghost" href="order-detail.php?id='.e($r['id']).'">বিস্তারিত</a></td></tr>';
  }
  if (!$rows) echo '<tr><td colspan="6">এখনো অর্ডার নেই।</td></tr>';
  echo '</table></div>';
} else {
  echo '<p class="muted">অর্ডারের টেবিল এখনো তৈরি হয়নি।</p>';
}
echo '</div>';

echo '<div class="grid" style="grid-template-columns:repeat(auto-fit,minmax(300px,1fr))">';
echo '<div class="card"><h2>সাম্প্রতিক ক্রয়</h2>';
if (pd_table_exists($pdo, 'purchases') && pd_has_col($pdo, 'purchases', 'agent_id')) {
  $st = $pdo->prepare("SELECT * FROM purchases WHERE agent_id=? ORDER BY id DESC LIMIT 10");
  $st->execute([$id]); $rows = $st->fetchAll();
  foreach ($rows as $r) {
    echo '<p><a href="purchases.php?id='.e($r['id']).'">ক্রয় #'.e($r['id']).'</a> — '
       . pd_show($r, ['supplier_name', 'supplier']) . ' • ' . taka(pd_first($r, ['total'], 0))
       . ' <small class="muted">'.pd_show($r, ['created_at']).'</small></p>';
  }
  if (!$rows) echo '<p class="muted">এখনো ক্রয় নেই।</p>';
} else {
  echo '<p class="muted">ক্রয়ের টেবিল এখনো তৈরি হয়নি।</p>';
}
echo '</div>';

echo '<div class="card"><h2>Low stock পণ্য (≤৫)</h2>';
if (pd_table_exists($pdo, 'products') && pd_has_col($pdo, 'products', 'agent_id')) {
  $st = $pdo->prepare("SELECT * FROM products WHERE agent_id=? AND stock<=5"
    . (pd_has_col($pdo, 'products', 'status') ? " AND status='active'" : "")
    . " ORDER BY stock ASC LIMIT 15");
  $st->execute([$id]); $rows = $st->fetchAll();
  foreach ($rows as $r) {
    echo '<p>'.e($r['name']).' — <b class="orange">'.e($r['stock']).'</b> '.pd_show($r, ['unit'], '').'</p>';
  }
  if (!$rows) echo '<p class="muted">Low stock পণ্য নেই।</p>';
} else {
  echo '<p class="muted">পণ্যের টেবিল এখনো তৈরি হয়নি।</p>';
}
echo '</div></div>';
foot();
