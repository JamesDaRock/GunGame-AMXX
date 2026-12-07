<?php
/** Read-only identity history from the SMA schema. */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
require_once __DIR__.'/public_players.php';
require_once __DIR__.'/country.php';
function gg_identity_games(PDO $db,array $schema): void {
 $e=$schema['players']??[];
 if(!isset($e['columns']['game'],$e['columns']['serverip']))return;
 try {
  $map=[];foreach($db->query('SELECT DISTINCT serverip,game FROM '.$e['table']) as $r){$g=ggGameFolder($r['game']);$s=$r['serverip'];if(!isset($map[$s]))$map[$s]=$g;elseif($map[$s]!==$g)$map[$s]='';}
  $GLOBALS['ggIdentityGames']=$map;
 }catch(PDOException $e){error_log('GunGame identity game discovery unavailable');}
}
function gg_identity_render(PDO $db,array $schema,string $auth,string $server,bool $history=true): void {
 $spec=['players'=>['title',['name','country_code','first_seen','last_seen','last_name_change'],'last_seen'],'player_names'=>['names',['name','first_seen','last_seen'],'last_seen'],'player_countries'=>['countries',['country_code','first_seen','last_seen'],'last_seen'],'player_sessions'=>['sessions',['name','country_code','connected_at','disconnected_at'],'connected_at']];
 foreach($spec as $key=>[$label,$fields,$order]){
  if(!$history && $key!=='players')continue;
  $e=$schema[$key]??[];$cols=$e['columns']??[];
  if(!isset($cols['authid'],$cols['serverip'],$cols['game'],$cols[$order]))continue;
  $fields=array_values(array_intersect(array_merge(['serverip','game'],$fields),array_keys($cols)));
  try {
   [$scope,$args]=gg_scope_table($db,$e['table'],$server);$game=gg_scope_game();
   if($game!==''){$scope.=' AND game=?';$args[]=$game;}
   $pageKey='ih_'.$key; $page=max(1,min(100000,(int)($_GET[$pageKey]??1))); $size=$key==='player_sessions'?25:100; $offset=($page-1)*$size;
   $tie=implode(',',array_intersect(['serverip','game','name','country_code','session_id'],array_keys($cols)));
   $st=$db->prepare('SELECT '.implode(',',$fields).' FROM '.$e['table'].' WHERE authid=?'.$scope.' ORDER BY '.$order.' DESC,'.$tie.' LIMIT '.($size+1).' OFFSET '.$offset);$st->execute(array_merge([$auth],$args));$rows=$st->fetchAll(); $more=count($rows)>$size; $rows=array_slice($rows,0,$size);
   echo '<section class="panel"><h2>'.h(translate('identity.'.$label)).'</h2>'; if ($key==='players' && gg_public_identity($auth)===true) echo '<p>'.h(translate('identity.bot')).'</p>';
   if(!$rows){echo '<p>'.h(translate('identity.unknown')).'</p>';if($page>1)echo '<a href="'.h(portal_url(array_merge($_GET,['view'=>'player',$pageKey=>1]))).'">'.h(translate('pagination.previous')).'</a>';echo '</section>';continue;}
   echo '<div class="table-wrap" style="overflow-x:auto"><table><thead><tr>';foreach($fields as $f)echo '<th>'.h(translate('identity.'.$f)).'</th>';echo '</tr></thead><tbody>';
   foreach($rows as $r){echo '<tr>';foreach($fields as $f){$v=$r[$f];if($v===null||$v==='')$v='–';elseif(in_array($f,['first_seen','last_seen','last_name_change','connected_at','disconnected_at'],true))$v=(int)$v>0?dt($v):'–';elseif($f==='country_code'){echo '<td>'.gg_country_flag((string)$v).h((string)$v).'</td>';continue;}elseif($f==='game')$v=gg_game_label($v);echo '<td>'.($f==='name' && isset($r['country_code'])?gg_country_flag((string)$r['country_code']):'').h((string)$v).'</td>';}echo '</tr>';}
   echo '</tbody></table></div>';
   echo '<nav class="leader-pagination">'; foreach([$page-1,$page+1] as $target)if($target>=1&&($target<$page||$more))echo '<a href="'.h(portal_url(array_merge($_GET,['view'=>'player',$pageKey=>$target]))).'">'.h(translate($target<$page?'pagination.previous':'pagination.next')).'</a> '; echo '</nav>'; if($key==='player_sessions') echo '<p class="muted">'.h(translate('identity.note')).'</p>'; echo '</section>';
  }catch(PDOException $e){error_log('GunGame identity history unavailable: '.$key);echo '<p class="panel">'.h(translate('error.database')).'</p>';}
 }
}

function gg_latest_identity_name(PDO $db,array $schema,string $auth,string $server=''): ?string {
 $e=$schema['players']??[];$cols=$e['columns']??[];
 if(!isset($cols['name'],$cols['name_seen'],$cols['authid'],$cols['serverip'],$cols['game'],$cols['last_seen']))return null;
 try {
 [$scope,$args]=gg_scope_table($db,$e['table'],$server);
 if(gg_scope_game()!==''){$scope.=' AND game=?';$args[]=gg_scope_game();}
 $st=$db->prepare('SELECT name FROM '.$e['table']." WHERE authid=? AND name<>''".$scope.' ORDER BY CASE WHEN name_seen<1000000000000 THEN name_seen*1000000 ELSE name_seen END DESC,last_seen DESC,serverip,game LIMIT 1');
 $st->execute(array_merge([$auth],$args));$v=$st->fetchColumn();return $v===false?null:(string)$v;
 } catch (PDOException $e) { error_log('GunGame latest identity unavailable'); return null; }
}

