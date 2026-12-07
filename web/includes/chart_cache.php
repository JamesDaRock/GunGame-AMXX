<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
/** Opt-in private cache outside the document root; failures fall back to SQL. */
function gg_chart_cached(string $query,array $args,callable $load): array {
 $c=$GLOBALS['c']??[];$cfg=$c['chart_cache']??[];$dir=$cfg['directory']??'';$ttl=max(0,min(300,(int)($cfg['ttl']??60)));
 $root=realpath(dirname(__DIR__));$docroot=realpath($_SERVER['DOCUMENT_ROOT']??dirname(__DIR__));$real=is_string($dir)&&$dir!==''?realpath($dir):false;
 if(!$ttl||!$real||$real===$root||str_starts_with($real,$root.DIRECTORY_SEPARATOR)||($docroot&&($real===$docroot||str_starts_with($real,$docroot.DIRECTORY_SEPARATOR)))||!is_dir($real)||!is_writable($real)||@fileperms($real)===false||(@fileperms($real)&0077))return $load();
 $key=hash('sha256',serialize(['web-04-10',$c['host']??'', $c['port']??3306,$c['database']??'', $c['username']??'', $query,$args]));
 $file=$real.'/gg-chart-'.$key.'.json';
 if(is_file($file)&&!is_link($file)&&@fileperms($file)!==false&&(@fileperms($file)&0077)===0&&@filemtime($file)>=time()-$ttl&&@filesize($file)<=2097152){$data=json_decode((string)@file_get_contents($file,false,null,0,2097153),true);if(is_array($data)&&($data===[] || array_keys($data)===range(0,count($data)-1)))return $data;}
 // Bound expired cache accumulation; only remove files belonging to this cache.
 if(random_int(1,20)===1)foreach(glob($real.'/gg-chart-*.json')?:[] as $old)if(!is_link($old)&&@filemtime($old)<time()-300)@unlink($old);
 $rows=$load();$json=json_encode($rows,JSON_INVALID_UTF8_SUBSTITUTE);if($json===false||strlen($json)>2097152)return $rows;
 $tmp=tempnam($real,'gg-tmp-');if($tmp!==false){if(dirname($tmp)===$real && @chmod($tmp,0600) && @file_put_contents($tmp,$json)===strlen($json))@rename($tmp,$file);if(is_file($tmp))@unlink($tmp);}
 return $rows;
}
function gg_chart_query(PDO $db,string $sql,array $args,bool $sample=false): array {
 return gg_chart_cached($sql.($sample?'|sample240':''),$args,function()use($db,$sql,$args,$sample){$st=$db->prepare($sql);$st->execute($args);return $sample?gg_chart_fetch_sample($st):$st->fetchAll(PDO::FETCH_ASSOC);});
}
