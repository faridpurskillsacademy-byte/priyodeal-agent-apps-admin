<?php
declare(strict_types=1);
// Filtered export: CSV / Excel (.xls) / PDF for admin lists.
require_once __DIR__.'/includes/layout.php';
$a=require_admin(); $pdo=db(); pd_ensure_merchant_id($pdo);
$type=$_GET['type']??'orders'; $format=$_GET['format']??'csv';
[$from,$to]=pd_date_range(); $q=trim((string)($_GET['q']??''));
$defs=[
 'orders'=>["SELECT o.id,o.customer_name,o.customer_mobile,o.total,o.paid,o.due,o.payment_method,o.status,o.created_at,CONCAT(a.name,' (',CASE WHEN a.account_type='personal' THEN COALESCE(NULLIF(a.user_id,''),CONCAT('PD-',LPAD(a.id,3,'0'))) ELSE COALESCE(NULLIF(a.merchant_id,''),CONCAT('PDM-',LPAD(a.id,3,'0'))) END,')') agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id",'o.created_at'],
 'cashbook'=>["SELECT id,entry_date,type,category,amount,note FROM cashbook",'entry_date'],
 'products'=>["SELECT p.id,p.name,p.name_bn,p.sku,p.price,p.cost_price,p.stock,p.unit,p.size,p.brand,p.weight,p.status,p.created_at FROM products p",'p.created_at'],
 'agents'=>["SELECT merchant_id,user_id,name,mobile,email,shop_name,account_type,status,created_at FROM agents",'created_at'],
 'reports'=>["SELECT DATE(created_at) date,COUNT(*) orders,SUM(total) sales FROM orders WHERE status<>'cancelled'",'created_at'],
 'purchases'=>["SELECT * FROM purchases",'created_at'],
 'activity'=>["SELECT * FROM activity_log",'created_at'],
];
if (!isset($defs[$type]) || !pd_table_exists($pdo, $type==='reports'?'orders':($type==='activity'?'activity_log':$type))) { http_response_code(404); echo 'No data'; exit; }
[$sql,$dateCol]=$defs[$type]; $where=[];$vals=[];
if ($from){$where[]="DATE($dateCol)>=?";$vals[]=$from;}
if ($to){$where[]="DATE($dateCol)<=?";$vals[]=$to;}
if ($type==='orders'){
  if(!empty($_GET['status'])){$where[]='o.status=?';$vals[]=$_GET['status'];}
  if(!empty($_GET['pay'])){$where[]='o.payment_method=?';$vals[]=$_GET['pay'];}
  if($q!==''){$where[]='(o.customer_name LIKE ? OR o.customer_mobile LIKE ?)';array_push($vals,pd_like($q),pd_like($q));}
}
if ($type==='cashbook'){
  if(in_array($_GET['type_filter']??$_GET['cbtype']??'',['income','expense'],true)){$where[]='type=?';$vals[]=$_GET['type_filter']??$_GET['cbtype'];}
  if($q!==''){$where[]='(category LIKE ? OR note LIKE ?)';array_push($vals,pd_like($q),pd_like($q));}
}
if ($type==='products' && $q!==''){$where[]='(p.name LIKE ? OR p.sku LIKE ?)';array_push($vals,pd_like($q),pd_like($q));}
$sql.=($where?' WHERE '.implode(' AND ',$where):'');
$sql.=($type==='reports'?' GROUP BY DATE(created_at) ORDER BY date DESC':' ORDER BY id DESC').' LIMIT 5000';
try{$st=$pdo->prepare($sql);$st->execute($vals);$rows=$st->fetchAll(PDO::FETCH_ASSOC);}catch(Throwable $ex){$rows=[];}
$cols=$rows?array_keys($rows[0]):['No data'];
$fname='priyodeal-'.$type.'-'.date('Ymd-His');
if ($format==='csv'){
  header('Content-Type: text/csv; charset=utf-8'); header('Content-Disposition: attachment; filename="'.$fname.'.csv"');
  echo "\xEF\xBB\xBF"; $out=fopen('php://output','w'); fputcsv($out,$cols);
  foreach($rows as $r) fputcsv($out,array_values($r)); fclose($out); exit;
}
if ($format==='xls'){
  header('Content-Type: application/vnd.ms-excel; charset=utf-8'); header('Content-Disposition: attachment; filename="'.$fname.'.xls"');
  echo "\xEF\xBB\xBF<table border=\"1\"><tr>"; foreach($cols as $c) echo '<th>'.htmlspecialchars($c).'</th>'; echo '</tr>';
  foreach($rows as $r){echo '<tr>';foreach($r as $v)echo '<td>'.htmlspecialchars((string)$v).'</td>';echo '</tr>';}
  echo '</table>'; exit;
}
// PDF: branded report (header band + logo, styled table, footer + page numbers)
$titles=['orders'=>'Orders Report','cashbook'=>'Cashbook Report','products'=>'Products Report','agents'=>'Agents Report','reports'=>'Sales Report','purchases'=>'Purchases Report','activity'=>'Activity Log Report'];
$title=$titles[$type]??(ucfirst($type).' Report');
$range=($from||$to)?(($from?:'...').'  to  '.($to?:'...')):'All dates';
$rowsPdf=array_slice($rows,0,500);
$esc=function($v){$v=preg_replace('/[^\x20-\x7E]/','?',(string)$v);return str_replace(['\\','(',')'],['\\\\','\\(','\\)'],$v);};
// A4 landscape
$W=842;$H=595;$margin=36;$usable=$W-2*$margin;
$ncol=max(1,count($cols)); $colW=$usable/$ncol;
$maxChars=max(6,(int)floor($colW/4.6));
$perPage=26; $pages=array_chunk($rowsPdf,$perPage); if(!$pages)$pages=[[]];
$totalPages=count($pages);
$logoPath=__DIR__.'/assets/logo.jpg'; $logoData=is_file($logoPath)?file_get_contents($logoPath):null;
$logoSize=$logoData?@getimagesize($logoPath):null;
if($logoData&&(!$logoSize||($logoSize[2]??0)!==IMAGETYPE_JPEG))$logoData=null;
$pageContents=[];
foreach($pages as $pi=>$pageRows){
  $c='';
  // Brand band (deep blue) + orange accent line
  $c.="0.00 0.20 0.55 rg 0 ".($H-72)." $W 72 re f\n";
  $c.="0.96 0.42 0.08 rg 0 ".($H-77)." $W 5 re f\n";
  $tx=$margin;
  if($logoData){$c.="q 46 0 0 46 $margin ".($H-59)." cm /Im1 Do Q\n";$tx=$margin+58;}
  $c.="1 1 1 rg BT /F2 20 Tf $tx ".($H-38)." Td (PriyoDeal) Tj ET\n";
  $c.="0.85 0.90 1 rg BT /F1 9 Tf $tx ".($H-54)." Td (Shop  |  Book  |  Save More) Tj ET\n";
  $c.="1 1 1 rg BT /F2 14 Tf ".($W-$margin-260)." ".($H-38)." Td (".$esc($title).") Tj ET\n";
  $c.="0.85 0.90 1 rg BT /F1 9 Tf ".($W-$margin-260)." ".($H-54)." Td (Date range: ".$esc($range).") Tj ET\n";
  $y=$H-98;
  $c.="0.25 0.30 0.38 rg BT /F1 9 Tf $margin $y Td (Generated: ".date('d M Y, h:i A')."    Total records: ".count($rows).(count($rows)>500?' (first 500 in PDF, full data in CSV/Excel)':'').") Tj ET\n";
  $y-=18;
  // Table header
  $c.="0.00 0.20 0.55 rg $margin ".($y-6)." $usable 20 re f\n";
  $x=$margin;
  foreach($cols as $col){$label=mb_strimwidth(strtoupper(str_replace('_',' ',$col)),0,$maxChars,'..');
    $c.="1 1 1 rg BT /F2 7.5 Tf ".($x+4)." ".($y)." Td (".$esc($label).") Tj ET\n";$x+=$colW;}
  $y-=20;
  foreach($pageRows as $ri=>$r){
    if($ri%2===1)$c.="0.95 0.97 1 rg $margin ".($y-5)." $usable 16 re f\n";
    $c.="0.88 0.90 0.94 RG 0.5 w $margin ".($y-5)." m ".($W-$margin)." ".($y-5)." l S\n";
    $x=$margin;
    foreach(array_values($r) as $v){$val=mb_strimwidth((string)$v,0,$maxChars,'..');
      $c.="0.12 0.16 0.22 rg BT /F1 7.5 Tf ".($x+4)." ".($y)." Td (".$esc($val).") Tj ET\n";$x+=$colW;}
    $y-=16;
  }
  if(!$pageRows)$c.="0.4 0.45 0.52 rg BT /F1 10 Tf $margin ".($y-10)." Td (No records found for this filter.) Tj ET\n";
  // Footer
  $c.="0.96 0.42 0.08 rg 0 30 $W 2 re f\n";
  $c.="0.35 0.40 0.48 rg BT /F1 8.5 Tf $margin 17 Td (PriyoDeal | ".date('Y').") Tj ET\n";
  $pg='Page '.($pi+1).' of '.$totalPages;
  $c.="0.35 0.40 0.48 rg BT /F1 8.5 Tf ".($W-$margin-70)." 17 Td (".$pg.") Tj ET\n";
  $pageContents[]=$c;
}
// Assemble PDF objects: 1 catalog, 2 pages, 3 font regular, 4 font bold, 5 logo (optional), then page/content pairs
$objs=[];$objs[1]='<< /Type /Catalog /Pages 2 0 R >>';
$fontR=3;$fontB=4;$logoObj=$logoData?5:null;$next=$logoData?6:5;
$pageObjNums=[];$contentObjNums=[];
foreach($pageContents as $i=>$c){$pageObjNums[]=$next++;$contentObjNums[]=$next++;}
$kids=implode(' ',array_map(fn($n)=>$n.' 0 R',$pageObjNums));
$objs[2]='<< /Type /Pages /Kids ['.$kids.'] /Count '.$totalPages.' >>';
$objs[$fontR]='<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>';
$objs[$fontB]='<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>';
if($logoData)$objs[$logoObj]='<< /Type /XObject /Subtype /Image /Width '.$logoSize[0].' /Height '.$logoSize[1].' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length '.strlen($logoData).' >> stream'."\n".$logoData."\nendstream";
foreach($pageContents as $i=>$c){
  $res='/Font << /F1 '.$fontR.' 0 R /F2 '.$fontB.' 0 R >>'.($logoData?' /XObject << /Im1 '.$logoObj.' 0 R >>':'');
  $objs[$pageObjNums[$i]]='<< /Type /Page /Parent 2 0 R /MediaBox [0 0 '.$W.' '.$H.'] /Contents '.$contentObjNums[$i].' 0 R /Resources << '.$res.' >> >>';
  $objs[$contentObjNums[$i]]='<< /Length '.strlen($c).' >> stream'."\n".$c."\nendstream";
}
ksort($objs);$maxObj=max(array_keys($objs));
$pdf="%PDF-1.4\n";$off=[];
for($i=1;$i<=$maxObj;$i++){$off[$i]=strlen($pdf);$pdf.=$i." 0 obj\n".$objs[$i]."\nendobj\n";}
$xref=strlen($pdf);$pdf.="xref\n0 ".($maxObj+1)."\n0000000000 65535 f \n";
for($i=1;$i<=$maxObj;$i++)$pdf.=sprintf("%010d 00000 n \n",$off[$i]);
$pdf.="trailer << /Size ".($maxObj+1)." /Root 1 0 R >>\nstartxref\n$xref\n%%EOF";
header('Content-Type: application/pdf'); header('Content-Disposition: attachment; filename="'.$fname.'.pdf"');
echo $pdf;
