<?php
declare(strict_types=1);
// Filtered export: CSV / Excel (.xls) / PDF for admin lists.
require_once __DIR__.'/includes/layout.php';
$a=require_admin(); $pdo=db();
$type=$_GET['type']??'orders'; $format=$_GET['format']??'csv';
[$from,$to]=pd_date_range(); $q=trim((string)($_GET['q']??''));
$defs=[
 'orders'=>["SELECT o.id,o.customer_name,o.customer_mobile,o.total,o.paid,o.due,o.payment_method,o.status,o.created_at,a.name agent FROM orders o LEFT JOIN agents a ON a.id=o.agent_id",'o.created_at'],
 'cashbook'=>["SELECT id,entry_date,type,category,amount,note FROM cashbook",'entry_date'],
 'products'=>["SELECT p.id,p.name,p.name_bn,p.sku,p.price,p.cost_price,p.stock,p.unit,p.size,p.brand,p.weight,p.status,p.created_at FROM products p",'p.created_at'],
 'agents'=>["SELECT id,name,mobile,email,shop_name,account_type,status,created_at FROM agents",'created_at'],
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
// PDF: minimal text PDF (filtered rows, first 200)
$lines=['PriyoDeal - '.ucfirst($type).'  '.($from?:'').' to '.($to?:''),'Generated '.date('Y-m-d H:i'),''];
$lines[]=implode(' | ',$cols);
foreach(array_slice($rows,0,200) as $r) $lines[]=implode(' | ',array_map(fn($v)=>mb_strimwidth((string)$v,0,28,'..'),array_values($r)));
if(count($rows)>200)$lines[]='... '.(count($rows)-200).' more rows in CSV/Excel';
$content='BT /F1 8 Tf 36 800 Td 11 TL ';
foreach($lines as $l){$l=preg_replace('/[^\x20-\x7E]/','?',$l);$l=str_replace(['\\','(',')'],['\\\\','\\(','\\)'],$l);$content.='('.substr($l,0,150).') Tj T* ';}
$content.='ET';
$objs=['<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
 '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
 '<< /Length '.strlen($content).' >> stream'."\n".$content."\nendstream",
 '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'];
$pdf="%PDF-1.4\n";$off=[];
foreach($objs as $i=>$o){$off[] = strlen($pdf);$pdf.=($i+1)." 0 obj\n$o\nendobj\n";}
$xref=strlen($pdf);$pdf.="xref\n0 ".(count($objs)+1)."\n0000000000 65535 f \n";
foreach($off as $o)$pdf.=sprintf("%010d 00000 n \n",$o);
$pdf.="trailer << /Size ".(count($objs)+1)." /Root 1 0 R >>\nstartxref\n$xref\n%%EOF";
header('Content-Type: application/pdf'); header('Content-Disposition: attachment; filename="'.$fname.'.pdf"');
echo $pdf;
