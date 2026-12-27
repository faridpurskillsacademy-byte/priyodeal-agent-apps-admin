<?php
declare(strict_types=1);
/* Admin Transactions: platform len-den 3 tab — Merchant / Customer / Courier.
   Merchant-er dokaner buyer hisab ekhane na, Merchant Profile tab-e. */
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/p0.php';
require_once __DIR__.'/includes/super.php';
$a=require_admin(); $pdo=db(); pd_super_schema($pdo); pd_ensure_merchant_id($pdo); pd_p0_schema($pdo);
$tab=$_GET['tab']??'merchant'; if(!in_array($tab,['merchant','customer','courier'],true)) $tab='merchant';

if($_SERVER['REQUEST_METHOD']==='POST'){
  csrf_check();
  try{
    if(($_POST['action']??'')==='courier_txn_add'){
      $pdo->prepare("INSERT INTO courier_transactions(courier_id,merchant_id,order_id,type,amount,method,status,trx_id,note,entry_date)
        VALUES(?,?,?,?,?,?,?,?,?,?)")->execute([
        (int)($_POST['courier_id']??0)?:null,(int)($_POST['merchant_id']??0)?:null,
        (int)($_POST['order_id']??0)?:null,
        in_array($_POST['type']??'',['cod_collection','delivery_charge','courier_payment','merchant_settlement','refund'],true)?$_POST['type']:'cod_collection',
        (float)($_POST['amount']??0),
        in_array($_POST['method']??'',['cash','bkash','nagad','rocket','bank','cod','other'],true)?$_POST['method']:'cod',
        in_array($_POST['status']??'',['pending','collected','settled','paid','failed'],true)?$_POST['status']:'pending',
        trim($_POST['trx_id']??'')?:null,trim($_POST['note']??'')?:null,
        pd_valid_date($_POST['entry_date']??'')?:date('Y-m-d')]);
      log_activity('admin',(int)$a['id'],'courier_txn_add',$_POST['type']??'');
      $_SESSION['ok']='Courier transaction সেভ হয়েছে।';
    }
  }catch(Throwable $ex){ $_SESSION['err']=$ex->getMessage(); }
  header('Location: transactions.php?tab=courier'); exit;
}
head('Transactions','transactions'); flash();
echo '<h1>Payments &amp; Finance — Transactions</h1>'
   .'<p class="muted">Platform len-den: Merchant settlement/commission, Customer payment/refund, Courier COD. '
   .'Merchant-er dokaner buyer hisab Merchant Profile tab-e.</p>';
pd_txn_tabs($tab);
$q=trim($_GET['q']??'');
echo '<form class="card filter-bar" method="get"><input type="hidden" name="tab" value="'.e($tab).'">'
   .'<label>Search<input type="search" name="q" value="'.e($q).'" placeholder="Name / ID / TrxID / Order"></label>'
   .'<div class="filter-actions"><button class="btn">Filter</button> <a class="btn ghost" href="transactions.php?tab='.e($tab).'">Clear</a></div></form>';
$like=pd_like($q);

