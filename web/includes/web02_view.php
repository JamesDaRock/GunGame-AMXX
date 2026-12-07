<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg02_show(string $key,array $filters=[],string $order='',int $limit=100): void {
 global $db,$ggSchema;
 try { gg02_table($key,gg02_rows($db,$ggSchema,$key,gg02_specs()[$key],$filters,$order,$limit)); }
 catch (PDOException $e) { error_log('GunGame WEB02 query: '.$key); echo '<p class="panel">'.translate('error.database').'</p>'; }
}
function gg_rank_metrics(): array {
 return ['kills'=>'combat','kd_ratio'=>'combat','headshots'=>'combat','knife_kills'=>'combat','grenade_kills'=>'combat','best_kill_streak'=>'combat','damage_dealt'=>'combat','skill'=>'skill','play_time'=>'activity'];
}
function gg_rank_tabs(bool $record=false): string {
 $metrics=gg_rank_metrics();$selected=$_GET['rank_metric']??'classic';
 if(!is_string($selected)||($selected!=='classic'&&!isset($metrics[$selected])))$selected='classic';
 echo '<section class="panel"><nav class="gg-tabs" aria-label="'.h(translate('ranking.title')).'">';
 foreach(['classic'=>'']+$metrics as $metric=>$key){echo '<a class="detail-button" '.($selected===$metric?'aria-current="page" ':'').'href="'.h(url(['rank_metric'=>$metric,'ep'=>1,'p'=>1])).'">'.($metric==='classic'?translate('rank.classic'):gg_stat_label($metric)).'</a>';}
 echo '</nav></section>';return $selected;
}
function gg02_rank_sql(string $key,string $metric,array $cols,string $table,string $classic,string $name,array $where,bool $wide): ?string {
 if(!in_array($metric,gg_player_fields()[$key]??[],true)||!isset($cols[$metric]))return null;
 $base=" FROM $table i LEFT JOIN $classic c ON c.authid=i.authid AND c.serverip=i.serverip";
 $filter=$where?' WHERE '.implode(' AND ',$where):'';
 if($wide && in_array($key,['combat','activity'],true)){
  if($metric==='kd_ratio'){
   if(!isset($cols['kills'],$cols['deaths']))return null;
   $expr='SUM(i.kills)/NULLIF(SUM(i.deaths),0)';$having='SUM(i.deaths)>=20';
  }else{
   $op=in_array($metric,['best_kill_streak','worst_death_streak','last_seen'],true)?'MAX':($metric==='first_seen'?'MIN':'SUM');
   $expr="$op(i.$metric)";$having="$expr IS NOT NULL";
  }
  return "SELECT i.authid,'' AS serverip,MAX($name) AS player_name,$expr AS $metric$base$filter GROUP BY i.authid HAVING $having ORDER BY $metric DESC,i.authid";
 }
 $where[]="i.$metric IS NOT NULL";
 if($metric==='kd_ratio'){if(!isset($cols['deaths'],$cols['kills']))return null;$where[]='i.deaths>=20';}
  $value=$metric==='kd_ratio'?'i.kills/NULLIF(i.deaths,0)':"i.$metric";
 return "SELECT i.authid,i.serverip,$name AS player_name,$value AS $metric$base WHERE ".implode(' AND ',$where)." ORDER BY $metric DESC,i.authid,i.serverip";
}
function gg02_rank(string $key,string $metric,bool $record=false): void {
 global $db,$ggSchema,$server,$c;
 $cols=$ggSchema[$key]['columns']??[]; if (!isset($cols[$metric],$cols['authid'],$cols['serverip'])) {gg02_table($key,null,gg_stat_label($metric));return;}
 $table=$ggSchema[$key]['table']; $classic=$c['tables']['stats'];
 $ep=$record?1:max(1,min(100000,(int)($_GET['ep']??1)));$size=$record?10:(in_array((int)($GLOBALS['leaderLimit']??25),[25,50,100],true)?(int)($GLOBALS['leaderLimit']??25):25);$offset=($ep-1)*$size;
 try {
 $where=[];$params=[];if (($GLOBALS['mode']??'all')!=='all') echo '<p class="muted">'.translate('extended.scope').'</p>';
 [$gs,$ga]=gg_scope_table($db,$table,$server,'i.serverip');if($gs!==''){$where[]=substr($gs,5);$params=$ga;}
 if($key==='skill'){if(!isset($cols['rated_kills'],$cols['rated_deaths']))return;$where[]='(i.rated_kills+i.rated_deaths)>0';}
 $name=gg_identity_name($classic,$ggSchema);
 $wide=gg_scope_game()!==''&&$server===''&&in_array($key,['combat','activity'],true);
 $sql=gg02_rank_sql($key,$metric,$cols,$table,$classic,$name,$where,$wide);if($sql===null)return; 
 if($wide){$ids=$db->query("SELECT DISTINCT serverip FROM $table")->fetchAll(PDO::FETCH_COLUMN);$latest=gg_wide_name_sql($ggSchema,$ids,'r.authid','r.player_name');$sql="SELECT r.authid,r.serverip,$latest AS player_name,r.$metric FROM ($sql) r ORDER BY r.$metric DESC,r.authid";}

 if(!$record && ($GLOBALS['q']??'')!==''){
  $needle='%'.$GLOBALS['q'].'%';$search='player_name LIKE ? OR authid LIKE ?';$params[]=$needle;$params[]=$needle;
  $hc=$ggSchema['player_names']['columns']??[];
  if(isset($hc['authid'],$hc['serverip'],$hc['game'],$hc['name'])){
   $ht=$ggSchema['player_names']['table'];$hs=' AND hn.serverip=ranked.serverip';$ha=[];
   if($wide){[$hs,$ha]=gg_scope_table($db,$ht,'');}
   $search.=" OR EXISTS (SELECT 1 FROM $ht hn WHERE hn.authid=ranked.authid AND hn.name LIKE ?$hs";
   $params[]= $needle;$params=array_merge($params,$ha);
   if(gg_scope_game()!==''){$search.=' AND hn.game=?';$params[]=gg_scope_game();}
   $search.=')';
  }
  $sql="SELECT * FROM ($sql) ranked WHERE ($search) ORDER BY $metric DESC,authid,serverip";
 }
 $st=$db->prepare($sql.' LIMIT '.($size+1)." OFFSET $offset");$st->execute($params);$rows=$st->fetchAll();$more=count($rows)>$size;gg02_table($key,array_slice($rows,0,$size),gg_stat_label($metric));
 if(!$record){echo '<nav class="leader-pagination">';if($ep>1)echo '<a href="'.h(url(['ep'=>$ep-1])).'">'.translate('pagination.previous').'</a>';echo '<span>'.translate('pagination.page').' '.$ep.'</span>';if($more)echo '<a href="'.h(url(['ep'=>$ep+1])).'">'.translate('pagination.next').'</a>';echo '</nav>';}
 }catch(PDOException $e){error_log('GunGame WEB02 ranking: '.$key);echo '<p class="panel">'.translate('error.database').'</p>';}
}

