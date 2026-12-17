<?php
require_once __DIR__ . '/auth.php';
function head(string $title, string $page=''): void {
  $a = admin(); $items=['dashboard'=>'ড্যাশবোর্ড','agents'=>'এজেন্ট','products'=>'পণ্য','orders'=>'অর্ডার','cashbook'=>'ক্যাশবুক','reports'=>'রিপোর্ট','settings'=>'সেটিংস'];
  echo '<!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">';
  echo '<title>'.e($title).' | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css"></head><body>';
  echo '<header class="top"><div class="brand"><img src="assets/logo.jpg" alt="PriyoDeal"><span>PriyoDeal Admin<br><small>Agent Apps • MySQL Live</small></span></div>';
  if ($a) { echo '<nav class="nav">'; foreach($items as $k=>$v) echo '<a class="'.($page===$k?'on':'').'" href="index.php?page='.$k.'">'.$v.'</a>';
    echo '<a class="'.($page==='business-categories'?'on':'').'" href="business-categories.php">ব্যবসার ধরন</a>';
    echo '<a href="logout.php">লগআউট ('.e($a['name']).')</a></nav>'; }
  echo '</header><main class="wrap">';
}
function foot(): void { echo '</main><footer>PriyoDeal • Shop • Book • Save More<br>Developed by Md. Rabby Islam</footer></body></html>'; }
function flash(): void { if(!empty($_SESSION['ok'])){echo '<p class="ok">'.e($_SESSION['ok']).'</p>';unset($_SESSION['ok']);} if(!empty($_SESSION['err'])){echo '<p class="err">'.e($_SESSION['err']).'</p>';unset($_SESSION['err']);} }
