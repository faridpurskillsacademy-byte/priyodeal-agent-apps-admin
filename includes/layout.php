<?php
require_once __DIR__ . '/auth.php';
function pd_sidebar(string $page): void {
  $a = admin(); if (!$a) return;
  $groups = [
    'Dashboard' => [['dashboard','index.php?page=dashboard','Dashboard'],['reports','index.php?page=reports','Analytics / Reports']],
    'User Management' => [['super-users','super-admin.php?tab=users','Customers / Users'],['super-merchants','super-admin.php?tab=merchants','Merchants'],['super-kyc','super-admin.php?tab=users&mod=kyc_documents','KYC Verification']],
    'Marketplace' => [['products','index.php?page=products','Products'],['product-categories','product-categories.php','Product Categories'],['product-sizes','product-attributes.php?type=size','Product Sizes'],['product-units','product-attributes.php?type=unit','Product Units'],['product-brands','product-attributes.php?type=brand','Product Brands'],['product-weights','product-attributes.php?type=weight','Product Weights'],['business-categories','business-categories.php','Shop Categories'],['super-products','super-admin.php?tab=products','Inventory / Featured'],['orders','index.php?page=orders','Orders'],['returns','returns.php','Returns / Refund']],
    'Booking Management' => [['super-bookings','super-admin.php?tab=bookings&mod=bookings','All Bookings'],['super-property','super-admin.php?tab=property&mod=properties','Property'],['super-tour','super-admin.php?tab=tour&mod=tour_packages','Tour & Travel']],
    'Referral & Affiliate' => [['super-referral','super-admin.php?tab=referral&mod=referrals','Referral Users'],['super-commissions','super-admin.php?tab=referral&mod=commissions','Commissions'],['super-withdrawals','super-admin.php?tab=referral&mod=withdrawals','Withdrawals']],
    'Accounting & Finance' => [['cashbook','index.php?page=cashbook','Cashbook'],['accounts','accounts.php','Accounts'],['parties','parties.php','Due / Receivable'],['purchases','purchases.php','Purchases'],['super-accounting','super-admin.php?tab=accounting','Ledger / VAT / Tax']],
    'Payment & Delivery' => [['super-payments','super-admin.php?tab=payments&mod=payment_transactions','Payments / Settlement'],['super-delivery-partners','super-admin.php?tab=delivery&mod=delivery_partners','Delivery Partners'],['super-delivery','super-admin.php?tab=delivery&mod=delivery_assignments','Delivery / Tracking']],
    'Marketing' => [['super-banners','super-admin.php?tab=marketing&mod=banners','Banners'],['super-coupons','super-admin.php?tab=marketing&mod=coupons','Coupons'],['super-campaigns','super-admin.php?tab=marketing&mod=campaigns','Campaigns'],['super-reviews','super-admin.php?tab=marketing&mod=product_reviews','Product Reviews']],
    'Customer Support' => [['super-support','super-admin.php?tab=support&mod=support_tickets','Tickets / Complaints'],['super-faqs','super-admin.php?tab=support&mod=faqs','FAQs']],
    'Management' => [['staff','staff.php','Employees / Staff'],['super-attendance','super-admin.php?tab=employees&mod=attendance','Attendance'],['super-salary','super-admin.php?tab=employees&mod=salary_payments','Salary'],['super-branches','super-admin.php?tab=employees&mod=branches','Branches'],['super-roles','super-admin.php?tab=roles&mod=admin_roles','Roles & Permissions'],['super-reports','super-admin.php?tab=reports','Reports & Analytics']],
    'System Settings' => [['settings','index.php?page=settings','Website & App Settings'],['super-cms','super-admin.php?tab=website&mod=cms_pages','Pages / SEO / Policy'],['super-security','super-admin.php?tab=security','Security / Backup / Logs'],['activity-log','activity-log.php','Activity Logs']],
  ];
  $curTab = $_GET['tab'] ?? '';
  echo '<aside class="sidebar" id="pdSidebar"><div class="side-brand"><img src="assets/logo.jpg" alt="PriyoDeal"><span>PRIYODEAL ADMIN</span></div>';
  echo '<nav class="side-nav">';
  foreach ($groups as $g => $links) {
    $groupOn = false;
    foreach ($links as [$key,$href,$label]) {
      if (($page === $key) || ($page === 'super-admin' && str_contains($href, 'tab='.$curTab) && $curTab !== '')) $groupOn = true;
    }
    echo '<details class="side-parent"'.($groupOn?' open':'').'><summary class="side-group'.($groupOn?' on':'').'">'.e($g).'<span class="chev">›</span></summary><div class="side-children">';
    foreach ($links as [$key,$href,$label]) {
      $on = ($page === $key) || ($page === 'super-admin' && str_contains($href, 'tab='.$curTab) && $curTab !== '');
      echo '<a class="side-link'.($on?' on':'').'" href="'.e($href).'">'.e($label).'</a>';
    }
    echo '</div></details>';
  }
  echo '</nav><div class="side-foot">'.e($a['name']).'<br><a href="logout.php">লগআউট</a></div></aside>';
  echo '<div class="side-overlay" id="pdOverlay"></div>';
}
function head(string $title, string $page=''): void {
  $a = admin();
  echo '<!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">';
  echo '<title>'.e($title).' | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css?v=searchdd27dec"></head><body class="'.($a?'has-side':'').'">';
  if ($a) {
    pd_sidebar($page);
    echo '<header class="top"><button class="side-toggle" id="pdToggle" aria-label="Menu hide/open">☰</button>'
       . '<div class="brand"><span>PriyoDeal Admin</span></div>'
       . '<a class="top-logout" href="logout.php">লগআউট ('.e($a['name']).')</a></header>';
    echo '<script>(function(){var b=document.body;try{if(localStorage.getItem("pdSide")==="hide"&&innerWidth>900)b.classList.add("side-hide")}catch(e){}'
       . 'function t(){if(innerWidth<=900){b.classList.toggle("side-open")}else{b.classList.toggle("side-hide");try{localStorage.setItem("pdSide",b.classList.contains("side-hide")?"hide":"open")}catch(e){}}}'
       . 'document.getElementById("pdToggle").addEventListener("click",t);'
       . 'document.getElementById("pdOverlay").addEventListener("click",function(){b.classList.remove("side-open")});'
       . 'var parents=document.querySelectorAll(".side-parent");parents.forEach(function(d){d.addEventListener("toggle",function(){if(d.open){parents.forEach(function(o){if(o!==d)o.open=false})}})});})();</script>';
  }
  echo '<main class="wrap">';
}
function foot(): void { echo <<<'PDSS'
<script>
/* Searchable dropdown: type inside the field, list filters live (no separate search box) */
(function(){
document.querySelectorAll('select.pd-searchable,select[name$="_id"]').forEach(function(sel){
  if(sel.dataset.pdSearch||sel.multiple) return; sel.dataset.pdSearch=1;
  var wrap=document.createElement('span'); wrap.className='pd-ss';
  sel.parentNode.insertBefore(wrap,sel); wrap.appendChild(sel);
  var inp=document.createElement('input'); inp.type='text'; inp.className='pd-ss-input';
  inp.autocomplete='off'; inp.setAttribute('role','combobox'); inp.setAttribute('aria-expanded','false');
  if(sel.required){inp.required=true; sel.required=false;}
  var list=document.createElement('ul'); list.className='pd-ss-list'; list.setAttribute('role','listbox');
  wrap.appendChild(inp); wrap.appendChild(list);
  sel.classList.add('pd-ss-native'); sel.setAttribute('aria-hidden','true'); sel.tabIndex=-1;
  function label(){var o=sel.options[sel.selectedIndex]; return o?o.text.trim():'';}
  function show(){inp.value=label();}
  function render(q){
    list.innerHTML=''; q=(q||'').toLowerCase(); var n=0;
    Array.prototype.forEach.call(sel.options,function(o){
      if(q && o.text.toLowerCase().indexOf(q)===-1) return;
      var li=document.createElement('li'); li.textContent=o.text; li.setAttribute('role','option');
      if(o.value===sel.value) li.className='on';
      li.addEventListener('mousedown',function(ev){ev.preventDefault(); pick(o);});
      list.appendChild(li); n++;
    });
    if(!n){var li=document.createElement('li'); li.className='pd-ss-empty'; li.textContent='No result'; list.appendChild(li);}
  }
  function open(){document.querySelectorAll('.pd-ss.open').forEach(function(w){if(w!==wrap)w.classList.remove('open')});
    wrap.classList.add('open'); inp.setAttribute('aria-expanded','true'); render(''); inp.select();}
  function close(){wrap.classList.remove('open'); inp.setAttribute('aria-expanded','false'); show();}
  function pick(o){sel.value=o.value; sel.dispatchEvent(new Event('change',{bubbles:true})); close();}
  show();
  inp.addEventListener('focus',open);
  inp.addEventListener('click',function(){if(!wrap.classList.contains('open'))open();});
  inp.addEventListener('input',function(){wrap.classList.add('open'); render(inp.value.trim());});
  inp.addEventListener('blur',function(){setTimeout(close,120);});
  inp.addEventListener('keydown',function(ev){
    var items=list.querySelectorAll('li:not(.pd-ss-empty)'), cur=list.querySelector('li.cur'), idx=Array.prototype.indexOf.call(items,cur);
    if(ev.key==='ArrowDown'||ev.key==='ArrowUp'){ev.preventDefault(); if(!wrap.classList.contains('open')){open();return;}
      idx=ev.key==='ArrowDown'?Math.min(idx+1,items.length-1):Math.max(idx-1,0);
      items.forEach(function(x){x.classList.remove('cur')}); if(items[idx]){items[idx].classList.add('cur'); items[idx].scrollIntoView({block:'nearest'});}}
    else if(ev.key==='Enter'){if(cur){ev.preventDefault(); cur.dispatchEvent(new Event('mousedown'));}}
    else if(ev.key==='Escape'){close(); inp.blur();}
  });
  sel.addEventListener('change',show);
});
document.addEventListener('click',function(ev){
  document.querySelectorAll('.pd-ss.open').forEach(function(w){if(!w.contains(ev.target))w.classList.remove('open')});
});
})();
</script>
PDSS; echo '</main><footer>PriyoDeal | '.date('Y').'</footer>'; echo "<script>(function(){
/* Dot (⋯) action menu: hide table Edit/Delete/all action buttons behind dot */
document.querySelectorAll('table td').forEach(function(td){
  var btns=td.querySelectorAll('a.btn,button.btn');
  if(!btns.length) return;
  if(td.querySelector('select,textarea,input:not([type=hidden])')) return;
  var wrap=document.createElement('span'); wrap.className='pd-actions';
  var dot=document.createElement('button'); dot.type='button'; dot.className='pd-dot'; dot.innerHTML='&#8943;';
  dot.setAttribute('aria-label','Actions'); dot.setAttribute('aria-haspopup','true'); dot.setAttribute('aria-expanded','false');
  var menu=document.createElement('span'); menu.className='pd-action-menu';
  while(td.firstChild) menu.appendChild(td.firstChild);
  wrap.appendChild(dot); wrap.appendChild(menu); td.appendChild(wrap); td.classList.add('pd-action-cell');
  dot.addEventListener('click',function(ev){
    ev.stopPropagation();
    var open=wrap.classList.contains('open');
    document.querySelectorAll('.pd-actions.open').forEach(function(o){o.classList.remove('open','up');o.querySelector('.pd-dot').setAttribute('aria-expanded','false')});
    if(!open){
      wrap.classList.add('open'); dot.setAttribute('aria-expanded','true');
      var r=menu.getBoundingClientRect();
      if(r.bottom>innerHeight-10) wrap.classList.add('up');
    }
  });
  menu.addEventListener('click',function(ev){ ev.stopPropagation(); });
});
document.addEventListener('click',function(){
  document.querySelectorAll('.pd-actions.open,.pd-download.open').forEach(function(o){o.classList.remove('open','up')});
});
document.addEventListener('keydown',function(ev){
  if(ev.key==='Escape') document.querySelectorAll('.pd-actions.open').forEach(function(o){o.classList.remove('open','up')});
});
/* Image preview beside field + remove x at top corner (single + multiple) */
document.querySelectorAll('.pd-img-field input[type=file]').forEach(function(inp){
  inp.addEventListener('change',function(){
    var label=inp.closest('label'); if(!label) return;
    var flag=label.querySelector('.pd-img-remove-flag'); if(flag) flag.value='0';
    if(inp.multiple){
      var box=label.querySelector('.pd-img-previews'); if(!box) return;
      Array.prototype.forEach.call(inp.files,function(f){
        var sp=document.createElement('span'); sp.className='pd-img-preview pd-new';
        sp.innerHTML='<img alt=\"\"><button type=\"button\" class=\"pd-img-remove\" title=\"Remove\">&times;</button>';
        sp.querySelector('img').src=URL.createObjectURL(f); box.appendChild(sp);
      });
    }else if(inp.files[0]){
      var prev=label.querySelector('.pd-img-preview'); if(!prev) return;
      prev.querySelector('img').src=URL.createObjectURL(inp.files[0]); prev.style.display='';
    }
  });
});
document.addEventListener('click',function(ev){
  var rm=ev.target.closest('.pd-img-remove'); if(!rm) return;
  ev.preventDefault();
  var prev=rm.closest('.pd-img-preview'), label=rm.closest('label');
  var hidden=prev?prev.querySelector('input[type=hidden][data-url]'):null;
  if(hidden){ hidden.value=hidden.getAttribute('data-url'); hidden.disabled=false; prev.style.display='none'; return; }
  if(prev && prev.classList.contains('pd-new')){ prev.remove(); return; }
  if(label){
    var flag=label.querySelector('.pd-img-remove-flag'); if(flag) flag.value='1';
    var inp=label.querySelector('input[type=file]'); if(inp) inp.value='';
  }
  if(prev) prev.style.display='none';
});
})();</script>"; echo '</body></html>'; }
function flash(): void { if(!empty($_SESSION['ok'])){echo '<p class="ok">'.e($_SESSION['ok']).'</p>';unset($_SESSION['ok']);} if(!empty($_SESSION['err'])){echo '<p class="err">'.e($_SESSION['err']).'</p>';unset($_SESSION['err']);} }

