<?php
declare(strict_types=1);
// Admin: Suppliers — per-merchant supplier record (parties type=supplier).
// Supplier app use kore na; merchant-er purchase/stock/due hisab-er jonno.
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/roles.php';
$a = require_admin(); $pdo = db(); pd_ensure_merchant_id($pdo); pd_ensure_role($pdo);
if (!pd_table_exists($pdo,'parties')) {
  // Create parties table same as API schema (no data delete).
  try { $pdo->exec("CREATE TABLE IF NOT EXISTS parties(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, agent_id INT UNSIGNED NOT NULL,
    type ENUM('customer','supplier') NOT NULL DEFAULT 'customer',
    name VARCHAR(160) NOT NULL, mobile VARCHAR(30) NULL, email VARCHAR(190) NULL,
    address TEXT NULL, opening_due DECIMAL(12,2) NOT NULL DEFAULT 0,
    due_amount DECIMAL(12,2) NOT NULL DEFAULT 0, note TEXT NULL,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_parties_agent(agent_id), INDEX idx_parties_mobile(agent_id,mobile)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  } catch (Throwable $ex) {}
}
$cols = pd_columns($pdo,'parties');
$has = fn($c)=>in_array($c,$cols,true);

if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check();
  $act = $_POST['act'] ?? '';
  if ($act==='save') {
    $id=(int)($_POST['id']??0); $merchantId=(int)($_POST['agent_id']??0);
    $name=trim($_POST['name']??''); $mobile=trim($_POST['mobile']??'')?:null;
    $email=trim($_POST['email']??'')?:null; $address=trim($_POST['address']??'')?:null;
    $due=max(0,(float)($_POST['due_amount']??0));
    $status=in_array($_POST['status']??'',['active','inactive'],true)?$_POST['status']:'active';
    // Merchant must be business account.
    $st=$pdo->prepare("SELECT id FROM agents WHERE id=? AND account_type='business'"); $st->execute([$merchantId]);
    if (!$name || !$st->fetch()) { $_SESSION['err']='Merchant (Business) + Supplier name required.'; }
    elseif ($id>0) {
      $pdo->prepare("UPDATE parties SET agent_id=?,name=?,mobile=?,email=?,address=?,due_amount=?,status=? WHERE id=? AND type='supplier'")
        ->execute([$merchantId,$name,$mobile,$email,$address,$due,$status,$id]);
      $_SESSION['ok']='Supplier updated.';
    } else {
      $pdo->prepare("INSERT INTO parties(agent_id,type,name,mobile,email,address,opening_due,due_amount,status) VALUES(?,'supplier',?,?,?,?,?,?,?)")
        ->execute([$merchantId,$name,$mobile,$email,$address,$due,$due,$status]);
      $_SESSION['ok']='Supplier added.';
    }
  } elseif ($act==='delete') {
    $id=(int)($_POST['id']??0);
    // Purchase thakle delete na, inactive (hisab safe).
    $used=0;
    if (pd_table_exists($pdo,'purchases') && pd_has_col($pdo,'purchases','supplier_id')) {
      $st=$pdo->prepare("SELECT COUNT(*) FROM purchases WHERE supplier_id=?"); $st->execute([$id]); $used=(int)$st->fetchColumn();
    }
    if ($used>0) { $pdo->prepare("UPDATE parties SET status='inactive' WHERE id=? AND type='supplier'")->execute([$id]); $_SESSION['ok']='Purchase ache, supplier inactive kora hoise (delete na).'; }
    else { $pdo->prepare("DELETE FROM parties WHERE id=? AND type='supplier'")->execute([$id]); $_SESSION['ok']='Supplier deleted.'; }
  }
  header('Location: suppliers.php'); exit;
}

