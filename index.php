<?php
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/business_categories.php';
require_once __DIR__.'/includes/product_attributes.php';
require_once __DIR__.'/includes/upload.php';
require_once __DIR__.'/includes/p0.php';
$a=require_admin(); $page=$_GET['page']??'dashboard';
$pdo=db(); ensure_business_categories($pdo); pd_ensure_product_attributes($pdo); pd_ensure_role($pdo); pd_ensure_merchant_id($pdo); pd_p0_schema($pdo);
if ($page==='agents') { header('Location: super-admin.php?tab=merchants'); exit; } // Agent system removed, Merchant only
// POST actions
if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check(); $act=$_POST['action']??'';
  try {
    if ($act==='agent_status') {
      $pdo->prepare("UPDATE agents SET status=? WHERE id=?")->execute([$_POST['status'],(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'agent_status',$_POST['id'].':'.$_POST['status']); $_SESSION['ok']='মার্চেন্ট আপডেট হয়েছে।';
    } elseif ($act==='product_save') {
      $id=(int)($_POST['id']??0);
      $name=trim($_POST['name']??''); if (!$name) throw new RuntimeException('পণ্যের নাম লাগবে।');
      $data=[
        'name'=>$name,
        'name_bn'=>trim($_POST['name_bn']??'')?:null,
        'sku'=>trim($_POST['sku']??'')?:null,
        'price'=>(float)($_POST['price']??0),
        'cost_price'=>(float)($_POST['cost_price']??0),
        'stock'=>(int)($_POST['stock']??0),
        'unit'=>trim($_POST['unit']??'pcs')?:'pcs',
        'status'=>(($_POST['status']??'active')==='inactive'?'inactive':'active'),
      ];
      // Optional columns: saved only when migrated (category/image + extra fields).
      if (pd_has_col($pdo,'products','category_id')) {
        $cid=(int)($_POST['category_id']??0);
        if ($cid>0) {
          $st=$pdo->prepare("SELECT id FROM categories WHERE id=?"); $st->execute([$cid]);
          if (!$st->fetch()) throw new RuntimeException('ক্যাটাগরি পাওয়া যায়নি।');
          $data['category_id']=$cid;
        } else $data['category_id']=null;
      }
      if (pd_has_col($pdo,'products','image_url')) { $ex=null; if(!empty($_POST['id'])){$st=$pdo->prepare("SELECT image_url FROM products WHERE id=?");$st->execute([(int)$_POST['id']]);$ex=$st->fetchColumn()?:null;} $data['image_url']=pd_handle_image_upload('image_file','products',$ex); }
      foreach (['batch_no','size','color','brand','shade','weight','barcode'] as $f) {
        if (pd_has_col($pdo,'products',$f)) $data[$f]=trim($_POST[$f]??'')?:null;
      }
      if (pd_has_col($pdo,'products','expiry_date')) {
        $exp=trim($_POST['expiry_date']??'');
        $data['expiry_date']=($exp!=='' && preg_match('/^\d{4}-\d{2}-\d{2}$/',$exp))?$exp:null;
      }
      $fields=array_keys($data);
      if ($id) {
        $set=implode(',',array_map(function($f){return "$f=?";},$fields));
        $pdo->prepare("UPDATE products SET $set WHERE id=?")->execute([...array_values($data),$id]);
      } else {
        $marks=implode(',',array_fill(0,count($fields),'?'));
        $pdo->prepare("INSERT INTO products(".implode(',',$fields).") VALUES($marks)")->execute(array_values($data));
      }
      log_activity('admin',(int)$a['id'],'product_save',$name);
      $_SESSION['ok']='পণ্য সেভ হয়েছে।';
    } elseif ($act==='product_delete') {
      // UI asks confirm (product + agent name); log who deleted what.
      $pid=(int)$_POST['id'];
      $st=$pdo->prepare(pd_has_col($pdo,'products','agent_id')
        ? "SELECT p.name, a.name agent_name FROM products p LEFT JOIN agents a ON a.id=p.agent_id WHERE p.id=?"
        : "SELECT p.name, NULL agent_name FROM products p WHERE p.id=?");
      $st->execute([$pid]); $row=$st->fetch();
      $pdo->prepare("DELETE FROM products WHERE id=?")->execute([$pid]);
      log_activity('admin',(int)$a['id'],'product_delete',($row['name']??('#'.$pid)).' / '.($row['agent_name']??'Global'));
      $_SESSION['ok']='পণ্য মুছে গেছে: '.($row['name']??('#'.$pid)).' ('.($row['agent_name']??'Global').')।';
    } elseif ($act==='product_toggle') {
      $pdo->prepare("UPDATE products SET status=CASE WHEN status='active' THEN 'inactive' ELSE 'active' END WHERE id=?")->execute([(int)$_POST['id']]);
      log_activity('admin',(int)$a['id'],'product_toggle',(string)$_POST['id']);
      $_SESSION['ok']='পণ্য স্ট্যাটাস আপডেট হয়েছে।';
    } elseif ($act==='order_status') {
      $pdo->prepare("UPDATE orders SET status=? WHERE id=?")->execute([$_POST['status'],(int)$_POST['id']]); $_SESSION['ok']='অর্ডার আপডেট হয়েছে।';
    } elseif ($act==='cash_add') {
      $pdo->prepare(pd_has_col($pdo,'cashbook','scope')
        ? "INSERT INTO cashbook(type,category,amount,note,entry_date,scope,agent_id) VALUES(?,?,?,?,?,'platform',NULL)"
        : "INSERT INTO cashbook(type,category,amount,note,entry_date) VALUES(?,?,?,?,?)")
        ->execute([$_POST['type'],trim($_POST['category']??''),(float)$_POST['amount'],trim($_POST['note']??''),$_POST['entry_date']?:date('Y-m-d')]);
      $_SESSION['ok']='ক্যাশবুক এন্ট্রি সেভ হয়েছে।';
    } elseif ($act==='settings_save') {
      $supEmail=trim($_POST['support_email']??'');
      if ($supEmail!=='' && !filter_var($supEmail,FILTER_VALIDATE_EMAIL)) throw new RuntimeException('Support email ঠিক নয়।');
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
    ['মোট মার্চেন্ট',$q("SELECT COUNT(*) FROM agents WHERE account_type='business'")],
    ['Pending মার্চেন্ট',$q("SELECT COUNT(*) FROM agents WHERE account_type='business' AND status='pending'")],
    ['Pending Doctor',$q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='pending'")],
    ['Verified Doctor',$q("SELECT COUNT(*) FROM agents WHERE account_type='doctor' AND status='active'")],
    ['মোট Doctor',$q("SELECT COUNT(*) FROM agents WHERE account_type='doctor'")],
    ['পণ্য',$q("SELECT COUNT(*) FROM products WHERE status='active'")],
    ['মোট অর্ডার',$q("SELECT COUNT(*) FROM orders")],
    ['আজকের Merchant বিক্রি (buyer)',taka($q("SELECT COALESCE(SUM(total),0) FROM orders WHERE DATE(created_at)=CURDATE()"))],
    ['মোট Merchant বিক্রি (buyer)',taka($q("SELECT COALESCE(SUM(total),0) FROM orders WHERE status<>'cancelled'"))],
    ['Platform ক্যাশ আয়',taka($q("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='income' AND agent_id IS NULL"))],
    ['Platform ক্যাশ ব্যয়',taka($q("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='expense' AND agent_id IS NULL"))],
  ];
  // Merged Super Dashboard stats (safe: missing table = 0)
  $qs=function($sql)use($pdo){try{return $pdo->query($sql)->fetchColumn();}catch(Throwable $ex){return 0;}};
  $salesAll=(float)$qs("SELECT COALESCE(SUM(total),0) FROM orders WHERE status<>'cancelled'");
  $expenseAll=(float)$qs("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='expense' AND agent_id IS NULL");
  $platformIncome=(float)$qs("SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE type='income' AND agent_id IS NULL");
  $commissionApproved=(float)$qs("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='approved'");
  $cards=array_merge($cards,[
    ['মোট Customer (User)',$qs("SELECT COUNT(*) FROM agents WHERE account_type='personal'")],
    ['মোট মার্চেন্ট',$qs("SELECT COUNT(*) FROM agents WHERE account_type='business'")],
    ['মোট সার্ভিস/বুকিং',$qs("SELECT COUNT(*) FROM bookings")],
    ['আজকের অর্ডার',$qs("SELECT COUNT(*) FROM orders WHERE DATE(created_at)=CURDATE()")],
    ['আজকের বুকিং',$qs("SELECT COUNT(*) FROM bookings WHERE DATE(created_at)=CURDATE()")],
    ['মোট কমিশন আয় (approved)',taka($qs("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='approved'"))],
    ['Referral আয় (pending)',taka($qs("SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='pending'"))],
    ['Platform লাভ (আয়+কমিশন−খরচ)',taka($platformIncome+$commissionApproved-$expenseAll)],
    ['পেমেন্ট পেন্ডিং (বাকি)',taka($qs("SELECT COALESCE(SUM(due),0) FROM orders WHERE status<>'cancelled'"))],
    ['রিফান্ড পেন্ডিং',taka($qs("SELECT COALESCE(SUM(refund_amount),0) FROM product_returns"))],
    ['নতুন গ্রাহক (৭ দিন)',$qs("SELECT COUNT(*) FROM parties WHERE created_at>=DATE_SUB(NOW(),INTERVAL 7 DAY)")],
    ['Blocked ইউজার',$qs("SELECT COUNT(*) FROM agents WHERE status='blocked'")],
    ['Low / Out of Stock',$qs("SELECT COUNT(*) FROM products WHERE stock<=5 AND stock>0 AND status='active'").' / '.$qs("SELECT COUNT(*) FROM products WHERE stock<=0 AND status='active'")],
    ['Support Ticket Open',$qs("SELECT COUNT(*) FROM support_tickets WHERE status='open'")],
  ]);
  echo '<section class="card dash-hero"><div><h1>Dashboard</h1><p>PriyoDeal — পুরো ব্যবসার সারসংক্ষেপ এক জায়গায়</p></div>'
     . '<a class="btn" href="index.php?page=reports">Reports দেখুন</a></section>';
  pd_stat_cards($cards);
  echo '<div class="chart-grid">';
  $sales14=[]; foreach($pdo->query("SELECT DATE(created_at)d,SUM(total)s FROM orders WHERE created_at>=DATE_SUB(CURDATE(),INTERVAL 14 DAY) AND status<>'cancelled' GROUP BY DATE(created_at) ORDER BY d")->fetchAll() as $r) $sales14[substr($r['d'],5)]=(float)$r['s'];
  pd_chart_line('বিক্রি — শেষ ১৪ দিন',$sales14,true);
  $byStatus=[]; foreach($pdo->query("SELECT status,COUNT(*)c FROM orders GROUP BY status ORDER BY c DESC")->fetchAll() as $r) $byStatus[$r['status']]=(int)$r['c'];
  pd_chart_donut('অর্ডার স্ট্যাটাস অনুযায়ী',$byStatus);
  $byPay=[]; foreach($pdo->query("SELECT payment_method,COUNT(*)c FROM orders GROUP BY payment_method ORDER BY c DESC")->fetchAll() as $r) $byPay[$r['payment_method']]=(int)$r['c'];
  pd_chart_bars('পেমেন্ট মেথড অনুযায়ী অর্ডার',$byPay);
  $top=[]; try{ foreach($pdo->query("SELECT product_name,SUM(subtotal)s FROM order_items GROUP BY product_name ORDER BY s DESC LIMIT 8")->fetchAll() as $r) $top[$r['product_name']]=(float)$r['s']; }catch(Throwable $ex){}
  pd_chart_bars('Top পণ্য (বিক্রি)',$top,true);
  $sales30=[]; try{foreach($pdo->query("SELECT DATE(created_at)d,SUM(total)s FROM orders WHERE created_at>=DATE_SUB(CURDATE(),INTERVAL 30 DAY) AND status<>'cancelled' GROUP BY DATE(created_at) ORDER BY d")->fetchAll() as $r) $sales30[substr($r['d'],5)]=(float)$r['s'];}catch(Throwable $ex){}
  pd_chart_line('বিক্রয় ও আয়ের গ্রাফ (শেষ ৩০ দিন)',$sales30,true);
  $byBook=[]; try{foreach($pdo->query("SELECT type,COUNT(*)c FROM bookings GROUP BY type ORDER BY c DESC")->fetchAll() as $r) $byBook[$r['type']]=(int)$r['c'];}catch(Throwable $ex){}
  pd_chart_bars('বুকিং টাইপ অনুযায়ী',$byBook);
  $byAgent=[]; foreach($pdo->query("SELECT account_type,COUNT(*)c FROM agents GROUP BY account_type")->fetchAll() as $r) $byAgent[$r['account_type']]=(int)$r['c'];
  pd_chart_donut('ইউজার টাইপ অনুযায়ী',$byAgent);
  echo '</div><div class="card" style="margin-top:14px"><h2>সাম্প্রতিক অর্ডার</h2>';
  $rows=$pdo->query("SELECT o.*,CONCAT(a.name,' (',CASE WHEN a.account_type='personal' THEN COALESCE(NULLIF(a.user_id,''),CONCAT('PD-',LPAD(a.id,3,'0'))) ELSE COALESCE(NULLIF(a.merchant_id,''),CONCAT('PDM-',LPAD(a.id,3,'0'))) END,')') agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id ORDER BY o.id DESC LIMIT 10")->fetchAll();
  echo '<div class="tbl"><table><tr><th>#</th><th>মার্চেন্ট/কাস্টমার</th><th>মোট</th><th>স্ট্যাটাস</th><th>তারিখ</th></tr>';
  foreach($rows as $r) echo '<tr><td><a href="order-detail.php?id='.e($r['id']).'">'.e($r['id']).'</a></td><td>'.e($r['agent']??$r['customer_name']).'</td><td>'.taka($r['total']).'</td><td><span class="badge">'.e($r['status']).'</span></td><td>'.e($r['created_at']).'</td></tr>';
  if(!$rows) echo '<tr><td colspan="5">এখনো অর্ডার নেই — অ্যাপ থেকে অর্ডার এলে এখানে দেখাবে।</td></tr>';
  echo '</table></div></div>';
} elseif ($page==='agents') {
  echo '<h1>মার্চেন্ট</h1>';
  pd_filter_form('index.php',['page'=>'agents'],[['q','খুঁজুন (নাম/মোবাইল/ইমেইল/দোকান)','search','Search...'],['status','স্ট্যাটাস','select',[''=>'সব স্ট্যাটাস','pending'=>'Pending','active'=>'Active','blocked'=>'Blocked']],['type','টাইপ','select',[''=>'সব টাইপ','business'=>'Business','personal'=>'Personal']],['from','তারিখ থেকে','date'],['to','তারিখ পর্যন্ত','date']],'index.php?page=agents');
  $where=['1=1'];$pp=[];
  if(!empty($_GET['q'])){$where[]='(a.name LIKE ? OR a.mobile LIKE ? OR a.email LIKE ? OR a.shop_name LIKE ? OR a.merchant_id LIKE ? OR a.user_id LIKE ?)';array_push($pp,pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']));}
  if(in_array($_GET['status']??'',['pending','active','blocked'],true)){$where[]='a.status=?';$pp[]=$_GET['status'];}
  if(in_array($_GET['type']??'',['business','personal'],true)){$where[]='a.account_type=?';$pp[]=$_GET['type'];}
  [$dFrom,$dTo]=pd_date_range(); if($dFrom){$where[]='DATE(a.created_at)>=?';$pp[]=$dFrom;} if($dTo){$where[]='DATE(a.created_at)<=?';$pp[]=$dTo;}
  $wSql=implode(' AND ',$where);
  $st=$pdo->prepare("SELECT COUNT(*) FROM agents a WHERE $wSql");$st->execute($pp);$total=(int)$st->fetchColumn();
  $per=50;$pg=max(1,(int)($_GET['p']??1));$off=($pg-1)*$per;
  $st=$pdo->prepare("SELECT a.*,bc.name_bn bc_name_bn,bc.icon bc_icon FROM agents a LEFT JOIN business_categories bc ON bc.id=a.business_category_id WHERE $wSql ORDER BY a.id DESC LIMIT $per OFFSET $off");$st->execute($pp);$agentRows=$st->fetchAll();
  pd_result_count(count($agentRows),$total);
  echo '<div class="tbl"><table><tr><th>নাম</th><th>মোবাইল / ইমেইল</th><th>দোকান</th><th>স্ট্যাটাস</th><th>অ্যাকশন</th></tr>';
  foreach($agentRows as $r){
    echo '<tr><td><b>'.e(pd_person_label($r)).'</b><br><small class="muted">'.e($r['created_at']).'</small></td><td>'.e($r['mobile']).'<br>'.e($r['email']).'</td><td>'.e($r['shop_name']).'<br><span class="badge">'.e(trim(($r['bc_icon']??'').' '.($r['bc_name_bn']??'—'))).'</span></td><td><span class="badge">'.e($r['status']).'</span></td><td>';
    echo '<a class="btn ghost" href="profile.php?id='.e($r['id']).'">বিস্তারিত</a> ';
    foreach(['active'=>'Approve','blocked'=>'Block','pending'=>'Pending'] as $s=>$label)
      echo '<form method="post" style="display:inline">'.csrf_field().'<input type="hidden" name="action" value="agent_status"><input type="hidden" name="id" value="'.e($r['id']).'"><input type="hidden" name="status" value="'.$s.'"><button class="btn ghost">'.$label.'</button></form> ';
    echo '</td></tr>'; }
  if(!$agentRows) echo '<tr><td colspan="5">কোনো মার্চেন্ট পাওয়া যায়নি।</td></tr>';
  echo '</table></div>'; pd_pager($total,$per,$pg,array_merge(['page'=>'agents'],array_intersect_key($_GET,array_flip(['q','status','type','from','to','preset']))));
} elseif ($page==='products') {
  $pCols=pd_columns($pdo,'products');
  $extraLabels=['expiry_date'=>'মেয়াদ শেষ (Expiry)','batch_no'=>'Batch No','size'=>'Size','color'=>'Color','brand'=>'Brand','shade'=>'Shade','weight'=>'Weight','barcode'=>'Barcode'];
  echo '<div style="display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap"><h1 style="margin:0">পণ্য</h1><a class="btn" href="product-form.php">+ Add New Product</a></div>';
  $listSql="SELECT p.*"
    .(in_array('agent_id',$pCols,true)?",a.name agent_name,a.merchant_id agent_merchant_id,a.user_id agent_user_id,a.account_type agent_account_type,a.id agent_pk":",NULL agent_name")
    .(in_array('category_id',$pCols,true)&&pd_table_exists($pdo,'categories')?",c.name category_name,".(pd_has_col($pdo,'categories','name_bn')?"c.name_bn":"NULL")." category_name_bn":",NULL category_name,NULL category_name_bn")
    ." FROM products p"
    .(in_array('agent_id',$pCols,true)?" LEFT JOIN agents a ON a.id=p.agent_id":"")
    .(in_array('category_id',$pCols,true)&&pd_table_exists($pdo,'categories')?" LEFT JOIN categories c ON c.id=p.category_id":"")
    ." WHERE 1=1";
  $pp=[];
  if(!empty($_GET['q'])){$listSql.=' AND (p.name LIKE ? OR p.name_bn LIKE ? OR p.sku LIKE ?)';array_push($pp,pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']));}
  if(!empty($_GET['agent_id'])){$listSql.=' AND p.agent_id=?';$pp[]=(int)$_GET['agent_id'];}
  if(!empty($_GET['category_id'])&&in_array('category_id',$pCols,true)){$listSql.=' AND p.category_id=?';$pp[]=(int)$_GET['category_id'];}
  $per=50;$pg=max(1,(int)($_GET['p']??1));$off=($pg-1)*$per;
  $listSql.=" ORDER BY p.id DESC LIMIT $per OFFSET $off";
  echo '<form class="card filter-bar" method="get"><input type="hidden" name="page" value="products">'
    .'<label>Product Name<input type="search" name="q" value="'.e($_GET['q']??'').'"></label>'
    .'<label>Merchant<select name="agent_id">'; pd_agent_options($pdo,(int)($_GET['agent_id']??0)); echo '</select></label>'
    .'<label>Product Category<select name="category_id"><option value="0">All Categories</option>';
  if(pd_table_exists($pdo,'categories')) foreach($pdo->query("SELECT id,name FROM categories WHERE status='active' ORDER BY name")->fetchAll() as $c) echo '<option value="'.e($c['id']).'"'.((int)($_GET['category_id']??0)===(int)$c['id']?' selected':'').'>'.e($c['name']).'</option>';
  echo '</select></label>';
  echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="index.php?page=products">Clear</a>'; pd_export_buttons('products'); echo '</div></form>';
  $st=$pdo->prepare($listSql);$st->execute($pp);$prodRows=$st->fetchAll(); pd_result_count(count($prodRows));
  echo '<div class="tbl"><table><tr><th>পণ্য</th><th>Merchant</th><th>দাম</th><th>স্টক</th><th>Status</th><th></th></tr>';
  foreach($prodRows as $r) {
    $agentName=!empty($r['agent_name'])?pd_person_label(['id'=>$r['agent_pk']??($r['agent_id']??0),'name'=>$r['agent_name'],'merchant_id'=>$r['agent_merchant_id']??null,'user_id'=>$r['agent_user_id']??null,'account_type'=>$r['agent_account_type']??'business']):'Global';
    $confirm='সত্যিই মুছবেন? পণ্য: '.$r['name'].' | মার্চেন্ট: '.$agentName;
    $status = strtolower(trim((string)($r['status'] ?? '')));
    $meta = [];
    if (!empty($r['category_name'])) $meta[] = ['category', $r['category_name_bn'] ?? $r['category_name']];
    foreach ($extraLabels as $f=>$label)
      if (in_array($f,$pCols,true) && !empty($r[$f])) $meta[] = [$f, $label.': '.$r[$f]];
    echo '<tr><td><div class="prod-cell">';
    if (!empty($r['image_url']) && preg_match('#^(https?://|/)#i',$r['image_url']))
      echo '<img class="prod-thumb" src="'.e($r['image_url']).'" alt="" loading="lazy">';
    else
      echo '<span class="prod-thumb prod-thumb-ph">'.e(mb_strtoupper(mb_substr(trim((string)$r['name']),0,1) ?: 'P')).'</span>';
    echo '<div class="prod-main"><div class="prod-name"><b>'.e($r['name']).'</b>'
       . ($status !== '' ? '<span class="badge st-'.e(preg_replace('/[^a-z0-9_-]/','',$status)).'">'.e(ucfirst($status)).'</span>' : '')
       . '</div>';
    if (!empty($r['name_bn']) && $r['name_bn'] !== $r['name']) echo '<div class="prod-bn">'.e($r['name_bn']).'</div>';
    if ($meta) { echo '<div class="prod-meta">'; foreach ($meta as [$mk,$mv]) echo '<span class="pill pill-'.e(preg_replace('/[^a-z0-9_-]/','',$mk)).'">'.e($mv).'</span>'; echo '</div>'; }
    echo '</div></div></td><td>'.(!empty($r['agent_id'])?'<a href="profile.php?id='.e($r['agent_id']).'">'.e($agentName).'</a>':'<span class="badge">Global</span>').'</td>'
      .'<td>'.taka($r['price']).'</td><td>'.e($r['stock']).' '.e($r['unit']).'</td>'
      .'<td><form method="post">'.csrf_field().'<input type="hidden" name="action" value="product_toggle"><input type="hidden" name="id" value="'.e($r['id']).'">'
      .'<label class="pd-switch" title="Active / Inactive"><input type="checkbox"'.($status==='active'?' checked':'').' onchange="this.form.submit()"><i></i></label></form></td>'
      .'<td><a class="btn ghost" href="product-form.php?id='.e($r['id']).'">Edit</a> '
      .'<form method="post" style="display:inline" onsubmit="return confirm('.e(json_encode($confirm,JSON_UNESCAPED_UNICODE) ?: '""').')">'
      .csrf_field().'<input type="hidden" name="action" value="product_delete"><input type="hidden" name="id" value="'.e($r['id']).'"><button class="btn ghost">Delete</button></form></td></tr>';
  }
  if(!$prodRows) echo '<tr><td colspan="6">কোনো পণ্য পাওয়া যায়নি।</td></tr>';
  echo '</table></div>'; pd_pager(count($prodRows)===$per?$pg*$per+1:$pg*$per,$per,$pg,array_merge(['page'=>'products'],array_intersect_key($_GET,array_flip(['q','agent_id','category_id']))));
} elseif ($page==='orders') {
  echo '<h1>অর্ডার</h1>';
  pd_filter_form('index.php',['page'=>'orders'],[['q','খুঁজুন (#/কাস্টমার/মোবাইল/মার্চেন্ট ID)','search','Search...'],['status','স্ট্যাটাস','select',[''=>'সব স্ট্যাটাস','pending'=>'Pending','confirmed'=>'Confirmed','delivered'=>'Delivered','cancelled'=>'Cancelled']],['pay','পেমেন্ট','select',[''=>'সব পেমেন্ট','cash'=>'Cash','bkash'=>'bKash','nagad'=>'Nagad','rocket'=>'Rocket','bank'=>'Bank','cod'=>'COD']],['from','তারিখ থেকে','date'],['to','তারিখ পর্যন্ত','date']],'index.php?page=orders');
  $where=['1=1'];$pp=[];
  if(!empty($_GET['q'])){$where[]='(o.id=? OR o.customer_name LIKE ? OR o.customer_mobile LIKE ? OR a.name LIKE ?)';array_push($pp,(int)$_GET['q'],pd_like($_GET['q']),pd_like($_GET['q']),pd_like($_GET['q']));}
  if(!empty($_GET['status'])){$where[]='o.status=?';$pp[]=$_GET['status'];}
  if(!empty($_GET['pay'])){$where[]='o.payment_method=?';$pp[]=$_GET['pay'];}
  [$dFrom,$dTo]=pd_date_range(); if($dFrom){$where[]='DATE(o.created_at)>=?';$pp[]=$dFrom;} if($dTo){$where[]='DATE(o.created_at)<=?';$pp[]=$dTo;}
  $wSql=implode(' AND ',$where);
  $st=$pdo->prepare("SELECT COUNT(*) FROM orders o LEFT JOIN agents a ON a.id=o.agent_id WHERE $wSql");$st->execute($pp);$total=(int)$st->fetchColumn();
  $per=50;$pg=max(1,(int)($_GET['p']??1));$off=($pg-1)*$per;
  $st=$pdo->prepare("SELECT o.*,CONCAT(a.name,' (',CASE WHEN a.account_type='personal' THEN COALESCE(NULLIF(a.user_id,''),CONCAT('PD-',LPAD(a.id,3,'0'))) ELSE COALESCE(NULLIF(a.merchant_id,''),CONCAT('PDM-',LPAD(a.id,3,'0'))) END,')') agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id WHERE $wSql ORDER BY o.id DESC LIMIT $per OFFSET $off");$st->execute($pp);$orderRows=$st->fetchAll();
  pd_result_count(count($orderRows),$total);
  echo '<div class="tbl"><table><tr><th>#</th><th>মার্চেন্ট/কাস্টমার</th><th>মোট / বাকি</th><th>পেমেন্ট</th><th>স্ট্যাটাস</th><th>তারিখ</th><th></th></tr>';
  foreach($orderRows as $r){
    echo '<tr><td>'.e($r['id']).'</td><td>'.e($r['agent']??$r['customer_name']).'<br>'.e($r['customer_mobile']).'</td><td>'.taka($r['total']).'<br><small>বাকি '.taka($r['due']).'</small></td><td>'.e($r['payment_method']).'</td><td><form method="post">'.csrf_field().'<input type="hidden" name="action" value="order_status"><input type="hidden" name="id" value="'.e($r['id']).'"><select name="status" onchange="this.form.submit()">';
    foreach(['pending','confirmed','delivered','cancelled'] as $s) echo '<option'.($r['status']===$s?' selected':'').'>'.$s.'</option>';
    echo '</select></form></td><td>'.e($r['created_at']).'</td><td><a class="btn ghost" href="order-detail.php?id='.e($r['id']).'">বিস্তারিত / ইনভয়েস</a></td></tr>'; }
  if(!$orderRows) echo '<tr><td colspan="7">কোনো অর্ডার পাওয়া যায়নি।</td></tr>';
  echo '</table></div>'; pd_pager($total,$per,$pg,array_merge(['page'=>'orders'],array_intersect_key($_GET,array_flip(['q','status','pay','from','to','preset']))));
} elseif ($page==='cashbook') {
  echo '<h1>Platform ক্যাশবুক</h1><p class="muted">PriyoDeal-এর নিজের হিসাব। Merchant-এর দোকানের cashbook Merchant Profile tab-এ।</p><p><a class="btn" href="index.php?page=cashbook&add=1">+ Add New Entry</a></p>';
  if (!empty($_GET['add'])) {
  echo '<form class="card form-grid" method="post" style="width:100%">'.csrf_field().'<input type="hidden" name="action" value="cash_add"><h2 style="grid-column:1/-1;margin:0">নতুন এন্ট্রি</h2>';
  echo '<label>ধরন<select name="type"><option value="income">আয়</option><option value="expense">ব্যয়</option></select></label><label>ক্যাটাগরি<input name="category"></label><label>পরিমাণ ৳<input type="number" step="0.01" name="amount" required></label><label>তারিখ<input type="date" name="entry_date" value="'.date('Y-m-d').'"></label><label>নোট<textarea name="note"></textarea></label><button class="btn">সেভ</button> <a class="btn ghost" href="index.php?page=cashbook">বাতিল</a></form>'; }
  pd_filter_form('index.php',['page'=>'cashbook'],[['q','খুঁজুন (ক্যাটাগরি/নোট)','search'],['type','ধরন','select',[''=>'সব','income'=>'আয়','expense'=>'ব্যয়']],['from','তারিখ থেকে','date'],['to','তারিখ পর্যন্ত','date']],'index.php?page=cashbook');
  $where=['agent_id IS NULL'];$pp=[];
  if(!empty($_GET['q'])){$where[]='(category LIKE ? OR note LIKE ?)';array_push($pp,pd_like($_GET['q']),pd_like($_GET['q']));}
  if(in_array($_GET['type']??'',['income','expense'],true)){$where[]='type=?';$pp[]=$_GET['type'];}
  [$dFrom,$dTo]=pd_date_range(); if($dFrom){$where[]='entry_date>=?';$pp[]=$dFrom;} if($dTo){$where[]='entry_date<=?';$pp[]=$dTo;}
  $wSql=implode(' AND ',$where);
  $st=$pdo->prepare("SELECT COUNT(*),COALESCE(SUM(amount),0) FROM cashbook WHERE $wSql");$st->execute($pp);[$total,$sumAmt]=$st->fetch(PDO::FETCH_NUM);
  $per=50;$pg=max(1,(int)($_GET['p']??1));$off=($pg-1)*$per;
  $st=$pdo->prepare("SELECT * FROM cashbook WHERE $wSql ORDER BY entry_date DESC,id DESC LIMIT $per OFFSET $off");$st->execute($pp);$cashRows=$st->fetchAll();
  pd_result_count(count($cashRows),(int)$total); echo '<p class="muted">Filter মোট: <b>'.taka($sumAmt).'</b></p>';
  echo '<div class="tbl"><table><tr><th>তারিখ</th><th>ধরন</th><th>ক্যাটাগরি</th><th>পরিমাণ</th><th>নোট</th></tr>';
  foreach($cashRows as $r)
    echo '<tr><td>'.e($r['entry_date']).'</td><td><span class="badge">'.e($r['type']).'</span></td><td>'.e($r['category']).'</td><td>'.taka($r['amount']).'</td><td>'.e($r['note']).'</td></tr>';
  if(!$cashRows) echo '<tr><td colspan="5">কোনো এন্ট্রি পাওয়া যায়নি।</td></tr>';
  echo '</table></div>'; pd_pager((int)$total,$per,$pg,array_merge(['page'=>'cashbook'],array_intersect_key($_GET,array_flip(['q','type','from','to','preset']))));
} elseif ($page==='reports') {
  echo '<h1>রিপোর্ট</h1>';
  pd_filter_form('index.php',['page'=>'reports'],[['from','তারিখ থেকে','date'],['to','তারিখ পর্যন্ত','date']],'index.php?page=reports');
  [$from,$to]=pd_date_range(); $from=$from?:date('Y-m-d',strtotime('-30 days')); $to=$to?:date('Y-m-d');
  $st=$pdo->prepare("SELECT DATE(created_at)d,COUNT(*)c,SUM(total)s FROM orders WHERE DATE(created_at) BETWEEN ? AND ? AND status<>'cancelled' GROUP BY DATE(created_at) ORDER BY d DESC");
  $st->execute([$from,$to]); $repRows=$st->fetchAll();
  $chart=[]; foreach(array_reverse($repRows) as $r) $chart[substr($r['d'],5)]=(float)$r['s'];
  pd_chart_line('দৈনিক বিক্রি ('.$from.' — '.$to.')',$chart,true);
  pd_result_count(count($repRows));
  echo '<div class="tbl" style="margin-top:14px"><table><tr><th>তারিখ</th><th>অর্ডার</th><th>বিক্রি</th></tr>';
  foreach($repRows as $r)
    echo '<tr><td>'.e($r['d']).'</td><td>'.e($r['c']).'</td><td>'.taka($r['s']).'</td></tr>';
  echo '</table></div><div class="card" style="margin-top:14px"><h2>Low stock</h2>';
  foreach($pdo->query("SELECT * FROM products WHERE stock<=5 AND status='active' ORDER BY stock")->fetchAll() as $r)
    echo '<p>'.e($r['name']).' — <b class="orange">'.e($r['stock']).'</b></p>';
  echo '</div>';
} elseif ($page==='settings') {
  $s=[]; foreach($pdo->query("SELECT * FROM settings")->fetchAll() as $r) $s[$r['skey']]=$r['svalue'];
  echo '<h1>সেটিংস</h1><form class="card" method="post">'.csrf_field().'<input type="hidden" name="action" value="settings_save">';
  echo '<label>Site name<input name="site_name" value="'.e($s['site_name']??'PriyoDeal').'"></label>';
  echo '<label>Support WhatsApp (দেশের কোডসহ, যেমন 8801XXXXXXXXX)<input type="tel" name="support_whatsapp" placeholder="8801XXXXXXXXX" value="'.e($s['support_whatsapp']??'').'"></label>';
  echo '<label>Support email<input type="email" name="support_email" placeholder="support@example.com" value="'.e($s['support_email']??'').'"></label>';
  echo '<button class="btn">সেভ</button><p class="muted">এই WhatsApp/ইমেইল অ্যাপ API দিয়ে পড়ে (settings: support_whatsapp, support_email)।<br>API Base: <b>https://priyodeal.smrabby.com/api/</b></p></form>';
} else { echo '<div class="card">Page not found.</div>'; }
foot();

