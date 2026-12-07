<?php
/**
 * Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
 * SPDX-License-Identifier: GPL-2.0-or-later
 * Read-only leaderboard queries. Rank before applying player search.
 */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
$mode = in_array($_GET['mode'] ?? '', ['solo','team'], true) ? $_GET['mode'] : 'all';
$sort = in_array($_GET['sort'] ?? '', ['wins','points','streak'], true) ? $_GET['sort'] : 'wins';
$limit = $leaderLimit;
$table = $c['tables']['stats'];
require_once __DIR__.'/web02_view.php';
if(is_string($_GET['rank_metric']??null) && isset(gg_rank_metrics()[$_GET['rank_metric']])) { $maxPage=1; return; }
$servers = $db->query("SELECT DISTINCT serverip FROM $table ORDER BY serverip")->fetchAll(PDO::FETCH_COLUMN);
$identity=gg_identity_source($ggSchema,$c['tables']['stats']);
$servers=array_values(array_unique(array_merge($servers,$db->query("SELECT DISTINCT serverip FROM $identity i")->fetchAll(PDO::FETCH_COLUMN)))); sort($servers);
if ($server!=='' && !in_array($server,$servers,true)) $server='!invalid';
// Keep server and mode identities separate, including in the combined view.
$parts=[];
foreach ($mode==='all'?['solo','team']:[$mode] as $m) {
    $suffix=$m==='team'?'_tp':'';
    $name=gg_identity_name($table,$ggSchema);
    $parts[]="SELECT i.authid,$name AS name,i.serverip,i.timestamp,'$m' AS mode,i.wins$suffix AS wins,i.points$suffix AS points,i.streak$suffix AS streak FROM $table i JOIN $table c ON c.authid=i.authid AND c.serverip=i.serverip";
}
[$scope,$params]=gg_game_scope($servers,gg_scope_game(),$server);
// Competition ranking uses the selected metric only; secondary fields stabilize display order.
$source='('.implode(' UNION ALL ',$parts).') AS stats_modes';
$ranked="SELECT stats_modes.*, RANK() OVER (ORDER BY $sort DESC) AS player_rank FROM $source WHERE (wins>0 OR points>0 OR streak>0)$scope";
if (!empty($_GET['history_game']) && $server==='') {
    $eligible="SELECT * FROM $source WHERE (wins>0 OR points>0 OR streak>0)$scope";
    $aggregate="SELECT authid,mode,MAX(CASE WHEN name_rank=1 THEN name END) AS name,MIN(serverip) AS serverip,MAX(timestamp) AS timestamp,SUM(wins) AS wins,SUM(points) AS points,MAX(streak) AS streak FROM (SELECT e.*,ROW_NUMBER() OVER (PARTITION BY authid,mode ORDER BY timestamp DESC,serverip ASC) AS name_rank FROM ($eligible) e) AS eligible GROUP BY authid,mode";
    $latest=gg_wide_name_sql($ggSchema,$servers,'combined.authid','combined.name');
    $ranked="SELECT combined.authid,combined.mode,$latest AS name,combined.serverip,combined.timestamp,combined.wins,combined.points,combined.streak, RANK() OVER (PARTITION BY mode ORDER BY $sort DESC) AS player_rank FROM ($aggregate) AS combined";
}

$search='';
if ($q!=='') {
 $history=''; $hc=$ggSchema['player_names']['columns']??[];
 if(isset($hc['authid'],$hc['serverip'],$hc['game'],$hc['name'])) {
  $ht=$ggSchema['player_names']['table'];
  $wide=true && gg_scope_game()!=='' && $server==='';
  [$hs,$ha]=gg_game_scope($servers,gg_scope_game(),$server,'serverip','hist');
  $gameClause=gg_scope_game()!=='' && ggGameFolder(gg_scope_game())===gg_scope_game()? ' AND hn.game=:histgame':'';
  if($gameClause!=='')$params['histgame']=gg_scope_game();
  $history=" OR EXISTS (SELECT 1 FROM $ht hn WHERE hn.authid=ranked.authid AND hn.name LIKE :histname".($wide?$hs:' AND hn.serverip=ranked.serverip').$gameClause.')';
  if($wide)$params=array_merge($params,$ha);
  $params['histname']='%'.$q.'%';
 }
 $search=' WHERE (name LIKE :name OR authid LIKE :auth'.$history.')'; $params['name']='%'.$q.'%'; $params['auth']='%'.$q.'%';
}
$from=" FROM ($ranked) AS ranked$search";
$st=$db->prepare('SELECT COUNT(*)'.$from); $st->execute($params); $total=(int)$st->fetchColumn();
$maxPage=max(1,(int)ceil($total/$limit)); $page=min($page,$maxPage); $offset=($page-1)*$limit;
$st=$db->prepare("SELECT *$from ORDER BY player_rank,wins DESC,points DESC,streak DESC,name,authid,serverip,mode LIMIT :lim OFFSET :off");
foreach ($params as $k=>$v) $st->bindValue(':'.$k,$v);
$st->bindValue(':lim',$limit,PDO::PARAM_INT); $st->bindValue(':off',$offset,PDO::PARAM_INT); $st->execute(); $players=$st->fetchAll();
