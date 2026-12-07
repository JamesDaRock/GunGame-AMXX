<?php
/**
 * Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
 * SPDX-License-Identifier: GPL-2.0-or-later
 * Read-only player directory queries.
 */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
$mode = in_array($_GET['mode'] ?? '', ['solo','team'], true) ? $_GET['mode'] : 'all';
$sort = in_array($_GET['sort'] ?? '', ['name','wins','points','streak'], true) ? $_GET['sort'] : 'name';
$limit = $leaderLimit;
$table = $c['tables']['stats'];
$identity=gg_identity_source($ggSchema,$table);
$servers = $db->query("SELECT DISTINCT serverip FROM $identity i ORDER BY serverip")->fetchAll(PDO::FETCH_COLUMN);
if ($server!=='' && !in_array($server,$servers,true)) $server='!invalid';
// Keep server and mode identities separate, including in the combined view.
$parts=[];
$name=gg_identity_name($table,$ggSchema);
foreach ($mode==='all'?['solo','team']:[$mode] as $m) {
    $suffix=$m==='team'?'_tp':'';
    $parts[]="SELECT i.authid,$name AS name,i.serverip,c.timestamp,'$m' AS mode,i.wins$suffix AS wins,i.points$suffix AS points,i.streak$suffix AS streak FROM $table i JOIN $table c ON c.authid=i.authid AND c.serverip=i.serverip";
}
if ($mode==='all') {
    $name=gg_identity_name($table,$ggSchema);
    $parts[]="SELECT i.authid,$name AS name,i.serverip,c.timestamp,'unknown' AS mode,NULL AS wins,NULL AS points,NULL AS streak FROM $identity i LEFT JOIN $table c ON c.authid=i.authid AND c.serverip=i.serverip WHERE c.authid IS NULL OR (COALESCE(c.wins,0)<=0 AND COALESCE(c.points,0)<=0 AND COALESCE(c.streak,0)<=0 AND COALESCE(c.wins_tp,0)<=0 AND COALESCE(c.points_tp,0)<=0 AND COALESCE(c.streak_tp,0)<=0)";
}
[$scope,$params]=gg_game_scope($servers,gg_scope_game(),$server);
// Normalize mode-specific columns for filtering and sorting.
$source='('.implode(' UNION ALL ',$parts).') AS stats_modes';
$ranked="SELECT stats_modes.* FROM $source WHERE (wins>0 OR points>0 OR streak>0 OR mode='unknown')$scope";
// The directory uses the same mode eligibility as the leaderboard.
$search='';
if ($q!=='') {
 $history=''; $hc=$ggSchema['player_names']['columns']??[];
 if(isset($hc['authid'],$hc['serverip'],$hc['game'],$hc['name'])) {
  $ht=$ggSchema['player_names']['table'];
  $gameClause=gg_scope_game()!=='' && ggGameFolder(gg_scope_game())===gg_scope_game()? ' AND hn.game=:histgame':'';
  if($gameClause!=='')$params['histgame']=gg_scope_game();
  $history=" OR EXISTS (SELECT 1 FROM $ht hn WHERE hn.authid=ranked.authid AND hn.name LIKE :histname".' AND hn.serverip=ranked.serverip'.$gameClause.')';
  $params['histname']='%'.$q.'%';
 }
 $search=' WHERE (name LIKE :name OR authid LIKE :auth'.$history.')'; $params['name']='%'.$q.'%'; $params['auth']='%'.$q.'%';
}
$from=" FROM ($ranked) AS ranked$search";
$st=$db->prepare('SELECT COUNT(*)'.$from); $st->execute($params); $total=(int)$st->fetchColumn();
$maxPage=max(1,(int)ceil($total/$limit)); $page=min($page,$maxPage); $offset=($page-1)*$limit;
$order = $sort === 'name' ? 'name ASC' : "$sort DESC, name ASC";
$st=$db->prepare("SELECT *$from ORDER BY $order,authid,serverip,mode LIMIT :lim OFFSET :off");
foreach ($params as $k=>$v) $st->bindValue(':'.$k,$v);
$st->bindValue(':lim',$limit,PDO::PARAM_INT); $st->bindValue(':off',$offset,PDO::PARAM_INT); $st->execute(); $players=$st->fetchAll();
$ggDirectory=gg_directory_data($db,$ggSchema,$players);
