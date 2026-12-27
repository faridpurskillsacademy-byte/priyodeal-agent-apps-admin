<?php
declare(strict_types=1);
// Admin: অর্ডার বিস্তারিত + print-friendly invoice view (?id=).
require_once __DIR__.'/includes/layout.php';
$a = require_admin();
$pdo = db(); pd_ensure_merchant_id($pdo);

$id = (int)($_GET['id'] ?? 0);
head('অর্ডার #'.$id, 'orders'); flash();

if (!pd_table_exists($pdo, 'orders') || $id <= 0) {
  echo '<div class="card">অর্ডার পাওয়া যায়নি। <a href="index.php?page=orders">অর্ডার তালিকায় ফিরুন</a></div>';
  foot(); exit;
}
$hasAgent = pd_has_col($pdo, 'orders', 'agent_id');
$sql = "SELECT o.*" . ($hasAgent ? ", CONCAT(ag.name,' (',CASE WHEN ag.account_type='personal' THEN COALESCE(NULLIF(ag.user_id,''),CONCAT('PD-',LPAD(ag.id,3,'0'))) ELSE COALESCE(NULLIF(ag.merchant_id,''),CONCAT('PDM-',LPAD(ag.id,3,'0'))) END,')') agent_name, ag.shop_name agent_shop, ag.mobile agent_mobile, ag.address agent_address" : "")
     . " FROM orders o" . ($hasAgent ? " LEFT JOIN agents ag ON ag.id=o.agent_id" : "")
     . " WHERE o.id=?";
$st = $pdo->prepare($sql); $st->execute([$id]); $o = $st->fetch();
if (!$o) {
  echo '<div class="card">অর্ডার #'.e($id).' পাওয়া যায়নি। <a href="index.php?page=orders">অর্ডার তালিকায় ফিরুন</a></div>';
  foot(); exit;
}

$items = [];
if (pd_table_exists($pdo, 'order_items')) {
  $st = $pdo->prepare("SELECT * FROM order_items WHERE order_id=? ORDER BY id");
  $st->execute([$id]); $items = $st->fetchAll();
}
$itemsTotal = 0.0;
foreach ($items as $it) {
  $sub = pd_first($it, ['subtotal', 'total']);
  $itemsTotal += $sub === null
    ? (float)pd_first($it, ['qty', 'quantity'], 0) * (float)pd_first($it, ['price', 'unit_price'], 0)
    : (float)$sub;
}
$subtotal = pd_first($o, ['subtotal']);
$subtotal = $subtotal === null ? $itemsTotal : (float)$subtotal;
$discount = (float)pd_first($o, ['discount'], 0);
$total = pd_first($o, ['total', 'grand_total']);
$total = $total === null ? max(0, $subtotal - $discount) : (float)$total;
$paid = (float)pd_first($o, ['paid', 'paid_amount'], 0);
$due = pd_first($o, ['due', 'due_amount']);
$due = $due === null ? max(0, $total - $paid) : (float)$due;

// Shop / invoice header: invoice_settings (if migrated) → agent → settings.
$inv = null;
if (pd_table_exists($pdo, 'invoice_settings')) {
  try {
    if ($hasAgent && !empty($o['agent_id']) && pd_has_col($pdo, 'invoice_settings', 'agent_id')) {
      $st = $pdo->prepare("SELECT * FROM invoice_settings WHERE agent_id=? ORDER BY id DESC LIMIT 1");
      $st->execute([(int)$o['agent_id']]); $inv = $st->fetch() ?: null;
    }
    if (!$inv) {
      $inv = $pdo->query("SELECT * FROM invoice_settings ORDER BY id DESC LIMIT 1")->fetch() ?: null;
    }
  } catch (Throwable $ex) { $inv = null; }
}
$settings = [];
if (pd_table_exists($pdo, 'settings')) {
  foreach ($pdo->query("SELECT skey,svalue FROM settings")->fetchAll() as $r) $settings[$r['skey']] = $r['svalue'];
}
$shopName = ($inv ? pd_first($inv, ['shop_name', 'business_name', 'name', 'invoice_title']) : null)
  ?? pd_first($o, ['agent_shop']) ?? pd_first($o, ['agent_name'])
  ?? ($settings['site_name'] ?? 'PriyoDeal');
$shopAddr = ($inv ? pd_first($inv, ['address', 'shop_address']) : null) ?? pd_first($o, ['agent_address']);
$shopPhone = ($inv ? pd_first($inv, ['phone', 'mobile', 'whatsapp']) : null)
  ?? pd_first($o, ['agent_mobile']) ?? ($settings['support_whatsapp'] ?? null);
