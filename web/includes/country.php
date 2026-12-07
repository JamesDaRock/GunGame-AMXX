<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg_country_flag(?string $code): string {
    $code=strtoupper(trim((string)$code));
    if (!preg_match('/^[A-Z]{2}$/D',$code) || in_array($code,['XX','ZZ'],true)) return '';
    $path='assets/images/flags/'.strtolower($code).'.png';
    if (!is_file(dirname(__DIR__).'/'.$path)) return '';
    static $names=null;
    if ($names===null) $names=json_decode(file_get_contents(dirname(__DIR__).'/assets/country-names.json'),true)??[];
    $name=$names[($GLOBALS['lang']??'en')==='de'?'de':'en'][$code]??$code;
    if (class_exists('Locale')) $name=Locale::getDisplayRegion('und_'.$code,($GLOBALS['lang']??'en')==='de'?'de':'en') ?: $code;
    return '<img class="gg-country-flag" src="'.h(asset_url($path)).'" width="20" height="14" alt="'.h($code).'" title="'.h($name).'" loading="lazy">';
}
function gg_player_country(string $auth,string $server): ?string {
    global $db,$ggSchema;
    static $cache=[];
    $e=$ggSchema['players']??[]; $cols=$e['columns']??[];
    if (!$db instanceof PDO || !isset($cols['authid'],$cols['serverip'],$cols['game'],$cols['country_code'],$cols['last_seen'])) return null;
    $game=gg_scope_game(); $key=json_encode([$server,$game]);
    if (!array_key_exists($key,$cache)) {
        $cache[$key]=[];
        try {
            [$scope,$args]=gg_scope_table($db,$e['table'],$server);
            $st=$db->prepare('SELECT authid,country_code FROM '.$e['table'].' WHERE 1=1'.$scope.' ORDER BY last_seen DESC,serverip,game');
            $st->execute($args);
            while($r=$st->fetch(PDO::FETCH_ASSOC)) if(!array_key_exists($r['authid'],$cache[$key])) $cache[$key][$r['authid']]=$r['country_code'];
        } catch(PDOException $ex) { error_log('GunGame country lookup unavailable'); }
    }
    return $cache[$key][$auth]??null;
}
function gg_player_label(string $name,string $auth,string $server): string {
    return gg_country_flag(gg_player_country($auth,$server)).h($name);
}