if($tab==='merchant'){
  $cards=[['Commission pending',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='pending'"))],
    ['Commission approved',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM commissions WHERE status='approved'"))],
    ['Withdrawal pending',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM withdrawals WHERE status='pending'"))],
    ['Settlement paid',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM payment_transactions WHERE type='settlement' AND status='verified'"))]];
  echo '<div class="grid">'; foreach($cards as $c) echo '<div class="card"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div>'; echo '</div>';
  echo '<div class="card" style="margin-top:14px"><h2>Merchant payment / settlement</h2>';
  pd_simple_table(pd_rows($pdo,"SELECT pt.id,m.name merchant,pt.type,pt.payer_type,pt.payee_type,pt.method,pt.trx_id,pt.amount,pt.status,pt.created_at
    FROM payment_transactions pt LEFT JOIN agents m ON m.id=COALESCE(pt.payee_id,pt.payer_id,pt.agent_id)
    WHERE pt.type IN ('merchant_payment','settlement','withdrawal')
      AND (?='' OR m.name LIKE ? OR pt.trx_id LIKE ? OR pt.id=?)
    ORDER BY pt.id DESC LIMIT 200",[$q,$like,$like,(int)$q]),
    ['id'=>'#','merchant'=>'Merchant','type'=>'Type','payer_type'=>'Payer','payee_type'=>'Payee','method'=>'Method','trx_id'=>'TrxID','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
  echo '</div><div class="card" style="margin-top:14px"><h2>Commission</h2>';
  pd_simple_table(pd_rows($pdo,"SELECT c.id,m.name merchant,c.source_type,c.source_id,c.level,c.amount,c.status,c.created_at
    FROM commissions c LEFT JOIN agents m ON m.id=c.agent_id
    WHERE (?='' OR m.name LIKE ? OR c.id=?) ORDER BY c.id DESC LIMIT 200",[$q,$like,(int)$q]),
    ['id'=>'#','merchant'=>'Merchant / User','source_type'=>'Source','source_id'=>'Source ID','level'=>'Level','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
  echo '</div><div class="card" style="margin-top:14px"><h2>Withdrawal</h2>';
  pd_simple_table(pd_rows($pdo,"SELECT w.id,m.name merchant,w.amount,w.method,w.account_no,w.status,w.created_at
    FROM withdrawals w LEFT JOIN agents m ON m.id=w.agent_id
    WHERE (?='' OR m.name LIKE ? OR w.id=?) ORDER BY w.id DESC LIMIT 200",[$q,$like,(int)$q]),
    ['id'=>'#','merchant'=>'Merchant / User','amount'=>'Amount','method'=>'Method','account_no'=>'Account','status'=>'Status','created_at'=>'তারিখ'],['amount']);
  echo '</div>';
} elseif($tab==='customer'){
  $cards=[['Customer payment',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM payment_transactions WHERE type='customer_payment' AND status='verified'"))],
    ['Refund',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM payment_transactions WHERE type='refund'"))],
    ['Order due (customer)',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(due),0) FROM orders WHERE status<>'cancelled'"))]];
  echo '<div class="grid">'; foreach($cards as $c) echo '<div class="card"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div>'; echo '</div>';
  echo '<div class="card" style="margin-top:14px"><h2>Customer payment / refund</h2>';
  pd_simple_table(pd_rows($pdo,"SELECT pt.id,COALESCE(u.name,o.customer_name) customer,pt.order_id,pt.type,pt.payer_type,pt.payee_type,pt.method,pt.trx_id,pt.amount,pt.status,pt.created_at
    FROM payment_transactions pt LEFT JOIN orders o ON o.id=pt.order_id
    LEFT JOIN agents u ON u.id=COALESCE(pt.payer_id,o.customer_user_id)
    WHERE pt.type IN ('customer_payment','refund')
      AND (?='' OR u.name LIKE ? OR o.customer_name LIKE ? OR pt.trx_id LIKE ? OR pt.order_id=?)
    ORDER BY pt.id DESC LIMIT 200",[$q,$like,$like,$like,(int)$q]),
    ['id'=>'#','customer'=>'Customer','order_id'=>'Order','type'=>'Type','payer_type'=>'Payer','payee_type'=>'Payee','method'=>'Method','trx_id'=>'TrxID','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
  echo '</div>';
} else {
  $cards=[['COD collected',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM courier_transactions WHERE type='cod_collection' AND status IN ('collected','settled')"))],
    ['COD pending',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM courier_transactions WHERE type='cod_collection' AND status='pending'"))],
    ['Courier payment',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM courier_transactions WHERE type='courier_payment'"))],
    ['Merchant settlement (courier)',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM courier_transactions WHERE type='merchant_settlement'"))]];
  echo '<div class="grid">'; foreach($cards as $c) echo '<div class="card"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div>'; echo '</div>';
  echo '<form class="card form-grid" method="post" style="width:100%;margin-top:14px">'.csrf_field()
     .'<input type="hidden" name="action" value="courier_txn_add"><h2 style="grid-column:1/-1;margin:0">+ Courier COD Transaction</h2>';
  echo '<label>Courier<select name="courier_id"><option value="0">— Courier —</option>';
  foreach(pd_rows($pdo,"SELECT id,name FROM delivery_partners ORDER BY name") as $r)
    echo '<option value="'.e($r['id']).'">'.e($r['name']).'</option>';
  echo '</select></label><label>Merchant<select name="merchant_id">'; pd_agent_options($pdo,0); echo '</select></label>';
  echo '<label>Order ID<input type="number" name="order_id"></label>'
     .'<label>Type<select name="type"><option value="cod_collection">COD Collection</option><option value="delivery_charge">Delivery Charge</option>'
     .'<option value="courier_payment">Courier Payment</option><option value="merchant_settlement">Merchant Settlement</option><option value="refund">Refund</option></select></label>'
     .'<label>Amount ৳<input type="number" step="0.01" name="amount" required></label>'
     .'<label>Method<select name="method"><option>cod</option><option>cash</option><option>bkash</option><option>nagad</option><option>rocket</option><option>bank</option></select></label>'
     .'<label>Status<select name="status"><option>pending</option><option>collected</option><option>settled</option><option>paid</option><option>failed</option></select></label>'
     .'<label>TrxID<input name="trx_id"></label><label>তারিখ<input type="date" name="entry_date" value="'.date('Y-m-d').'"></label>'
     .'<label>Note<input name="note"></label><button class="btn">Save</button></form>';
  pd_simple_table(pd_rows($pdo,"SELECT ct.id,dp.name courier,m.name merchant,ct.order_id,ct.type,ct.amount,ct.method,ct.status,ct.trx_id,ct.entry_date
    FROM courier_transactions ct LEFT JOIN delivery_partners dp ON dp.id=ct.courier_id
    LEFT JOIN agents m ON m.id=ct.merchant_id
    WHERE (?='' OR dp.name LIKE ? OR m.name LIKE ? OR ct.trx_id LIKE ? OR ct.order_id=?)
    ORDER BY ct.id DESC LIMIT 200",[$q,$like,$like,$like,(int)$q]),
    ['id'=>'#','courier'=>'Courier','merchant'=>'Merchant','order_id'=>'Order','type'=>'Type','amount'=>'Amount','method'=>'Method','status'=>'Status','trx_id'=>'TrxID','entry_date'=>'তারিখ'],['amount']);
}
foot();
