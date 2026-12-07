<?php
/** Server-scoped optional statistics. SPDX-License-Identifier: GPL-2.0-or-later */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg_player_fields(): array { return [
'combat'=>['kills','deaths','suicides','teamkills','knife_kills','grenade_kills','levels_stolen','levels_lost','best_kill_streak','worst_death_streak','teamkills_allowed','teamkills_penalized','human_kills','human_deaths','bot_kills','bot_deaths','headshots','hits','damage_dealt','damage_taken','shots_fired','shots_hit','shots_measured','kd_ratio'],
'skill'=>['skill','skill_highest','skill_lowest','skill_gained','skill_lost','skill_uncertainty','skill_volatility','rated_kills','rated_deaths','skill_updated','model_version'],
'activity'=>['first_seen','last_seen','connections','online_time','play_time','spectator_time','matches_played','matches_completed'],
'skill_history'=>['history_date','skill_start','skill_end','skill_highest','skill_lowest','rated_kills','rated_deaths','play_time']]; }
function gg_player_data(PDO $db,array $schema,string $auth,string $server): array {
    require_once __DIR__.'/public_players.php';
    $out=[];
    foreach (gg_player_fields() as $key=>$wanted) {
        $fields=gg_fields($schema,$key,$wanted);
        if (!$fields || ($key==='skill_history' && !in_array('history_date',$fields,true))) continue;
        try {
            $sql='SELECT '.implode(',',$fields).' FROM '.$schema[$key]['table'].' WHERE authid=? AND serverip=?';
             $args=[$auth,$server];
            if($key==='skill_history' && ($days=gg_chart_days())){$sql.=' AND history_date>=?';$args[]=gmdate('Y-m-d',gg_chart_cutoff($days));}
            if ($key==='skill_history') { $out[$key]=array_reverse(gg_chart_query($db,$sql.' ORDER BY history_date DESC',$args)); } else { $st=$db->prepare($sql.' LIMIT 1'); $st->execute($args); $out[$key]=$st->fetch() ?: []; if($key==='combat' && $out[$key] && ($_GET['tab']??'overview')==='combat') $out[$key]=gg_public_combat_query($db,$schema,$auth,$server,$out[$key]); }
        } catch (PDOException $e) { error_log('GunGame optional player module unavailable: '.$key); }
    }
    return $out;
}
function gg_directory_data(PDO $db,array $schema,array $players): array {
    $out=[]; $pairs=[];
    foreach ($players as $p) $pairs[json_encode([$p['authid'],$p['serverip']])]=[$p['authid'],$p['serverip']];
    if (!$pairs) return [];
    foreach (['combat'=>['kills','deaths'],'skill'=>['skill','rated_kills','rated_deaths'],'activity'=>['play_time']] as $key=>$wanted) {
        $fields=gg_fields($schema,$key,$wanted); if (!$fields) continue;
        try {
            $st=$db->prepare('SELECT authid,serverip,'.implode(',',$fields).' FROM '.$schema[$key]['table'].' WHERE (authid,serverip) IN ('.implode(',',array_fill(0,count($pairs),'(?,?)')).')');
            $st->execute(array_merge(...array_values($pairs)));
            foreach ($st->fetchAll() as $r) $out[json_encode([$r['authid'],$r['serverip']])][$key]=$r;
        } catch (PDOException $e) { error_log('GunGame optional directory module unavailable: '.$key); }
    }
    return $out;
}
function gg_value(string $field,$value): string {
    if ($value===null || $value==='') return '–';
    if (in_array($field,['first_seen','last_seen','skill_updated'],true)) return dt($value);
    if (in_array($field,['online_time','play_time','spectator_time'],true) && (float)$value<60) return num($value).' s';
    if (in_array($field,['online_time','play_time','spectator_time'],true)) return num(floor((float)$value/3600)).' h '.num(floor((float)$value/60)%60).' min';
    if ($field==='model_version') return (string)$value;
    if (in_array($field,['kd_ratio','skill','skill_highest','skill_lowest','skill_gained','skill_lost','skill_uncertainty','skill_volatility','accuracy'],true)) return number_format((float)$value,2,($GLOBALS['lang']??'en')==='de'?',':'.',($GLOBALS['lang']??'en')==='de'?'.':',').($field==='accuracy'?' %':'');
    return num($value);
}
function gg_rated(array $row): bool { return (float)($row['rated_kills']??0)+(float)($row['rated_deaths']??0)>0; }

/** Aggregate only additive counters; ratings remain individual-server metrics. */
function gg_lifetime_fields(string $key,array $fields): array {
 $out=[];foreach($fields as $f){if($f==='kd_ratio')continue;$op=in_array($f,['first_seen'],true)?'MIN':(in_array($f,['last_seen','best_kill_streak','worst_death_streak'],true)?'MAX':'SUM');$out[]=$f==='first_seen'?"MIN(NULLIF(first_seen,0)) AS first_seen":"$op($f) AS $f";}return $out;
}
function gg_lifetime_data(PDO $db,array $schema,string $auth): array {
 $out=[];foreach(['combat','activity'] as $key){$fields=gg_fields($schema,$key,gg_player_fields()[$key]);$expr=gg_lifetime_fields($key,$fields);if(!$expr||!isset($schema[$key]['columns']['authid'],$schema[$key]['columns']['serverip']))continue;
 [$scope,$args]=gg_scope_table($db,$schema[$key]['table']);$st=$db->prepare('SELECT '.implode(',',$expr).' FROM '.$schema[$key]['table'].' WHERE authid=?'.$scope.' HAVING COUNT(*)>0');$st->execute(array_merge([$auth],$args));$r=$st->fetch();if($r){if($key==='combat'&&isset($r['kills'],$r['deaths']))$r['kd_ratio']=$r['deaths']>0?$r['kills']/$r['deaths']:null;if($key==='combat' && ($_GET['tab']??'overview')==='combat') {require_once __DIR__.'/public_players.php';$detail=$db->prepare('SELECT serverip,'.implode(',',$fields).' FROM '.$schema[$key]['table'].' WHERE authid=?'.$scope);$detail->execute(array_merge([$auth],$args));$sums=['human_kills'=>0,'human_deaths'=>0,'bot_kills'=>0,'bot_deaths'=>0];foreach($detail->fetchAll() as $part){$part=gg_public_combat_query($db,$schema,$auth,$part['serverip'],$part);foreach($sums as $f=>$v)$sums[$f]=$v===null||!isset($part[$f])?null:$v+$part[$f];} $r=array_replace($r,$sums); }$out[$key]=$r;}}
 return $out;
}
