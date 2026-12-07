<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
$sections=$ggTab==='overview'?['combat','skill','activity']:[$ggTab];
foreach ($sections as $key):
$row=$ggProfile[$key]??[];
require_once __DIR__.'/public_players.php';
// Detailed opponent counters are reconciled per server in the data layer.
if ($ggTab==='overview' && !$row) continue;
if ($key==='skill' && !gg_rated($row)) $row=[];
if ($key==='combat' && isset($row['shots_hit'],$row['shots_measured']) && $row['shots_measured']>0 && $row['shots_hit']<=$row['shots_measured']) $row['accuracy']=100*$row['shots_hit']/$row['shots_measured'];
if ($ggTab==='overview') $row=array_intersect_key($row,array_flip(['kills','deaths','kd_ratio','skill','play_time','matches_played']));
?>
<section class="panel"><div class="section-title"><h2><?= translate('extended.'.$key) ?></h2></div>
<?php if ($key==='combat' && $ggTab==='combat'): ?><p class="muted"><?= h(translate('extended.identity_counts_note')) ?></p><?php endif; ?>
<?php if (!$row): ?><p class="muted"><?= translate('extended.unavailable') ?></p><?php else: ?><?php $groups=$key==='combat' && $ggTab==='combat' ? [ 'combat_main'=>['kills','deaths','kd_ratio','headshots','best_kill_streak','worst_death_streak'], 'combat_opponents'=>['human_kills','human_deaths','bot_kills','bot_deaths'], 'combat_shots'=>['shots_fired','shots_hit','shots_measured','accuracy','hits','damage_dealt','damage_taken'], 'combat_other'=>array_diff(array_keys($row),['kills','deaths','kd_ratio','headshots','best_kill_streak','worst_death_streak','human_kills','human_deaths','bot_kills','bot_deaths','shots_fired','shots_hit','shots_measured','accuracy','hits','damage_dealt','damage_taken']) ] : [''=>array_keys($row)]; foreach($groups as $group=>$fields): if($group!=='') echo '<h3>'.h(translate('extended.'.$group)).'</h3>'; ?><div class="profile-grid"><?php foreach (array_intersect_key($row,array_flip($fields)) as $field=>$value): ?><div><small><?= translate('extended.'.$field) ?></small><strong><?= h(gg_value($field,$value)) ?></strong></div><?php endforeach; ?></div><?php endforeach; endif; ?>
<?php if ($key==='combat' && $ggTab==='combat'): require_once __DIR__.'/charts.php'; $chartRows=[];foreach(['kills','deaths','headshots','knife_kills','grenade_kills'] as $m)if(isset($row[$m]))$chartRows[]=['label'=>strip_tags(gg_stat_label($m)),'count'=>$row[$m]];gg_chart(translate('chart.combat'),$chartRows,'label',['count']); /* FUTURE: enable when SMA hitgroup collection is available.
 require_once __DIR__.'/integration.php'; gg_hitgroup_view($db,$ggSchema,$profile['authid'],$profile['serverip']); */ endif; ?>
<?php if ($key==='skill' && $ggTab==='skill'): $history=$ggProfile['skill_history']??[]; $points=array_values(array_filter($history,static fn($r)=>isset($r['skill_end'])&&is_numeric($r['skill_end']))); ?>
<h3><?= translate('extended.skill_history') ?></h3>
<?php require_once __DIR__.'/charts.php'; gg_chart_period(['view'=>'player','player'=>$profile['authid']??'','server'=>$profile['serverip']??'','tab'=>'skill','lang'=>$GLOBALS['languagePreference']??'en']+array_intersect_key($_GET,array_flip(['return_view','return_server','return_mode','return_page','return_limit','return_sort','return_q','return_rank_metric','return_ep']))); if ($points): gg_chart(translate('extended.skill_history'),gg_chart_sample($points),'history_date',['skill_end','skill_highest','skill_lowest'],true); ?>
<div class="table-scroll"><table class="gg-stat-table"><thead><tr><th><?= translate('extended.date') ?></th><th><?= translate('extended.skill_end') ?></th></tr></thead><tbody><?php foreach (array_reverse($points) as $r): ?><tr><td><?= h($r['history_date']) ?></td><td><?= h(gg_value('skill',$r['skill_end'])) ?></td></tr><?php endforeach; ?></tbody></table></div>
<?php else: ?><p class="muted"><?= translate('extended.unavailable') ?></p><?php endif; endif; ?>
</section><?php endforeach; ?>
