<?php
/**
 * Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
 * SPDX-License-Identifier: GPL-2.0-or-later
 * Leaderboard filters, ranked results and pagination.
 */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
require_once __DIR__.'/../includes/match_display.php';
function leaderboardPagination(): void {
    global $page,$maxPage;
    ?> <nav class="leader-pagination" aria-label="<?= translate('pagination.page') ?>">
    <?php if ($page>1): ?><a class="detail-button" href="<?= h(url(['p'=>$page-1])) ?>#rankings"><?= translate('pagination.previous') ?></a><?php endif; ?>
    <span><?= translate('pagination.page') ?> <?= num($page) ?> / <?= num($maxPage) ?></span>
    <?php if ($page<$maxPage): ?><a class="detail-button" href="<?= h(url(['p'=>$page+1])) ?>#rankings"><?= translate('pagination.next') ?></a><?php endif; ?></nav><?php
}
require_once __DIR__.'/../includes/web02_view.php';
$rankMetric=gg_rank_tabs();
?>
<form class="filters history-filters leader-filters" method="get" data-route="leaderboard" action="<?= h(portal_path('index.php')) ?>">
<input type="hidden" name="view" value="leaderboard"><?php if ($languagePreference !== 'auto'): ?><input type="hidden" name="lang" value="<?= h($languagePreference) ?>"><?php endif; ?>
<input type="hidden" name="rank_metric" value="<?= h($rankMetric) ?>">
<input type="hidden" name="server" value="<?= h($server) ?>">
<label><?= translate('filter.mode') ?><select name="mode"><?php foreach (['all','solo','team'] as $m): ?><option value="<?= $m ?>" <?= $mode===$m?'selected':'' ?>><?= translate($m==='all'?'history.all_modes':'mode.'.$m) ?></option><?php endforeach; ?></select></label>
<?php if($rankMetric==='classic'): ?><label><?= translate('filter.sort') ?><select name="sort"><?php foreach (['wins','points','streak'] as $key): ?><option value="<?= $key ?>" <?= $sort===$key?'selected':'' ?>><?= translate('stats.'.$key) ?></option><?php endforeach; ?></select></label><?php endif; ?>
<label><?= translate('filter.search') ?><input name="q" value="<?= h($q) ?>" placeholder="<?= translate('filter.placeholder') ?>"></label>
<label><?= translate('ranking.per_page') ?><select name="per_page"><?php foreach ([25,50,100] as $n): ?><option value="<?= $n ?>" <?= $limit===$n?'selected':'' ?>><?= $n ?></option><?php endforeach; ?></select></label>
<div class="leader-actions"><a class="detail-button" href="<?= h(url(['server'=>$server,'mode'=>'all','sort'=>'wins','q'=>null,'p'=>1,'per_page'=>25,'ep'=>1])) ?>"><?= translate('history.reset') ?></a><button type="submit"><?= translate('history.find') ?></button></div>
<?php if (!empty($_GET['history_game'])): ?><input type="hidden" name="history_game" value="<?= h($_GET['history_game']) ?>"><?php endif; ?>
</form>
<?php if (!empty($_GET['history_game']) && $server===''): ?><p class="muted"><?= translate('scope.aggregate_note') ?></p><?php endif; ?>
<?php if($rankMetric==='classic'): ?>
<section class="panel leader-panel" id="rankings">
<div class="section-title"><h2><?= translate('ranking.title') ?> <span class="muted">· <?= translate($mode==='all'?'history.all_modes':'mode.'.$mode) ?></span></h2><span class="muted"><?= num($total) ?> <?= translate('ranking.results') ?></span></div>
<?php if ($maxPage>1) leaderboardPagination(); ?>
<div class="table-scroll"><table class="leader-table"><thead><tr><th><?= translate('ranking.rank') ?></th><th><?= translate('player.name') ?></th><?php foreach (['wins','points','streak'] as $key): ?><th <?= $sort===$key?'aria-sort="descending" class="leader-active"':'' ?>><a href="<?= h(url(['sort'=>$key,'p'=>1])) ?>#rankings"><?= translate('stats.'.$key) ?><?= $sort===$key?' ↓':'' ?></a></th><?php endforeach; ?><th><?= translate('stats.last_saved') ?></th></tr></thead><tbody>
<?php foreach ($players as $p): $rank=(int)$p['player_rank']; $name=matchServerName($p['serverip']); $name=preg_replace('/^\([^)]*\)\s*>\s*/','',$name); $name=preg_replace('/\s+vs\s+GunGame::(?:Solo|Team)$/i','',$name); ?>
<tr><td><span class="rank leader-rank-<?= min(4,$rank) ?>">#<?= num($rank) ?></span></td><td><a class="player" href="<?= h(url(['view'=>'player','player'=>$p['authid'],'server'=>(gg_scope_game()!==''&&$server===''?'':$p['serverip']),'mode'=>$p['mode'],'return_server'=>$server,'return_mode'=>$mode,'return_page'=>$page,'return_limit'=>$limit,'return_view'=>'leaderboard','return_sort'=>$sort,'return_q'=>$q])) ?>"><?= gg_player_label($p['name'],$p['authid'],$p['serverip']) ?></a><small class="sub"><?= h($name) ?> · <?= translate('mode.'.$p['mode']) ?></small></td><?php foreach (['wins','points','streak'] as $key): ?><td class="<?= $sort===$key?'accent':'' ?>"><?= num($p[$key]) ?></td><?php endforeach; ?><td class="muted"><?= dt($p['timestamp']) ?></td></tr>
<?php endforeach; if (!$players): ?><tr><td colspan="6" class="empty"><?= translate('ranking.empty_filtered') ?></td></tr><?php endif; ?>
</tbody></table></div>
<p class="muted leader-scope"><?= translate('ranking.scope_new') ?></p><?php leaderboardPagination(); ?>
</section>

<?php else: gg02_rank(gg_rank_metrics()[$rankMetric],$rankMetric); endif; ?>
