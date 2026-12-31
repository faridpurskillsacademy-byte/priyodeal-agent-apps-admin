<?php
/* PriyoDeal Super Admin — doc-er 21 section live.
   Same MySQL as APK API: admin-e change -> APK-te, APK order -> admin-e. */
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/super.php';
require_once __DIR__.'/includes/upload.php';
require_once __DIR__.'/includes/roles.php';
require_once __DIR__.'/includes/p0.php';
require_once __DIR__.'/includes/security.php';
require_once __DIR__.'/includes/business_categories.php';
$a = require_admin();
$pdo = db();
ensure_business_categories($pdo); // doctor enum + legacy doctor backfill
pd_super_schema($pdo); pd_ensure_merchant_id($pdo); pd_ensure_role($pdo); pd_p0_schema($pdo);
$tab = $_GET['tab'] ?? 'dashboard';
if ($tab === 'dashboard' && empty($_GET['mod'])) { header('Location: index.php?page=dashboard'); exit; } // merged into single Dashboard
$mod = $_GET['mod'] ?? '';
$modules = pd_modules();
$q = function (string $sql, array $p = []) use ($pdo) {
  try { $st = $pdo->prepare($sql); $st->execute($p); return $st->fetchColumn(); }
  catch (Throwable $ex) { return 0; }
};
$rows = function (string $sql, array $p = []) use ($pdo) {
  try { $st = $pdo->prepare($sql); $st->execute($p); return $st->fetchAll(); }
  catch (Throwable $ex) { return []; }
};
$cards = function (array $list): void { pd_stat_cards($list); };
$modLinks = function (array $keys) use ($modules, $tab): void { /* modules are in sidebar menu only */ };