head('Suppliers','suppliers'); flash();
echo '<h1>Suppliers</h1><p class="muted">Supplier app use kore na — merchant-er product kena, stock ar due hisab-er record.</p>';
$edit=null;
if (!empty($_GET['edit'])) { $st=$pdo->prepare("SELECT * FROM parties WHERE id=? AND type='supplier'"); $st->execute([(int)$_GET['edit']]); $edit=$st->fetch()?:null; }
if (isset($_GET['add']) || $edit) {
  echo '<form class="card" method="post">'.csrf_field().'<input type="hidden" name="act" value="save"><input type="hidden" name="id" value="'.e($edit['id']??0).'">';
  echo '<label>Merchant <span style="color:red">*</span><select name="agent_id" required>'; pd_agent_options($pdo,(int)($edit['agent_id']??0)); echo '</select></label>';
  echo '<label>Supplier Name <span style="color:red">*</span><input name="name" required value="'.e($edit['name']??'').'"></label>';
  echo '<label>Mobile<input name="mobile" value="'.e($edit['mobile']??'').'"></label>';
  echo '<label>Email<input name="email" type="email" value="'.e($edit['email']??'').'"></label>';
  echo '<label>Address<input name="address" value="'.e($edit['address']??'').'"></label>';
  echo '<label>Due / Payable (৳)<input name="due_amount" type="number" step="0.01" min="0" value="'.e($edit['due_amount']??0).'"></label>';
  echo '<label>Status<select name="status"><option value="active"'.(($edit['status']??'active')==='active'?' selected':'').'>Active</option><option value="inactive"'.(($edit['status']??'')==='inactive'?' selected':'').'>Inactive</option></select></label>';
  echo '<button class="btn">Save Supplier</button> <a class="btn ghost" href="suppliers.php">Cancel</a></form>';
} else {
  echo '<p><a class="btn" href="suppliers.php?add=1">+ Add New Supplier</a></p>';
}
$q=trim($_GET['q']??''); $merchantId=(int)($_GET['agent_id']??0);
$where=["p.type='supplier'"]; $vals=[];
if ($merchantId>0){$where[]='p.agent_id=?';$vals[]=$merchantId;}
if ($q!==''){ $like=pd_like($q); $where[]="(p.name LIKE ? ESCAPE '\\\\' OR p.mobile LIKE ? ESCAPE '\\\\' OR ag.name LIKE ? ESCAPE '\\\\')"; $vals[]=$like;$vals[]=$like;$vals[]=$like; }
echo '<form class="card filter-bar" method="get"><label>Search<input name="q" value="'.e($q).'" placeholder="Supplier / mobile / merchant"></label>';
echo '<label>Merchant<select name="agent_id">'; pd_agent_options($pdo,$merchantId); echo '</select></label>';
echo '<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="suppliers.php">Clear</a></div></form>';
$hasPurch = pd_table_exists($pdo,'purchases') && pd_has_col($pdo,'purchases','supplier_id');
$sql="SELECT p.*, ag.name merchant_name, ag.account_type, ag.merchant_id"
  .($hasPurch?", (SELECT COUNT(*) FROM purchases pu WHERE pu.supplier_id=p.id) purchase_count, (SELECT COALESCE(SUM(pu.total),0) FROM purchases pu WHERE pu.supplier_id=p.id) purchase_total":" ,0 purchase_count,0 purchase_total")
  ." FROM parties p LEFT JOIN agents ag ON ag.id=p.agent_id WHERE ".implode(' AND ',$where)." ORDER BY p.id DESC LIMIT 500";
$st=$pdo->prepare($sql); $st->execute($vals); $rows=$st->fetchAll();
echo '<p class="muted">দেখানো হচ্ছে '.count($rows).' টি রেকর্ড</p><div class="tbl"><table><tr><th>Supplier</th><th>Merchant</th><th>Mobile</th><th>Purchases</th><th>Purchase Total</th><th>Due / Payable</th><th>Status</th><th>Action</th></tr>';
foreach($rows as $r){
  echo '<tr><td><b>'.e($r['name']).'</b>'.(!empty($r['address'])?'<br><small class="muted">'.e($r['address']).'</small>':'').'</td>';
  echo '<td>'.($r['merchant_name']?e(pd_person_label(['name'=>$r['merchant_name'],'account_type'=>'business','merchant_id'=>$r['merchant_id'],'id'=>$r['agent_id']])):'—').'</td>';
  echo '<td>'.e($r['mobile']??'—').'</td><td>'.e($r['purchase_count']).'</td><td>'.taka($r['purchase_total']).'</td><td>'.taka($r['due_amount']??0).'</td>';
  echo '<td><span class="badge">'.e($r['status']??'active').'</span></td>';
  echo '<td class="actions"><a class="btn ghost" href="suppliers.php?edit='.e($r['id']).'">Edit</a> '
     .'<a class="btn ghost" href="purchases.php?q='.urlencode((string)$r['name']).'">Purchases</a> '
     .'<form method="post" style="display:inline" onsubmit="return confirm(\'Delete supplier?\')">'.csrf_field().'<input type="hidden" name="act" value="delete"><input type="hidden" name="id" value="'.e($r['id']).'"><button class="btn ghost">Delete</button></form></td></tr>';
}
if(!$rows) echo '<tr><td colspan="8">কোনো supplier পাওয়া যায়নি।</td></tr>';
echo '</table></div>'; foot();
