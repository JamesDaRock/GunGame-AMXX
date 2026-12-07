<?php
/** Public presentation only; never modify stored identity or telemetry. */
function gg_public_steamid(string $auth): bool {
    return preg_match('/^STEAM_[0-5]:[01]:[0-9]+$/D', $auth) === 1
        || preg_match('/^\[U:1:[0-9]+\]$/D', $auth) === 1
        || preg_match('/^7656119[0-9]{10}$/D', $auth) === 1;
}
/** Only the literal engine BOT identity is classified as a bot. */
function gg_public_identity(string $auth): ?bool {
    if (gg_public_steamid($auth)) return false;
    return strtoupper(trim($auth)) === 'BOT' ? true : null;
}
/** Aggregates have no participant IDs. Zero raw bots proves zero public bots;
 * otherwise the split cannot be recovered from these counters alone. */
function gg_public_population(array $row): array {
    if (!isset($row['bots']) || !is_numeric($row['bots']) || (int)$row['bots'] !== 0) {
        $row['humans'] = null; $row['bots'] = null;
    }
    return $row;
}
function gg_public_combat(array $row, array $events=[]): array {
    foreach (['kills','deaths'] as $metric) {
        $h='human_'.$metric; $b='bot_'.$metric;
        if (!isset($row[$h],$row[$b])) continue;
        $total=(int)$row[$h]+(int)$row[$b]; $counts=[0,0]; $unknown=0;
        foreach ($events[$metric]??[] as $event) {
            $type=gg_public_identity((string)$event['opponent']); $n=(int)$event['n'];
            if ($type===null) $unknown+=$n; else $counts[(int)$type]+=$n;
        }
        if (!$unknown && array_sum($counts)===$total) { $row[$h]=$counts[0]; $row[$b]=$counts[1]; }
        elseif ((int)$row[$b]!==0) { $row[$h]=null; $row[$b]=null; }
    }
    return $row;
}
function gg_public_combat_query(PDO $db,array $schema,string $auth,string $server,array $row): array {
    $e=$schema['rating_events']??[]; $cols=$e['columns']??[]; $events=[];
    if (!isset($cols['killer'],$cols['victim'],$cols['serverip'],$cols['allowed'],$cols['teamkill'])) return gg_public_combat($row);
    try {
        foreach (['kills'=>['killer','victim'],'deaths'=>['victim','killer']] as $metric=>[$own,$other]) {
            $st=$db->prepare("SELECT $other AS opponent,COUNT(*) AS n FROM {$e['table']} WHERE serverip=? AND $own=? AND allowed=1 AND teamkill=0 GROUP BY $other");
            $st->execute([$server,$auth]); $events[$metric]=$st->fetchAll(PDO::FETCH_ASSOC);
        }
    } catch (PDOException $ex) { error_log('GunGame public combat events unavailable'); }
    return gg_public_combat($row,$events);
}
function gg_public_population_sessions(array $row,array $sessions): array {
    $out=gg_public_population($row); $ids=[]; $t=(int)($row['recorded_at']??0);
    foreach ($sessions as $s) {
        if ((int)$s['connected_at']>$t || !isset($s['disconnected_at']) || (int)$s['disconnected_at']<=$t) continue;
        $ids[(string)$s['authid']]=gg_public_identity((string)$s['authid']);
    }
    if (isset($row['players']) && count($ids)===(int)$row['players'] && !in_array(null,$ids,true)) {
        $out['bots']=count(array_filter($ids,static fn($v)=>$v===true)); $out['humans']=count($ids)-$out['bots'];
    }
    return $out;
}
