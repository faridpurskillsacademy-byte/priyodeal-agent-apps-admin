<?php
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/business_categories.php';
$a=require_admin(); $page=$_GET['page']??'dashboard';
$pdo=db(); ensure_business_categories($pdo);
// POST actions
if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check(); $act=$_POST['action']??'';
  try {
    if ($act==='agent_status') {
      $pdo->prepare("UPDATE agents SET status=? WHERE id=?")->execute([$_POST['status'],(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'agent_status',$_POST['id'].':'.$_POST['status']); $_SESSION['ok']='এজেন্ট আপডেট হয়েছে।';
    } elseif ($act==='product_save') {
      $id=(int)($_POST['id']??0);
      $vals=[trim($_POST['name']),trim($_POST['name_bn']??''),trim($_POST['sku']??'')?:null,(float)$_POST['price'],(float)($_POST['cost_price']??0),(int)$_POST['stock'],trim($_POST['unit']??'pcs'),$_POST['status']??'active'];
      if ($id) { $pdo->prepare("UPDATE products SET name=?,name_bn=?,sku=?,price=?,cost_price=?,stock=?,unit=?,status=? WHERE id=?")->execute([...$vals,$id]); }
      else { $pdo->prepare("INSERT INTO products(name,name_bn,sku,price,cost_price,stock,unit,status) VALUES(?,?,?,?,?,?,?,?)")->execute($vals); }
      $_SESSION['ok']='পণ্য সেভ হয়েছে (MySQL)।';
    } elseif ($act==='product_delete') {
      $pdo->prepare("DELETE FROM products WHERE id=?")->execute([(int)$_POST['id']]); $_SESSION['ok']='পণ্য মুছে গেছে।';
    } elseif ($act==='order_status') {
      $pdo->prepare("UPDATE orders SET status=? WHERE id=?")->execute([$_POST['status'],(int)$_POST['id']]); $_SESSION['ok']='অর্ডার আপডেট হয়েছে।';
    } elseif ($act==='cash_add') {
      $pdo->prepare("INSERT INTO cashbook(type,category,amount,note,entry_date) VALUES(?,?,?,?,?)")
        ->execute([$_POST['type'],trim($_POST['category']??''),(float)$_POST['amount'],trim($_POST['note']??''),$_POST['entry_date']?:date('Y-m-d')]);
      $_SESSION['ok']='ক্যাশবুক এন্ট্রি সেভ হয়েছে।';
    } elseif ($act==='settings_save') {
      foreach (['site_name','support_whatsapp','support_email'] as $k) {
        $pdo->prepare("INSERT INTO settings(skey,svalue) VALUES(?,?) ON DUPLICATE KEY UPDATE svalue=VALUES(svalue)")->execute([$k,trim($_POST[$k]??'')]);
      } $_SESSION['ok']='সেটিংস সেভ হয়েছে।';
    }
  } catch (Throwable $ex) { $_SESSION['err']=$ex->getMessage(); }
  header('Location: index.php?page='.urlencode($page)); exit;
}
head(ucfirst($page),$page); flash();
if ($page==='dashboard') {
  $q=function($sql){return db()->query($sql)->fetchColumn();};
  $cards=[
    ['মোট এজেন্ট',$q("SELECT COUNT(*) FROM agents")],
    ['Pending এজেন্ট',$q("SELECT COUNT(*) FROM agents WHERE status='pending'")],
    ['পণ্য',$q("SELECT COUNT(*) FROM products WHERE status='active'")],
    ['মোট অর্ডার',$q("SELECT COUNT(*) FROM orders")],
    ['আজকের বিক্রি',taka($q("SELECT COALESCE(SUM(total),0) FROM orders WHERE DATE(created_at)=CURDATE()"))],
    ['মোট বিক্রি',taka($q("SELECT COALESCE(SUM(total),0) FROM orders WHERE status<>'cancelled'"))],
    ['ক্যাশ আয়',taka($q("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='income'"))],
    ['ক্যাশ ব্যয়',taka($q("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='expense'"))],
  ];
  echo '<h1>ড্যাশবোর্ড <span class="orange">• Live MySQL</span></h1><div class="grid">';
  foreach($cards as $c) echo '<div class="card"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div>';
  echo '</div><div class="card" style="margin-top:14px"><h2>সাম্প্রতিক অর্ডার</h2>';
  $rows=$pdo->query("SELECT o.*,a.name agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id ORDER BY o.id DESC LIMIT 10")->fetchAll();
  echo '<div class="tbl"><table><tr><th>#</th><th>এজেন্ট/কাস্টমার</th><th>মোট</th><th>স্ট্যাটাস</th><th>তারিখ</th></tr>';
  foreach($rows as $r) echo '<tr><td>'.e($r['id']).'</td><td>'.e($r['agent']??$r['customer_name']).'</td><td>'.taka($r['total']).'</td><td><span class="badge">'.e($r['status']).'</span></td><td>'.e($r['created_at']).'</td></tr>';
  if(!$rows) echo '<tr><td colspan="5">এখনো অর্ডার নেই — অ্যাপ থেকে অর্ডার এলে MySQL থেকে এখানে দেখাবে।</td></tr>';
  echo '</table></div></div>';
} elseif ($page==='agents') {
  echo '<h1>এজেন্ট</h1><div class="tbl"><table><tr><th>নাম</th><th>মোবাইল / ইমেইল</th><th>দোকান</th><th>স্ট্যাটাস</th><th>অ্যাকশন</th></tr>';
  foreach($pdo->query("SELECT a.*,bc.name_bn bc_name_bn,bc.icon bc_icon FROM agents a LEFT JOIN business_categories bc ON bc.id=a.business_category_id ORDER BY a.id DESC")->fetchAll() as $r){
    echo '<tr><td><b>'.e($r['name']).'</b><br><small class="muted">'.e($r['created_at']).'</small></td><td>'.e($r['mobile']).'<br>'.e($r['email']).'</td><td>'.e($r['shop_name']).'<br><span class="badge">'.e(trim(($r['bc_icon']??'').' '.($r['bc_name_bn']??'—'))).'</span></td><td><span class="badge">'.e($r['status']).'</span></td><td>';
    foreach(['active'=>'Approve','blocked'=>'Block','pending'=>'Pending'] as $s=>$label)
      echo '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="agent_status"><input type="hidden" name="id" value="'.e($r['id']).'"><input type="hidden" name="status" value="'.$s.'"><button class="btn ghost">'.$label.'</button></form> ';
    echo '</td></tr>'; }
  echo '</table></div>';
} elseif ($page==='products') {
  $edit=null; if(!empty($_GET['edit'])){ $st=$pdo->prepare("SELECT * FROM products WHERE id=?"); $st->execute([(int)$_GET['edit']]); $edit=$st->fetch(); }
  echo '<h1>পণ্য</h1><div class="grid" style="grid-template-columns:repeat(auto-fit,minmax(300px,1fr))"><form class="card" method="post">'.csrf_field().'<input type="hidden" name="action" value="product_save"><input type="hidden" name="id" value="'.e($edit['id']??'').'"><h2>'.($edit?'পণ্য এডিট':'নতুন পণ্য').'</h2>';
  echo '<label>নাম (EN)<input name="name" required value="'.e($edit['name']??'').'"></label><label>নাম (বাংলা)<input name="name_bn" value="'.e($edit['name_bn']??'').'"></label>';
  echo '<label>SKU<input name="sku" value="'.e($edit['sku']??'').'"></label><label>দাম ৳<input type="number" step="0.01" name="price" required value="'.e($edit['price']??'').'"></label>';
  echo '<label>কেনা দাম ৳<input type="number" step="0.01" name="cost_price" value="'.e($edit['cost_price']??'0').'"></label><label>স্টক<input type="number" name="stock" value="'.e($edit['stock']??'0').'"></label>';
  echo '<label>Unit<input name="unit" value="'.e($edit['unit']??'pcs').'"></label><label>স্ট্যাটাস<select name="status"><option value="active">Active</option><option value="inactive"'.(($edit['status']??'')==='inactive'?' selected':'').'>Inactive</option></select></label>';
  echo '<button class="btn">সেভ করুন</button></form><div class="tbl"><table><tr><th>পণ্য</th><th>দাম</th><th>স্টক</th><th></th></tr>';
  foreach($pdo->query("SELECT * FROM products ORDER BY id DESC")->fetchAll() as $r)
    echo '<tr><td><b>'.e($r['name']).'</b><br>'.e($r['name_bn']).' <span class="badge">'.e($r['status']).'</span></td><td>'.taka($r['price']).'</td><td>'.e($r['stock']).' '.e($r['unit']).'</td><td><a class="btn ghost" href="index.php?page=products&edit='.e($r['id']).'">Edit</a> <form method="post" style="display:inline" onsubmit="return confirm(\'Delete?\')">'.csrf_field().'<input type="hidden" name="action" value="product_delete"><input type="hidden" name="id" value="'.e($r['id']).'"><button class="btn ghost">Delete</button></form></td></tr>';
  echo '</table></div></div>';
} elseif ($page==='orders') {
  echo '<h1>অর্ডার</h1><div class="tbl"><table><tr><th>#</th><th>এজেন্ট/কাস্টমার</th><th>মোট / বাকি</th><th>পেমেন্ট</th><th>স্ট্যাটাস</th><th>তারিখ</th></tr>';
  foreach($pdo->query("SELECT o.*,a.name agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id ORDER BY o.id DESC LIMIT 200")->fetchAll() as $r){
    echo '<tr><td>'.e($r['id']).'</td><td>'.e($r['agent']??$r['customer_name']).'<br>'.e($r['customer_mobile']).'</td><td>'.taka($r['total']).'<br><small>বাকি '.taka($r['due']).'</small></td><td>'.e($r['payment_method']).'</td><td><form method="post">'.csrf_field().'<input type="hidden" name="action" value="order_status"><input type="hidden" name="id" value="'.e($r['id']).'"><select name="status" onchange="this.form.submit()">';
    foreach(['pending','confirmed','delivered','cancelled'] as $s) echo '<option'.($r['status']===$s?' selected':'').'>'.$s.'</option>';
    echo '</select></form></td><td>'.e($r['created_at']).'</td></tr>'; }
  echo '</table></div>';
} elseif ($page==='cashbook') {
  echo '<h1>ক্যাশবুক</h1><div class="grid"><form class="card" method="post">'.csrf_field().'<input type="hidden" name="action" value="cash_add"><h2>নতুন এন্ট্রি</h2>';
  echo '<label>ধরন<select name="type"><option value="income">আয়</option><option value="expense">ব্যয়</option></select></label><label>ক্যাটাগরি<input name="category"></label><label>পরিমাণ ৳<input type="number" step="0.01" name="amount" required></label><label>তারিখ<input type="date" name="entry_date" value="'.date('Y-m-d').'"></label><label>নোট<textarea name="note"></textarea></label><button class="btn">সেভ</button></form>';
  echo '<div class="tbl"><table><tr><th>তারিখ</th><th>ধরন</th><th>ক্যাটাগরি</th><th>পরিমাণ</th><th>নোট</th></tr>';
  foreach($pdo->query("SELECT * FROM cashbook ORDER BY entry_date DESC,id DESC LIMIT 200")->fetchAll() as $r)
    echo '<tr><td>'.e($r['entry_date']).'</td><td><span class="badge">'.e($r['type']).'</span></td><td>'.e($r['category']).'</td><td>'.taka($r['amount']).'</td><td>'.e($r['note']).'</td></tr>';
  echo '</table></div></div>';
} elseif ($page==='reports') {
  echo '<h1>রিপোর্ট (শেষ ৩০ দিন)</h1><div class="tbl"><table><tr><th>তারিখ</th><th>অর্ডার</th><th>বিক্রি</th></tr>';
  foreach($pdo->query("SELECT DATE(created_at)d,COUNT(*)c,SUM(total)s FROM orders WHERE created_at>=DATE_SUB(CURDATE(),INTERVAL 30 DAY) AND status<>'cancelled' GROUP BY DATE(created_at) ORDER BY d DESC")->fetchAll() as $r)
    echo '<tr><td>'.e($r['d']).'</td><td>'.e($r['c']).'</td><td>'.taka($r['s']).'</td></tr>';
  echo '</table></div><div class="card" style="margin-top:14px"><h2>Low stock</h2>';
  foreach($pdo->query("SELECT * FROM products WHERE stock<=5 AND status='active' ORDER BY stock")->fetchAll() as $r)
    echo '<p>'.e($r['name']).' — <b class="orange">'.e($r['stock']).'</b></p>';
  echo '</div>';
} elseif ($page==='settings') {
  $s=[]; foreach($pdo->query("SELECT * FROM settings")->fetchAll() as $r) $s[$r['skey']]=$r['svalue'];
  echo '<h1>সেটিংস</h1><form class="card" method="post">'.csrf_field().'<input type="hidden" name="action" value="settings_save">';
  echo '<label>Site name<input name="site_name" value="'.e($s['site_name']??'PriyoDeal').'"></label>';
  echo '<label>Support WhatsApp<input name="support_whatsapp" value="'.e($s['support_whatsapp']??'').'"></label>';
  echo '<label>Support email<input name="support_email" value="'.e($s['support_email']??'').'"></label>';
  echo '<button class="btn">সেভ</button><p class="muted">API Base: <b>https://priyodeal.smrabby.com/api/</b></p></form>';
} else { echo '<div class="card">Page not found.</div>'; }
foot();