$invFooter = $inv ? pd_first($inv, ['footer_note', 'footer', 'note', 'terms']) : null;

echo '<style>@media print{header.top,footer,.no-print{display:none!important}body{background:#fff}.wrap{max-width:100%;padding:0}.card{box-shadow:none;border:0}}</style>';
echo '<p class="no-print"><a class="btn ghost" href="index.php?page=orders">← সব অর্ডার</a> '
   . '<button class="btn" onclick="window.print()">🖨️ ইনভয়েস প্রিন্ট</button>'
   . ($hasAgent && !empty($o['agent_id']) ? ' <a class="btn ghost" href="agent-detail.php?id='.e($o['agent_id']).'">মার্চেন্ট বিস্তারিত</a>' : '')
   . '</p>';

echo '<div class="card">';
echo '<div style="display:flex;justify-content:space-between;flex-wrap:wrap;gap:12px">'
   . '<div><h1 style="margin:0">'.e($shopName).'</h1>'
   . ($shopAddr ? '<div class="muted">'.e($shopAddr).'</div>' : '')
   . ($shopPhone ? '<div class="muted">মোবাইল/WhatsApp: '.e($shopPhone).'</div>' : '')
   . '</div>'
   . '<div style="text-align:right"><h2 style="margin:0">ইনভয়েস #'.e($o['id']).'</h2>'
   . '<div class="muted">তারিখ: '.pd_show($o, ['created_at', 'order_date', 'date']).'</div>'
   . '<span class="badge">'.pd_show($o, ['status']).'</span></div></div>';

echo '<hr style="border:0;border-top:1px solid #dbe6f5;margin:16px 0">';
echo '<p>কাস্টমার: <b>'.pd_show($o, ['customer_name', 'customer']).'</b>'
   . '<br>মোবাইল: '.pd_show($o, ['customer_mobile', 'customer_phone', 'mobile'])
   . ($hasAgent ? '<br>মার্চেন্ট: <b>'.e($o['agent_name'] ?? '—').'</b>'
      . (!empty($o['agent_shop']) ? ' ('.e($o['agent_shop']).')' : '') : '')
   . '<br>পেমেন্ট মাধ্যম: '.pd_show($o, ['payment_method', 'payment_type'])
   . (!empty($o['note']) ? '<br>নোট: '.e($o['note']) : '')
   . '</p>';

echo '<div class="tbl"><table><tr><th>#</th><th>পণ্য</th><th>পরিমাণ</th><th>দাম</th><th>সাবটোটাল</th></tr>';
$n = 0;
foreach ($items as $it) {
  $n++;
  $qty = (float)pd_first($it, ['qty', 'quantity'], 0);
  $price = (float)pd_first($it, ['price', 'unit_price'], 0);
  $sub = pd_first($it, ['subtotal', 'total']);
  echo '<tr><td>'.$n.'</td><td><b>'.pd_show($it, ['product_name', 'name']).'</b></td>'
     . '<td>'.e($qty).'</td><td>'.taka($price).'</td>'
     . '<td>'.taka($sub === null ? $qty * $price : $sub).'</td></tr>';
}
if (!$items) {
  echo '<tr><td colspan="5">আইটেমের রেকর্ড নেই'
     . (pd_table_exists($pdo, 'order_items') ? '।' : ' (order_items টেবিল এখনো তৈরি হয়নি)।')
     . ' নিচে অর্ডারের মোট হিসাব দেখানো হচ্ছে।</td></tr>';
}
echo '</table></div>';

echo '<div style="max-width:360px;margin-left:auto;margin-top:14px"><div class="tbl"><table>'
   . '<tr><td>সাবটোটাল</td><td style="text-align:right">'.taka($subtotal).'</td></tr>'
   . '<tr><td>ডিসকাউন্ট</td><td style="text-align:right">'.taka($discount).'</td></tr>'
   . '<tr><td><b>মোট</b></td><td style="text-align:right"><b>'.taka($total).'</b></td></tr>'
   . '<tr><td>পরিশোধিত</td><td style="text-align:right">'.taka($paid).'</td></tr>'
   . '<tr><td><b>বাকি</b></td><td style="text-align:right"><b>'.taka($due).'</b></td></tr>'
   . '</table></div></div>';

if ($invFooter) echo '<p class="muted" style="margin-top:16px">'.e($invFooter).'</p>';
echo '<p class="muted" style="margin-top:16px">ধন্যবাদ! • PriyoDeal</p>';
echo '</div>';
foot();
