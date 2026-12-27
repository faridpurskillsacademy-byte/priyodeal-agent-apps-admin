<?php
require_once __DIR__ . '/includes/auth.php';
require_once __DIR__ . '/includes/security.php';
require_once __DIR__ . '/includes/super.php';
if (admin()) { header('Location: index.php'); exit; }
$err='';
if ($_SERVER['REQUEST_METHOD']==='POST') {
  csrf_check();
  try {
    $st=db()->prepare("SELECT * FROM admins WHERE email=? AND status='active' LIMIT 1");
    $st->execute([trim($_POST['email']??'')]); $u=$st->fetch();
    pd_super_schema(db());
    if ($u && !pd_ip_allowed(db())) { $err='Ei IP theke admin login allowed na.'; }
    elseif ($u && password_verify($_POST['password']??'', $u['password_hash'])
        && !empty($u['totp_enabled']) && !pd_totp_verify((string)($u['totp_secret']??''), $_POST['totp']??'')) {
      $err='2FA code vul ba dewa hoyni.';
    } elseif ($u && password_verify($_POST['password']??'', $u['password_hash'])) {
      session_regenerate_id(true);
      $_SESSION['admin']=['id'=>(int)$u['id'],'name'=>$u['name'],'email'=>$u['email'],'role'=>$u['role']];
      log_activity('admin',(int)$u['id'],'login'); header('Location: index.php'); exit;
    } $err='ইমেইল বা পাসওয়ার্ড ভুল।';
  } catch (Throwable $ex) { $err='MySQL setup baki / database connect hoyni. config.php check korun.'; }
}
?><!doctype html><html lang="bn"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Login | PriyoDeal Admin</title><link rel="stylesheet" href="assets/style.css"></head><body>
<div class="login"><form class="card" method="post"><?=csrf_field()?>
<img class="logo" src="assets/logo.jpg" alt="PriyoDeal">
<h1 style="text-align:center;color:#0047AB">PriyoDeal Admin</h1>

<?php if($err):?><p class="err"><?=e($err)?></p><?php endif;?>
<label>ইমেইল<input type="email" name="email" required autocomplete="username"></label>
<label>পাসওয়ার্ড<input type="password" name="password" required autocomplete="current-password"></label>
<label>2FA Code (chalu thakle)<input name="totp" inputmode="numeric" autocomplete="one-time-code"></label>
<button class="btn" style="width:100%">লগইন করুন</button>
</form></div></body></html>
