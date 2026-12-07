<?php
/**
 * Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
 * SPDX-License-Identifier: GPL-2.0-or-later
 * Player directory filters, results and pagination.
 */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
require_once __DIR__.'/../includes/match_display.php';
function playersPagination(): void {
    global $page,$maxPage;
    ?> <nav class="leader-pagination" aria-label="<?= translate('pagination.page') ?>">
    <?php if ($page>1): ?><a class="detail-button" href="<?= h(url(['p'=>$page-1])) ?>#rankings"><?= translate('pagination.previous') ?></a><?php endif; ?>
    <span><?= translate('pagination.page') ?> <?= num($page) ?> / <?= num($maxPage) ?></span>
    <?php if ($page<$maxPage): ?><a class="detail-button" href="<?= h(url(['p'=>$page+1])) ?>#rankings"><?= translate('pagination.next') ?></a><?php endif; ?></nav><?php
}
?>
<form class="filters history-filters leader-filters" method="get" data-route="players" action="<?= h(portal_path('index.php')) ?>">
<input type="hidden" name="view" value="players"><?php if ($languagePreference !== 'auto'): ?><input type="hidden" name="lang" value="<?= h($languagePreference) ?>"><?php endif; ?>
<input type="hidden" name="server" value="<?= h($server) ?>">
<label><?= translate('filter.mode') ?><select name="mode"><?php foreach (['all','solo','team'] as $m): ?><option value="<?= $m ?>" <?= $mode===$m?'selected':'' ?>><?= translate($m==='all'?'history.all_modes':'mode.'.$m) ?></option><?php endforeach; ?></select></label>
<label><?= translate('filter.sort') ?><select name="sort"><?php foreach (['name','wins','points','streak'] as $key): ?><option value="<?= $key ?>" <?= $sort===$key?'selected':'' ?>><?= translate($key==='name'?'player.sort_name':'stats.'.$key) ?></option><?php endforeach; ?></select></label>
<label><?= translate('filter.search') ?><input name="q" value="<?= h($q) ?>" placeholder="<?= translate('filter.placeholder') ?>"></label>
<label><?= translate('ranking.per_page') ?><select name="per_page"><?php foreach ([25,50,100] as $n): ?><option value="<?= $n ?>" <?= $limit===$n?'selected':'' ?>><?= $n ?></option><?php endforeach; ?></select></label>
<div class="leader-actions"><a class="detail-button" href="<?= h(url(['server'=>$server,'mode'=>'all','sort'=>'name','q'=>null,'p'=>1,'per_page'=>25])) ?>"><?= translate('history.reset') ?></a><button type="submit"><?= translate('history.find') ?></button></div>
<?php if (!empty($_GET['history_game'])): ?><input type="hidden" name="history_game" value="<?= h($_GET['history_game']) ?>"><?php endif; ?>
</form>
<section class="panel leader-panel" id="rankings">
<div class="section-title"><h2><?= translate('navigation.players') ?> <span class="muted">· <?= translate($mode==='all'?'history.all_modes':'mode.'.$mode) ?></span></h2><span class="muted"><?= num($total) ?> <?= translate('player.directory_entries') ?></span></div>
<?php if ($maxPage>1) playersPagination(); ?>
<div class="table-scroll"><table class="gg-stat-table gg-directory-table"><thead><tr><th <?= $sort==='name'?'aria-sort="ascending" class="leader-active"':'' ?>><a href="<?= h(url(['sort'=>'name','p'=>1])) ?>#rankings"><?= translate('player.name') ?><?= $sort==='name'?' ↑':'' ?></a></th><?php foreach (['wins','points','streak'] as $key): ?><th <?= $sort===$key?'aria-sort="descending" class="leader-active"':'' ?>><a href="<?= h(url(['sort'=>$key,'p'=>1])) ?>#rankings"><?= translate('stats.'.$key) ?><?= $sort===$key?' ↓':'' ?></a></th><?php endforeach; ?><?php foreach(['kills','deaths','skill','play_time'] as $f): ?><th><?= translate('extended.'.$f) ?></th><?php endforeach; ?><th><?= translate('stats.last_saved') ?></th></tr></thead><tbody>
<?php foreach ($players as $p): $name=matchServerName($p['serverip']); $name=preg_replace('/^\([^)]*\)\s*>\s*/','',$name); $name=preg_replace('/\s+vs\s+GunGame::(?:Solo|Team)$/i','',$name); ?>
<tr><td><a class="player" href="<?= h(url(['view'=>'player','player'=>$p['authid'],'server'=>$p['serverip'],'mode'=>$p['mode'],'return_server'=>$server,'return_mode'=>$mode,'return_page'=>$page,'return_limit'=>$limit,'return_view'=>'players','return_sort'=>$sort,'return_q'=>$q])) ?>"><?= gg_player_label($p['name']===$p['authid']?translate('player.pending_name'):$p['name'],$p['authid'],$p['serverip']) ?></a><?php if($p['name']===$p['authid']): ?><small class="sub"><?= h($p['authid']) ?></small><?php endif; ?><small class="sub"><?= h($name) ?> · <?= translate($p['mode']==='unknown'?'web02.unknown_mode':'mode.'.$p['mode']) ?></small><?php $extra=$ggDirectory[json_encode([$p['authid'],$p['serverip']])]??[]; ?></td><?php foreach (['wins','points','streak'] as $key): ?><td class="<?= $sort===$key?'accent':'' ?>"><?= ($p[$key]===null?'–':num($p[$key])) ?></td><?php endforeach; ?><?php foreach(['kills'=>'combat','deaths'=>'combat','skill'=>'skill','play_time'=>'activity'] as $f=>$k): ?><td><?= isset($extra[$k][$f]) && ($k!=='skill'||gg_rated($extra[$k]))?h(gg_value($f,$extra[$k][$f])):'–' ?></td><?php endforeach; ?><td class="muted"><?= ($p['timestamp']===null?'–':dt($p['timestamp'])) ?></td></tr>
<?php endforeach; if (!$players): ?><tr><td colspan="9" class="empty"><?= translate('ranking.empty_filtered') ?></td></tr><?php endif; ?>
</tbody></table></div>
<?php playersPagination(); ?>
</section>