/* ---------- Defensive schema helpers ----------
   Newer tables/columns (parties, returns, accounts, invoice_settings,
   extra product fields, ...) may not be migrated yet on a given server.
   Admin pages check before querying and show a graceful empty state
   instead of crashing. Results are cached per request. */
function pd_table_exists(PDO $pdo, string $table): bool {
  static $cache = [];
  if (isset($cache[$table])) return $cache[$table];
  try {
    $st = $pdo->prepare("SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?");
    $st->execute([$table]);
    return $cache[$table] = ((int)$st->fetchColumn() > 0);
  } catch (Throwable $ex) { return $cache[$table] = false; }
}
function pd_columns(PDO $pdo, string $table): array {
  static $cache = [];
  if (isset($cache[$table])) return $cache[$table];
  try {
    $st = $pdo->prepare("SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?");
    $st->execute([$table]);
    return $cache[$table] = $st->fetchAll(PDO::FETCH_COLUMN) ?: [];
  } catch (Throwable $ex) { return $cache[$table] = []; }
}
function pd_has_col(PDO $pdo, string $table, string $col): bool {
  return in_array($col, pd_columns($pdo, $table), true);
}
/** First non-empty value among candidate column names (schema variants). */
function pd_first(array $row, array $keys, $default = null) {
  foreach ($keys as $k) {
    if (isset($row[$k]) && $row[$k] !== '' && $row[$k] !== null) return $row[$k];
  }
  return $default;
}
function pd_show(array $row, array $keys, string $default = '—'): string {
  $v = pd_first($row, $keys);
  return $v === null ? $default : e($v);
}
function pd_money_first(array $row, array $keys): string {
  $v = pd_first($row, $keys);
  return $v === null ? '—' : taka($v);
}
/** Graceful empty state for a not-yet-migrated table/feature. */
function pd_not_migrated(string $title, string $table): void {
  echo '<div class="card"><h2>'.e($title).'</h2>'
     . '<p class="muted">এই ফিচারের ডাটাবেজ টেবিল (<b>'.e($table).'</b>) এখনো তৈরি হয়নি / মাইগ্রেশন বাকি আছে। '
     . 'মাইগ্রেশন হয়ে গেলে এখানে ডেটা অটোমেটিক দেখাবে — নতুন করে কিছু করতে হবে না।</p></div>';
}
/** Unique merchant ID: PD-M-000001 (business accounts). Backfills existing, no data delete. */
function pd_merchant_code(int $id): string { return 'PD-M-' . str_pad((string)$id, 6, '0', STR_PAD_LEFT); }
function pd_ensure_merchant_id(PDO $pdo): void {
  static $done=false; if($done) return; $done=true;
  if (!pd_table_exists($pdo,'agents')) return;
  try {
    if (!pd_has_col($pdo,'agents','merchant_id')) $pdo->exec("ALTER TABLE agents ADD COLUMN merchant_id VARCHAR(20) NULL");
    try { $pdo->exec("ALTER TABLE agents ADD UNIQUE INDEX uq_agents_merchant_id (merchant_id)"); } catch (Throwable $ex) {}
    $pdo->exec("UPDATE agents SET merchant_id=CONCAT('PD-M-',LPAD(id,6,'0')) WHERE account_type='business' AND (merchant_id IS NULL OR merchant_id='')");
  } catch (Throwable $ex) {}
}
/** Merchant <select> options for filter forms (value = merchant id, 0 = all). */
function pd_agent_options(PDO $pdo, int $selected): void {
  echo '<option value="0">সব মার্চেন্ট</option>';
  if (!pd_table_exists($pdo, 'agents')) return;
  pd_ensure_merchant_id($pdo);
  $hasMid = pd_has_col($pdo,'agents','merchant_id');
  $sql = "SELECT id,name,shop_name".($hasMid?",merchant_id":"")." FROM agents WHERE account_type='business' ORDER BY name";
  foreach ($pdo->query($sql)->fetchAll() as $r) {
    $label = (!empty($r['merchant_id']) ? $r['merchant_id'].' — ' : '') . $r['name'] . (!empty($r['shop_name']) ? ' ('.$r['shop_name'].')' : '');
    echo '<option value="'.e($r['id']).'"'.((int)$r['id'] === $selected ? ' selected' : '').'>'.e($label).'</option>';
  }
}
/** Escape a search term for LIKE ... ESCAPE '\\'. */
function pd_like(string $q): string {
  return '%' . addcslashes($q, '%_\\') . '%';
}
function pd_valid_date($v): ?string {
  $v = trim((string)$v);
  return preg_match('/^\d{4}-\d{2}-\d{2}$/', $v) ? $v : null;
}

