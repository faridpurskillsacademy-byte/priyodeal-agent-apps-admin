<?php
declare(strict_types=1);
/* Merchant Profile (business PDM-): dokaner buyer len-den tab akare ekhane.
   User Profile (personal PD-): Orders/Booking/Payment/Referral/KYC.
   Merchant card user profile-e nai. */
require_once __DIR__.'/includes/layout.php';
require_once __DIR__.'/includes/p0.php';
$a=require_admin(); $pdo=db(); pd_ensure_merchant_id($pdo); pd_p0_schema($pdo);
$id=(int)($_GET['id']??0);
$ag=null;
if($id>0 && pd_table_exists($pdo,'agents')){
  $hasBc=pd_table_exists($pdo,'business_categories')&&pd_has_col($pdo,'agents','business_category_id');
  $st=$pdo->prepare("SELECT ag.*".($hasBc?",bc.name_bn bc_name_bn,bc.icon bc_icon":"")
    ." FROM agents ag".($hasBc?" LEFT JOIN business_categories bc ON bc.id=ag.business_category_id":"")
    ." WHERE ag.id=?");
  $st->execute([$id]); $ag=$st->fetch()?:null;
}
if(!$ag){ head('Profile','super-users'); flash();
  echo '<div class="card">Profile পাওয়া যায়নি। <a href="super-admin.php?tab=users">User তালিকায় ফিরুন</a></div>'; foot(); exit; }
$isMerchant=(($ag['account_type']??'')==='business');
$title=$isMerchant?'Merchant Profile':'User Profile';
$tabs=$isMerchant
  ? ['overview'=>'Overview','products'=>'Products','orders'=>'Orders','customers'=>'Customers',
     'suppliers'=>'Suppliers','purchases'=>'Purchases','cashbook'=>'Cashbook','due'=>'Due',
     'staff'=>'Staff','courier'=>'Courier / COD','commission'=>'Commission / Settlement','kyc'=>'KYC']
  : ['overview'=>'Overview','orders'=>'Orders','booking'=>'Booking','payment'=>'Payment',
     'referral'=>'Referral','kyc'=>'KYC'];
$tab=$_GET['tab']??'overview'; if(!isset($tabs[$tab])) $tab='overview';
head($title,$isMerchant?'super-merchants':'super-users'); flash();
echo '<p><a class="btn ghost" href="'.($isMerchant?'super-admin.php?tab=merchants':'super-admin.php?tab=users').'">'
   .($isMerchant?'← সব Vendors / Sellers (Merchant)':'← সব Customers').'</a></p>';
echo '<div class="card"><p class="muted" style="margin:0">'.e($title).'</p>'
   .'<h1 style="margin-top:0">'.e(pd_person_label($ag)).' <span class="badge">'.pd_show($ag,['status']).'</span></h1>'
   .'<p>'.($isMerchant?'দোকান: <b>'.pd_show($ag,['shop_name']).'</b>'
        .(!empty($ag['bc_name_bn'])?' <span class="badge">'.e(trim(($ag['bc_icon']??'').' '.$ag['bc_name_bn'])).'</span>':'')
        :'Account Type: <b>Personal (Customer)</b>')
   .'<br>মোবাইল: '.pd_show($ag,['mobile']).' • ইমেইল: '.pd_show($ag,['email'])
   .(!empty($ag['address'])?'<br>ঠিকানা: '.e($ag['address']):'')
   .'<br><small class="muted">রেজিস্ট্রেশন: '.pd_show($ag,['created_at']).'</small></p></div>';
pd_profile_tabs($tabs,$tab,$id);

$cards=function(array $list){ echo '<div class="grid" style="margin:14px 0">';
  foreach($list as $c) echo '<div class="card"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div>';
  echo '</div>'; };

