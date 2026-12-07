<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
require_once __DIR__.'/game_assets.php';
require_once __DIR__.'/charts.php';
function gg_identity_source(array $schema,string $classic): string {
    $parts=["SELECT authid,serverip FROM $classic"];
    foreach (['players','combat','activity','skill','weapons','progression','skill_history','season_players','season_awards'] as $k) if (isset($schema[$k]['columns']['authid'],$schema[$k]['columns']['serverip'])) $parts[]='SELECT authid,serverip FROM '.$schema[$k]['table'];
    return '('.implode(' UNION ',$parts).')';
}
function gg_identity_name(string $classic,array $schema): string {
    $parts=["NULLIF(c.name,'')"];
    $cols=$schema['players']['columns']??[];
    $field=isset($cols['name'])?'name':(isset($cols['player_name'])?'player_name':'');
    $gameCondition=isset($cols['game']) && function_exists('gg_scope_game') && gg_scope_game()!=='' && ggGameFolder(gg_scope_game())===gg_scope_game() ? " AND p.game='".gg_scope_game()."'" : '';
    $identityOrder=isset($cols['name_seen'])?'CASE WHEN p.name_seen<1000000000000 THEN p.name_seen*1000000 ELSE p.name_seen END DESC,':(isset($cols['name_updated'])?'p.name_updated DESC,':(isset($cols['last_seen'])?'p.last_seen DESC,':''));
    if($field!=='' && isset($cols['authid'],$cols['serverip'])) array_unshift($parts,"(SELECT NULLIF(p.$field,'') FROM {$schema['players']['table']} p WHERE p.authid=i.authid AND p.serverip=i.serverip AND p.$field<>''$gameCondition ORDER BY {$identityOrder}p.$field LIMIT 1)");
    foreach (['season_players','season_awards'] as $k) if (isset($schema[$k]['columns']['authid'],$schema[$k]['columns']['serverip'],$schema[$k]['columns']['player_name'],$schema[$k]['columns']['season'])) $parts[]="(SELECT NULLIF(n.player_name,'') FROM {$schema[$k]['table']} n WHERE n.authid=i.authid AND n.serverip=i.serverip ORDER BY n.season DESC,n.player_name LIMIT 1)";
    return 'COALESCE('.implode(',',$parts).',i.authid)';
}
/** Latest identity name across the selected, unambiguous game servers. */
function gg_wide_name_sql(array $schema,array $servers,string $authExpr,string $fallback): string {
 $e=$schema['players']??[];$cols=$e['columns']??[];$game=gg_scope_game();
 if(!isset($cols['name'],$cols['name_seen'],$cols['authid'],$cols['serverip'],$cols['game'],$cols['last_seen'])||$game===''||ggGameFolder($game)!==$game)return $fallback;
 // Server IDs are obtained from SQL, encoded as hex literals to avoid interpolation of raw text.
 $ids=[];foreach($servers as $id)if($id!==''&&ggAssetServerGame($id)===$game)$ids[]='0x'.bin2hex($id);
 if(!$ids)return $fallback;
 return "COALESCE((SELECT p.name FROM {$e['table']} p WHERE p.authid=$authExpr AND p.game='$game' AND p.serverip IN (".implode(',',$ids).") AND p.name<>'' ORDER BY CASE WHEN p.name_seen<1000000000000 THEN p.name_seen*1000000 ELSE p.name_seen END DESC,p.last_seen DESC,p.serverip LIMIT 1),$fallback)";
}
function gg02_rows(PDO $db,array $schema,string $key,array $fields,array $filters=[],string $order='',int $limit=100): ?array {
    $cols=$schema[$key]['columns']??[];
    if (!$cols || array_diff(array_keys($filters),array_keys($cols))) return null;
    $fields=array_values(array_intersect(array_unique(array_merge(['serverip'],$fields)),array_keys($cols))); if (!$fields) return null;
    $where=[]; $params=[]; foreach ($filters as $k=>$v) { $where[]="$k=?"; $params[]=$v; }
    if(gg_scope_game()!=='' && isset($cols['serverip'])) { [$gs,$ga]=gg_scope_table($db,$schema[$key]['table'],(string)($filters['serverip']??$GLOBALS['server']??'')); if($gs!==''){$where[]=substr($gs,5);$params=array_merge($params,$ga);} }
    $order=in_array($order,$fields,true)?" ORDER BY $order DESC":'';
    $st=$db->prepare('SELECT '.implode(',',$fields).' FROM '.$schema[$key]['table'].($where?' WHERE '.implode(' AND ',$where):'').$order.' LIMIT '.max(1,min(500,$limit)));
    $st->execute($params); return $st->fetchAll();
}
function gg02_specs(): array {return [
'weapons'=>['weapon_id','kills','deaths','killed_by','headshots','shots','hits','shots_hit','shots_measured','damage_dealt','damage_taken','time_used'],
'weapon_rating'=>['weapon_id','rating_initial','rating_current','rating_highest','rating_lowest','uncertainty','rated_events','last_update','model_version'],
'weapon_matchups'=>['weapon_id','opponent_weapon_id','wins','losses','rated_events','expected_wins'],
'progression'=>['weapon_id','level','required_progress','weapon_order_id','ruleset_id','achieved_progress','level_attempts','level_completions','level_kills','level_deaths','level_time','levels_stolen','levels_lost'],
'match_history'=>['match_id','played_map','mode','end_reason','winner_authid','loser_authid','winning_team','duration_seconds','ended_at'],
'season_players'=>['season','authid','player_name','wins','points','wins_tp','points_tp','kills','deaths','headshots','play_time','skill','rating'],
'seasons'=>['season','status','started_at','closed_at'],
'season_awards'=>['season','match_id','authid','player_name','wins','points','kills','deaths','headshots','play_time','recorded_at']];}
function gg02_weapon($id,string $game=""): string {if(!in_array(ggGameFolder($game),["","cstrike","czero"],true))return "#".$id;return [1=>'P228',3=>'Scout',4=>'HE Grenade',5=>'XM1014',6=>'C4',7=>'MAC-10',8=>'AUG',9=>'Smoke Grenade',10=>'Elite',11=>'Five-Seven',12=>'UMP45',13=>'SG550',14=>'Galil',15=>'FAMAS',16=>'USP',17=>'Glock',18=>'AWP',19=>'MP5',20=>'M249',21=>'M3',22=>'M4A1',23=>'TMP',24=>'G3SG1',25=>'Flashbang',26=>'Desert Eagle',27=>'SG552',28=>'AK-47',29=>'Knife',30=>'P90'][(int)$id]??('#'.$id);}
function gg_stat_duration($v): string {
    if (!is_numeric($v) || $v < 0) return '–';
    $n=(int)$v; return sprintf('%d:%02d:%02d',intdiv($n,3600),intdiv($n%3600,60),$n%60);
}
function gg_stat_value(string $f,$v): string {
    if ($v===null || $v==='') return '–';
    if (in_array($f,['time_used','level_time','duration_seconds','play_time','uptime_sec'],true)) return gg_stat_duration($v);
    if (in_array($f,['ended_at','recorded_at','last_update','started_at','closed_at','updated_at'],true)) return dt($v);
    if (is_numeric($v) && !in_array($f,['authid','match_id','weapon_order_id','ruleset_id','model_version','serverip','player_name','winner_authid','loser_authid','season','mode','end_reason','winning_team'],true)) {
        if (preg_match('/^-?\d+$/D',(string)$v)) return preg_replace('/\B(?=(\d{3})+(?!\d))/',($GLOBALS['lang']??'en')==='de'?'.':',',(string)$v);
        return number_format((float)$v, str_contains((string)$v,'.')?2:0,($GLOBALS['lang']??'en')==='de'?',':'.',($GLOBALS['lang']??'en')==='de'?'.':',');
    }
    return (string)$v;
}
function gg_stat_label(string $f,string $prefix='field.'): string {
    $key=$prefix.$f; $label=translate($key); return $label===$key?h(str_replace('_',' ',$f)):$label;
}
function gg_stat_server(string $s): string {
    $name=$s===''&&gg_scope_game()!==''?gg_game_label(gg_scope_game()):(function_exists('matchServerName')?matchServerName($s):$s);
    return '<span title="'.h($s).'">'.h($name).'</span>';
}
function gg_stat_cell(string $f,$v,array $r): string {
    if ($f==='player_name' && isset($r['authid'],$r['serverip'])) {
        $name=($v===null||$v===''||$v===$r['authid'])?translate('player.pending_name'):h($v);
        return '<a class="player" href="'.h(portal_url(['view'=>'player','player'=>$r['authid'],'server'=>$r['serverip'],'history_game'=>gg_scope_game(),'lang'=>$GLOBALS['languagePreference']??'auto','return_view'=>in_array($GLOBALS['route']??'',['leaderboard','top10'],true)?$GLOBALS['route']:'players','return_server'=>$GLOBALS['server']??'','return_mode'=>$GLOBALS['mode']??'all','return_page'=>$GLOBALS['page']??1,'return_limit'=>$GLOBALS['leaderLimit']??25,'return_sort'=>$GLOBALS['sort']??'','return_q'=>$GLOBALS['q']??'','return_rank_metric'=>$_GET['rank_metric']??'classic','return_ep'=>$_GET['ep']??1,'return_month'=>$_GET['month']??''])).'">'.gg_country_flag(gg_player_country((string)$r['authid'],(string)$r['serverip'])).$name.'</a><small class="sub">'.h($r['authid']).'</small>';
    }
    if($f==='accuracy')return $v===null?'–':h(number_format((float)$v,1,($GLOBALS['lang']??'en')==='de'?',':'.','')).'%';
    if ($v===null || $v==='') return '–';
    $server=(string)($r['serverip']??$GLOBALS['server']??''); $game=gg_scope_game()?:ggAssetServerGame($server);
    if (in_array($f,['weapon_id','opponent_weapon_id'],true)) {
        $image=ggWeaponImage($game,(int)$v);
        return '<span class="gg-stat-weapon">'.($image!==''?'<img class="gg-weapon-image" src="'.h(asset_url($image)).'" alt="" loading="lazy">':'').'<span>'.h(gg02_weapon($v,$game)).'</span></span>';
    }
    if($f==='status' && $v==='open')return h(translate('season.open'));
    if($f==='mode' && in_array((string)$v,['0','1'],true))return h(translate((string)$v==='0'?'mode.solo':'mode.team'));
    if($f==='end_reason' && $v==='NORMAL_WIN')return h(translate('history.normal_win'));
    if($f==='winning_team' && (string)($r['mode']??'')==='0')return '–';
    if($f==='match_id' && str_starts_with((string)$v,'disconnect-'))return h(translate('season.disconnect')).'<small class="sub">'.h($v).'</small>';
    if(in_array($f,['winner_authid','loser_authid'],true) && gg_public_steamid((string)$v)){global $db,$ggSchema;static $names=[];$k=$server.'|'.$v;if(!array_key_exists($k,$names))$names[$k]=gg_latest_identity_name($db,$ggSchema,(string)$v,$server);return '<a href="'.h(portal_url(['view'=>'player','player'=>$v,'server'=>$server])).'">'.gg_player_label($names[$k]??$v,(string)$v,$server).'</a>';}
    if ($f==='serverip') return gg_stat_server((string)$v);
    if ($f==='played_map') return '<span class="gg-stat-map"><img class="gg-history-map" src="'.h(asset_url(ggMapImage($game,(string)$v))).'" width="240" height="140" alt="" loading="lazy">'.h($v).'</span>';
    if ($f==='authid' && isset($r['serverip'])) return '<a href="'.h(portal_url(['view'=>'player','player'=>$v,'server'=>$r['serverip'],'lang'=>$GLOBALS['languagePreference']??'auto'])).'">'.h($v).'</a>';
    if ($f==='player_name' && $v===($r['authid']??null)) return translate('player.pending_name');
    return h(gg_stat_value($f,$v));
}
function gg_weapon_accuracy(array $r): ?float {
 $hit=$r['shots_hit']??null;$measured=$r['shots_measured']??null;
 if(!is_numeric($hit)||!is_numeric($measured)||$measured<=0||$hit<0||$hit>$measured)return null;
 return 100*(float)$hit/(float)$measured;
}
function gg_progress_label(array $rows): string {
    usort($rows,fn($a,$b)=>[$a['level'],$a['weapon_id']]<=>[$b['level'],$b['weapon_id']]);
    $game=gg_scope_game()?:ggAssetServerGame((string)($rows[0]['serverip']??''));
    $levels=[];$requirements=[];foreach($rows as $r){$levels[(int)$r['level']]=gg02_weapon($r['weapon_id'],$game);if(isset($r['required_progress']))$requirements[]=(int)$r['required_progress'];}
    $names=array_slice(array_values($levels),0,3);$label=implode(' → ',$names).(count($levels)>3?' …':'');
    $label.=' · '.count($levels).' '.translate('progress.levels');
    if($requirements)$label.=' · '.translate('progress.required').' '.min($requirements).(min($requirements)!==max($requirements)?'–'.max($requirements):'');
    return $label;
}
function gg02_table(string $key,?array $rows,?string $title=null): void {
    echo '<section class="panel"><h2>'.($title??translate('web02.'.$key)).'</h2>';
    if ($rows===null || !$rows) {echo '<p class="muted">'.translate($rows===null?'web02.missing':'web02.empty').'</p></section>';return;}
    if($key==='weapons'){foreach($rows as &$r){$r['accuracy']=gg_weapon_accuracy($r);}unset($r);$sort=$_GET['weapon_sort']??'kills';if(!is_string($sort)||!in_array($sort,['kills','deaths','headshots','accuracy','time_used'],true))$sort='kills';usort($rows,fn($a,$b)=>($b[$sort]??-1)<=>($a[$sort]??-1));echo '<nav class="gg-tabs">';foreach(['kills','deaths','headshots','accuracy','time_used'] as $m)echo '<a class="detail-button" '.($sort===$m?'aria-current="page" ':'').'href="'.h(portal_url(array_merge($_GET,['view'=>$GLOBALS['route'],'weapon_sort'=>$m]))).'">'.gg_stat_label($m).'</a>';echo '</nav>';}
    if($key==='progression'){
        $groups=[];foreach($rows as $r){$id=($r['serverip']??'').'|'.($r['weapon_order_id']??'').'|'.($r['ruleset_id']??'');$groups[hash('sha256',$id)][]=$r;}
        $selected=$_GET['progress_group']??'';if(!is_string($selected)||!isset($groups[$selected]))$selected=array_key_first($groups);
        $labels=[];foreach($groups as $id=>&$g){usort($g,fn($a,$b)=>[$a['level'],$a['weapon_id']]<=>[$b['level'],$b['weapon_id']]);$labels[$id]=gg_progress_label($g);}unset($g);
        $counts=array_count_values($labels);$seen=[];
        echo '<div class="gg-tabs"><label for="gg-progress-select">'.h(translate('progress.select')).'</label><select id="gg-progress-select" onchange="if(this.value) window.location.assign(this.value)">';
        foreach($groups as $id=>$g){$label=$labels[$id];if($counts[$label]>1){$seen[$label]=($seen[$label]??0)+1;$label.=' · '.translate('progress.variant').' '.$seen[$label];}echo '<option value="'.h(portal_url(array_merge($_GET,['view'=>'player','progress_group'=>$id]))).'"'.($id===$selected?' selected':'').'>'.h($label).'</option>';}
        echo '</select></div><p class="muted">'.h(translate('progress.observed')).'</p>';
        $rows=$groups[$selected];
        echo '<details class="gg-stat-details"><summary>'.h(translate('stat.details')).'</summary><p>'.h(($rows[0]['weapon_order_id']??'').' / '.($rows[0]['ruleset_id']??'')).'</p></details>';
    }
    if($key==='season_players')echo '<p class="muted">'.h(translate('season.raw_note')).'</p>';
    gg_weapon_charts($key,$rows);
    $fields=array_keys($rows[0]);
    $details=['weapon_order_id','ruleset_id','model_version'];
    if ($key==='weapons') $details=array_merge($details,['killed_by','shots_hit','shots_measured','damage_dealt','damage_taken']);
    $servers=array_unique(array_column($rows,'serverip'));
    if (count($servers)===1) {echo '<p class="muted">'.gg_stat_label('serverip').': '.gg_stat_server((string)reset($servers)).'</p>'; $fields=array_values(array_diff($fields,['serverip']));}
    if(in_array('player_name',$fields,true)&&in_array('authid',$fields,true))$fields=array_values(array_diff($fields,['authid']));
    $extra=array_values(array_intersect($fields,$details)); $fields=array_values(array_diff($fields,$extra));
    echo '<div class="table-scroll gg-stat-scroll" tabindex="0" role="region" aria-label="'.translate('web02.'.$key).'"><table class="gg-stat-table"><thead><tr>';
    foreach($fields as $f) echo '<th scope="col">'.gg_stat_label($f).'</th>';
    if($extra) echo '<th scope="col">'.translate('stat.details').'</th>';
    echo '</tr></thead><tbody>';
    foreach($rows as $r){echo '<tr>';foreach($fields as $f) echo '<td>'.gg_stat_cell($f,$r[$f]??null,$r).'</td>';
        if($extra){echo '<td><details class="gg-stat-details"><summary>'.translate('stat.details').'</summary><dl>';foreach($extra as $f) echo '<dt>'.gg_stat_label($f).'</dt><dd>'.gg_stat_cell($f,$r[$f]??null,$r).'</dd>';echo '</dl></details></td>';}echo '</tr>';}
    echo '</tbody></table></div></section>';
}
