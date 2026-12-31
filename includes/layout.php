<?php
require_once __DIR__ . '/auth.php';
require_once __DIR__ . '/roles.php';
function pd_sidebar(string $page): void {
  $a = admin(); if (!$a) return;
  // New PDF sidebar (somonnoy): Agent nai, Vendors/Sellers = Merchant.
  $groups = [
    'Dashboard' => [['dashboard','index.php?page=dashboard','Dashboard'],['reports','index.php?page=reports','Analytics']],
    'Orders' => [['orders','index.php?page=orders','All Orders'],['returns','returns.php','Returns / Refund'],['super-bookings','super-admin.php?tab=bookings&mod=bookings','Bookings']],
    'Customers' => [['super-users','super-admin.php?tab=users','Customers / Users'],['super-kyc-users','super-admin.php?tab=users&mod=kyc_documents','Customer KYC']],
    'Vendors / Sellers' => [['super-merchants','super-admin.php?tab=merchants','Vendors / Sellers (Merchant)'],['business-categories','business-categories.php','Shop Categories'],['suppliers','suppliers.php','Suppliers'],['super-partner-apps','super-admin.php?tab=merchants&mod=partner_applications','Partner Applications']],
    'Products' => [['products','index.php?page=products','Products'],['product-categories','product-categories.php','Product Categories'],['product-sizes','product-attributes.php?type=size','Product Sizes'],['product-units','product-attributes.php?type=unit','Product Units'],['product-brands','product-attributes.php?type=brand','Product Brands'],['product-weights','product-attributes.php?type=weight','Product Weights'],['super-products','super-admin.php?tab=products','Inventory / Featured'],['super-reviews','super-admin.php?tab=marketing&mod=product_reviews','Product Reviews']],
    'Delivery' => [['super-delivery-partners','super-admin.php?tab=delivery&mod=delivery_partners','Courier / Delivery Partners'],['super-delivery','super-admin.php?tab=delivery&mod=delivery_assignments','Delivery / Tracking'],['transactions-courier','transactions.php?tab=courier','Courier COD Transactions']],
    'Payments & Finance' => [['transactions','transactions.php?tab=merchant','Transactions'],['super-payments','super-admin.php?tab=payments&mod=payment_transactions','Payment Records'],['cashbook','index.php?page=cashbook','Platform Cashbook'],['accounts','accounts.php','Accounts'],['parties','parties.php','Due / Receivable'],['purchases','purchases.php','Purchases'],['super-accounting','super-admin.php?tab=accounting','Ledger / VAT / Tax'],['super-chart','super-admin.php?tab=accounting&mod=chart_accounts','Chart of Accounts'],['super-paymethods','super-admin.php?tab=payments&mod=payment_methods','Payment Methods']],
    'Offers & Coupons' => [['super-coupons','super-admin.php?tab=marketing&mod=coupons','Coupons'],['super-campaigns','super-admin.php?tab=marketing&mod=campaigns','Offers / Campaigns'],['super-banners','super-admin.php?tab=marketing&mod=banners','Banners']],
    'Others Services' => [['super-tour','super-admin.php?tab=services&mod=tour_packages','Tour & Travel'],['super-tolet','super-admin.php?tab=services&mod=to_let_listings','To-let'],['super-doctor-pending','super-admin.php?tab=doctors&status=pending','Doctor Pending'],['super-doctor-verified','super-admin.php?tab=doctors&status=active','Doctor Verified'],['super-doctor-report','super-admin.php?tab=doctors&view=report','Doctor Report'],['super-doctors','super-admin.php?tab=services&mod=doctors','Doctor'],['super-houserent','super-admin.php?tab=services&mod=house_rent_listings','HouseRent'],['super-property','super-admin.php?tab=services&mod=properties','Property'],['super-service-bookings','super-admin.php?tab=services&mod=bookings','Service Bookings']],
    'Reports' => [['super-reports','super-admin.php?tab=reports','Reports & Analytics'],['activity-log','activity-log.php','Activity Logs']],
    'Support' => [['super-support','super-admin.php?tab=support&mod=support_tickets','Tickets / Complaints'],['super-faqs','super-admin.php?tab=support&mod=faqs','FAQs']],
    'Team / Referral' => [['staff','staff.php','Employees / Staff'],['super-attendance','super-admin.php?tab=employees&mod=attendance','Attendance'],['super-salary','super-admin.php?tab=employees&mod=salary_payments','Salary'],['super-branches','super-admin.php?tab=employees&mod=branches','Branches'],['super-departments','super-admin.php?tab=employees&mod=departments','Departments'],['super-referral','super-admin.php?tab=referral&mod=referrals','Referral Users'],['super-commissions','super-admin.php?tab=referral&mod=commissions','Commissions'],['super-withdrawals','super-admin.php?tab=referral&mod=withdrawals','Withdrawals']],
    'Notifications' => [['super-notifications','super-admin.php?tab=marketing&mod=notifications','Notifications'],['super-campaigns2','super-admin.php?tab=marketing&mod=campaigns','SMS/Push Campaigns']],
    'Settings' => [['settings','index.php?page=settings','Website & App Settings'],['super-cms','super-admin.php?tab=website&mod=cms_pages','Pages / SEO / Policy'],['super-roles','super-admin.php?tab=roles&mod=admin_roles','Roles & Permissions'],['super-security','super-admin.php?tab=security','Security / Backup / Logs']],
  ];
  $curTab = $_GET['tab'] ?? ''; $curMod = $_GET['mod'] ?? '';
  $isOn = function($key,$href) use ($page,$curTab,$curMod) {
    if ($page === 'transactions') return $key === 'transactions' || ($key === 'transactions-courier' && ($_GET['tab'] ?? '') === 'courier');
    if ($page !== 'super-admin') return $page === $key;
    parse_str(parse_url($href, PHP_URL_QUERY) ?? '', $hq);
    if (($hq['tab'] ?? '') !== $curTab || ($hq['mod'] ?? '') !== $curMod) return false;
    // Doctor Pending / Verified / Report share tab=doctors: match view/status too.
    if (isset($hq['view'])) return ($_GET['view'] ?? '') === $hq['view'];
    if (isset($hq['status'])) return (($_GET['view'] ?? '') !== 'report')
      && (($_GET['status'] ?? 'pending') === $hq['status']);
    return true;
  };
  echo '<aside class="sidebar" id="pdSidebar"><div class="side-brand"><img src="assets/logo.jpg" alt="PriyoDeal"><span>PRIYODEAL ADMIN</span></div>';
  echo '<nav class="side-nav">';
  foreach ($groups as $g => $links) {
    $groupOn = false;
    foreach ($links as [$key,$href,$label]) {
      if ($isOn($key,$href)) $groupOn = true;
    }
    echo '<details class="side-parent"'.($groupOn?' open':'').'><summary class="side-group'.($groupOn?' on':'').'">'.e($g).'<span class="chev">›</span></summary><div class="side-children">';
    foreach ($links as [$key,$href,$label]) {
      $on = $isOn($key,$href);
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
  echo '<title>'.e($title).' | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css?v=design27dec"></head><body class="'.($a?'has-side':'').'">';
  if ($a) {
    pd_sidebar($page);
    echo '<header class="top"><button class="side-toggle" id="pdToggle" aria-label="Menu hide/open">☰</button>'
       . '<div class="brand"><span>PriyoDeal Admin</span></div>'
       . '<div class="pd-gsearch"><input type="search" id="pdGlobalSearch" placeholder="Search product, merchant, user, order…" autocomplete="off" aria-label="Global search"><div class="pd-gsearch-list" id="pdGlobalResults" hidden></div></div>'
       . '<div class="pd-clock" id="pdClock" title="Date & time"></div>'
       . '<button type="button" class="pd-calc-btn" id="pdCalcBtn" title="Calculator" aria-label="Calculator"><svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" aria-hidden="true"><rect x="5" y="3" width="14" height="18" rx="2"/><path d="M8.5 7h7"/><path d="M8.5 12h.01M12 12h.01M15.5 12h.01M8.5 15.5h.01M12 15.5h.01M15.5 15.5h.01"/></svg></button>'
       . '<a class="top-logout" href="logout.php">লগআউট ('.e($a['name']).')</a></header>'
       . '<div class="pd-calc-modal" id="pdCalcModal" hidden><div class="pd-calc-box" role="dialog" aria-label="Calculator">'
       . '<div class="pd-calc-head"><b>Calculator</b><button type="button" id="pdCalcClose" aria-label="Close">×</button></div>'
       . '<div class="pd-calc-display" id="pdCalcDisplay">0</div><div class="pd-calc-grid" id="pdCalcGrid"></div></div></div>';
    echo '<script>(function(){var b=document.body;try{if(localStorage.getItem("pdSide")==="hide"&&innerWidth>900)b.classList.add("side-hide")}catch(e){}'
       . 'function t(){if(innerWidth<=900){b.classList.toggle("side-open")}else{b.classList.toggle("side-hide");try{localStorage.setItem("pdSide",b.classList.contains("side-hide")?"hide":"open")}catch(e){}}}'
       . 'document.getElementById("pdToggle").addEventListener("click",t);'
       . 'document.getElementById("pdOverlay").addEventListener("click",function(){b.classList.remove("side-open")});'
       . 'var parents=document.querySelectorAll(".side-parent");parents.forEach(function(d){d.addEventListener("toggle",function(){if(d.open){parents.forEach(function(o){if(o!==d)o.open=false})}})});'
       . '/* live clock */var clock=document.getElementById("pdClock");function tick(){var d=new Date();'
       . 'clock.innerHTML="<b>"+d.toLocaleTimeString("en-GB",{hour:"2-digit",minute:"2-digit",second:"2-digit"})+"</b><small>"'
       . '+d.toLocaleDateString("en-GB",{weekday:"short",day:"numeric",month:"short",year:"numeric"})+"</small>";}tick();setInterval(tick,1000);'
       . '/* global AJAX search */var gs=document.getElementById("pdGlobalSearch"),gr=document.getElementById("pdGlobalResults"),gt=null,gseq=0;'
       . 'function gclose(){gr.hidden=true;}'
       . 'gs.addEventListener("input",function(){clearTimeout(gt);var q=gs.value.trim();if(q.length<2&&!/^\d+$/.test(q)){gclose();return;}'
       . 'gt=setTimeout(function(){var seq=++gseq;gr.hidden=false;gr.innerHTML="<div class=pd-gs-empty>Searching…</div>";'
       . 'fetch("global-search.php?q="+encodeURIComponent(q),{headers:{"X-Requested-With":"XMLHttpRequest"},credentials:"same-origin"})'
       . '.then(function(r){if(!r.ok)throw 0;return r.json()}).then(function(rows){if(seq!==gseq)return;'
       . 'if(!rows.length){gr.innerHTML="<div class=pd-gs-empty>No result</div>";return;}'
       . 'var html="",last="";rows.forEach(function(r){if(r.group!==last){html+="<div class=pd-gs-group>"+r.group+"</div>";last=r.group;}'
       . 'var a=document.createElement("a");a.href=r.url;a.className="pd-gs-item";a.innerHTML="<b></b><small></small>";'
       . 'a.querySelector("b").textContent=r.label;a.querySelector("small").textContent=r.sub||"";html+=a.outerHTML;});gr.innerHTML=html;})'
       . '.catch(function(){gr.innerHTML="<div class=pd-gs-empty>Search failed</div>";});},300);});'
       . 'document.addEventListener("click",function(ev){if(!ev.target.closest(".pd-gsearch"))gclose();});'
       . 'gs.addEventListener("keydown",function(ev){if(ev.key==="Escape")gclose();'
       . 'if(ev.key==="Enter"){var f=gr.querySelector(".pd-gs-item");if(f)location.href=f.href;}});'
       . '/* calculator */var modal=document.getElementById("pdCalcModal"),disp=document.getElementById("pdCalcDisplay"),grid=document.getElementById("pdCalcGrid");'
       . 'var expr="";function cshow(){disp.textContent=expr||"0";}'
       . 'function ckey(k){if(k==="C"){expr="";}else if(k==="⌫"){expr=expr.slice(0,-1);}'
       . 'else if(k==="="){try{if(!/^[0-9+\-*\/.()% ]+$/.test(expr))throw 0;var v=Function("return ("+expr.replace(/%/g,"/100")+")")();'
       . 'expr=String(Math.round(v*1e10)/1e10);}catch(e){expr="Error";}}'
       . 'else{if(expr==="Error")expr="";expr+=k;}cshow();}'
       . '["C","⌫","%","/","7","8","9","*","4","5","6","-","1","2","3","+","0",".","(",")","="].forEach(function(k){'
       . 'var b=document.createElement("button");b.type="button";b.textContent=k;if("+-*/%=".indexOf(k)>-1)b.className="op";'
       . 'if(k==="=")b.className="eq";b.addEventListener("click",function(){ckey(k)});grid.appendChild(b);});'
       . 'document.getElementById("pdCalcBtn").addEventListener("click",function(){modal.hidden=false;cshow();});'
       . 'document.getElementById("pdCalcClose").addEventListener("click",function(){modal.hidden=true;});'
       . 'modal.addEventListener("click",function(ev){if(ev.target===modal)modal.hidden=true;});'
       . 'document.addEventListener("keydown",function(ev){if(modal.hidden)return;'
       . 'if(/^[0-9+\-*\/.()%]$/.test(ev.key))ckey(ev.key);else if(ev.key==="Enter")ckey("=");'
       . 'else if(ev.key==="Backspace")ckey("⌫");else if(ev.key==="Escape")modal.hidden=true;});'
       . '})();</script>';
  }
  echo '<main class="wrap">';
}
function foot(): void { echo <<<'PDSS'
<script>
/* Searchable dropdown: type inside the field, AJAX live search (local fallback) */
window.pdInitSearchable=function(root){
(root||document).querySelectorAll('select.pd-searchable,select[name$="_id"]').forEach(function(sel){
  if(sel.dataset.pdSearch||sel.multiple) return; sel.dataset.pdSearch=1;
  var wrap=document.createElement('span'); wrap.className='pd-ss';
  sel.parentNode.insertBefore(wrap,sel); wrap.appendChild(sel);
  var inp=document.createElement('input'); inp.type='text'; inp.className='pd-ss-input';
  inp.autocomplete='off'; inp.setAttribute('role','combobox'); inp.setAttribute('aria-expanded','false');
  if(sel.required){inp.required=true; sel.required=false;}
  var list=document.createElement('ul'); list.className='pd-ss-list'; list.setAttribute('role','listbox');
  var ico=document.createElement('span'); ico.className='pd-ss-icon'; ico.textContent='\u{1F50D}'; ico.setAttribute('aria-hidden','true');
  wrap.appendChild(inp); wrap.appendChild(ico); wrap.appendChild(list);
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
  var ajaxTimer=null, ajaxSeq=0;
  inp.addEventListener('input',function(){
    wrap.classList.add('open'); var q=inp.value.trim(); render(q);
    if(!/_id$/.test(sel.name)) return;
    clearTimeout(ajaxTimer);
    ajaxTimer=setTimeout(function(){
      var seq=++ajaxSeq; wrap.classList.add('pd-ss-loading');
      fetch('ajax-options.php?source='+encodeURIComponent(sel.name)+'&q='+encodeURIComponent(q),
            {headers:{'X-Requested-With':'XMLHttpRequest'},credentials:'same-origin'})
      .then(function(r){ if(!r.ok) throw 0; return r.json(); })
      .then(function(rows){
        if(seq!==ajaxSeq) return;
        var keepVal=sel.value, keepOpt=sel.options[sel.selectedIndex];
        var first=sel.options[0] && (sel.options[0].value===''||sel.options[0].value==='0') ? sel.options[0] : null;
        sel.innerHTML='';
        if(first) sel.appendChild(first);
        if(keepOpt && keepVal!=='' && keepVal!=='0' && !rows.some(function(r){return String(r.value)===String(keepVal)})) sel.appendChild(keepOpt);
        rows.forEach(function(r){ var o=document.createElement('option'); o.value=r.value; o.textContent=r.label; sel.appendChild(o); });
        sel.value=keepVal; render(q);
      })
      .catch(function(){ /* local filter already shown */ })
      .finally(function(){ if(seq===ajaxSeq) wrap.classList.remove('pd-ss-loading'); });
    },300);
  });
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
};
document.addEventListener('click',function(ev){
  document.querySelectorAll('.pd-ss.open').forEach(function(w){if(!w.contains(ev.target))w.classList.remove('open')});
});
pdInitSearchable(document);
</script>
PDSS; echo '</main><nav class="pd-bottomnav" aria-label="Mobile navigation">'
 . '<a href="index.php?page=dashboard"><span>⌂</span>Dashboard</a>'
 . '<a href="index.php?page=orders"><span>▤</span>Orders</a>'
 . '<a href="index.php?page=products"><span>▦</span>Products</a>'
 . '<a href="super-admin.php?tab=bookings"><span>▩</span>Bookings</a>'
 . '<button type="button" onclick="document.body.classList.add(\'side-open\')"><span>☰</span>Menu</button></nav><footer>PriyoDeal | '.date('Y').'</footer>'; echo "<script>
window.pdInitActions=function(root){
/* Dot (⋯) action menu: hide table Edit/Delete/all action buttons behind dot */
(root||document).querySelectorAll('table td').forEach(function(td){
  var btns=td.querySelectorAll('a.btn,button.btn');
  if(!btns.length || td.querySelector('.pd-actions')) return;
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
(root||document).querySelectorAll('.pd-img-field input[type=file]').forEach(function(inp){ if(inp.dataset.pdImg) return; inp.dataset.pdImg=1;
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

}; pdInitActions(document);
</script>"; echo <<<'PDAJAX'
<script>
/* AJAX search/filter: GET filter forms + pagination, no page reload.
   Debounce typing, loading state, shareable URL (pushState), JS-off = normal submit. */
(function(){
var main=document.querySelector('main.wrap'); if(!main || !window.fetch || !window.DOMParser) return;
var seq=0, ctrl=null, timer=null;
function isFilterForm(f){ return f && f.method.toLowerCase()==='get' && !f.hasAttribute('data-no-ajax') && !f.querySelector('input[type=file]'); }
function formUrl(f){
  var u=new URL(f.action||location.href, location.href), fd=new FormData(f);
  u.search=''; fd.forEach(function(v,k){ if(v!==''&&v!=null) u.searchParams.append(k,v); });
  return u;
}
function load(url, push){
  var my=++seq;
  if(ctrl) ctrl.abort();
  ctrl=('AbortController' in window)?new AbortController():null;
  var active=document.activeElement, aName=active&&active.name, aVal=active&&active.value,
      aStart=(active&&active.selectionStart!=null)?active.selectionStart:null;
  main.classList.add('pd-loading'); main.setAttribute('aria-busy','true');
  fetch(url,{headers:{'X-Requested-With':'XMLHttpRequest'},credentials:'same-origin',
             signal:ctrl?ctrl.signal:undefined})
  .then(function(r){ if(!r.ok) throw 0; return r.text(); })
  .then(function(html){
    if(my!==seq) return;
    var doc=new DOMParser().parseFromString(html,'text/html');
    var fresh=doc.querySelector('main.wrap');
    if(!fresh){ location.href=url; return; }
    main.innerHTML=fresh.innerHTML;
    if(doc.title) document.title=doc.title;
    if(push!==false && location.href!==String(url)) history.pushState({pdAjax:1},'',url);
    /* run inline scripts inside swapped content (e.g. date-preset hide) */
    main.querySelectorAll('script').forEach(function(old){
      var sc=document.createElement('script'); sc.textContent=old.textContent; old.replaceWith(sc);
    });
    if(window.pdInitSearchable) pdInitSearchable(main);
    if(window.pdInitActions) pdInitActions(main);
    if(aName){
      var el=main.querySelector('[name="'+CSS.escape(aName)+'"]');
      if(el && (el.tagName==='INPUT')){ el.focus(); if(aStart!=null&&el.setSelectionRange){try{el.setSelectionRange(aStart,aStart)}catch(e){}} }
    }
  })
  .catch(function(e){ if(e&&e.name==='AbortError') return; if(my===seq) location.href=url; })
  .finally(function(){ if(my===seq){ main.classList.remove('pd-loading'); main.removeAttribute('aria-busy'); } });
}
function schedule(f, delay){
  clearTimeout(timer);
  timer=setTimeout(function(){ load(formUrl(f)); }, delay==null?400:delay);
}
main.addEventListener('submit',function(ev){
  var f=ev.target; if(!isFilterForm(f)) return;
  ev.preventDefault(); schedule(f,0);
});
main.addEventListener('input',function(ev){
  var el=ev.target, f=el.form; if(!isFilterForm(f)) return;
  if(el.classList.contains('pd-ss-input')) return; /* dropdown typing = option search */
  if(el.type==='text'||el.type==='search'||el.type==='number'||el.type==='tel') schedule(f,400);
});
main.addEventListener('change',function(ev){
  var el=ev.target, f=el.form; if(!isFilterForm(f)) return;
  if(el.type==='date' && f.querySelector('[name=preset]') && f.querySelector('[name=preset]').value!=='custom') return;
  schedule(f,0);
});
main.addEventListener('click',function(ev){
  var a=ev.target.closest('a'); if(!a) return;
  var inPager=a.closest('.pager'), inFilter=a.closest('form.filter-bar,form[method="get"]');
  if(!inPager && !inFilter) return;
  if(a.href.indexOf('export.php')!==-1 || a.hasAttribute('download')) return;
  var u; try{ u=new URL(a.href,location.href); }catch(e){ return; }
  if(u.origin!==location.origin) return;
  ev.preventDefault(); load(u);
});
window.addEventListener('popstate',function(){ load(location.href,false); });
})();
</script>
PDAJAX;
echo '</body></html>'; }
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
/** Unique IDs: Merchant PDM-005 (business), User PD-005 (personal). Migrates old PD-M-000005. */
function pd_merchant_code(int $id): string { return 'PDM-' . str_pad((string)$id, 3, '0', STR_PAD_LEFT); }
function pd_user_code(int $id): string { return 'PD-' . str_pad((string)$id, 3, '0', STR_PAD_LEFT); }
function pd_doctor_code(int $id): string { return 'PDD-' . str_pad((string)$id, 3, '0', STR_PAD_LEFT); }
function pd_person_code(array $r): string {
  $id = (int)($r['id'] ?? 0);
  $type = function_exists('pd_agent_type') ? pd_agent_type($r)
    : strtolower(trim((string)($r['account_type'] ?? 'business')));
  $prefix = ['business'=>'PDM-','doctor'=>'PDD-','tour'=>'PDT-','house_rent'=>'PDH-'][$type] ?? null;
  if ($type === 'personal') {
    $uid = trim((string)($r['user_id'] ?? ''));
    return str_starts_with($uid, 'PD-') ? $uid : pd_user_code($id);
  }
  // Stale codes from other systems (PD0001 / Pdm0001 / old PDM- on a
  // doctor) must never display — only a code with this type's own
  // prefix is trusted, otherwise generate the canonical one.
  $mid = trim((string)($r['merchant_id'] ?? ''));
  return ($prefix && str_starts_with($mid, $prefix)) ? $mid : $prefix . str_pad((string)$id, 3, '0', STR_PAD_LEFT);
}
/** Display: Name (ID), e.g. Mosarof Hosen (PDM-005) */
function pd_person_label(array $r): string {
  $name = trim((string)($r['name'] ?? '')) ?: '—';
  return $name . ' (' . pd_person_code($r) . ')';
}
function pd_ensure_merchant_id(PDO $pdo): void {
  static $done=false; if($done) return; $done=true;
  if (!pd_table_exists($pdo,'agents')) return;
  try {
    if (!pd_has_col($pdo,'agents','merchant_id')) $pdo->exec("ALTER TABLE agents ADD COLUMN merchant_id VARCHAR(20) NULL");
    if (!pd_has_col($pdo,'agents','user_id')) $pdo->exec("ALTER TABLE agents ADD COLUMN user_id VARCHAR(20) NULL");
    try { $pdo->exec("ALTER TABLE agents ADD UNIQUE INDEX uq_agents_merchant_id (merchant_id)"); } catch (Throwable $ex) {}
    try { $pdo->exec("ALTER TABLE agents ADD UNIQUE INDEX uq_agents_user_id (user_id)"); } catch (Throwable $ex) {}
    // Canonical codes per type: PD-/PDM-/PDD-/PDT-/PDH- + id. Any code
    // without its own type prefix (PD0001, Pdm0001, PD-M-..., a doctor
    // still carrying PDM-) is regenerated; wrong-type column cleared.
    // Each UPDATE isolated so a unique-index clash on one type cannot
    // stop the others.
    foreach (['business'=>'PDM-','doctor'=>'PDD-','tour'=>'PDT-','house_rent'=>'PDH-'] as $t=>$pfx) {
      try { $pdo->exec("UPDATE agents SET merchant_id=CONCAT('$pfx',LPAD(id,3,'0')), user_id=NULL WHERE account_type='$t' AND (merchant_id IS NULL OR merchant_id NOT LIKE '$pfx%')"); } catch (Throwable $ex) {}
      try { $pdo->exec("UPDATE agents SET user_id=NULL WHERE account_type='$t' AND user_id IS NOT NULL"); } catch (Throwable $ex) {}
    }
    try { $pdo->exec("UPDATE agents SET user_id=CONCAT('PD-',LPAD(id,3,'0')), merchant_id=NULL WHERE account_type='personal' AND (user_id IS NULL OR user_id NOT LIKE 'PD-%')"); } catch (Throwable $ex) {}
  } catch (Throwable $ex) {}
}
/** Merchant <select> options for filter forms (value = merchant id, 0 = all). */
function pd_agent_options(PDO $pdo, int $selected): void {
  echo '<option value="0">সব মার্চেন্ট</option>';
  if (!pd_table_exists($pdo, 'agents')) return;
  pd_ensure_merchant_id($pdo);
  $hasMid = pd_has_col($pdo,'agents','merchant_id');
  $sql = "SELECT id,name,shop_name,account_type".($hasMid?",merchant_id":"")." FROM agents WHERE account_type='business' ORDER BY name";
  foreach ($pdo->query($sql)->fetchAll() as $r) {
    $label = pd_person_label($r);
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


/* ---------- Design system v2 (PDF screenshot layout, PriyoDeal branding) ---------- */
function pd_stat_cards(array $list, string $cls=''): void {
  $icons=['◈','◎','▦','▤','৳','↗','⬢','⬣','◉','✦','▩','⬟'];
  echo '<div class="grid stat-grid-v2 '.e($cls).'">';
  foreach ($list as $i=>$c) {
    echo '<div class="card stat-card tone-'.($i%6).'"><span class="stat-ico" aria-hidden="true">'.$icons[$i%count($icons)].'</span>'
       . '<div class="stat-body"><div class="muted">'.e($c[0]).'</div><div class="stat">'.e($c[1]).'</div></div></div>';
  }
  echo '</div>';
}
function pd_chart_line(string $title, array $data, bool $money=false): void {
  echo '<div class="card chart-card chart-wide"><div class="chart-head"><h2>'.e($title).'</h2><span class="badge">PriyoDeal</span></div>';
  if (!$data) { echo '<p class="muted">এখনো ডেটা নেই।</p></div>'; return; }
  $vals=array_values(array_map(fn($v)=>(float)$v,$data)); $labels=array_keys($data);
  $max=max(1,max($vals)); $n=count($vals); $w=640; $h=210; $pad=28;
  $pts=[]; foreach($vals as $i=>$v){ $x=$n>1?$pad+$i*($w-2*$pad)/($n-1):$w/2; $y=$h-30-($v/$max)*($h-60); $pts[]=round($x,1).','.round($y,1); }
  $line=implode(' ',$pts); $area=$pad.','.($h-30).' '.$line.' '.($w-$pad).','.($h-30);
  echo '<svg class="pd-linechart" viewBox="0 0 '.$w.' '.$h.'" role="img" aria-label="'.e($title).'">';
  for($g=0;$g<4;$g++){ $y=30+$g*($h-60)/3; echo '<line x1="'.$pad.'" y1="'.$y.'" x2="'.($w-$pad).'" y2="'.$y.'" class="pd-gridline"/>'; }
  echo '<polygon points="'.$area.'" class="pd-area" fill="rgba(0,71,171,.14)"/><polyline points="'.$line.'" class="pd-line" fill="none" stroke="#0047AB" stroke-width="3"/>';
  foreach($pts as $i=>$pt){ [$x,$y]=explode(',',$pt); echo '<circle cx="'.$x.'" cy="'.$y.'" r="3.5" class="pd-dotpt"><title>'.e($labels[$i]).': '.e($money?taka($vals[$i]):number_format($vals[$i])).'</title></circle>'; }
  echo '</svg><div class="chart-axis"><span>'.e($labels[0]).'</span><span>'.e($labels[$n-1]).'</span></div></div>';
}
function pd_chart_donut(string $title, array $data, bool $money=false): void {
  echo '<div class="card chart-card"><div class="chart-head"><h2>'.e($title).'</h2></div>';
  $total=array_sum(array_map(fn($v)=>(float)$v,$data));
  if (!$data || $total<=0) { echo '<p class="muted">এখনো ডেটা নেই।</p></div>'; return; }
  $colors=['#0047AB','#FF7300','#16a34a','#7c3aed','#0891b2','#db2777','#ca8a04','#475569'];
  $r=70; $c=2*M_PI*$r; $off=0; $i=0;
  echo '<div class="donut-wrap"><svg class="pd-donut" viewBox="0 0 180 180" role="img" aria-label="'.e($title).'">';
  echo '<circle cx="90" cy="90" r="'.$r.'" class="donut-bg" fill="none" stroke="#edf2fa" stroke-width="26"/>';
  foreach($data as $label=>$v){ $frac=(float)$v/$total; $len=$frac*$c;
    echo '<circle cx="90" cy="90" r="'.$r.'" fill="none" stroke="'.$colors[$i%count($colors)].'" stroke-width="26" stroke-dasharray="'.round($len,1).' '.round($c-$len,1).'" stroke-dashoffset="'.round(-$off,1).'" transform="rotate(-90 90 90)"><title>'.e($label).': '.e($money?taka($v):number_format((float)$v)).'</title></circle>';
    $off+=$len; $i++; }
  echo '<text x="90" y="86" text-anchor="middle" class="donut-total">'.e($money?taka($total):number_format($total)).'</text>'
     . '<text x="90" y="106" text-anchor="middle" class="donut-sub">মোট</text></svg><ul class="donut-legend">';
  $i=0; foreach($data as $label=>$v){ echo '<li><span class="legend-dot" style="background:'.$colors[$i%count($colors)].'"></span>'.e($label).' <b>'.e($money?taka($v):number_format((float)$v)).'</b></li>'; $i++; }
  echo '</ul></div></div>';
}
function pd_booking_calendar(array $rows, string $month): void {
  $ts=strtotime($month.'-01'); $days=(int)date('t',$ts); $first=(int)date('N',$ts);
  $byDay=[]; foreach($rows as $r){ $d=(int)date('j',strtotime($r['slot_at']?:$r['created_at'])); $byDay[$d][]=$r; }
  echo '<div class="card calendar-card"><div class="chart-head"><h2>Appointment Calendar — '.e(date('F Y',$ts)).'</h2>'
     . '<span class="cal-nav"><a class="btn ghost" href="super-admin.php?tab=bookings&month='.e(date('Y-m',strtotime('-1 month',$ts))).'">‹ Prev</a> '
     . '<a class="btn ghost" href="super-admin.php?tab=bookings&month='.e(date('Y-m',strtotime('+1 month',$ts))).'">Next ›</a></span></div>'
     . '<div class="cal-scroll"><div class="pd-calendar">';
  foreach(['Mon','Tue','Wed','Thu','Fri','Sat','Sun'] as $d) echo '<div class="cal-dow">'.e($d).'</div>';
  for($i=1;$i<$first;$i++) echo '<div class="cal-day empty"></div>';
  for($d=1;$d<=$days;$d++){
    $today=date('Y-m-d',$ts)===date('Y-m-').str_pad((string)$d,2,'0',STR_PAD_LEFT);
    echo '<div class="cal-day'.($today?' today':'').'"><span class="cal-num">'.$d.'</span>';
    foreach(array_slice($byDay[$d]??[],0,3) as $r){
      $time=$r['slot_at']?date('H:i',strtotime($r['slot_at'])):'';
      echo '<span class="cal-event type-'.e(preg_replace('/[^a-z]/','',(string)$r['type'])).'" title="'.e(trim(($r['title']??'').' '.($r['customer_name']??''))).'">'
         . e(trim($time.' '.ucfirst((string)$r['type']).' '.($r['customer_name']??''))).'</span>';
    }
    if(count($byDay[$d]??[])>3) echo '<span class="cal-more">+'.(count($byDay[$d])-3).' more</span>';
    echo '</div>';
  }
  echo '</div></div></div>';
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
