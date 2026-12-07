<?php
/** Read-only integration helpers. SPDX-License-Identifier: GPL-2.0-or-later */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg_game_server_picker(PDO $db,array $schema,string $classic,string $route,string $selected): void {
 $tables=[$classic];foreach(array_intersect_key($schema,array_flip(['players','combat','skill','activity','weapons','weapon_rating','weapon_matchups','progression','match_history','health_live','health_history','seasons','season_players','season_awards'])) as $entry)if(isset($entry['columns']['serverip']))$tables[]=$entry['table'];
 $servers=[];foreach(array_unique($tables) as $table){try{foreach($db->query("SELECT DISTINCT serverip FROM $table")->fetchAll(PDO::FETCH_COLUMN) as $s)if(is_string($s)&&$s!=='')$servers[$s]=true;}catch(PDOException $e){error_log('GunGame server picker discovery failed');}}
 if(!$servers)return;$groups=[];foreach(array_keys($servers) as $s)$groups[ggAssetServerGame($s)][]=$s;ksort($groups);
 echo '<form class="panel gg-scope-picker" method="get" action="'.h(portal_path('index.php')).'">';
 foreach(portal_clean(array_merge($_GET,['view'=>$route])) as $k=>$v)if(!in_array($k,['server','p','ep','hp','mid','ms','history_game'],true))echo '<input type="hidden" name="'.h($k).'" value="'.h($v).'">';
 if(in_array($route,['overview','players','leaderboard','top10','matches','weapons','monitoring'],true)){echo '<label>'.translate('scope.game').'<select name="history_game" data-scope-game><option value="">'.translate('scope.all_games').'</option>';foreach($groups as $game=>$list)if($game!=='')echo '<option value="'.h($game).'"'.(($game===($_GET['history_game']??''))?' selected':'').'>'.h(gg_game_label($game)).'</option>';echo '</select></label>';}else if(!empty($_GET['history_game']))echo '<input type="hidden" name="history_game" value="'.h($_GET['history_game']).'">';
 echo '<label>'.translate('filter.server').'<select name="server" data-scope-server><option value="">'.translate('filter.all_servers').'</option>';
 foreach($groups as $game=>$list){sort($list);echo '<optgroup label="'.h(gg_game_label($game)).'">';foreach($list as $s)echo '<option data-game="'.h($game).'" value="'.h($s).'"'.($s===$selected?' selected':'').'>'.h($s).'</option>';echo '</optgroup>';}
 echo '</select></label><button type="submit">'.translate('filter.apply').'</button><p class="muted">'.translate('scope.note').'</p></form>';
 if($route==='overview'){ $game=$_GET['history_game']??'';if(is_string($game)&&$selected===''){gg_game_history($db,$schema,$groups,$game);gg_game_lifetime($db,$classic,$groups,$game);}}

}
function gg_hitgroup_view(PDO $db,array $schema,string $auth,string $server): void {
 $entry=$schema['hitgroups']??[];$fields=['authid','serverip','weapon_id','hitgroup','hits_dealt','hits_received','damage_dealt','damage_received'];
 if(array_diff($fields,array_keys($entry['columns']??[]))){gg_hitgroup_placeholder();return;}
 [$hs,$ha]=gg_scope_table($db,$entry['table'],$server);try{$rows=gg_chart_query($db,'SELECT hitgroup,SUM(hits_dealt) AS hits_dealt,SUM(hits_received) AS hits_received,SUM(damage_dealt) AS damage_dealt,SUM(damage_received) AS damage_received FROM '.$entry['table'].' WHERE authid=?'.$hs.' GROUP BY hitgroup ORDER BY hitgroup',array_merge([$auth],$ha));}catch(PDOException $e){gg_hitgroup_placeholder();return;}
 if(!$rows){gg_hitgroup_placeholder();return;}
 gg_hitgroup_heatmap($rows,'hits_dealt'); gg_hitgroup_heatmap($rows,'hits_received');
 foreach($rows as &$r)$r['region']=translate('hitgroup.'.(int)$r['hitgroup']);unset($r);
 gg_chart(translate('scope.hitgroups'),$rows,'region',['hits_dealt','hits_received']);
 echo '<div class="table-scroll"><table class="gg-stat-table"><thead><tr><th>'.translate('scope.region').'</th>';foreach(array_slice($fields,4) as $f)echo '<th>'.gg_stat_label($f).'</th>';echo '</tr></thead><tbody>';foreach($rows as $r){echo '<tr><td>'.h($r['region']).'</td>';foreach(array_slice($fields,4) as $f)echo '<td>'.h(gg_stat_value($f,$r[$f])).'</td>';echo '</tr>';}echo '</tbody></table></div>';
}

