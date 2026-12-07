<?php
/**
 * Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * This file is part of GunGame AMXX 3++ - pur3gaming Edition.
 *
 * See LICENSE for the full license text.
 */

/** Render the server content module. */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
?>
<?php require __DIR__ . '/servers.php'; ?>

<section class="panel"><a class="detail-button" href="<?= h(portal_url(['view'=>'monitoring','server'=>$server,'lang'=>$languagePreference])) ?>"><?= translate('monitor.title') ?> →</a></section>

<?php if ($db instanceof PDO && isset($ggSchema)) gg_portal_history_summary($db,$ggSchema,$server,'all'); ?>