function gg03_matrix(?array $rows,string $server): void {
 if(!$rows)return;$ids=[];$cells=[];foreach($rows as $r){if(!isset($r['weapon_id'],$r['opponent_weapon_id'],$r['wins'],$r['losses']))continue;$a=$r['weapon_id'];$b=$r['opponent_weapon_id'];$ids[$a]=$a;$ids[$b]=$b;$cells[$a][$b]=$r;}if(!$ids)return;ksort($ids);$game=ggAssetServerGame($server);echo '<section class="panel"><h2>'.translate('web03.matrix').'</h2><p class="muted">'.translate('web03.matrix_note').'</p><div class="table-scroll"><table class="gg-stat-table gg-matrix-table"><thead><tr><th scope="col"></th>';foreach($ids as $id)echo '<th>'.h(gg02_weapon($id,$game)).'</th>';echo '</tr></thead><tbody>';foreach($ids as $a){echo '<tr><th>'.h(gg02_weapon($a,$game)).'</th>';foreach($ids as $b){$r=$cells[$a][$b]??null; $n=$r?((float)$r['wins']+(float)$r['losses']):0; $ratio=$n>0?(float)$r['wins']/$n:null; $style=$ratio===null?'':' style="background:rgba('.($ratio>=.5?'67,160,105':'210,95,70').','.round(.12+abs($ratio-.5)*1.2,2).')"'; echo '<td'.$style.'>'.($r?h($r['wins'].' / '.$r['losses']):'–').($ratio===null?'':'<small class="gg-heat-rate">'.h(number_format(100*$ratio,1)).'%</small>').'</td>';}echo '</tr>';}echo '</tbody></table></div></section>';
}