/* ---------- POST actions ---------- */
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
  csrf_check(); $act = $_POST['action'] ?? '';
  try {
    if ($act === 'crud_save' && isset($modules[$_POST['mod'] ?? ''])) {
      $m = $modules[$_POST['mod']]; $id = (int)($_POST['id'] ?? 0); $data = [];
      foreach ($m['fields'] as $f => $def) {
        $v = trim((string)($_POST[$f] ?? ''));
        if ($def[1] === 'image') { $ex=null; if($id){$st=$pdo->prepare("SELECT `$f` FROM `{$m['table']}` WHERE id=?");$st->execute([$id]);$ex=$st->fetchColumn()?:null;} $data[$f]=pd_handle_image_upload($f.'_file',$_POST['mod'],$ex); }
        elseif ($def[1] === 'number' || $def[1] === 'fk') $data[$f] = $v === '' ? null : (float)$v;
        elseif ($def[1] === 'datetime') $data[$f] = $v === '' ? null : str_replace('T',' ',$v).(strlen($v)===16?':00':'');
        else $data[$f] = $v === '' ? null : $v;
      }
      // NOT NULL title-ish fields: keep empty string instead of null.
      foreach (['title','name','code','subject','question','slug','account_name','entry_date'] as $req)
        if (array_key_exists($req,$data) && $data[$req] === null) $data[$req] = $req==='entry_date' ? date('Y-m-d') : '';
      $fields = array_keys($data);
      if ($id) {
        $set = implode(',', array_map(fn($f)=>"`$f`=?", $fields));
        $pdo->prepare("UPDATE `{$m['table']}` SET $set WHERE id=?")->execute([...array_values($data),$id]);
      } else {
        $marks = implode(',', array_fill(0,count($fields),'?'));
        $pdo->prepare("INSERT INTO `{$m['table']}`(`".implode('`,`',$fields)."`) VALUES($marks)")->execute(array_values($data));
      }
      log_activity('admin',(int)$a['id'],'super_crud_save',$_POST['mod'].':'.($id?:'new'));
      $_SESSION['ok'] = $m['title'].' সেভ হয়েছে।';
    } elseif ($act === 'crud_delete' && isset($modules[$_POST['mod'] ?? ''])) {
      $m = $modules[$_POST['mod']];
      $pdo->prepare("DELETE FROM `{$m['table']}` WHERE id=?")->execute([(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'super_crud_delete',$_POST['mod'].':'.$_POST['id']);
      $_SESSION['ok'] = 'মুছে গেছে।';
    } elseif ($act === 'agent_status') {
      $s = in_array($_POST['status'] ?? '', ['pending','active','blocked'], true) ? $_POST['status'] : 'pending';
      $pdo->prepare("UPDATE agents SET status=? WHERE id=?")->execute([$s,(int)$_POST['id']]);
      if (pd_has_col($pdo,'agents','kyc_status') && isset($_POST['kyc']))
        $pdo->prepare("UPDATE agents SET kyc_status=? WHERE id=?")->execute([$_POST['kyc'],(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'super_agent_status',$_POST['id'].':'.$s);
      $_SESSION['ok'] = 'ইউজার/মার্চেন্ট আপডেট হয়েছে।';
    } elseif ($act === 'order_status') {
      $s = in_array($_POST['status'] ?? '', ['pending','confirmed','processing','ready','shipped','delivered','cancelled','returned','exchanged','refunded'], true) ? $_POST['status'] : 'pending';
      $pdo->prepare("UPDATE orders SET status=? WHERE id=?")->execute([$s,(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'super_order_status',$_POST['id'].':'.$s);
      $_SESSION['ok'] = 'অর্ডার স্ট্যাটাস আপডেট হয়েছে।';
    } elseif ($act === 'product_featured') {
      $pdo->prepare("UPDATE products SET featured=1-featured WHERE id=?")->execute([(int)$_POST['id']]);
      $_SESSION['ok'] = 'Featured আপডেট হয়েছে।';
    } elseif ($act === 'settings_save') {
      $st = $pdo->prepare("INSERT INTO settings(skey,svalue) VALUES(?,?) ON DUPLICATE KEY UPDATE svalue=VALUES(svalue)");
      foreach ($_POST as $k => $v) if (str_starts_with($k,'set_')) $st->execute([substr($k,4), trim((string)$v)]);
      log_activity('admin',(int)$a['id'],'super_settings','');
      $_SESSION['ok'] = 'সেটিংস সেভ হয়েছে।';
    } elseif ($act === 'product_status') {
      $st2 = in_array($_POST['status'] ?? '', ['active','pending','inactive','blocked'], true) ? $_POST['status'] : 'pending';
      $pdo->prepare("UPDATE products SET status=? WHERE id=?")->execute([$st2,(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'product_status',$_POST['id'].':'.$st2);
      $_SESSION['ok'] = 'Product approval status update.';
    } elseif ($act === 'totp_setup') {
      $secret = pd_base32_encode(random_bytes(20));
      $pdo->prepare("UPDATE admins SET totp_secret=?, totp_enabled=0 WHERE id=?")->execute([$secret,(int)$a['id']]);
      $_SESSION['totp_secret_once'] = $secret;
      $_SESSION['ok'] = '2FA secret toiri. Authenticator-e add kore code diye enable koro.';
    } elseif ($act === 'totp_enable') {
      $st2=$pdo->prepare("SELECT totp_secret FROM admins WHERE id=?"); $st2->execute([(int)$a['id']]);
      if (pd_totp_verify((string)$st2->fetchColumn(), $_POST['totp'] ?? '')) {
        $pdo->prepare("UPDATE admins SET totp_enabled=1 WHERE id=?")->execute([(int)$a['id']]);
        unset($_SESSION['totp_secret_once']); $_SESSION['ok']='2FA chalu hoise.';
      } else $_SESSION['err']='2FA code mile nai.';
    } elseif ($act === 'totp_disable') {
      $st2=$pdo->prepare("SELECT totp_secret FROM admins WHERE id=?"); $st2->execute([(int)$a['id']]);
      if (pd_totp_verify((string)$st2->fetchColumn(), $_POST['totp'] ?? '')) {
        $pdo->prepare("UPDATE admins SET totp_enabled=0, totp_secret=NULL WHERE id=?")->execute([(int)$a['id']]);
        $_SESSION['ok']='2FA bondho hoise.';
      } else $_SESSION['err']='2FA code mile nai.';
    } elseif ($act === 'api_key_create') {
      $plain = 'pd_'.bin2hex(random_bytes(24));
      $pdo->prepare("INSERT INTO admin_api_keys(label,key_hash) VALUES(?,?)")
        ->execute([trim($_POST['label'] ?? 'API Key') ?: 'API Key', hash('sha256',$plain)]);
      $_SESSION['api_key_once'] = $plain;
      log_activity('admin',(int)$a['id'],'api_key_create','');
      $_SESSION['ok']='API key toiri, ekbar-i dekhabe.';
    } elseif ($act === 'api_key_revoke') {
      $pdo->prepare("UPDATE admin_api_keys SET status='revoked' WHERE id=?")->execute([(int)$_POST['id']]);
      $_SESSION['ok']='API key revoke hoise.';
    } elseif ($act === 'db_backup') {
      $tables = $pdo->query("SHOW TABLES")->fetchAll(PDO::FETCH_COLUMN);
      header('Content-Type: application/sql');
      header('Content-Disposition: attachment; filename="priyodeal-backup-'.date('Ymd-His').'.sql"');
      echo "-- PriyoDeal backup ".date('c')."\nSET FOREIGN_KEY_CHECKS=0;\n";
      foreach ($tables as $t) {
        $create = $pdo->query("SHOW CREATE TABLE `$t`")->fetch(PDO::FETCH_NUM);
        echo "\nDROP TABLE IF EXISTS `$t`;\n".$create[1].";\n";
        foreach ($pdo->query("SELECT * FROM `$t`") as $row) {
          $vals = array_map(fn($v)=>$v===null?'NULL':$pdo->quote((string)$v), array_values($row));
          echo "INSERT INTO `$t` VALUES(".implode(',',$vals).");\n";
        }
      }
      log_activity('admin',(int)$a['id'],'db_backup','');
      exit;
    } elseif ($act === 'referral_generate') {
      // 3-level referral tree from agents.referred_by + commission on approved orders.
      $created = 0;
      $agents = $rows("SELECT id,referred_by FROM agents WHERE referred_by IS NOT NULL AND referred_by>0");
      $parent = []; foreach ($rows("SELECT id,referred_by FROM agents") as $r) $parent[(int)$r['id']] = (int)($r['referred_by'] ?? 0);
      $ins = $pdo->prepare("INSERT IGNORE INTO referrals(agent_id,referred_agent_id,level,code) VALUES(?,?,?,?)");
      foreach ($agents as $r) {
        $cur = (int)$r['referred_by']; $child = (int)$r['id'];
        for ($lvl = 1; $lvl <= 3 && $cur > 0; $lvl++) {
          $ins->execute([$cur,$child,$lvl,'REF'.$cur]); $created += $ins->rowCount();
          $cur = $parent[$cur] ?? 0;
        }
      }
      $_SESSION['ok'] = "Referral tree তৈরি: নতুন $created টি Level 1/2/3 সম্পর্ক।";
    } elseif ($act === 'commission_generate') {
      $set = []; foreach ($rows("SELECT * FROM settings") as $r) $set[$r['skey']] = $r['svalue'];
      $rates = [1=>(float)($set['referral_level1_percent'] ?? 5),2=>(float)($set['referral_level2_percent'] ?? 3),3=>(float)($set['referral_level3_percent'] ?? 2)];
      $made = 0;
      foreach ($rows("SELECT o.id,o.agent_id,o.total FROM orders o WHERE o.status IN ('confirmed','delivered') AND o.agent_id IS NOT NULL") as $o) {
        foreach ($rows("SELECT agent_id,level FROM referrals WHERE referred_agent_id=?", [(int)$o['agent_id']]) as $ref) {
          $amt = round((float)$o['total'] * ($rates[(int)$ref['level']] ?? 0) / 100, 2);
          if ($amt <= 0) continue;
          $exists = $q("SELECT COUNT(*) FROM commissions WHERE agent_id=? AND source_type='order' AND source_id=? AND level=?",
            [(int)$ref['agent_id'],(int)$o['id'],(int)$ref['level']]);
          if (!$exists) {
            $pdo->prepare("INSERT INTO commissions(agent_id,source_type,source_id,level,amount,status) VALUES(?,'order',?,?,?,'pending')")
              ->execute([(int)$ref['agent_id'],(int)$o['id'],(int)$ref['level'],$amt]);
            $made++;
          }
        }
      }
      $_SESSION['ok'] = "Commission তৈরি: $made টি pending (approve করলে payable)।";
    } elseif ($act === 'auto_accounting') {
      // Auto ledger from orders + cashbook (idempotent by ref).
      $made = 0;
      foreach ($rows("SELECT id,total,created_at FROM orders WHERE status<>'cancelled'") as $o) {
        if (!$q("SELECT COUNT(*) FROM ledger_entries WHERE ref_type='order' AND ref_id=?", [(int)$o['id']])) {
          $pdo->prepare("INSERT INTO ledger_entries(entry_date,account_name,voucher_type,debit,credit,ref_type,ref_id,note) VALUES(?, 'Sales','receipt',0,?,'order',?,?)")
            ->execute([substr((string)$o['created_at'],0,10),(float)$o['total'],(int)$o['id'],'Auto: order #'.$o['id']]);
          $made++;
        }
      }
      foreach ($rows("SELECT id,type,category,amount,entry_date FROM cashbook") as $c) {
        if (!$q("SELECT COUNT(*) FROM ledger_entries WHERE ref_type='cashbook' AND ref_id=?", [(int)$c['id']])) {
          $pdo->prepare("INSERT INTO ledger_entries(entry_date,account_name,voucher_type,debit,credit,ref_type,ref_id,note) VALUES(?,?,?,?,?,'cashbook',?,?)")
            ->execute([$c['entry_date'],$c['category'] ?: 'Cashbook',$c['type']==='income'?'receipt':'payment',
              $c['type']==='expense'?(float)$c['amount']:0,$c['type']==='income'?(float)$c['amount']:0,
              (int)$c['id'],'Auto: cashbook #'.$c['id']]);
          $made++;
        }
      }
      $_SESSION['ok'] = "Auto Accounting: $made টি ledger entry তৈরি।";
    }
  } catch (Throwable $ex) { $_SESSION['err'] = $ex->getMessage(); }
  $back = 'super-admin.php?tab='.urlencode($tab).($mod ? '&mod='.urlencode($mod) : '');
  header('Location: '.$back); exit;
}

/* ---------- Generic CRUD renderer ---------- */
function pd_crud(PDO $pdo, string $key, array $m, string $tab): void {
  $edit = null;
  if (!empty($_GET['edit'])) {
    $st = $pdo->prepare("SELECT * FROM `{$m['table']}` WHERE id=?");
    $st->execute([(int)$_GET['edit']]); $edit = $st->fetch() ?: null;
  }
  echo '<h2>'.e($m['title']).'</h2><p><a class="btn" href="super-admin.php?tab='.e($tab).'&mod='.e($key).'&add=1">+ Add New</a></p>';
  if ($edit || !empty($_GET['add'])) {
  echo '<form class="card form-grid" method="post" enctype="multipart/form-data" style="width:100%">'.csrf_field()
     . '<input type="hidden" name="action" value="crud_save"><input type="hidden" name="mod" value="'.e($key).'">'
     . '<input type="hidden" name="id" value="'.e($edit['id'] ?? '').'"><h3 style="grid-column:1/-1;margin:0">'.($edit ? 'Edit' : 'নতুন যোগ করুন').'</h3>';
  foreach ($m['fields'] as $f => $def) {
    $v = $edit[$f] ?? '';
    echo '<label>'.e($def[0]);
    if ($def[1] === 'fk') {
      $tbl = $def[2] ?? 'agents';
      echo '<select name="'.e($f).'" class="pd-searchable"><option value="">— Select —</option>';
      try {
        $cols = pd_columns($pdo, $tbl);
        $labelCols = array_values(array_intersect(['name','merchant_id','user_id','account_type','title','customer_name','shop_name','mobile','phone','code','subject'], $cols));
        $sel = 'id' . ($labelCols ? ',' . implode(',', array_map(fn($c)=>"`$c`", $labelCols)) : '');
        foreach ($pdo->query("SELECT $sel FROM `$tbl` ORDER BY id DESC LIMIT 1000")->fetchAll() as $o) {
          if ($tbl === 'agents') $lab = pd_person_label($o); else { $lab = '#'.$o['id']; foreach ($labelCols as $c) if (!empty($o[$c])) $lab .= ' — '.$o[$c]; }
          echo '<option value="'.e($o['id']).'"'.((string)$v === (string)$o['id'] ? ' selected' : '').'>'.e($lab).'</option>';
        }
      } catch (Throwable $ex) {}
      echo '</select>';
    } elseif ($def[1] === 'select') {
      echo '<select name="'.e($f).'">';
      foreach ($def[2] as $o) echo '<option'.((string)$v === (string)$o ? ' selected' : '').'>'.e($o).'</option>';
      echo '</select>';
    } elseif ($def[1] === 'image') { echo '</label>'; pd_image_field($f.'_file',$def[0],$v?:null); echo '<label style="display:none">'; }
    elseif ($def[1] === 'textarea') echo '<textarea name="'.e($f).'">'.e($v).'</textarea>';
    elseif ($def[1] === 'datetime') echo '<input type="datetime-local" name="'.e($f).'" value="'.e($v ? substr(str_replace(' ','T',(string)$v),0,16) : '').'">';
    elseif ($def[1] === 'date') echo '<input type="date" name="'.e($f).'" value="'.e($v).'">';
    elseif ($def[1] === 'number') echo '<input type="number" step="0.01" name="'.e($f).'" value="'.e($v).'">';
    else echo '<input name="'.e($f).'" value="'.e($v).'">';
    echo '</label>';
  }
  echo '<button class="btn">সেভ করুন</button>';
  echo ' <a class="btn ghost" href="super-admin.php?tab='.e($tab).'&mod='.e($key).'">বাতিল</a>';
  echo '</form>'; }
  $search = trim($_GET['q'] ?? ''); $fStatus = trim($_GET['status'] ?? '');
  [$fFrom,$fTo]=pd_date_range();
  $hasStatus = isset($m['fields']['status']);
  echo '<form class="card filter-bar" method="get"><input type="hidden" name="tab" value="'.e($tab).'"><input type="hidden" name="mod" value="'.e($key).'">'
     . '<label>খুঁজুন<input type="search" name="q" placeholder="Search..." value="'.e($search).'"></label>';
  if ($hasStatus) {
    echo '<label>স্ট্যাটাস<select name="status"><option value="">সব স্ট্যাটাস</option>';
    foreach (($m['fields']['status'][2] ?? []) as $o) echo '<option'.($fStatus===$o?' selected':'').'>'.e($o).'</option>';
    echo '</select></label>';
  }
  pd_preset_field(); echo '<label>তারিখ থেকে<input type="date" name="from" value="'.e($fFrom ?? '').'"></label>'
     . '<label>তারিখ পর্যন্ত<input type="date" name="to" value="'.e($fTo ?? '').'"></label>'
     . '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="super-admin.php?tab='.e($tab).'&mod='.e($key).'">Clear</a></div></form>';
  $cols = array_slice(array_keys($m['fields']), 0, 6);
  try {
    $all = $pdo->query("SELECT * FROM `{$m['table']}` ORDER BY id DESC LIMIT 1000")->fetchAll();
  } catch (Throwable $ex) { $all = []; }
  $filtered = [];
  foreach ($all as $r) {
    if ($search !== '' && stripos(json_encode($r, JSON_UNESCAPED_UNICODE), $search) === false) continue;
    if ($hasStatus && $fStatus !== '' && (string)($r['status'] ?? '') !== $fStatus) continue;
    $rd = substr((string)($r['created_at'] ?? ($r['entry_date'] ?? '')),0,10);
    if ($fFrom && $rd !== '' && $rd < $fFrom) continue;
    if ($fTo && $rd !== '' && $rd > $fTo) continue;
    $filtered[] = $r;
  }
  $per=50; $pg=max(1,(int)($_GET['p']??1));
  $list = array_slice($filtered, ($pg-1)*$per, $per);
  pd_result_count(count($list), count($filtered));
  echo '<div class="tbl"><table><tr><th>#</th>';
  foreach ($cols as $c) echo '<th>'.e($m['fields'][$c][0]).'</th>';
  echo '<th>তারিখ</th><th></th></tr>';
  foreach ($list as $r) {
    echo '<tr><td>'.e($r['id']).'</td>';
    foreach ($cols as $c) echo '<td>'.e(is_string($r[$c] ?? null) ? mb_strimwidth((string)$r[$c],0,60,'…') : ($r[$c] ?? '—')).'</td>';
    echo '<td>'.e($r['created_at'] ?? ($r['updated_at'] ?? '')).'</td><td>'
       . '<a class="btn ghost" href="super-admin.php?tab='.e($tab).'&mod='.e($key).'&edit='.e($r['id']).'">Edit</a> '
       . '<form method="post" style="display:inline" onsubmit="return confirm(\'সত্যিই মুছবেন?\')">'.csrf_field()
       . '<input type="hidden" name="action" value="crud_delete"><input type="hidden" name="mod" value="'.e($key).'">'
       . '<input type="hidden" name="id" value="'.e($r['id']).'"><button class="btn ghost">Delete</button></form></td></tr>';
  }
  if (!$list) echo '<tr><td colspan="9">কোনো রেকর্ড পাওয়া যায়নি।</td></tr>';
  echo '</table></div>';
  pd_pager(count($filtered),$per,$pg,array_merge(['tab'=>$tab,'mod'=>$key],array_intersect_key($_GET,array_flip(['q','status','from','to']))));
}

head('Super Admin', 'super-admin'); flash();
$tabs = ['dashboard'=>'১. Dashboard','users'=>'২. User','merchants'=>'৩. Merchant','products'=>'৪. Product',
  'orders'=>'৫. Order','bookings'=>'৬. Booking','property'=>'৭. Property','tour'=>'৮. Tour & Travel',
  'referral'=>'৯. Referral','accounting'=>'১০. Accounting','payments'=>'১১. Payment','delivery'=>'১২. Delivery',
  'marketing'=>'১৩. Marketing','support'=>'১৪. Support','website'=>'১৫. Website & App','employees'=>'১৬. Employee',
  'reports'=>'১৭. Reports','security'=>'১৮. Security','roles'=>'১৯. Role & Permission',
  'features'=>'২০. Special Features','phases'=>'২১. Phases'];

if ($mod && isset($modules[$mod])) { pd_crud($pdo, $mod, $modules[$mod], $tab); foot(); exit; }

$sales = (float)$q("SELECT COALESCE(SUM(total),0) FROM orders WHERE status<>'cancelled'");
$expense = (float)$q("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='expense'");

if ($tab === 'dashboard') {
  $cards([
    ['মোট গ্রাহক (Party)', $q("SELECT COUNT(*) FROM parties WHERE type='customer'")],
    ['মোট মার্চেন্ট', $q("SELECT COUNT(*) FROM agents WHERE account_type='business'")],
    ['মোট ইউজার', $q("SELECT COUNT(*) FROM agents")],
    ['মোট পণ্য', $q("SELECT COUNT(*) FROM products WHERE status='active'")],
    ['মোট সার্ভিস/বুকিং', $q("SELECT COUNT(*) FROM bookings")],
    ['মোট অর্ডার', $q("SELECT COUNT(*) FROM orders")],
    ['আজকের অর্ডার', $q("SELECT COUNT(*) FROM orders WHERE DATE(created_at)=CURDATE()")],
    ['আজকের বুকিং', $q("SELECT COUNT(*) FROM bookings WHERE DATE(created_at)=CURDATE()")],
    ['মোট বিক্রয়', taka($sales)],
    ['মোট কমিশন আয় (approved)', taka($q("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='approved'"))],
    ['Referral আয় (pending)', taka($q("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='pending'"))],
    ['মোট খরচ', taka($expense)],
    ['মোট লাভ (বিক্রি−খরচ)', taka($sales - $expense)],
    ['পেমেন্ট পেন্ডিং (বাকি)', taka($q("SELECT COALESCE(SUM(due),0) FROM orders WHERE status<>'cancelled'"))],
    ['রিফান্ড পেন্ডিং', taka($q("SELECT COALESCE(SUM(refund_amount),0) FROM product_returns"))],
    ['নতুন মার্চেন্ট আবেদন', $q("SELECT COUNT(*) FROM agents WHERE account_type='business' AND status='pending'")],
    ['Pending Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='pending'")],
    ['Verified Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='active'")],
    ['মোট Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor'")],
    ['নতুন গ্রাহক (৭ দিন)', $q("SELECT COUNT(*) FROM parties WHERE created_at>=DATE_SUB(NOW(),INTERVAL 7 DAY)")],
    ['Blocked ইউজার', $q("SELECT COUNT(*) FROM agents WHERE status='blocked'")],
    ['Low / Out of Stock', $q("SELECT COUNT(*) FROM products WHERE stock<=5 AND stock>0 AND status='active'").' / '.$q("SELECT COUNT(*) FROM products WHERE stock<=0 AND status='active'")],
    ['Support Ticket Open', $q("SELECT COUNT(*) FROM support_tickets WHERE status='open'")],
  ]);
  echo '<div class="card" style="margin-top:14px"><h2>বিক্রয় ও আয়ের গ্রাফ (শেষ ৩০ দিন)</h2>';
  $daily = $rows("SELECT DATE(created_at) d, SUM(total) s FROM orders WHERE created_at>=DATE_SUB(CURDATE(),INTERVAL 30 DAY) AND status<>'cancelled' GROUP BY DATE(created_at) ORDER BY d");
  $max = 1; foreach ($daily as $r) $max = max($max, (float)$r['s']);
  if (!$daily) echo '<p class="muted">এখনো বিক্রির ডেটা নেই — APK থেকে অর্ডার এলে এখানে দেখাবে।</p>';
  foreach ($daily as $r) {
    $w = max(2, (int)round((float)$r['s'] / $max * 100));
    echo '<p style="margin:4px 0"><small>'.e($r['d']).'</small> <span style="display:inline-block;height:14px;width:'.$w.'%;min-width:8px;background:#0047AB;border-radius:4px;vertical-align:middle"></span> '.taka($r['s']).'</p>';
  }
  echo '</div><div class="chart-grid">';
  $byStatus=[]; foreach($rows("SELECT status,COUNT(*)c FROM orders GROUP BY status ORDER BY c DESC") as $r) $byStatus[$r['status']]=(int)$r['c'];
  pd_chart_bars('অর্ডার স্ট্যাটাস অনুযায়ী',$byStatus);
  $byBook=[]; foreach($rows("SELECT type,COUNT(*)c FROM bookings GROUP BY type ORDER BY c DESC") as $r) $byBook[$r['type']]=(int)$r['c'];
  pd_chart_bars('বুকিং টাইপ অনুযায়ী',$byBook);
  $byAgent=[]; foreach($rows("SELECT account_type,COUNT(*)c FROM agents GROUP BY account_type") as $r) $byAgent[$r['account_type']]=(int)$r['c'];
  pd_chart_bars('ইউজার টাইপ অনুযায়ী',$byAgent);
  $top=[]; foreach($rows("SELECT product_name,SUM(subtotal)s FROM order_items GROUP BY product_name ORDER BY s DESC LIMIT 8") as $r) $top[$r['product_name']]=(float)$r['s'];
  pd_chart_bars('Top পণ্য (বিক্রি)',$top,true);
  echo '</div>';
} elseif ($tab === 'doctors') {
  // Doctor users: app Doctor Account registrations (account_type='doctor',
  // specialty in shop_name). Separate menus: Pending / Verified / Report.
  $status = $_GET['status'] ?? 'pending'; $search = trim($_GET['q'] ?? '');
  $docCards = [
    ['Pending Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='pending'")],
    ['Verified Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='active'")],
    ['Blocked Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='blocked'")],
    ['মোট Doctor', $q("SELECT COUNT(*) FROM agents WHERE account_type='doctor'")],
  ];
  if (($_GET['view'] ?? '') === 'report') {
    echo '<h2>Doctor Report</h2>';
    $cards($docCards);
    $byStatus = [];
    foreach ($rows("SELECT status,COUNT(*) c FROM agents WHERE account_type='doctor' GROUP BY status") as $r)
      $byStatus[$r['status'] === 'active' ? 'Verified' : ucfirst($r['status'])] = (int)$r['c'];
    $byMonth = [];
    foreach ($rows("SELECT DATE_FORMAT(created_at,'%Y-%m') m,COUNT(*) c FROM agents
        WHERE account_type='doctor' AND created_at>=DATE_SUB(CURDATE(),INTERVAL 6 MONTH)
        GROUP BY m ORDER BY m") as $r) $byMonth[$r['m']] = (int)$r['c'];
    echo '<div class="chart-grid">';
    pd_chart_bars('Doctor স্ট্যাটাস অনুযায়ী', $byStatus);
    pd_chart_bars('নতুন Doctor আবেদন (শেষ ৬ মাস)', $byMonth);
    echo '</div>';
    $specRows = $rows("SELECT COALESCE(NULLIF(shop_name,''),'—') specialty,COUNT(*) total,
        SUM(status='pending') pending,SUM(status='active') verified,SUM(status='blocked') blocked
      FROM agents WHERE account_type='doctor' GROUP BY specialty ORDER BY total DESC");
    echo '<div class="card" style="margin-top:14px"><h2>স্পেশালিটি অনুযায়ী Doctor</h2>'
       . '<div class="tbl"><table><tr><th>স্পেশালিটি</th><th>মোট</th><th>Pending</th><th>Verified</th><th>Blocked</th></tr>';
    foreach ($specRows as $r)
      echo '<tr><td>'.e($r['specialty']).'</td><td>'.e($r['total']).'</td><td>'.e($r['pending'])
         . '</td><td>'.e($r['verified']).'</td><td>'.e($r['blocked']).'</td></tr>';
    if (!$specRows) echo '<tr><td colspan="5">কোনো Doctor আবেদন নেই।</td></tr>';
    echo '</table></div></div>';
    echo '<p class="muted"><a href="super-admin.php?tab=doctors&status=pending">Doctor Pending</a> · '
       . '<a href="super-admin.php?tab=doctors&status=active">Doctor Verified</a></p>';
  } else {
  echo '<h2>'.($status === 'active' ? 'Doctor Verified'
    : ($status === 'pending' ? 'Doctor Pending' : 'Doctor Users')).'</h2>';
  $cards($docCards);
  echo '<form class="card filter-bar" method="get"><input type="hidden" name="tab" value="doctors">'
     . '<label>খুঁজুন<input type="search" name="q" placeholder="Doctor ID (PDD-)/নাম/মোবাইল/ইমেইল/স্পেশালিটি" value="'.e($search).'"></label><label>স্ট্যাটাস<select name="status"><option value="">সব স্ট্যাটাস</option>';
  foreach (['pending','active','blocked'] as $s2) echo '<option'.($status === $s2 ? ' selected' : '').'>'.$s2.'</option>';
  echo '</select></label>';
  echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="super-admin.php?tab=doctors">Clear</a></div></form>';
  $where = ["a.account_type='doctor'"]; $p = [];
  if (in_array($status, ['pending','active','blocked'], true)) { $where[] = 'a.status=?'; $p[] = $status; }
  if ($search) {
    $where[] = '(a.name LIKE ? OR a.mobile LIKE ? OR a.email LIKE ? OR a.shop_name LIKE ? OR a.merchant_id LIKE ?)';
    array_push($p, pd_like($search), pd_like($search), pd_like($search), pd_like($search), pd_like($search));
  }
  $list = $rows("SELECT a.* FROM agents a WHERE ".implode(' AND ', $where)." ORDER BY a.id DESC LIMIT 300", $p);
  pd_result_count(count($list));
  echo '<div class="tbl"><table><tr><th>ডাক্তারের নাম</th><th>মোবাইল/ইমেইল</th><th>স্পেশালিটি</th><th>স্ট্যাটাস</th><th>আবেদনের তারিখ</th><th>অ্যাকশন</th></tr>';
  foreach ($list as $r) {
    echo '<tr><td><b>'.e(pd_person_label($r)).'</b><br><small class="muted">doctor</small></td>'
       . '<td>'.e($r['mobile']).'<br>'.e($r['email']).'</td>'
       . '<td><span class="badge">'.e($r['shop_name'] ?: '—').'</span></td>'
       . '<td><span class="badge st-'.e($r['status']).'">'.e($r['status']).'</span></td>'
       . '<td>'.e($r['created_at']).'</td><td>'
       . '<a class="btn ghost" href="profile.php?id='.e($r['id']).'">Profile</a> ';
    foreach (['active'=>'Approve','blocked'=>'Block/Suspend','pending'=>'Pending'] as $s2 => $label)
      echo '<form method="post" style="display:inline">'.csrf_field()
         . '<input type="hidden" name="action" value="agent_status"><input type="hidden" name="id" value="'.e($r['id']).'">'
         . '<input type="hidden" name="status" value="'.$s2.'"><button class="btn ghost">'.$label.'</button></form> ';
    echo '</td></tr>';
  }
  if (!$list) echo '<tr><td colspan="6">কোনো Doctor আবেদন নেই।</td></tr>';
  echo '</table></div><p class="muted">Approve করলে ডাক্তার app-এ login করে Doctor Dashboard পাবে। '
     . 'Doctor listing (public) manage: <a href="super-admin.php?tab=services&mod=doctors">Others Services → Doctor</a>।</p>';
  }
} elseif ($tab === 'users' || $tab === 'merchants') {
  $isMerchants = $tab === 'merchants';
  $type = $isMerchants ? 'business' : 'personal'; // Customers/Users = personal (PD-) only, Merchants = business (PDM-) only
  $status = $_GET['status'] ?? ''; $search = trim($_GET['q'] ?? '');
  echo '<h2>'.($isMerchants ? 'Merchants' : 'Customers / Users').'</h2>';
  $modLinks(['kyc_documents']);
  echo '<form class="card filter-bar" method="get"><input type="hidden" name="tab" value="'.e($tab).'">'
     . '<label>খুঁজুন<input type="search" name="q" placeholder="'.($isMerchants ? 'Merchant ID (PDM-)/নাম/মোবাইল/ইমেইল/দোকান' : 'User ID (PD-)/নাম/মোবাইল/ইমেইল').'" value="'.e($search).'"></label><label>স্ট্যাটাস<select name="status"><option value="">সব স্ট্যাটাস</option>';
  foreach (['pending','active','blocked'] as $s) echo '<option'.($status === $s ? ' selected' : '').'>'.$s.'</option>';
  echo '</select></label>';
  echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="super-admin.php?tab='.e($tab).'">Clear</a></div></form>';
  $where = ['1=1']; $p = [];
  if ($type) { $where[] = 'a.account_type=?'; $p[] = $type; }
  if ($status) { $where[] = 'a.status=?'; $p[] = $status; }
  if ($search) {
    if ($isMerchants) { $where[] = '(a.name LIKE ? OR a.mobile LIKE ? OR a.email LIKE ? OR a.shop_name LIKE ? OR a.merchant_id LIKE ?)';
      array_push($p, pd_like($search), pd_like($search), pd_like($search), pd_like($search), pd_like($search)); }
    else { $where[] = '(a.name LIKE ? OR a.mobile LIKE ? OR a.email LIKE ? OR a.user_id LIKE ?)';
      array_push($p, pd_like($search), pd_like($search), pd_like($search), pd_like($search)); }
  }
  $list = $rows("SELECT a.*, bc.name_bn bc_name,
      (SELECT COUNT(*) FROM products pr WHERE pr.agent_id=a.id) pc,
      (SELECT COUNT(*) FROM orders o WHERE o.agent_id=a.id) oc,
      (SELECT COALESCE(SUM(total),0) FROM orders o WHERE o.agent_id=a.id AND o.status<>'cancelled') sales,
      (SELECT COALESCE(SUM(due),0) FROM orders o WHERE o.agent_id=a.id AND o.status<>'cancelled') due,
      (SELECT COALESCE(SUM(amount),0) FROM commissions c WHERE c.agent_id=a.id AND c.status='approved') comm
    FROM agents a LEFT JOIN business_categories bc ON bc.id=a.business_category_id
    WHERE ".implode(' AND ', $where)." ORDER BY a.id DESC LIMIT 300", $p);
  pd_result_count(count($list));
  echo '<div class="tbl"><table><tr><th>নাম</th><th>মোবাইল/ইমেইল</th>'.($isMerchants ? '<th>দোকান/ক্যাটাগরি</th>' : '<th>টাইপ</th>').'<th>পণ্য/অর্ডার</th><th>বিক্রি/বাকি/কমিশন</th><th>KYC/স্ট্যাটাস</th><th>অ্যাকশন</th></tr>';
  foreach ($list as $r) {
    echo '<tr><td><b>'.e(pd_person_label($r)).'</b><br><small class="muted">'.e($r['account_type']).' • '.e($r['created_at']).'</small></td>'
       . '<td>'.e($r['mobile']).'<br>'.e($r['email']).'</td>'
       . ($isMerchants ? '<td>'.e($r['shop_name']).'<br><span class="badge">'.e($r['bc_name'] ?? '—').'</span></td>' : '<td><span class="badge">Customer / Personal</span></td>')
       . '<td>'.e($r['pc']).' / '.e($r['oc']).'</td>'
       . '<td>'.taka($r['sales']).'<br><small>বাকি '.taka($r['due']).' • কমিশন '.taka($r['comm']).'</small></td>'
       . '<td><span class="badge">KYC: '.e($r['kyc_status'] ?? 'pending').'</span> <span class="badge">'.e($r['status']).'</span></td><td>'
       . '<a class="btn ghost" href="profile.php?id='.e($r['id']).'">Profile</a> ';
    foreach (['active'=>'Approve','blocked'=>'Block/Suspend','pending'=>'Pending'] as $s => $label)
      echo '<form method="post" style="display:inline">'.csrf_field()
         . '<input type="hidden" name="action" value="agent_status"><input type="hidden" name="id" value="'.e($r['id']).'">'
         . '<input type="hidden" name="status" value="'.$s.'"><button class="btn ghost">'.$label.'</button></form> ';
    echo '<form method="post" style="display:inline">'.csrf_field()
       . '<input type="hidden" name="action" value="agent_status"><input type="hidden" name="id" value="'.e($r['id']).'">'
       . '<input type="hidden" name="status" value="'.e($r['status']).'"><input type="hidden" name="kyc" value="verified">'
       . '<button class="btn ghost">KYC Verify</button></form>';
    echo '</td></tr>';
  }
  if (!$list) echo '<tr><td colspan="7">কোনো রেকর্ড নেই।</td></tr>';
  echo '</table></div><p class="muted">Login History / User Activity: <a href="activity-log.php">Activity Log</a>। '
     . 'নতুন ইউজার APK রেজিস্ট্রেশন থেকে আসে; Password Reset OTP API দিয়ে হয়।</p>';
} elseif ($tab === 'products') {
  echo '<h2>Product Management</h2><p class="tabs"><a class="btn" href="index.php?page=products">Add / Edit Product</a>'
     . '<a class="btn ghost" href="product-categories.php">Category / Subcategory</a>'
     . '<a class="btn ghost" href="business-categories.php">Shop Category</a></p>';
  $modLinks(['product_reviews','coupons']);
  $cards([
    ['মোট পণ্য', $q("SELECT COUNT(*) FROM products")],
    ['Low Stock (≤5)', $q("SELECT COUNT(*) FROM products WHERE stock<=5 AND stock>0 AND status='active'")],
    ['Out of Stock', $q("SELECT COUNT(*) FROM products WHERE stock<=0 AND status='active'")],
    ['Brand সংখ্যা', $q("SELECT COUNT(DISTINCT brand) FROM products WHERE brand IS NOT NULL AND brand<>''")],
    ['Featured পণ্য', $q("SELECT COUNT(*) FROM products WHERE featured=1")],
    ['Review Pending', $q("SELECT COUNT(*) FROM product_reviews WHERE status='pending'")],['Product Approval Pending', $q("SELECT COUNT(*) FROM products WHERE status='pending'")],
  ]);
  echo '<div class="card" style="margin-top:14px"><h2>Best Selling</h2><div class="tbl"><table><tr><th>পণ্য</th><th>বিক্রি (qty)</th><th>আয়</th></tr>';
  foreach ($rows("SELECT product_name, SUM(qty) qty, SUM(subtotal) amt FROM order_items GROUP BY product_name ORDER BY qty DESC LIMIT 20") as $r)
    echo '<tr><td>'.e($r['product_name']).'</td><td>'.e($r['qty']).'</td><td>'.taka($r['amt']).'</td></tr>';
  echo '</table></div></div><div class="card" style="margin-top:14px"><h2>সব পণ্য — Featured / Stock</h2>';
  pd_filter_form('super-admin.php',['tab'=>'products'],[['q','খুঁজুন (পণ্য/মার্চেন্ট)','search'],['stock','স্টক','select',[''=>'সব স্টক','low'=>'Low (≤5)','out'=>'Out of stock']]],'super-admin.php?tab=products');
  $pw=['1=1'];$pp=[];
  if(!empty($_GET['q'])){$pw[]='(p.name LIKE ? OR a.name LIKE ?)';array_push($pp,pd_like($_GET['q']),pd_like($_GET['q']));}
  if(($_GET['stock']??'')==='low')$pw[]='p.stock<=5 AND p.stock>0';
  if(($_GET['stock']??'')==='out')$pw[]='p.stock<=0';
  $prodList=$rows("SELECT p.*, CONCAT(a.name,' (',CASE WHEN a.account_type='personal' THEN COALESCE(NULLIF(a.user_id,''),CONCAT('PD-',LPAD(a.id,3,'0'))) ELSE COALESCE(NULLIF(a.merchant_id,''),CONCAT('PDM-',LPAD(a.id,3,'0'))) END,')') agent_name FROM products p LEFT JOIN agents a ON a.id=p.agent_id WHERE ".implode(' AND ',$pw)." ORDER BY p.id DESC LIMIT 100",$pp);
  pd_result_count(count($prodList));
  foreach ($prodList as $r) {
    echo '<p>'.e($r['name']).' — '.taka($r['price']).' • স্টক <b class="orange">'.e($r['stock']).'</b> ('.e($r['agent_name'] ?? 'Global').') '
       . '<form method="post" style="display:inline-flex;align-items:center;gap:7px;vertical-align:middle">'.csrf_field()
       . '<input type="hidden" name="action" value="product_featured"><input type="hidden" name="id" value="'.e($r['id']).'">'
       . '<label class="pd-switch" title="Featured"><input type="checkbox"'.(!empty($r['featured'])?' checked':'').' onchange="this.form.submit()"><i></i></label><span>Featured</span></form> '
       . '<span class="badge">'.e($r['status'] ?? '').'</span> '
       . '<form method="post" style="display:inline">'.csrf_field()
       . '<input type="hidden" name="action" value="product_status"><input type="hidden" name="id" value="'.e($r['id']).'">'
       . '<button class="btn ghost" name="status" value="active">Approve</button> '
       . '<button class="btn ghost" name="status" value="inactive">Reject/Hide</button></form></p>';
  }
  echo '<p class="muted">Variations: size stock (product_size_stock) APK থেকে; Attributes: brand/size/color/weight/barcode পণ্য ফর্মে।</p></div>';
} elseif ($tab === 'orders') {
  $status = $_GET['status'] ?? '';
  echo '<h2>Order Management</h2><p class="tabs">';
  foreach ([''=>'All','pending'=>'New','confirmed'=>'Confirmed','processing'=>'Processing','ready'=>'Ready','shipped'=>'Shipped','delivered'=>'Delivered','cancelled'=>'Cancelled','returned'=>'Return','exchanged'=>'Exchange','refunded'=>'Refund'] as $k => $v)
    echo '<a class="btn '.($status === $k ? '' : 'ghost').'" href="super-admin.php?tab=orders&status='.$k.'">'.$v.' ('.e($k ? $q("SELECT COUNT(*) FROM orders WHERE status=?",[$k]) : $q("SELECT COUNT(*) FROM orders")).')</a>';
  echo '<a class="btn ghost" href="returns.php">Return / Refund বিস্তারিত</a></p>';
  pd_filter_form('super-admin.php',['tab'=>'orders','status'=>$status],[['q','খুঁজুন (#/কাস্টমার/মোবাইল)','search'],['from','তারিখ থেকে','date'],['to','তারিখ পর্যন্ত','date']],'super-admin.php?tab=orders');
  $ow=['1=1'];$op=[];
  if($status){$ow[]='o.status=?';$op[]=$status;}
  if(!empty($_GET['q'])){$ow[]='(o.id=? OR o.customer_name LIKE ? OR o.customer_mobile LIKE ? OR a.name LIKE ?)';array_push($op,(int)$_GET['q'],pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']));}
  if($d=pd_valid_date($_GET['from']??'')){$ow[]='DATE(o.created_at)>=?';$op[]=$d;}
  if($d=pd_valid_date($_GET['to']??'')){$ow[]='DATE(o.created_at)<=?';$op[]=$d;}
  $list = $rows("SELECT o.*, CONCAT(a.name,' (',CASE WHEN a.account_type='personal' THEN COALESCE(NULLIF(a.user_id,''),CONCAT('PD-',LPAD(a.id,3,'0'))) ELSE COALESCE(NULLIF(a.merchant_id,''),CONCAT('PDM-',LPAD(a.id,3,'0'))) END,')') agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id WHERE ".implode(' AND ',$ow)." ORDER BY o.id DESC LIMIT 200", $op);
  pd_result_count(count($list));
  echo '<div class="tbl"><table><tr><th>#</th><th>মার্চেন্ট/কাস্টমার</th><th>মোট/বাকি</th><th>পেমেন্ট</th><th>স্ট্যাটাস</th><th>তারিখ</th><th></th></tr>';
  foreach ($list as $r) {
    echo '<tr><td>'.e($r['id']).'</td><td>'.e($r['agent'] ?? $r['customer_name']).'<br>'.e($r['customer_mobile']).'</td>'
       . '<td>'.taka($r['total']).'<br><small>বাকি '.taka($r['due']).'</small></td><td>'.e($r['payment_method']).'</td>'
       . '<td><form method="post">'.csrf_field().'<input type="hidden" name="action" value="order_status">'
       . '<input type="hidden" name="id" value="'.e($r['id']).'"><select name="status" onchange="this.form.submit()">';
    foreach (['pending','confirmed','processing','ready','shipped','delivered','cancelled','returned','exchanged','refunded'] as $s)
      echo '<option'.($r['status'] === $s ? ' selected' : '').'>'.$s.'</option>';
    echo '</select></form></td><td>'.e($r['created_at']).'</td>'
       . '<td><a class="btn ghost" href="order-detail.php?id='.e($r['id']).'">Invoice</a></td></tr>';
  }
  if (!$list) echo '<tr><td colspan="7">অর্ডার নেই।</td></tr>';
  echo '</table></div><p class="muted">Tracking: Delivery ট্যাবে assignment + tracking code।</p>';
} elseif ($tab === 'bookings') {
  echo '<h2>Booking Management</h2>';
  $cards([['মোট বুকিং',$q("SELECT COUNT(*) FROM bookings")],['আজকের বুকিং',$q("SELECT COUNT(*) FROM bookings WHERE DATE(created_at)=CURDATE()")],
    ['Pending',$q("SELECT COUNT(*) FROM bookings WHERE status='pending'")],['Confirmed',$q("SELECT COUNT(*) FROM bookings WHERE status='confirmed'")],
    ['বুকিং আয়',taka($q("SELECT COALESCE(SUM(paid),0) FROM bookings"))],['বুকিং কমিশন',taka($q("SELECT COALESCE(SUM(commission),0) FROM bookings"))]]);
  echo '<p class="tabs">';
  foreach (['doctor'=>'Doctor Appointment','hotel'=>'Hotel','tour'=>'Tour & Travel','vehicle'=>'Vehicle','property'=>'House/Property','event'=>'Event','service'=>'Service'] as $k=>$v)
    echo '<span class="badge">'.e($v).': '.e($q("SELECT COUNT(*) FROM bookings WHERE type=?",[$k])).'</span> ';
  echo '</p>'; $modLinks(['bookings']);
  $calMonth = preg_match('/^\d{4}-\d{2}$/', $_GET['month'] ?? '') ? $_GET['month'] : date('Y-m');
  $calRows = $rows("SELECT * FROM bookings WHERE DATE(COALESCE(slot_at,created_at)) BETWEEN ? AND ? ORDER BY COALESCE(slot_at,created_at)",
    [$calMonth.'-01', date('Y-m-t', strtotime($calMonth.'-01'))]);
  pd_booking_calendar($calRows, $calMonth);
  $upcoming = $rows("SELECT * FROM bookings WHERE COALESCE(slot_at,created_at)>=NOW() ORDER BY COALESCE(slot_at,created_at) LIMIT 8");
  echo '<div class="card" style="margin-top:14px"><h2>Upcoming Appointments</h2>';
  if (!$upcoming) echo '<p class="muted">আসন্ন বুকিং নেই।</p>';
  foreach ($upcoming as $r) echo '<p><span class="badge">'.e(ucfirst((string)$r['type'])).'</span> '
    . e($r['title'] ?: $r['customer_name'] ?: 'Booking #'.$r['id']) . ' — <span class="muted">'
    . e($r['slot_at'] ?: $r['created_at']) . ' • ' . e($r['status']) . '</span></p>';
  echo '</div>';
  echo '<p class="muted">Available Slots: slot_at দিয়ে schedule; Confirmation/Cancellation/Refund স্ট্যাটাস বদলেই হবে।</p>';
} elseif ($tab === 'property') {
  echo '<h2>PriyoDeal Property Management</h2>';
  $cards([['মোট Property',$q("SELECT COUNT(*) FROM properties")],['Approved',$q("SELECT COUNT(*) FROM properties WHERE status='approved'")],
    ['Booked',$q("SELECT COUNT(*) FROM properties WHERE status='booked'")],['Pending Approval',$q("SELECT COUNT(*) FROM properties WHERE status='pending'")]]);
  $modLinks(['properties','bookings']);
} elseif ($tab === 'tour') {
  echo '<h2>Tour & Travel Management</h2>';
  $cards([['Tour Package',$q("SELECT COUNT(*) FROM tour_packages")],['মোট Seat',$q("SELECT COALESCE(SUM(seats_total),0) FROM tour_packages")],
    ['Booked Seat',$q("SELECT COALESCE(SUM(seats_booked),0) FROM tour_packages")],
    ['Available Seat',(int)$q("SELECT COALESCE(SUM(seats_total-seats_booked),0) FROM tour_packages")]]);
  $modLinks(['tour_packages','bookings']);
} elseif ($tab === 'referral') {
  echo '<h2>Referral & Affiliate Management</h2>';
  $cards([['Referral সম্পর্ক',$q("SELECT COUNT(*) FROM referrals")],
    ['Level 1',$q("SELECT COUNT(*) FROM referrals WHERE level=1")],
    ['Level 2',$q("SELECT COUNT(*) FROM referrals WHERE level=2")],
    ['Level 3',$q("SELECT COUNT(*) FROM referrals WHERE level=3")],
    ['Commission Pending',taka($q("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='pending'"))],
    ['Commission Approved',taka($q("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='approved'"))],
    ['Withdrawal Pending',$q("SELECT COUNT(*) FROM withdrawals WHERE status='pending'")]]);
  echo '<p class="tabs">'
     . '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="referral_generate"><button class="btn">Referral Tree তৈরি করুন</button></form> '
     . '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="commission_generate"><button class="btn blue">Order থেকে Commission তৈরি</button></form></p>';
  $modLinks(['referrals','commissions','withdrawals']);
  echo '<div class="card"><h3>Fraud Detection</h3><p>একই মোবাইল/ইমেইল ডুপ্লিকেট: <b>'.e($q("SELECT COUNT(*) FROM (SELECT mobile FROM agents GROUP BY mobile HAVING COUNT(*)>1) x")).'</b> • '
     . 'নিজেকে refer করা: <b>'.e($q("SELECT COUNT(*) FROM agents WHERE referred_by=id")).'</b></p></div>';
} elseif ($tab === 'accounting') {
  echo '<h2>Accounting & Finance</h2>';
  $cards([['মোট বিক্রি',taka($sales)],['মোট খরচ',taka($expense)],['লাভ (P&L)',taka($sales-$expense)],
    ['Receivable (বাকি)',taka($q("SELECT COALESCE(SUM(due),0) FROM orders WHERE status<>'cancelled'"))],
    ['Payable (ক্রয় বাকি)',taka($q("SELECT COALESCE(SUM(due),0) FROM purchases"))],
    ['Ledger Debit',taka($q("SELECT COALESCE(SUM(debit),0) FROM ledger_entries"))],
    ['Ledger Credit',taka($q("SELECT COALESCE(SUM(credit),0) FROM ledger_entries"))],
    ['VAT',taka($q("SELECT COALESCE(SUM(vat),0) FROM ledger_entries"))],
    ['Tax/TDS/VDS',taka($q("SELECT COALESCE(SUM(tax),0) FROM ledger_entries"))]]);
  $finMonths=[]; foreach($rows("SELECT DATE_FORMAT(entry_date,'%Y-%m') m,SUM(CASE WHEN type='income' THEN amount ELSE 0 END) inc,SUM(CASE WHEN type='expense' THEN amount ELSE 0 END) exp FROM cashbook WHERE agent_id IS NULL AND entry_date>=DATE_SUB(CURDATE(),INTERVAL 6 MONTH) GROUP BY m ORDER BY m") as $r) $finMonths[$r['m']]=(float)$r['inc']-(float)$r['exp'];
  echo '<div class="chart-grid">';
  pd_chart_line('Financial Dashboard — মাসিক Cash Flow (আয়−ব্যয়)',$finMonths,true);
  pd_chart_donut('Ledger Summary',[
    'Debit'=>(float)$q("SELECT COALESCE(SUM(debit),0) FROM ledger_entries"),
    'Credit'=>(float)$q("SELECT COALESCE(SUM(credit),0) FROM ledger_entries"),
    'VAT'=>(float)$q("SELECT COALESCE(SUM(vat),0) FROM ledger_entries"),
    'Tax'=>(float)$q("SELECT COALESCE(SUM(tax),0) FROM ledger_entries")],true);
  pd_chart_bars('Receivable / Payable',[
    'Receivable'=>(float)$q("SELECT COALESCE(SUM(due),0) FROM orders WHERE status<>'cancelled'"),
    'Payable'=>(float)$q("SELECT COALESCE(SUM(due),0) FROM purchases")],true);
  echo '</div>';
  echo '<p class="tabs"><a class="btn" href="index.php?page=cashbook">Cash Book</a>'
     . '<a class="btn ghost" href="accounts.php">Cash/Bank/Mobile Banking Accounts</a>'
     . '<a class="btn ghost" href="parties.php">Receivable/Payable</a>'
     . '<a class="btn ghost" href="purchases.php">Purchase Accounting</a>'
     . '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="auto_accounting"><button class="btn blue">Auto Accounting চালান</button></form></p>';
  $modLinks(['ledger_entries']);
  echo '<div class="card"><h3>Balance Sheet / Cash Flow (সারসংক্ষেপ)</h3>'
     . '<p>সম্পদ (বাকি+স্টক মূল্য): '.taka((float)$q("SELECT COALESCE(SUM(due),0) FROM orders WHERE status<>'cancelled'") + (float)$q("SELECT COALESCE(SUM(stock*cost_price),0) FROM products"))
     . '<br>দায় (ক্রয় বাকি): '.taka($q("SELECT COALESCE(SUM(due),0) FROM purchases"))
     . '<br>Cash Flow (আয়−ব্যয়): '.taka((float)$q("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='income'") - $expense).'</p></div>';
} elseif ($tab === 'payments') {
  echo '<h2>Payment Management</h2>';
  $cards([['Transaction',$q("SELECT COUNT(*) FROM payment_transactions")],
    ['Verified',taka($q("SELECT COALESCE(SUM(amount),0) FROM payment_transactions WHERE status='verified'"))],
    ['Pending Verification',$q("SELECT COUNT(*) FROM payment_transactions WHERE status='pending'")],
    ['Failed',$q("SELECT COUNT(*) FROM payment_transactions WHERE status='failed'")],
    ['Refund',taka($q("SELECT COALESCE(SUM(amount),0) FROM payment_transactions WHERE type='refund'"))],
    ['Withdrawal Pending',$q("SELECT COUNT(*) FROM withdrawals WHERE status='pending'")]]);
  echo '<p class="tabs">'; foreach (['bkash','nagad','rocket','bank','cod'] as $m)
    echo '<span class="badge">'.strtoupper($m).': '.taka($q("SELECT COALESCE(SUM(amount),0) FROM payment_transactions WHERE method=?",[$m])).'</span> ';
  echo '</p>'; $modLinks(['payment_transactions','withdrawals']);
} elseif ($tab === 'delivery') {
  echo '<h2>Delivery Management</h2>';
  $cards([['Delivery Partner',$q("SELECT COUNT(*) FROM delivery_partners WHERE status='active'")],
    ['Assignment',$q("SELECT COUNT(*) FROM delivery_assignments")],
    ['On The Way',$q("SELECT COUNT(*) FROM delivery_assignments WHERE status='on_the_way'")],
    ['Delivered',$q("SELECT COUNT(*) FROM delivery_assignments WHERE status='delivered'")],
    ['Delivery আয়',taka($q("SELECT COALESCE(SUM(charge),0) FROM delivery_assignments"))]]);
  $modLinks(['delivery_partners','delivery_assignments']);
} elseif ($tab === 'marketing') {
  echo '<h2>Marketing Management</h2>';
  $cards([['Banner/Slider',$q("SELECT COUNT(*) FROM banners WHERE status='active'")],
    ['Coupon Active',$q("SELECT COUNT(*) FROM coupons WHERE status='active'")],
    ['Campaign',$q("SELECT COUNT(*) FROM campaigns")],
    ['Featured পণ্য',$q("SELECT COUNT(*) FROM products WHERE featured=1")]]);
  $modLinks(['banners','coupons','campaigns']);
  echo '<p class="muted">Flash Sale/Discount: Coupon + পণ্যের discount_price; Homepage Section: Banner placement=home।</p>';
} elseif ($tab === 'support') {
  echo '<h2>Customer Support Management</h2>';
  $cards([['Open Ticket',$q("SELECT COUNT(*) FROM support_tickets WHERE status='open'")],
    ['Complaint',$q("SELECT COUNT(*) FROM support_tickets WHERE type='complaint'")],
    ['Refund Complaint',$q("SELECT COUNT(*) FROM support_tickets WHERE type='refund'")],
    ['Dispute',$q("SELECT COUNT(*) FROM support_tickets WHERE type='dispute'")],
    ['Feedback',$q("SELECT COUNT(*) FROM support_tickets WHERE type='feedback'")]]);
  $modLinks(['support_tickets','faqs']);
} elseif ($tab === 'website') {
  $set = []; foreach ($rows("SELECT * FROM settings") as $r) $set[$r['skey']] = $r['svalue'];
  echo '<h2>Website & App Management</h2>';
  $modLinks(['cms_pages','faqs','banners']);
  echo '<form class="card" method="post" enctype="multipart/form-data">'.csrf_field().'<input type="hidden" name="action" value="settings_save"><h3>Settings</h3>';
  foreach (['site_name'=>'Site Name','support_whatsapp'=>'Support WhatsApp','support_email'=>'Support Email',
    'seo_title'=>'SEO Title','seo_description'=>'SEO Description','app_version'=>'App Version',
    'maintenance_mode'=>'Maintenance Mode (0/1)','merchant_commission_percent'=>'Merchant Commission %',
    'referral_level1_percent'=>'Referral Level 1 %','referral_level2_percent'=>'Referral Level 2 %',
    'referral_level3_percent'=>'Referral Level 3 %','vat_percent'=>'VAT %','tax_percent'=>'Tax %','cod_enabled'=>'COD Enabled (0/1)','delivery_charge'=>'Delivery Charge ৳','homepage_sections'=>'Homepage Sections','sms_provider'=>'SMS Provider','email_provider'=>'Email Provider','payment_gateway'=>'Payment Gateway','password_min_length'=>'Password Min Length'] as $k=>$label)
    echo '<label>'.e($label).'<input name="set_'.e($k).'" value="'.e($set[$k] ?? '').'"></label>';
  echo '<button class="btn">সেভ করুন</button><p class="muted">Menu/Homepage: বাম sidebar + Banner; এই settings API দিয়ে APK পড়ে।</p></form>';
} elseif ($tab === 'employees') {
  echo '<h2>Employee & Role Management</h2>';
  $cards([['Employee/Staff',$q("SELECT COUNT(*) FROM staff")],['Branch',$q("SELECT COUNT(*) FROM branches WHERE status='active'")],
    ['আজ Present',$q("SELECT COUNT(*) FROM attendance WHERE entry_date=CURDATE() AND status='present'")],
    ['Salary Pending',taka($q("SELECT COALESCE(SUM(amount),0) FROM salary_payments WHERE status='pending'"))]]);
  echo '<p class="tabs"><a class="btn" href="staff.php">Employee List / Add</a><a class="btn ghost" href="activity-log.php">Employee Activity / Login History</a></p>';
  $modLinks(['branches','attendance','salary_payments','admin_roles']);
} elseif ($tab === 'reports') {
  echo '<h2>Reports & Analytics</h2>';
  foreach ([['আজ',"DATE(created_at)=CURDATE()"],['সপ্তাহ',"created_at>=DATE_SUB(NOW(),INTERVAL 7 DAY)"],
            ['মাস',"created_at>=DATE_SUB(NOW(),INTERVAL 30 DAY)"],['বছর',"created_at>=DATE_SUB(NOW(),INTERVAL 365 DAY)"]] as [$label,$cond]) {
    echo '<div class="card" style="margin-bottom:12px"><h3>'.e($label).' Report</h3><p>'
       . 'অর্ডার: <b>'.e($q("SELECT COUNT(*) FROM orders WHERE $cond")).'</b> • বিক্রি: <b>'.taka($q("SELECT COALESCE(SUM(total),0) FROM orders WHERE $cond AND status<>'cancelled'")).'</b>'
       . ' • বুকিং: <b>'.e($q("SELECT COUNT(*) FROM bookings WHERE $cond")).'</b>'
       . ' • নতুন ইউজার: <b>'.e($q("SELECT COUNT(*) FROM agents WHERE $cond")).'</b>'
       . ' • কমিশন: <b>'.taka($q("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE $cond")).'</b></p></div>';
  }
  echo '<p class="tabs"><a class="btn" href="index.php?page=reports">Daily Sales Report</a>'
     . '<a class="btn ghost" href="purchases.php">Purchase Report</a><a class="btn ghost" href="parties.php">Customer/Merchant Due</a></p>';
  echo '<div class="card"><h3>Top Merchant</h3>';
  foreach ($rows("SELECT a.name, SUM(o.total) s, COUNT(o.id) c FROM orders o JOIN agents a ON a.id=o.agent_id WHERE o.status<>'cancelled' GROUP BY a.id ORDER BY s DESC LIMIT 10") as $r)
    echo '<p>'.e($r['name']).' — '.taka($r['s']).' ('.e($r['c']).' অর্ডার)</p>';
  echo '</div>';
} elseif ($tab === 'security') {
  echo '<h2>Security & System Settings</h2>';
  $cards([['Admin User',$q("SELECT COUNT(*) FROM admins")],['API Token Active',$q("SELECT COUNT(*) FROM api_tokens")],
    ['Activity Log',$q("SELECT COUNT(*) FROM activity_log")],['Blocked User',$q("SELECT COUNT(*) FROM agents WHERE status='blocked'")]]);
  echo '<div class="card"><h3>চালু আছে</h3><p>✅ Admin Login (session + CSRF)<br>✅ API Token (merchant-wise, APK)<br>'
     . '✅ Audit/Activity Log — <a href="activity-log.php">দেখুন</a><br>✅ Password Reset OTP (API)<br>'
     . '✅ SMS/Email/Payment API settings Website ট্যাবে<br>'
     . '✅ 2FA (TOTP), IP Whitelist, DB Backup, API Key — niche theke manage koro।</p></div>';
  $me = $rows("SELECT totp_enabled FROM admins WHERE id=?", [(int)$a['id']])[0] ?? [];
  echo '<div class="card" style="margin-top:12px"><h3>Two-Factor Authentication (2FA)</h3>';
  if (!empty($_SESSION['totp_secret_once']))
    echo '<p>Authenticator secret (ekbar-i): <code>'.e($_SESSION['totp_secret_once']).'</code><br>'
       . '<small>otpauth://totp/PriyoDeal:'.e($a['email']).'?secret='.e($_SESSION['totp_secret_once']).'&issuer=PriyoDeal</small></p>';
  echo '<p>Status: <b>'.(!empty($me['totp_enabled']) ? 'Chalu' : 'Bondho').'</b></p>'
     . '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="totp_setup"><button class="btn ghost">Notun Secret</button></form> '
     . '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="totp_enable">'
     . '<input name="totp" placeholder="6-digit code" inputmode="numeric" required> <button class="btn">Enable</button></form> '
     . '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="totp_disable">'
     . '<input name="totp" placeholder="6-digit code" inputmode="numeric" required> <button class="btn ghost">Disable</button></form></div>';
  $ipw = $q("SELECT svalue FROM settings WHERE skey='admin_ip_whitelist'");
  echo '<div class="card" style="margin-top:12px"><h3>IP Whitelist + Backup + API Key</h3>'
     . '<form method="post">'.csrf_field().'<input type="hidden" name="action" value="settings_save">'
     . '<label>Admin IP Whitelist (faka = sob IP, comma diye alada)<input name="set_admin_ip_whitelist" value="'.e($ipw).'"></label>'
     . '<button class="btn">Save</button></form>'
     . '<form method="post" style="margin-top:10px">'.csrf_field().'<input type="hidden" name="action" value="db_backup">'
     . '<button class="btn blue">Database Backup Download (.sql)</button></form>';
  if (!empty($_SESSION['api_key_once'])) { echo '<p>Notun API key (ekbar-i): <code>'.e($_SESSION['api_key_once']).'</code></p>'; unset($_SESSION['api_key_once']); }
  echo '<form method="post" style="margin-top:10px">'.csrf_field().'<input type="hidden" name="action" value="api_key_create">'
     . '<input name="label" placeholder="Key label" required> <button class="btn">API Key Toiri</button></form>';
  foreach ($rows("SELECT id,label,status,created_at,last_used_at FROM admin_api_keys ORDER BY id DESC") as $k)
    echo '<p>#'.e($k['id']).' '.e($k['label']).' — '.e($k['status']).' <small>'.e($k['created_at']).'</small> '
       . ($k['status']==='active' ? '<form method="post" style="display:inline">'.csrf_field()
         . '<input type="hidden" name="action" value="api_key_revoke"><input type="hidden" name="id" value="'.e($k['id']).'">'
         . '<button class="btn ghost">Revoke</button></form>' : '').'</p>';
  echo '</div>';
  $errLog = __DIR__.'/error_log';
  echo '<div class="card" style="margin-top:12px"><h3>Error Log (shesh 30 line)</h3><pre style="white-space:pre-wrap;font-size:12px">'
     . e(is_readable($errLog) ? implode('', array_slice(file($errLog) ?: [], -30)) : 'error_log file nai / pora jay na.')
     . '</pre></div>';
  echo '<div class="card" style="margin-top:12px"><h3>সাম্প্রতিক Login/Activity</h3>';
  foreach ($rows("SELECT * FROM activity_log ORDER BY id DESC LIMIT 20") as $r)
    echo '<p><small>'.e($r['created_at']).'</small> '.e($r['actor_type']).' #'.e($r['actor_id']).' — '.e($r['action']).' '.e($r['details']).' <small class="muted">'.e($r['ip']).'</small></p>';
  echo '</div>';
} elseif ($tab === 'roles') {
  echo '<h2>Role & Permission</h2><div class="tbl"><table><tr><th>Role</th><th>Access</th><th>Permission</th></tr>';
  foreach (pd_role_matrix() as $rm) echo '<tr><td><b>'.e($rm[0]).'</b></td><td>'.e($rm[1]).'</td><td>'.e($rm[2]).'</td></tr>';
  echo '</table></div><h2 style="margin-top:18px">Admin Sub-Roles</h2>';
  $modLinks(['admin_roles']);
  echo '<div class="tbl"><table><tr><th>Role</th><th>দায়িত্ব</th><th>Permissions</th></tr>';
  foreach ($rows("SELECT * FROM admin_roles ORDER BY id") as $r)
    echo '<tr><td><b>'.e($r['label']).'</b><br><small>'.e($r['name']).'</small></td><td>'.e($r['label']).'</td><td>'.e($r['permissions']).'</td></tr>';
  echo '</table></div><p class="muted">Multi-Level Approval: Withdrawal/Refund আগে pending, তারপর approve — Payment ট্যাবে। '
     . 'বর্তমান admin: '.e($a['name']).' ('.e($a['role'] ?? 'admin').')।</p>';
} elseif ($tab === 'features') {
  echo '<h2>বিশেষ গুরুত্বপূর্ণ ফিচার — Live Status</h2><div class="card">';
  $feat = [
    ['Central Dashboard','dashboard'],['Multi-Service Management','bookings'],
    ['Multi-Merchant Accounting','accounting'],['Three-Level Referral','referral'],
    ['Auto Accounting','accounting'],['Multi-Level Approval','payments'],
    ['Fraud Detection','referral'],['Audit Trail','security'],
    ['Multi-Branch Management','employees'],['Mobile Responsive (sidebar hide/open)','dashboard']];
  foreach ($feat as $i => $f)
    echo '<p>'.($i+1).'. <b>'.e($f[0]).'</b> — ✅ <a href="super-admin.php?tab='.e($f[1]).'">খুলুন</a></p>';
  echo '</div>';
} elseif ($tab === 'phases') {
  echo '<h2>ডেভেলপমেন্টের ধাপ — সব Live</h2><div class="tbl"><table><tr><th>ধাপ</th><th>কাজ</th><th>Status</th></tr>';
  foreach ([['Phase 1','Dashboard, User, Merchant, Product, Order','dashboard'],
    ['Phase 2','Booking, Property, Tour & Travel','bookings'],
    ['Phase 3','Payment, Delivery, Referral','payments'],
    ['Phase 4','Accounting, VAT, Tax, Reports','accounting'],
    ['Phase 5','Marketing, Support, Employee','marketing'],
    ['Phase 6','Security, API, Automation, Analytics','security']] as $p)
    echo '<tr><td>'.e($p[0]).'</td><td>'.e($p[1]).'</td><td>✅ <a href="super-admin.php?tab='.e($p[2]).'">Live</a></td></tr>';
  echo '</table></div>';
} else {
  echo '<div class="card">Tab পাওয়া যায়নি।</div>';
}
foot();