if($isMerchant){
  if($tab==='overview'){
    $cards([
      ['মোট বিক্রি (buyer)',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(total),0) FROM orders WHERE agent_id=? AND status<>'cancelled'",[$id]))],
      ['Buyer বাকি',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(due),0) FROM orders WHERE agent_id=? AND status<>'cancelled'",[$id]))],
      ['অর্ডার',pd_scalar($pdo,"SELECT COUNT(*) FROM orders WHERE agent_id=?",[$id])],
      ['পণ্য',pd_scalar($pdo,"SELECT COUNT(*) FROM products WHERE agent_id=?",[$id])],
      ['মোট ক্রয়',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(total),0) FROM purchases WHERE agent_id=?",[$id]))],
      ['Supplier বাকি',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(due),0) FROM purchases WHERE agent_id=?",[$id]))],
      ['ক্যাশ ব্যালান্স',taka((float)pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE agent_id=? AND type='income'",[$id])
                              -(float)pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM cashbook WHERE agent_id=? AND type='expense'",[$id]))],
      ['Commission pending',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM commissions WHERE agent_id=? AND status='pending'",[$id]))],
    ]);
    echo '<div class="card"><h2>সাম্প্রতিক buyer অর্ডার</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT id,customer_name,customer_mobile,total,due,status,created_at FROM orders WHERE agent_id=? ORDER BY id DESC LIMIT 15",[$id]),
      ['id'=>'#','customer_name'=>'Buyer','customer_mobile'=>'মোবাইল','total'=>'মোট','due'=>'বাকি','status'=>'স্ট্যাটাস','created_at'=>'তারিখ'],['total','due']);
    echo '</div>';
  } elseif($tab==='products'){
    pd_simple_table(pd_rows($pdo,"SELECT id,name,price,stock,unit,status FROM products WHERE agent_id=? ORDER BY id DESC LIMIT 200",[$id]),
      ['id'=>'#','name'=>'পণ্য','price'=>'দাম','stock'=>'স্টক','unit'=>'Unit','status'=>'স্ট্যাটাস'],['price']);
  } elseif($tab==='orders'){
    pd_simple_table(pd_rows($pdo,"SELECT o.id,o.customer_name,o.customer_mobile,cu.name app_user,o.total,o.paid,o.due,o.payment_method,o.status,o.created_at
      FROM orders o LEFT JOIN agents cu ON cu.id=o.customer_user_id WHERE o.agent_id=? ORDER BY o.id DESC LIMIT 200",[$id]),
      ['id'=>'#','customer_name'=>'Buyer','customer_mobile'=>'মোবাইল','app_user'=>'App Customer','total'=>'মোট','paid'=>'Paid','due'=>'বাকি','payment_method'=>'পেমেন্ট','status'=>'স্ট্যাটাস','created_at'=>'তারিখ'],['total','paid','due']);
  } elseif($tab==='customers'){
    pd_simple_table(pd_rows($pdo,"SELECT id,name,mobile,email,due_amount,status FROM parties WHERE agent_id=? AND type='customer' ORDER BY id DESC LIMIT 200",[$id]),
      ['id'=>'#','name'=>'Buyer / Customer','mobile'=>'মোবাইল','email'=>'ইমেইল','due_amount'=>'বাকি','status'=>'স্ট্যাটাস'],['due_amount']);
  } elseif($tab==='suppliers'){
    echo '<p><a class="btn" href="suppliers.php?add=1">+ Add Supplier</a></p>';
    pd_simple_table(pd_rows($pdo,"SELECT id,name,mobile,email,due_amount,status FROM parties WHERE agent_id=? AND type='supplier' ORDER BY id DESC LIMIT 200",[$id]),
      ['id'=>'#','name'=>'Supplier','mobile'=>'মোবাইল','email'=>'ইমেইল','due_amount'=>'Payable বাকি','status'=>'স্ট্যাটাস'],['due_amount']);
  } elseif($tab==='purchases'){
    pd_simple_table(pd_rows($pdo,"SELECT id,supplier_name,total,paid,due,payment_method,entry_date,created_at FROM purchases WHERE agent_id=? ORDER BY id DESC LIMIT 200",[$id]),
      ['id'=>'#','supplier_name'=>'Supplier','total'=>'মোট','paid'=>'Paid','due'=>'বাকি','payment_method'=>'পেমেন্ট','entry_date'=>'তারিখ','created_at'=>'Created'],['total','paid','due']);
  } elseif($tab==='cashbook'){
    pd_simple_table(pd_rows($pdo,"SELECT entry_date,type,category,amount,note FROM cashbook WHERE agent_id=? ORDER BY entry_date DESC,id DESC LIMIT 200",[$id]),
      ['entry_date'=>'তারিখ','type'=>'ধরন','category'=>'ক্যাটাগরি','amount'=>'পরিমাণ','note'=>'নোট'],['amount']);
  } elseif($tab==='due'){
    echo '<div class="card"><h2>Buyer বাকি</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT id,name,mobile,due_amount FROM parties WHERE agent_id=? AND type='customer' AND due_amount>0 ORDER BY due_amount DESC",[$id]),
      ['id'=>'#','name'=>'Buyer','mobile'=>'মোবাইল','due_amount'=>'বাকি'],['due_amount']);
    echo '</div><div class="card" style="margin-top:14px"><h2>Supplier payable</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT id,supplier_name,total,paid,due,entry_date FROM purchases WHERE agent_id=? AND due>0 ORDER BY due DESC",[$id]),
      ['id'=>'#','supplier_name'=>'Supplier','total'=>'মোট','paid'=>'Paid','due'=>'বাকি','entry_date'=>'তারিখ'],['total','paid','due']);
    echo '</div>';
  } elseif($tab==='staff'){
    pd_simple_table(pd_rows($pdo,"SELECT id,name,mobile,role,salary,status FROM staff WHERE agent_id=? ORDER BY id DESC",[$id]),
      ['id'=>'#','name'=>'Staff','mobile'=>'মোবাইল','role'=>'Role','salary'=>'Salary','status'=>'স্ট্যাটাস'],['salary']);
  } elseif($tab==='courier'){
    pd_simple_table(pd_rows($pdo,"SELECT ct.id,dp.name courier,ct.order_id,ct.type,ct.amount,ct.method,ct.status,ct.entry_date,ct.created_at
      FROM courier_transactions ct LEFT JOIN delivery_partners dp ON dp.id=ct.courier_id
      WHERE ct.merchant_id=? ORDER BY ct.id DESC LIMIT 200",[$id]),
      ['id'=>'#','courier'=>'Courier','order_id'=>'Order','type'=>'Type','amount'=>'Amount','method'=>'Method','status'=>'Status','entry_date'=>'তারিখ','created_at'=>'Created'],['amount']);
  } elseif($tab==='commission'){
    echo '<div class="card"><h2>Commission</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT id,source_type,source_id,level,amount,status,created_at FROM commissions WHERE agent_id=? ORDER BY id DESC LIMIT 100",[$id]),
      ['id'=>'#','source_type'=>'Source','source_id'=>'Source ID','level'=>'Level','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
    echo '</div><div class="card" style="margin-top:14px"><h2>Settlement / Withdrawal / Payment</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT id,type,payer_type,payee_type,method,trx_id,amount,status,created_at FROM payment_transactions
      WHERE agent_id=? OR (payee_type='merchant' AND payee_id=?) OR (payer_type='merchant' AND payer_id=?)
      ORDER BY id DESC LIMIT 100",[$id,$id,$id]),
      ['id'=>'#','type'=>'Type','payer_type'=>'Payer','payee_type'=>'Payee','method'=>'Method','trx_id'=>'TrxID','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
    pd_simple_table(pd_rows($pdo,"SELECT id,amount,method,account_no,status,created_at FROM withdrawals WHERE agent_id=? ORDER BY id DESC LIMIT 100",[$id]),
      ['id'=>'#','amount'=>'Withdrawal','method'=>'Method','account_no'=>'Account','status'=>'Status','created_at'=>'তারিখ'],['amount']);
    echo '</div>';
  } elseif($tab==='kyc'){
    echo '<p class="muted">KYC Status: <span class="badge">'.e($ag['kyc_status']??'pending').'</span></p>';
    pd_simple_table(pd_rows($pdo,"SELECT id,doc_type,doc_no,status,created_at FROM kyc_documents WHERE agent_id=? ORDER BY id DESC",[$id]),
      ['id'=>'#','doc_type'=>'Doc Type','doc_no'=>'Doc No','status'=>'Status','created_at'=>'তারিখ']);
  }
} else {
  // User / Customer: merchant card nai.
  if($tab==='overview'){
    $cards([
      ['মোট অর্ডার',pd_scalar($pdo,"SELECT COUNT(*) FROM orders WHERE customer_user_id=?",[$id])],
      ['মোট কেনাকাটা',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(total),0) FROM orders WHERE customer_user_id=? AND status<>'cancelled'",[$id]))],
      ['বাকি',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(due),0) FROM orders WHERE customer_user_id=? AND status<>'cancelled'",[$id]))],
      ['Booking',pd_scalar($pdo,"SELECT COUNT(*) FROM bookings WHERE customer_user_id=? OR agent_id=?",[$id,$id])],
      ['Referral commission',taka(pd_scalar($pdo,"SELECT COALESCE(SUM(amount),0) FROM commissions WHERE agent_id=?",[$id]))],
      ['KYC',e($ag['kyc_status']??'pending')],
    ]);
  } elseif($tab==='orders'){
    pd_simple_table(pd_rows($pdo,"SELECT o.id,m.name merchant,o.total,o.paid,o.due,o.payment_method,o.status,o.created_at
      FROM orders o LEFT JOIN agents m ON m.id=o.agent_id WHERE o.customer_user_id=? ORDER BY o.id DESC LIMIT 200",[$id]),
      ['id'=>'#','merchant'=>'Merchant','total'=>'মোট','paid'=>'Paid','due'=>'বাকি','payment_method'=>'পেমেন্ট','status'=>'স্ট্যাটাস','created_at'=>'তারিখ'],['total','paid','due']);
  } elseif($tab==='booking'){
    pd_simple_table(pd_rows($pdo,"SELECT id,type,title,slot_at,total,paid,status,created_at FROM bookings
      WHERE customer_user_id=? OR agent_id=? ORDER BY id DESC LIMIT 200",[$id,$id]),
      ['id'=>'#','type'=>'Type','title'=>'Title','slot_at'=>'Schedule','total'=>'Total','paid'=>'Paid','status'=>'Status','created_at'=>'তারিখ'],['total','paid']);
  } elseif($tab==='payment'){
    pd_simple_table(pd_rows($pdo,"SELECT id,type,payer_type,payee_type,method,trx_id,amount,status,created_at FROM payment_transactions
      WHERE (payer_type='customer' AND payer_id=?) OR (payee_type='customer' AND payee_id=?) OR agent_id=?
      ORDER BY id DESC LIMIT 200",[$id,$id,$id]),
      ['id'=>'#','type'=>'Type','payer_type'=>'Payer','payee_type'=>'Payee','method'=>'Method','trx_id'=>'TrxID','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
  } elseif($tab==='referral'){
    echo '<div class="card"><h2>Referral tree</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT r.id,r.level,u.name referred,r.code,r.created_at FROM referrals r
      LEFT JOIN agents u ON u.id=r.referred_agent_id WHERE r.agent_id=? ORDER BY r.level,r.id",[$id]),
      ['id'=>'#','level'=>'Level','referred'=>'Referred User/Merchant','code'=>'Code','created_at'=>'তারিখ']);
    echo '</div><div class="card" style="margin-top:14px"><h2>Commission</h2>';
    pd_simple_table(pd_rows($pdo,"SELECT id,source_type,source_id,level,amount,status,created_at FROM commissions WHERE agent_id=? ORDER BY id DESC",[$id]),
      ['id'=>'#','source_type'=>'Source','source_id'=>'Source ID','level'=>'Level','amount'=>'Amount','status'=>'Status','created_at'=>'তারিখ'],['amount']);
    echo '</div>';
  } elseif($tab==='kyc'){
    echo '<p class="muted">KYC Status: <span class="badge">'.e($ag['kyc_status']??'pending').'</span></p>';
    pd_simple_table(pd_rows($pdo,"SELECT id,doc_type,doc_no,status,created_at FROM kyc_documents WHERE agent_id=? ORDER BY id DESC",[$id]),
      ['id'=>'#','doc_type'=>'Doc Type','doc_no'=>'Doc No','status'=>'Status','created_at'=>'তারিখ']);
  }
}
foot();