/* ---------- Filter / search / pagination / chart helpers ---------- */
function pd_filter_form(string $action, array $hidden, array $fields, string $clearUrl): void {
  echo '<form class="card filter-bar" method="get" action="'.e($action).'">';
  foreach ($hidden as $k=>$v) echo '<input type="hidden" name="'.e($k).'" value="'.e($v).'">';
  $hasDate=false; foreach($fields as $f) if($f[0]==='from') $hasDate=true;
  foreach ($fields as $f) {
    [$name,$label,$type] = [$f[0],$f[1],$f[2]??'text'];
    if ($name==='from') pd_preset_field();
    $val = $_GET[$name] ?? '';
    echo '<label>'.e($label);
    if ($type==='select') {
      echo '<select name="'.e($name).'">';
      foreach (($f[3]??[]) as $k=>$v) echo '<option value="'.e($k).'"'.((string)$val===(string)$k?' selected':'').'>'.e($v).'</option>';
      echo '</select>';
    } else {
      echo '<input type="'.e($type).'" name="'.e($name).'" value="'.e($val).'" placeholder="'.e($f[3]??'').'">';
    }
    echo '</label>';
  }
  echo '<div class="filter-actions"><button class="btn">Filter / খুঁজুন</button> '
     . '<a class="btn ghost" href="'.e($clearUrl).'">Clear</a>';
  $expType=$hidden['page']??($hidden['tab']??null);
  if ($expType && in_array($expType,['orders','cashbook','reports','agents','products'],true)) pd_export_buttons($expType);
  echo '</div></form>';
}
function pd_result_count(int $shown, ?int $total=null): void {
  echo '<p class="muted result-count">দেখানো হচ্ছে <b>'.$shown.'</b>'.($total!==null?' / মোট <b>'.$total.'</b>':'').' টি রেকর্ড</p>';
}
function pd_pager(int $total, int $per, int $page, array $params): void {
  $pages = max(1,(int)ceil($total/max(1,$per)));
  if ($pages<=1) return;
  echo '<p class="tabs pager">';
  for ($i=1;$i<=$pages;$i++) {
    if ($pages>12 && $i>3 && $i<$pages-2 && abs($i-$page)>2) { if ($i===4) echo '<span class="badge">…</span>'; continue; }
    $params['p']=$i;
    echo '<a class="btn '.($i===$page?'':'ghost').'" href="?'.e(http_build_query($params)).'">'.$i.'</a>';
  }
  echo '</p>';
}
function pd_chart_bars(string $title, array $data, bool $money=false): void {
  echo '<div class="card chart-card"><h2>'.e($title).'</h2>';
  if (!$data) { echo '<p class="muted">এখনো ডেটা নেই।</p></div>'; return; }
  $max = max(1, max(array_map(fn($v)=>(float)$v,$data)));
  foreach ($data as $label=>$v) {
    $w = max(2,(int)round((float)$v/$max*100));
    echo '<div class="chart-row"><span class="chart-label">'.e($label).'</span>'
       . '<span class="chart-track"><span class="chart-fill" style="width:'.$w.'%"></span></span>'
       . '<b>'.($money?taka($v):e(number_format((float)$v))).'</b></div>';
  }
  echo '</div>';
}