function gg03_history(): void {
 global $db,$ggSchema,$server,$mode,$mapFilter,$from,$to,$q,$languagePreference;
 $cols=$ggSchema['match_history']['columns']??[];if(!isset($cols['match_id'],$cols['serverip'],$cols['ended_at'])){gg02_show('match_history');return;}
 $fields=array_values(array_intersect(array_merge(['serverip'],gg02_specs()['match_history']),array_keys($cols)));$where=[];$args=[];$mid=is_string($_GET['mid']??null)?$_GET['mid']:'';$ms=is_string($_GET['ms']??null)?$_GET['ms']:'';
 $filters=$mid!==''&&$ms!==''?['match_id'=>$mid,'serverip'=>$ms]:array_filter(['serverip'=>$server,'played_map'=>$mapFilter??''],fn($v)=>$v!=='');if($mid===''&&$mode!=='all')$filters['mode']=$mode==='team'?1:0;
 foreach($filters as $k=>$v)if(isset($cols[$k])){$where[]="$k=?";$args[]=$v;} [$gs,$ga]=gg_scope_table($db,$ggSchema['match_history']['table'],$filters['serverip']??'');if($gs!==''){$where[]=substr($gs,5);$args=array_merge($args,$ga);}
 if($mid===''){foreach(['from'=>['>=',$from??''],'to'=>['<',$to??'']] as $k=>[$op,$v])if($v!==''&&($t=strtotime($v.($k==='to'?' +1 day':'')))!==false){$where[]="ended_at $op ?";$args[]=$t;}if($q!==''){$search=[];foreach(['match_id','played_map','winner_authid','loser_authid'] as $k)if(isset($cols[$k])){$search[]="$k LIKE ?";$args[]='%'.$q.'%';}if($search)$where[]='('.implode(' OR ',$search).')';}}
 $page=max(1,min(100000,(int)($_GET['hp']??1)));$off=$mid!==''?0:($page-1)*25;
 try{if($mid==='' && isset($cols['played_map'])) gg_match_charts($db,$ggSchema['match_history']['table'],$where,$args,isset($cols['duration_seconds']));$st=$db->prepare('SELECT '.implode(',',$fields).' FROM '.$ggSchema['match_history']['table'].($where?' WHERE '.implode(' AND ',$where):'')." ORDER BY ended_at DESC,serverip,match_id LIMIT 26 OFFSET $off");$st->execute($args);$rows=$st->fetchAll();gg02_table('match_history',array_slice($rows,0,25));$base=['view'=>'matches','server'=>$server,'mode'=>$mode,'map'=>$mapFilter??'','from'=>$from??'','to'=>$to??'','q'=>$q,'lang'=>$languagePreference];echo '<section class="panel">';if($mid!==''&&$ms!==''){echo '<a href="'.h(portal_url($base)).'">'.translate('history.reset').'</a>';if($rows)gg02_show('season_awards',['serverip'=>$ms,'match_id'=>$mid],'recorded_at',500);}else{foreach(array_slice($rows,0,25) as $r)echo '<a class="detail-button" href="'.h(portal_url($base+['mid'=>$r['match_id'],'ms'=>$r['serverip']])).'">'.translate('match.details').' · '.h($r['match_id']).'</a> ';if($page>1)echo '<a href="'.h(portal_url($base+['hp'=>$page-1])).'">'.translate('pagination.previous').'</a> ';if(count($rows)>25)echo '<a href="'.h(portal_url($base+['hp'=>$page+1])).'">'.translate('pagination.next').'</a>'; }echo '</section>';}catch(PDOException $e){echo '<p>'.translate('error.database').'</p>';}
}
function gg03_month(string $month,string $server): void {
 global $db,$ggSchema;$cols=$ggSchema['season_awards']['columns']??[];if(!isset($cols['serverip'],$cols['authid'],$cols['season'],$cols['wins'],$cols['player_name']))return;
 try{$table=$ggSchema['season_awards']['table'];[$ms,$ma]=gg_scope_table($db,$table,$server);$st=$db->prepare("SELECT serverip,authid,MAX(player_name) AS player_name,SUM(wins) AS wins FROM $table WHERE season=?".$ms.' GROUP BY serverip,authid HAVING SUM(wins)>0 ORDER BY serverip,wins DESC,authid');$st->execute(array_merge([$month],$ma));$best=[];$rows=[];while($r=$st->fetch()){if(!isset($best[$r['serverip']]))$best[$r['serverip']]=$r['wins'];if($r['wins']==$best[$r['serverip']]){$r['player_name']=gg_latest_identity_name($db,$ggSchema,$r['authid'],$r['serverip'])??$r['player_name'];$rows[]=$r;}}echo '<p class="muted">'.translate('web03.month_note').'</p>';gg02_table('monthly_winners',$rows);}catch(PDOException $e){echo '<p>'.translate('error.database').'</p>';}
}
