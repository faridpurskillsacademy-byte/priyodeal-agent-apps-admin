<?php
declare(strict_types=1);
// Header global search: products / merchants / users / orders (AJAX, admin only)
require_once __DIR__ . '/includes/layout.php';
require_admin();
header('Content-Type: application/json; charset=utf-8');
$pdo = db(); pd_ensure_merchant_id($pdo);
$q = trim((string)($_GET['q'] ?? ''));
if (mb_strlen($q) < 2 && !ctype_digit($q)) { echo '[]'; exit; }
$like = pd_like($q); $out = [];
function pd_gs(PDO $pdo, string $sql, array $vals): array {
  try { $st=$pdo->prepare($sql); $st->execute($vals); return $st->fetchAll(PDO::FETCH_ASSOC)?:[]; }
  catch (Throwable $ex) { return []; }
}
if (pd_table_exists($pdo,'products')) {
  $pc=pd_columns($pdo,'products');
  $sel=['id','name']; foreach(['name_bn','sku','barcode','price','stock'] as $c) $sel[]=in_array($c,$pc,true)?$c:"NULL AS $c";
  $cond=['name']; foreach(['name_bn','sku','barcode'] as $c) if(in_array($c,$pc,true)) $cond[]=$c;
  $where=implode(' OR ',array_map(fn($c)=>"$c LIKE ? ESCAPE '\\\\'",$cond));
  foreach (pd_gs($pdo,"SELECT ".implode(',',$sel)." FROM products WHERE $where ORDER BY id DESC LIMIT 8",array_fill(0,count($cond),$like)) as $r)
    $out[]=['group'=>'Products','label'=>$r['name'],'sub'=>trim(($r['sku']?'SKU '.$r['sku'].' · ':'').'৳'.number_format((float)$r['price'],2).' · Stock '.$r['stock']),'url'=>'product-form.php?id='.(int)$r['id']];
}
if (pd_table_exists($pdo,'agents')) {
  $cols=pd_columns($pdo,'agents'); $mid=in_array('merchant_id',$cols,true)?'merchant_id':'NULL AS merchant_id';
  $uid=in_array('user_id',$cols,true)?'user_id':'NULL AS user_id';
  $acond=['name','shop_name','mobile']; if(in_array('merchant_id',$cols,true))$acond[]='merchant_id'; if(in_array('user_id',$cols,true))$acond[]='user_id';
  $awhere=implode(' OR ',array_map(fn($c)=>"$c LIKE ? ESCAPE '\\\\'",$acond));
  foreach (pd_gs($pdo,"SELECT id,name,shop_name,mobile,account_type,$mid,$uid FROM agents WHERE $awhere ORDER BY (account_type='business') DESC, id DESC LIMIT 10",
      array_fill(0,count($acond),$like)) as $r) {
    $isM=($r['account_type']==='business');
    $out[]=['group'=>$isM?'Merchants':(($r['account_type']==='doctor')?'Doctors':'Users'),'label'=>pd_person_label($r),
      'sub'=>trim(($r['shop_name']?$r['shop_name'].' · ':'').($r['mobile']??'')),
      'url'=>'profile.php?id='.(int)$r['id']];
  }
}
if (pd_table_exists($pdo,'orders')) {
  $vals=[$like,$like]; $idq='';
  if (ctype_digit($q)) { $idq=' OR id=?'; $vals[]=(int)$q; }
  foreach (pd_gs($pdo,"SELECT id,customer_name,customer_mobile,total,status,created_at FROM orders WHERE customer_name LIKE ? ESCAPE '\\\\' OR customer_mobile LIKE ? ESCAPE '\\\\'$idq ORDER BY id DESC LIMIT 8",$vals) as $r)
    $out[]=['group'=>'Orders','label'=>'Order #'.(int)$r['id'].' — '.($r['customer_name']?:'Customer'),
      'sub'=>trim(($r['customer_mobile']?$r['customer_mobile'].' · ':'').'৳'.number_format((float)$r['total'],2).' · '.$r['status']),
      'url'=>'order-detail.php?id='.(int)$r['id']];
}
echo json_encode($out, JSON_UNESCAPED_UNICODE);
