<?php
declare(strict_types=1);
/* TOTP 2FA (RFC 6238) + IP whitelist helpers. No secret is ever shown after setup. */
function pd_base32_encode(string $bin): string {
  $alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'; $out=''; $bits=0; $val=0;
  foreach (str_split($bin) as $ch) { $val=($val<<8)|ord($ch); $bits+=8;
    while ($bits>=5) { $out.=$alphabet[($val>>($bits-5))&31]; $bits-=5; } }
  if ($bits>0) $out.=$alphabet[($val<<(5-$bits))&31];
  return $out;
}
function pd_base32_decode(string $s): string {
  $alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'; $s=strtoupper(preg_replace('/[^A-Z2-7]/','',$s));
  $out=''; $bits=0; $val=0;
  foreach (str_split($s) as $ch) { $val=($val<<5)|strpos($alphabet,$ch); $bits+=5;
    if ($bits>=8) { $out.=chr(($val>>($bits-8))&255); $bits-=8; } }
  return $out;
}
function pd_totp_verify(string $secret, string $code): bool {
  $code=preg_replace('/\D/','',$code); if (strlen($code)!==6) return false;
  $key=pd_base32_decode($secret); $counter=intdiv(time(),30);
  for ($i=-1;$i<=1;$i++) {
    $hash=hash_hmac('sha1',pack('J',$counter+$i),$key,true);
    $off=ord($hash[19])&15;
    $otp=((ord($hash[$off])&127)<<24|(ord($hash[$off+1])&255)<<16|(ord($hash[$off+2])&255)<<8|(ord($hash[$off+3])&255))%1000000;
    if (hash_equals(str_pad((string)$otp,6,'0',STR_PAD_LEFT),$code)) return true;
  }
  return false;
}
function pd_ip_allowed(PDO $pdo): bool {
  try { $st=$pdo->prepare("SELECT svalue FROM settings WHERE skey='admin_ip_whitelist'"); $st->execute();
    $list=trim((string)$st->fetchColumn()); } catch (Throwable $ex) { return true; }
  if ($list==='') return true;
  $ip=$_SERVER['REMOTE_ADDR']??'';
  foreach (preg_split('/[\s,]+/',$list) as $allow) if ($allow!=='' && $allow===$ip) return true;
  return false;
}
