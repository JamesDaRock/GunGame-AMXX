<?php
/** Optional read-only schema discovery. SPDX-License-Identifier: GPL-2.0-or-later */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg_schema(PDO $db, array $config): array {
    $defaults = [
        'players'=>'gg_players',
        'player_names'=>'gg_player_names',
        'player_countries'=>'gg_player_countries',
        'player_sessions'=>'gg_player_sessions',
        'hitgroups'=>'gg_stats_hitgroups',
        'combat'=>'gg_stats_combat',
        'skill'=>'gg_stats_skill',
        'skill_history'=>'gg_stats_skill_history',
        'activity'=>'gg_stats_activity',
        'weapons'=>'gg_stats_weapons',
        'weapon_rating'=>'gg_stats_weapon_rating',
        'weapon_matchups'=>'gg_stats_weapon_matchups',
        'progression'=>'gg_stats_progression',
        'rating_events'=>'gg_stats_rating_events',
        'match_history'=>'gg_match_history',
        'seasons'=>'gg_stats_seasons',
        'season_players'=>'gg_stats_season_players',
        'season_awards'=>'gg_stats_season_awards',
        'health_live'=>'gg_health_live',
        'health_history'=>'gg_health_history',
        'health_routines'=>'gg_health_routines',
        'health_events'=>'gg_health_events',
        'health_engine'=>'gg_health_engine',
    ];
    $out=[];
    try {
        $st=$db->prepare('SELECT TABLE_NAME,COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE()');
        $st->execute(); $columns=[];
        foreach ($st->fetchAll(PDO::FETCH_NUM) as [$table,$column]) $columns[$table][$column]=true;
        foreach ($defaults as $key=>$default) {
            if (($config['modules'][$key] ?? true) === false) continue;
            $name=$config['tables'][$key] ?? $default;
            if (!is_string($name) || !isset($columns[$name])) continue;
            try { $out[$key]=['table'=>tableName($name),'columns'=>$columns[$name]]; } catch (Throwable $e) { continue; }
        }
    } catch (PDOException $e) { error_log('GunGame optional schema unavailable'); }
    return $out;
}
function gg_fields(array $schema,string $key,array $fields): array {
    $cols=$schema[$key]['columns'] ?? [];
    if (!isset($cols['authid'],$cols['serverip'])) return [];
    return array_values(array_filter($fields,static fn($f)=>isset($cols[$f])));
}
