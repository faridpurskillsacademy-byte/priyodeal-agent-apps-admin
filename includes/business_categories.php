<?php
declare(strict_types=1);
// PriyoDeal business categories (ব্যবসার ধরন) — shared by API + admin panel.
// Runtime migration is idempotent: safe to run on every request.

/** All feature keys an admin can toggle per business category. */
function bc_feature_keys(): array {
  return ['pos','inventory','purchase','cashbook','staff','online_store',
          'expiry','batch','size','color','brand','shade','weight',
          'barcode','supplier','reports'];
}

/** Bangla labels for the admin feature checkboxes. */
function bc_feature_labels(): array {
  return [
    'pos'=>'POS / বিক্রি', 'inventory'=>'ইনভেন্টরি / স্টক', 'purchase'=>'ক্রয় (Purchase)',
    'cashbook'=>'ক্যাশবুক', 'staff'=>'স্টাফ', 'online_store'=>'অনলাইন স্টোর',
    'expiry'=>'মেয়াদ (Expiry)', 'batch'=>'ব্যাচ (Batch)', 'size'=>'সাইজ (Size)',
    'color'=>'রং (Color)', 'brand'=>'ব্র্যান্ড (Brand)', 'shade'=>'শেড (Shade)',
    'weight'=>'ওজন (Weight)', 'barcode'=>'বারকোড', 'supplier'=>'সাপ্লায়ার',
    'reports'=>'রিপোর্ট',
  ];
}

/** Doctor specialties (app Doctor Account picker sends the specialty as
 * shop_name). Shared so admin/API can tell a doctor account apart from a
 * business account. Keep in sync with DoctorAccountStore.specialties. */
function pd_doctor_specialties(): array {
  return ['মেডিসিন বিশেষজ্ঞ','শিশু রোগ বিশেষজ্ঞ','গাইনি ও প্রসূতি বিশেষজ্ঞ',
    'হৃদরোগ (কার্ডিওলজি) বিশেষজ্ঞ','নাক, কান ও গলা (ENT) বিশেষজ্ঞ',
    'চর্ম ও যৌন রোগ বিশেষজ্ঞ','অর্থোপেডিক ও হাড়জোড় বিশেষজ্ঞ','চক্ষু বিশেষজ্ঞ',
    'দন্ত (ডেন্টাল) বিশেষজ্ঞ','সার্জারি বিশেষজ্ঞ','নিউরোমেডিসিন বিশেষজ্ঞ',
    'ডায়াবেটিস ও হরমোন বিশেষজ্ঞ','জেনারেল ফিজিশিয়ান'];
}
function pd_is_doctor_specialty(?string $shopName): bool {
  return in_array(trim((string)$shopName), pd_doctor_specialties(), true);
}

/** Base features every business category gets, before its extras. */
function bc_base_features(): array {
  return ['pos','inventory','purchase','cashbook','staff','online_store',
          'barcode','supplier','reports'];
}

/** Seed rows used when business_categories is empty. */
function bc_seeds(): array {
  return [
    // name_bn, name_en, slug, icon, extra features, sort
    ['কসমেটিকস', 'Cosmetics', 'cosmetics', '💄', ['brand','shade'], 1],
    ['মুদি দোকান', 'Grocery', 'grocery', '🛒', ['weight','expiry'], 2],
    ['গার্মেন্টস', 'Garments', 'garments', '👕', ['size','color'], 3],
    ['ওষুধের দোকান', 'Pharmacy', 'pharmacy', '💊', ['expiry','batch'], 4],
    ['ইলেকট্রনিকস', 'Electronics', 'electronics', '🔌', ['brand'], 5],
    ['সাধারণ/অন্যান্য', 'General', 'general', '🏪', [], 6],
  ];
}

/**
 * Create business_categories + agents.business_category_id +
 * agents.account_type if missing, seed the default categories if the
 * table is empty, add Electronics once to already-seeded DBs, and
 * default any BUSINESS agent without a category to "general"
 * (personal agents keep business_category_id NULL). Idempotent.
 */