/* Date presets: Today / Weekly (last week) / Monthly (last month) / Yearly (last year) / Choose Duration */
function pd_date_range(): array {
  $preset=$_GET['preset']??'custom'; $today=date('Y-m-d');
  if ($preset==='today') return [$today,$today,$preset];
  if ($preset==='week') { $mon=strtotime('monday last week'); return [date('Y-m-d',$mon),date('Y-m-d',strtotime('+6 days',$mon)),$preset]; }
  if ($preset==='month'||$preset==='last_month') return [date('Y-m-01',strtotime('first day of last month')),date('Y-m-t',strtotime('last month')),'month'];
  if ($preset==='year') { $y=(int)date('Y')-1; return [$y.'-01-01',$y.'-12-31',$preset]; }
  return [pd_valid_date($_GET['from']??''),pd_valid_date($_GET['to']??''),'custom'];
}
function pd_preset_field(): void {
  $p=$_GET['preset']??'custom'; if ($p==='last_month') $p='month';
  echo '<label>সময়কাল<select name="preset" onchange="var c=this.value===\'custom\';this.form.querySelectorAll(\'input[type=date]\').forEach(function(i){i.disabled=!c;i.closest(\'label\').style.display=c?\'\':\'none\'})">';
  foreach (['today'=>'Today','week'=>'Weekly','month'=>'Monthly','year'=>'Yearly','custom'=>'Choose Duration'] as $k=>$v)
    echo '<option value="'.$k.'"'.($p===$k?' selected':'').'>'.$v.'</option>';
  echo '</select></label>';
  if ($p!=='custom') echo '<script>document.currentScript.closest("form").querySelectorAll("input[type=date]").forEach(function(i){i.disabled=true;i.closest("label").style.display="none"})</script>';
}
function pd_export_buttons(string $type): void {
  $q=$_GET; unset($q['p']); if(isset($q['type'])&&in_array($q['type'],['income','expense'],true)){$q['cbtype']=$q['type'];}
  echo ' <span class="pd-download"><button type="button" class="btn ghost" aria-haspopup="true" aria-expanded="false" onclick="var w=this.parentNode,o=w.classList.contains(\'open\');document.querySelectorAll(\'.pd-download.open\').forEach(function(x){x.classList.remove(\'open\')});if(!o)w.classList.add(\'open\');this.setAttribute(\'aria-expanded\',o?\'false\':\'true\');event.stopPropagation()">Download &#9662;</button><span class="pd-download-menu">';
  foreach (['csv'=>'CSV','xls'=>'Excel','pdf'=>'PDF'] as $f=>$label) {
    $q['type']=$type; $q['format']=$f;
    echo '<a href="export.php?'.e(http_build_query($q)).'">'.$label.'</a>';
  }
  echo '</span></span>';
}
