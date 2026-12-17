<?php
declare(strict_types=1);
// PriyoDeal API — base https://priyodeal.smrabby.com/api/
// ALL data from MySQL. No browser/local storage.
require_once dirname(__DIR__).'/includes/db.php';
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
if ($_SERVER['REQUEST_METHOD']==='OPTIONS') exit;
function out($data,int $code=200): void { http_response_code($code); echo json_encode($data,JSON_UNESCAPED_UNICODE); exit; }
function body(): array { $j=json_decode(file_get_contents('php://input'),true); return is_array($j)?$j:$_POST; }
function agent_auth(): array {
  $h=$_SERVER['HTTP_AUTHORIZATION']??'';
  if (!preg_match('/Bearer\s+(.+)/i',$h,$m)) out(['ok'=>false,'error'=>'Token required'],401);
  $st=db()->prepare("SELECT a.* FROM api_tokens t JOIN agents a ON a.id=t.agent_id WHERE t.token_hash=? AND a.status='active' AND (t.expires_at IS NULL OR t.expires_at>NOW()) LIMIT 1");
  $st->execute([hash('sha256',trim($m[1]))]); $a=$st->fetch();
  if (!$a) out(['ok'=>false,'error'=>'Invalid/expired token or agent not approved'],401);
  unset($a['password_hash']); return $a;
}
$route=trim($_GET['route']??'', '/');
if ($route==='' ) { // direct /api/index.php?route=login or path info fallback
  $uri=parse_url($_SERVER['REQUEST_URI']??'',PHP_URL_PATH); $pos=strpos($uri,'/api/'); if($pos!==false) $route=trim(substr($uri,$pos+5),'/');
}
try {
  $pdo=db(); $in=body();
  if ($route==='' || $route==='health') out(['ok'=>true,'service'=>'PriyoDeal API','database'=>'MySQL','time'=>date('c')]);
  if ($route==='register' && $_SERVER['REQUEST_METHOD']==='POST') {
    $name=trim($in['name']??''); $mobile=trim($in['mobile']??''); $email=trim($in['email']??'')?:null; $pass=$in['password']??'';
    if (!$name||!$mobile||strlen($pass)<6) out(['ok'=>false,'error'=>'name, mobile, password (min 6) required'],422);
    $pdo->prepare("INSERT INTO agents(name,mobile,email,password_hash,shop_name,status) VALUES(?,?,?,?,?,'pending')")
      ->execute([$name,$mobile,$email,password_hash($pass,PASSWORD_DEFAULT),trim($in['shop_name']??'')?:null]);
    out(['ok'=>true,'message'=>'Registration received. Admin approval pending.','agent_id'=>(int)$pdo->lastInsertId()],201);
  }
  if ($route==='login' && $_SERVER['REQUEST_METHOD']==='POST') {
    $id=trim($in['mobile']??$in['email']??''); $pass=$in['password']??'';
    $st=$pdo->prepare("SELECT * FROM agents WHERE mobile=? OR email=? LIMIT 1"); $st->execute([$id,$id]); $a=$st->fetch();
    if (!$a||!password_verify($pass,$a['password_hash'])) out(['ok'=>false,'error'=>'Mobile/email or password wrong'],401);
    if ($a['status']!=='active') out(['ok'=>false,'error'=>'Account '.$a['status'].'. Admin approval lagbe.'],403);
    $token=bin2hex(random_bytes(32));
    $pdo->prepare("INSERT INTO api_tokens(agent_id,token_hash,device,expires_at) VALUES(?,?,?,DATE_ADD(NOW(),INTERVAL 90 DAY))")
      ->execute([$a['id'],hash('sha256',$token),trim($in['device']??'')?:null]);
    unset($a['password_hash']); out(['ok'=>true,'token'=>$token,'agent'=>$a]);
  }
  if ($route==='profile') { $a=agent_auth(); out(['ok'=>true,'agent'=>$a]); }
  if ($route==='logout' && $_SERVER['REQUEST_METHOD']==='POST') {
    $a=agent_auth(); preg_match('/Bearer\s+(.+)/i',$_SERVER['HTTP_AUTHORIZATION'],$m);
    $pdo->prepare("DELETE FROM api_tokens WHERE token_hash=?")->execute([hash('sha256',trim($m[1]))]);
    out(['ok'=>true,'message'=>'Logged out']);
  }
  if ($route==='products') {
    agent_auth();
    $rows=$pdo->query("SELECT id,category_id,name,name_bn,sku,price,cost_price,stock,unit,image_url,status FROM products WHERE status='active' ORDER BY name")->fetchAll();
    out(['ok'=>true,'products'=>$rows]);
  }
  if ($route==='dashboard') {
    $a=agent_auth();
    $st=$pdo->prepare("SELECT COUNT(*) orders,COALESCE(SUM(total),0) sales,COALESCE(SUM(due),0) due FROM orders WHERE agent_id=? AND status<>'cancelled'");
    $st->execute([$a['id']]); out(['ok'=>true,'summary'=>$st->fetch()]);
  }
  if ($route==='orders' && $_SERVER['REQUEST_METHOD']==='GET') {
    $a=agent_auth(); $st=$pdo->prepare("SELECT * FROM orders WHERE agent_id=? ORDER BY id DESC LIMIT 200"); $st->execute([$a['id']]);
    out(['ok'=>true,'orders'=>$st->fetchAll()]);
  }
  if ($route==='orders' && $_SERVER['REQUEST_METHOD']==='POST') {
    $a=agent_auth(); $items=$in['items']??[];
    if (!is_array($items)||!$items) out(['ok'=>false,'error'=>'items required'],422);
    $pdo->beginTransaction();
    $total=0; $lines=[];
    foreach($items as $it){
      $pid=(int)($it['product_id']??0); $qty=(float)($it['qty']??1);
      $st=$pdo->prepare("SELECT * FROM products WHERE id=? AND status='active' FOR UPDATE"); $st->execute([$pid]); $p=$st->fetch();
      if(!$p) throw new Exception('Product not found: '.$pid);
      if($p['stock']<$qty) throw new Exception('Stock kom: '.$p['name']);
      $sub=$qty*(float)$p['price']; $total+=$sub; $lines[]=[$p,$qty,$sub];
    }
    $paid=(float)($in['paid']??0);
    $pdo->prepare("INSERT INTO orders(agent_id,customer_name,customer_mobile,total,paid,due,payment_method,status,note) VALUES(?,?,?,?,?,?,?,'pending',?)")
      ->execute([$a['id'],trim($in['customer_name']??'')?:null,trim($in['customer_mobile']??'')?:null,$total,$paid,max(0,$total-$paid),$in['payment_method']??'cash',trim($in['note']??'')?:null]);
    $oid=(int)$pdo->lastInsertId();
    foreach($lines as [$p,$qty,$sub]){
      $pdo->prepare("INSERT INTO order_items(order_id,product_id,product_name,qty,price,subtotal) VALUES(?,?,?,?,?,?)")
        ->execute([$oid,$p['id'],$p['name'],$qty,$p['price'],$sub]);
      $pdo->prepare("UPDATE products SET stock=stock-? WHERE id=?")->execute([$qty,$p['id']]);
    }
    $pdo->commit(); log_activity('agent',(int)$a['id'],'order_create',(string)$oid);
    out(['ok'=>true,'order_id'=>$oid,'total'=>$total,'due'=>max(0,$total-$paid)],201);
  }
  if ($route==='cashbook' && $_SERVER['REQUEST_METHOD']==='GET') {
    $a=agent_auth(); $st=$pdo->prepare("SELECT * FROM cashbook WHERE agent_id=? ORDER BY entry_date DESC,id DESC LIMIT 200"); $st->execute([$a['id']]);
    out(['ok'=>true,'cashbook'=>$st->fetchAll()]);
  }
  if ($route==='cashbook' && $_SERVER['REQUEST_METHOD']==='POST') {
    $a=agent_auth();
    $pdo->prepare("INSERT INTO cashbook(agent_id,type,category,amount,note,entry_date) VALUES(?,?,?,?,?,?)")
      ->execute([$a['id'],$in['type']??'income',trim($in['category']??'')?:null,(float)($in['amount']??0),trim($in['note']??'')?:null,$in['entry_date']??date('Y-m-d')]);
    out(['ok'=>true,'id'=>(int)$pdo->lastInsertId()],201);
  }
  out(['ok'=>false,'error'=>'Route not found','routes'=>['health','register','login','profile','products','dashboard','orders','cashbook','logout']],404);
} catch (Throwable $ex) {
  if (isset($pdo) && $pdo->inTransaction()) $pdo->rollBack();
  $code = ($ex instanceof PDOException && $ex->getCode()==='23000') ? 409 : 500;
  out(['ok'=>false,'error'=>$code===409?'Mobile/email already registered':$ex->getMessage()],$code);
}