function ensure_business_categories(PDO $pdo): void {
  $pdo->exec("CREATE TABLE IF NOT EXISTS business_categories(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name_bn VARCHAR(120) NOT NULL, name_en VARCHAR(120) NOT NULL,
    slug VARCHAR(80) NOT NULL UNIQUE, icon VARCHAR(64) NULL,
    features TEXT NULL, `sort` INT NOT NULL DEFAULT 0,
    status ENUM('active','inactive') NOT NULL DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_bc_status_sort(status, `sort`)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");

  $st = $pdo->query("SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'agents'
      AND COLUMN_NAME = 'business_category_id'");
  if (!(int)$st->fetchColumn()) {
    $pdo->exec("ALTER TABLE agents ADD COLUMN business_category_id INT UNSIGNED NULL");
  }
  $st = $pdo->query("SELECT COUNT(*) FROM information_schema.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'agents'
      AND INDEX_NAME = 'idx_agents_business_category'");
  if (!(int)$st->fetchColumn()) {
    $pdo->exec("ALTER TABLE agents ADD INDEX idx_agents_business_category (business_category_id)");
  }
  // Personal (ব্যক্তিগত) vs business (ব্যবসায়/প্রতিষ্ঠান) accounts.
  // Existing agents stay 'business' via the column default.
  $st = $pdo->query("SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'agents'
      AND COLUMN_NAME = 'account_type'");
  if (!(int)$st->fetchColumn()) {
    $pdo->exec("ALTER TABLE agents ADD COLUMN
      account_type ENUM('personal','business','doctor','tour','house_rent') NOT NULL DEFAULT 'business'");
  } else {
    // Doctor accounts are their own type (31 Dec 2026): widen the enum on
    // already-migrated DBs, then backfill doctors that registered as
    // 'business' with their specialty in shop_name (old app builds).
    $ct = (string)$pdo->query("SELECT COLUMN_TYPE FROM information_schema.COLUMNS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'agents'
        AND COLUMN_NAME = 'account_type'")->fetchColumn();
    if (!str_contains($ct, "'tour'")) {
      // Doctor / Tour / House-rent are separate login roles (31 Dec 2026),
      // never stored as 'business'.
      $pdo->exec("ALTER TABLE agents MODIFY account_type
        ENUM('personal','business','doctor','tour','house_rent') NOT NULL DEFAULT 'business'");
    }
    $spec = pd_doctor_specialties();
    $marks = implode(',', array_fill(0, count($spec), '?'));
    $pdo->prepare("UPDATE agents SET account_type='doctor', business_category_id=NULL
      WHERE account_type='business' AND shop_name IN ($marks)")->execute($spec);
  }

  $ins = $pdo->prepare("INSERT IGNORE INTO business_categories
    (name_bn,name_en,slug,icon,features,`sort`,status) VALUES(?,?,?,?,?,?,'active')");
  if (!(int)$pdo->query("SELECT COUNT(*) FROM business_categories")->fetchColumn()) {
    foreach (bc_seeds() as [$bn, $en, $slug, $icon, $extra, $sort]) {
      $ins->execute([$bn, $en, $slug, $icon,
                     json_encode(array_merge(bc_base_features(), $extra), JSON_UNESCAPED_UNICODE), $sort]);
    }
  }

  // Electronics was added after the first 5 seeds shipped, so already-seeded
  // DBs need it inserted once. A settings marker keeps this one-time: if the
  // admin later deletes Electronics it is NOT resurrected, and no other
  // deleted category is ever re-seeded here.
  $pdo->exec("CREATE TABLE IF NOT EXISTS settings(
    id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    skey VARCHAR(120) NOT NULL UNIQUE, svalue TEXT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
  $st = $pdo->prepare("SELECT svalue FROM settings WHERE skey='bc_electronics_seeded' LIMIT 1");
  $st->execute();
  if ($st->fetchColumn() === false) {
    $st = $pdo->prepare("SELECT id FROM business_categories WHERE slug='electronics' LIMIT 1");
    $st->execute();
    if (!$st->fetch()) {
      // Keep "general" last in the picker: if it still sits at its original
      // seed sort (5), Electronics takes 5 and general moves to 6. If the
      // admin has reordered things, Electronics simply goes at the end.
      $st = $pdo->prepare("SELECT id,`sort` FROM business_categories WHERE slug='general' LIMIT 1");
      $st->execute(); $general = $st->fetch();
      if ($general && (int)$general['sort'] === 5) {
        $sort = 5;
        $pdo->prepare("UPDATE business_categories SET `sort`=6 WHERE id=?")
          ->execute([(int)$general['id']]);
      } else {
        $sort = (int)$pdo->query("SELECT COALESCE(MAX(`sort`),0)+1 FROM business_categories")
          ->fetchColumn();
      }
      $ins->execute(['ইলেকট্রনিকস', 'Electronics', 'electronics', '🔌',
                     json_encode(array_merge(bc_base_features(), ['brand']), JSON_UNESCAPED_UNICODE),
                     $sort]);
    }
    $pdo->prepare("INSERT IGNORE INTO settings(skey,svalue) VALUES('bc_electronics_seeded','1')")
      ->execute();
  }

  // Business agents without a category (registered before categories
  // existed) -> general. Personal agents must stay NULL.
  $pdo->exec("UPDATE agents SET business_category_id =
      (SELECT id FROM business_categories WHERE slug = 'general')
    WHERE business_category_id IS NULL
      AND (account_type = 'business' OR account_type IS NULL)");
}

/** Decode a features JSON/TEXT value into a clean list of known keys. */
function bc_decode_features($raw): array {
  $v = is_array($raw) ? $raw : json_decode((string)($raw ?? ''), true);
  if (!is_array($v)) return [];
  $v = array_filter($v, static fn($x) => is_string($x));
  return array_values(array_intersect($v, bc_feature_keys()));
}

/** Public shape of one business category row (API + nested in agent). */
function bc_format(array $r): array {
  return [
    'id' => (int)$r['id'],
    'name_bn' => $r['name_bn'],
    'name_en' => $r['name_en'],
    'slug' => $r['slug'],
    'icon' => $r['icon'] ?? null,
    'features' => bc_decode_features($r['features'] ?? null),
    'sort' => (int)($r['sort'] ?? 0),
    'status' => $r['status'] ?? 'active',
  ];
}

/** Id of the fallback "general" category, or null if admin removed it. */
function bc_general_id(PDO $pdo): ?int {
  $st = $pdo->prepare("SELECT id FROM business_categories WHERE slug='general' LIMIT 1");
  $st->execute(); $id = $st->fetchColumn();
  return $id === false ? null : (int)$id;
}