/** Missing regions remain neutral; percentages include generic and shield hits. */
function gg_hitgroup_heatmap(array $rows,string $metric): void {
 if(!in_array($metric,['hits_dealt','hits_received'],true))return;
 $counts=[];foreach($rows as $r)if(isset($r['hitgroup'],$r[$metric])&&is_numeric($r[$metric])&&$r[$metric]>=0)$counts[(int)$r['hitgroup']]=(float)$r[$metric];
 $total=array_sum($counts);
 $paths=[1=>'M110 6 A22 26 0 1 1 109.9 6 Z',2=>'M85 62 H135 L145 125 H75 Z',3=>'M75 128 H145 L138 170 H82 Z',5=>'M81 64 L63 70 L39 155 L55 160 L80 101 Z',4=>'M139 64 L157 70 L181 155 L165 160 L140 101 Z',7=>'M82 173 H108 L104 281 H80 Z',6=>'M112 173 H138 L140 281 H116 Z'];
 echo '<figure class="gg-plot gg-body-preview"><figcaption>'.gg_stat_label($metric).'</figcaption><svg viewBox="0 0 220 300" role="img" aria-label="'.h(strip_tags(gg_stat_label($metric))).'">';
 foreach($paths as $id=>$path){$v=$counts[$id]??null;$pct=$v!==null&&$total>0?100*$v/$total:null;$color=$pct===null?'#526575':($pct>=30?'#e16e32':($pct>=15?'#d99b48':($pct>0?'#a68a62':'#344556')));$label=translate('hitgroup.'.$id).' · '.($v===null?'–':gg_stat_value($metric,$v)).($pct===null?'':' ('.number_format($pct,1).'%)');echo '<path d="'.$path.'" fill="'.$color.'" stroke="#9aabb8" stroke-width="2"><title>'.h($label).'</title></path>';}
 echo '</svg><p class="muted">'.translate('scope.heat_note').'</p></figure>';
}

/** Compare retained history across known servers of a selected game. */
function gg_game_history(PDO $db,array $schema,array $groups,string $game): void {
 if(!isset($groups[$game])||$game==='')return;
 $entry=$schema['match_history']??[];if(array_diff(['serverip','ended_at','mode'],array_keys($entry['columns']??[])))return;
 $ids=array_values($groups[$game]);$marks=implode(',',array_fill(0,count($ids),'?'));
 $sql='SELECT serverip,mode,COUNT(*) AS match_count,MIN(ended_at) AS first_match,MAX(ended_at) AS last_match FROM '.$entry['table']." WHERE serverip IN ($marks) GROUP BY serverip,mode ORDER BY serverip,mode";
 try{$rows=gg_chart_query($db,$sql,$ids);echo '<section class="panel"><h2>'.h(gg_game_label($game)).' · '.translate('chart.retained').'</h2><p class="muted">'.translate('chart.retained_note').'</p>';if(!$rows)echo '<p>'.translate('web02.empty').'</p>';else{echo '<div class="table-scroll"><table class="gg-stat-table"><thead><tr>';foreach(['serverip','mode','match_count','first_match','last_match'] as $f)echo '<th>'.gg_stat_label($f).'</th>';echo '</tr></thead><tbody>';foreach($rows as $r){echo '<tr><td>'.h($r['serverip']).'</td><td>'.h($r['mode']==0?'Solo':($r['mode']==1?'Teamplay':$r['mode'])).'</td><td>'.h(num($r['match_count'])).'</td><td>'.h(dt($r['first_match'])).'</td><td>'.h(dt($r['last_match'])).'</td></tr>';}echo '</tbody></table></div>';}echo '</section>';}catch(PDOException $e){error_log('GunGame game history query failed');}
}

/** Lifetime counters by server, not a deduplicated player count or a rating sum. */
function gg_game_lifetime(PDO $db,string $table,array $groups,string $game): void {
 if($game===''||empty($groups[$game]))return;
 $ids=array_values($groups[$game]);$marks=implode(',',array_fill(0,count($ids),'?'));
 try{$rows=gg_chart_query($db,"SELECT serverip,COUNT(DISTINCT authid) AS player_count,SUM(wins) AS wins,SUM(points) AS points,SUM(wins_tp) AS wins_tp,SUM(points_tp) AS points_tp FROM $table WHERE serverip IN ($marks) GROUP BY serverip ORDER BY serverip",$ids);
 echo '<section class="panel"><h2>'.h(gg_game_label($game)).' · '.translate('scope.lifetime').'</h2><p class="muted">'.translate('scope.lifetime_note').'</p><div class="table-scroll"><table class="gg-stat-table"><thead><tr>';foreach(['serverip','player_count','wins','points','wins_tp','points_tp'] as $f)echo '<th>'.gg_stat_label($f).'</th>';echo '</tr></thead><tbody>';foreach($rows as $r){echo '<tr><td>'.h($r['serverip']).'</td>';foreach(['player_count','wins','points','wins_tp','points_tp'] as $f)echo '<td>'.h($r[$f]===null?'–':num($r[$f])).'</td>';echo '</tr>';}echo '</tbody></table></div></section>';
 }catch(PDOException $e){error_log('GunGame lifetime summary unavailable');}
}
