<?php
/** Read-only game scope, with bound parameters and fail-closed selection. */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg_game_scope(array $servers,string $game,string $server,string $column='serverip',string $prefix='gs'): array {
 if (!in_array($column,['serverip','m.serverip','i.serverip'],true)||!preg_match('/^[a-z]+$/D',$prefix)) throw new InvalidArgumentException('Invalid scope');
 if ($game==='') return $server===''?['',[]]:[" AND $column=:$prefix",[$prefix=>$server]];
 $ids=array_values(array_unique(array_filter($servers,static fn($s)=>is_string($s)&&ggAssetServerGame($s)===$game&&($server===''||$s===$server))));
 if (!$ids||ggGameFolder($game)!==$game) return [' AND 1=0',[]];
 $args=[];$marks=[];foreach($ids as $i=>$id){$key=$prefix.$i;$marks[]=':'.$key;$args[$key]=$id;}
 return [' AND '.$column.' IN ('.implode(',',$marks).')',$args];
}

function gg_scope_game(): string { $g=$_GET['history_game']??''; return is_string($g)?$g:'!invalid'; }
function gg_scope_pos(array $servers,string $server='',string $column='serverip'): array {
 [$sql,$args]=gg_game_scope($servers,gg_scope_game(),$server,$column);
 return [preg_replace('/:[a-z]+[0-9]*/','?',$sql),array_values($args)];
}
function gg_scope_table(PDO $db,string $table,string $server='',string $column='serverip'): array {
 if(!preg_match('/^(?:`[a-zA-Z0-9_-]+`|[a-zA-Z0-9_]+)$/D',$table)) throw new InvalidArgumentException('Invalid scope table');
 if(gg_scope_game()==='') return gg_scope_pos([],$server,$column);
 static $discovery=[]; $key=spl_object_id($db).':'.$table;
 if(!isset($discovery[$key])) $discovery[$key]=$db->query("SELECT DISTINCT serverip FROM $table")->fetchAll(PDO::FETCH_COLUMN);
 return gg_scope_pos($discovery[$key],$server,$column);
}
