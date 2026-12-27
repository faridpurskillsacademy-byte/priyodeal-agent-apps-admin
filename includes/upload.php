<?php
// Image upload helper: replaces image-URL text fields in admin.
// Validates type/size, stores under uploads/<subdir>/, returns absolute URL.
function pd_handle_image_upload(string $field, string $subdir, ?string $existing=null): ?string {
  if (empty($_FILES[$field]) || ($_FILES[$field]['error']??UPLOAD_ERR_NO_FILE)===UPLOAD_ERR_NO_FILE)
    return $existing; // keep existing image if no new upload
  $f=$_FILES[$field];
  if ($f['error']!==UPLOAD_ERR_OK) throw new RuntimeException('ছবি আপলোড ব্যর্থ (error '.$f['error'].')।');
  if (($f['size']??0) > 5*1024*1024) throw new RuntimeException('ছবি সর্বোচ্চ 5MB হতে পারবে।');
  $info=@getimagesize($f['tmp_name']);
  $map=[IMAGETYPE_JPEG=>'jpg',IMAGETYPE_PNG=>'png',IMAGETYPE_WEBP=>'webp',IMAGETYPE_GIF=>'gif'];
  if (!$info || !isset($map[$info[2]])) throw new RuntimeException('শুধু JPG, PNG, WEBP বা GIF ছবি দেওয়া যাবে।');
  $subdir=preg_replace('/[^a-z0-9_-]/i','',$subdir)?:'general';
  $rel='uploads/'.$subdir.'/'.date('Y/m');
  $dir=dirname(__DIR__).'/'.$rel;
  if (!is_dir($dir) && !mkdir($dir,0755,true)) throw new RuntimeException('Upload folder তৈরি করা যায়নি।');
  $name=date('YmdHis').'-'.bin2hex(random_bytes(6)).'.'.$map[$info[2]];
  if (!move_uploaded_file($f['tmp_name'],$dir.'/'.$name)) throw new RuntimeException('ছবি সেভ করা যায়নি।');
  $host=$_SERVER['HTTP_HOST']??'priyodeal.smrabby.com';
  if (!preg_match('/^[a-z0-9.-]+(:\d+)?$/i',$host)) $host='priyodeal.smrabby.com';
  return 'https://'.$host.'/'.$rel.'/'.$name;
}
function pd_image_field(string $field, string $label, ?string $existing=null): void {
  echo '<label>'.e($label).' (Upload)<input type="file" name="'.e($field).'" accept="image/jpeg,image/png,image/webp,image/gif" onchange="var i=this.nextElementSibling;if(this.files[0]){i.src=URL.createObjectURL(this.files[0]);i.style.display=\'block\'}">';
  echo '<img src="'.e($existing??'').'" alt="" style="max-width:160px;max-height:120px;border-radius:10px;margin-top:6px;'.($existing?'':'display:none').'">';
  echo '<small class="muted">JPG/PNG/WEBP/GIF, সর্বোচ্চ 5MB. নতুন ছবি না দিলে আগেরটাই থাকবে।</small></label>';
}
