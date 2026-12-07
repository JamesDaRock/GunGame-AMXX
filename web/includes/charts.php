<?php
/** Local, dependency-free statistics charts. SPDX-License-Identifier: GPL-2.0-or-later */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
require_once __DIR__.'/chart_cache.php';
function gg_chart_label(string $m): string {
 $key='monitor.'.$m; return translate($key)!==$key?translate($key):gg_stat_label($m);
}
function gg_chart_number(float $v,int $dec=0): string {
 return number_format($v,$dec,($GLOBALS['lang']??'en')==='de'?',':'.',($GLOBALS['lang']??'en')==='de'?'.':',');
}
function gg_chart_horizontal(string $title,array $rows,string $label,array $metrics): void {
 $colors=['#f5a451','#75b9df','#82c49a','#c4a0e8'];$max=0;
 foreach($rows as $r)foreach($metrics as $m)if(isset($r[$m])&&is_numeric($r[$m]))$max=max($max,(float)$r[$m]);
 $max=$metrics===['accuracy']?100:max(1,$max);
 echo '<figure class="gg-plot gg-horizontal"><figcaption>'.h($title).'</figcaption>';
 foreach($rows as $r){echo '<div class="gg-bar-row"><span class="gg-bar-label">'.h($r[$label]).'</span><div>';
 foreach($metrics as $j=>$m){$v=$r[$m]??null;if(!is_numeric($v)||!is_finite((float)$v))continue;$formatted=$m==='avg_duration'?gg_stat_duration(round($v)):gg_chart_number((float)$v,in_array($m,['accuracy','rating_current'],true)?1:0).($m==='accuracy'?' %':'');echo '<div class="gg-bar-line"><span class="gg-bar-track"><span style="width:'.max(0,min(100,100*$v/$max)).'%;background:'.$colors[$j%4].'"></span></span><span class="gg-bar-value" title="'.h(strip_tags(gg_chart_label($m))).'">'.h($formatted).'</span></div>';}
 echo '</div></div>';}
 echo '<div class="gg-plot-legend">';foreach($metrics as $j=>$m)echo '<span style="color:'.$colors[$j%4].'">'.gg_chart_label($m).'</span>';echo '</div><p class="muted">'.translate('chart.sample').': '.count($rows).'</p></figure>';
}
function gg_chart(string $title,array $rows,string $label,array $metrics,bool $time=false): void {
 $rows=array_values(array_filter($rows,fn($r)=>isset($r[$label]))); if($time){$days=gg_chart_days();if($days) $rows=array_values(array_filter($rows,fn($r)=>(is_numeric($r[$label])?(float)$r[$label]:gg_chart_timestamp($r[$label]))>=gg_chart_cutoff($days)));usort($rows,fn($a,$b)=>(is_numeric($a[$label])?(float)$a[$label]:gg_chart_timestamp($a[$label]))<=>(is_numeric($b[$label])?(float)$b[$label]:gg_chart_timestamp($b[$label])));} if(!$rows){if($time)echo '<p class="muted">'.translate('web02.empty').'</p>';return;}
 if(!$time && ($label==='played_map'||($label==='chart_label'&&(!in_array('rating_current',$metrics,true)||!array_filter($rows,fn($r)=>($r['rating_current']??0)<0))))){gg_chart_horizontal($title,$rows,$label,$metrics);return;}
 if($time && count($rows)===1){echo '<figure class="gg-plot"><figcaption>'.h($title).'</figcaption><div class="profile-grid">';foreach($metrics as $m)if(isset($rows[0][$m]))echo '<div><small>'.gg_chart_label($m).'</small><strong>'.h(gg_stat_value($m,$rows[0][$m])).'</strong></div>';echo '</div><p class="muted">'.h((string)$rows[0][$label]).'</p></figure>';return;}
 $colors=['#f5a451','#75b9df','#82c49a','#c4a0e8']; $values=[];
 foreach($rows as $r)foreach($metrics as $m)if(isset($r[$m])&&is_numeric($r[$m])&&is_finite((float)$r[$m]))$values[]=(float)$r[$m]; if(!$values)return;
 $integer=!array_diff($metrics,['match_count','count','players','humans','bots','pending','pending_peak','journal_pending','kills','deaths']);$lo=min(0,min($values));$hi=max($values);if($integer)$hi=max(4,ceil($hi/4)*4);if($metrics===['accuracy'])$hi=100;if($hi<=$lo)$hi=$lo+1;
 $times=[];if($time){foreach($rows as $r)$times[]=is_numeric($r[$label])?(float)$r[$label]:gg_chart_timestamp($r[$label]);if(in_array(false,$times,true))return;}
 $tmin=$time?min($times):0;$tspan=$time?max(1,max($times)-$tmin):1;
 $x=fn($i)=>65+650*($time?(($times[$i]-$tmin)/$tspan):($i+.5)/count($rows));
 $y=fn($v)=>205-175*($v-$lo)/($hi-$lo);
 echo '<figure class="gg-plot"><figcaption>'.h($title).'</figcaption><div class="gg-plot-legend">';foreach($metrics as $j=>$m)echo '<span style="color:'.$colors[$j%4].'">'.gg_chart_label($m).(!array_filter($rows,fn($r)=>isset($r[$m])&&is_numeric($r[$m]))?' (–)':'').'</span>';echo '</div><svg viewBox="0 0 760 260" role="img" aria-label="'.h($title).'">';
 for($i=0;$i<=4;$i++){ $v=$lo+($hi-$lo)*$i/4;$yy=$y($v);echo '<path d="M65 '.$yy.' H715" stroke="currentColor" opacity=".15"/><text x="58" y="'.($yy+4).'" text-anchor="end">'.h(gg_chart_number($v,$integer?0:(abs($hi-$lo)<10?2:0))).'</text>';}
 foreach($metrics as $j=>$m){$prev=null;$color=$colors[$j%4];foreach($rows as $i=>$r){if(!isset($r[$m])||!is_numeric($r[$m])||!is_finite((float)$r[$m])){$prev=null;continue;}$xx=$x($i);$yy=$y($r[$m]);$tip=h(($time&&is_numeric($r[$label])?gmdate('Y-m-d H:i',(int)$r[$label]).' UTC':(string)$r[$label]).' · '.strip_tags(gg_chart_label($m)).': '.gg_stat_value($m,$r[$m]));if($time){if($prev!==null && ($label!=='recorded_at' || $times[$i]-$prev[2]<=180))echo '<path d="M'.$prev[0].' '.$prev[1].' L'.$xx.' '.$yy.'" stroke="'.$color.'" fill="none" stroke-width="2"/>';echo '<circle cx="'.$xx.'" cy="'.$yy.'" r="3" fill="'.$color.'"><title>'.$tip.'</title></circle>';$prev=[$xx,$yy,$times[$i]];}else{$w=min(35,580/count($rows)/count($metrics));echo '<rect x="'.($xx+($j-count($metrics)/2)*$w).'" y="'.min($yy,$y(0)).'" width="'.max(1,$w-1).'" height="'.abs($yy-$y(0)).'" fill="'.$color.'"><title>'.$tip.'</title></rect>';}}}
 foreach($rows as $i=>$r){if(($time||count($rows)>12)&&$i%max(1,(int)ceil(count($rows)/7))!==0&&$i!==count($rows)-1)continue;$s=$time&&is_numeric($r[$label])?gmdate('d.m H:i',(int)$r[$label]):(string)$r[$label];echo '<text x="'.$x($i).'" y="225" text-anchor="middle"'.(!$time&&count($rows)>7?' font-size="9"':'').'>'.h($s).'</text>';}
 echo '</svg><p class="muted">'.translate('chart.sample').': '.count($rows).'</p></figure>';
}
function gg_weapon_charts(string $key,array $rows): void {
 if(!in_array($key,['weapons','weapon_rating','progression'],true)||!$rows)return;
 $servers=array_unique(array_column($rows,'serverip'));if(count($servers)>1)return;
 $game=gg_scope_game()?:ggAssetServerGame((string)($servers[0]??$GLOBALS['server']??''));
 foreach($rows as &$r){if(!isset($r['weapon_id']))return;$r['chart_label']=gg02_weapon($r['weapon_id'],$game);$r['accuracy']=gg_weapon_accuracy($r);}unset($r);
 if($key==='progression'){ $groups=[];foreach($rows as $r){$k=($r['weapon_order_id']??'').' / '.($r['ruleset_id']??'');$groups[$k][]=$r;}foreach($groups as $group=>$g){usort($g,fn($a,$b)=>($a['level']??0)<=>($b['level']??0));foreach($g as &$r)$r['chart_label']=($r['level']??'?').' '.$r['chart_label'];unset($r);gg_chart(translate('chart.progress'),array_slice($g,0,30),'chart_label',['level_attempts','level_completions']);}return;}
 $metric=$key==='weapons'?'kills':'rating_current';usort($rows,fn($a,$b)=>($b[$metric]??0)<=>($a[$metric]??0));$rows=array_slice($rows,0,12);gg_chart(translate('chart.'.$key),$rows,'chart_label',$key==='weapons'?['kills','deaths']:['rating_current']);if($key==='weapons')gg_chart(translate('chart.accuracy'),array_values(array_filter($rows,fn($r)=>$r['accuracy']!==null)),'chart_label',['accuracy']);
}

function gg_chart_days(): int { $v=$_GET['chart_days']??'0';return is_string($v)&&in_array($v,['0','1','7','30','90'],true)?(int)$v:0; }
function gg_chart_period(array $base): void {
 echo '<nav class="gg-tabs" aria-label="'.h(translate('chart.period')).'">';foreach([1,7,30,90,0] as $d)echo '<a class="detail-button" '.(gg_chart_days()===$d?'aria-current="page" ':'').'href="'.h(portal_url(array_merge($base,['chart_days'=>$d]))).'">'.h(translate('chart.period_'.$d)).'</a>';echo '</nav><p class="muted">'.translate('chart.period_note').'</p>';
}
function gg_match_charts(PDO $db,string $table,array $where,array $args,bool $duration): void {
 $base=['view'=>'matches','server'=>$GLOBALS['server']??'','mode'=>$GLOBALS['mode']??'all','map'=>$GLOBALS['mapFilter']??'','from'=>$GLOBALS['from']??'','to'=>$GLOBALS['to']??'','q'=>$GLOBALS['q']??'','lang'=>$GLOBALS['languagePreference']??'en','history_game'=>gg_scope_game()];
 echo '<section class="panel"><h2>'.translate('chart.matches').'</h2>';gg_chart_period($base);
 if(gg_chart_days()){ $where[]='ended_at >= ?';$args[]=gg_chart_cutoff(gg_chart_days()); }$w=$where?' WHERE '.implode(' AND ',$where):'';
 try{$rows=gg_chart_query($db,"SELECT played_map,COUNT(*) AS match_count".($duration?',AVG(CASE WHEN duration_seconds>0 THEN duration_seconds END) AS avg_duration':'')." FROM $table $w GROUP BY played_map ORDER BY match_count DESC,played_map LIMIT 12",$args);if(!$rows)echo '<p class="muted">'.translate('web02.empty').'</p>';gg_chart(translate('chart.maps'),$rows,'played_map',['match_count']);if($duration)gg_chart(translate('chart.duration'),$rows,'played_map',['avg_duration']);
 gg_chart(translate('chart.match_days'),gg_chart_query($db,"SELECT FLOOR(ended_at/86400)*86400 AS day,COUNT(*) AS match_count FROM $table $w GROUP BY day ORDER BY day DESC",$args,true),'day',['match_count'],true);
 }catch(PDOException $e){echo '<p class="muted">'.translate('error.database').'</p>';}echo '</section>';
}
function gg_hitgroup_placeholder(): void {
 echo '<figure class="gg-plot gg-body-preview"><figcaption>'.translate('chart.hitgroups').'</figcaption><svg viewBox="0 0 220 300" role="img" aria-label="'.h(translate('chart.hitgroups_pending')).'"><g fill="#526575" stroke="#9aabb8" stroke-width="2"><ellipse cx="110" cy="32" rx="22" ry="26"/><path d="M85 62 H135 L145 125 H75 Z"/><path d="M75 128 H145 L138 170 H82 Z"/><path d="M81 64 L63 70 L39 155 L55 160 L80 101 Z"/><path d="M139 64 L157 70 L181 155 L165 160 L140 101 Z"/><path d="M82 173 H108 L104 281 H80 Z"/><path d="M112 173 H138 L140 281 H116 Z"/></g></svg><p class="muted">'.translate('chart.hitgroups_pending').'</p></figure>';
}

function gg_chart_timestamp($value) { return is_numeric($value)?(float)$value:strtotime((string)$value.' UTC'); }
function gg_chart_cutoff(int $days): int { static $now=null; $now ??= time(); return $now-$days*86400; }
/** Evenly spaced actual observations; no invented averages or percentile merging. */
function gg_chart_sample(array $rows,int $limit=240): array {
 if($limit<2)return array_slice($rows,0,max(0,$limit));
 if(count($rows)<=$limit)return $rows;
 $out=[];for($i=0;$i<$limit;$i++)$out[]=$rows[(int)round($i*(count($rows)-1)/($limit-1))];return $out;
}
function gg_health_chart_rows(PDO $db,array $schema,string $server): array {
 $cols=$schema['health_history']['columns']??[];if(!isset($cols['serverip'],$cols['recorded_at'])||$server==='')return [];
 $fields=array_values(array_intersect(['recorded_at','avg_callback_ms','max_callback_ms','p95_callback_ms','p99_callback_ms','players','humans','bots','pending','pending_peak','journal_pending'],array_keys($cols)));
 $table=$schema['health_history']['table'];$where='serverip=?';$args=[$server];if($d=gg_chart_days()){$where.=' AND recorded_at>=?';$args[]=gg_chart_cutoff($d);}
 $bounds=gg_chart_query($db,"SELECT MIN(recorded_at) AS lo,MAX(recorded_at) AS hi FROM $table WHERE $where",$args);$lo=$bounds[0]['lo']??null;$hi=$bounds[0]['hi']??null;if($lo===null)return [];
 $bucket=max(1,(int)ceil(((int)$hi-(int)$lo+1)/240));
 return gg_chart_query($db,'SELECT '.implode(',',array_map(fn($f)=>'h.'.$f,$fields))." FROM $table h JOIN (SELECT MAX(recorded_at) AS t FROM $table WHERE $where GROUP BY FLOOR((recorded_at-?)/?)) b ON h.recorded_at=b.t WHERE h.serverip=? ORDER BY h.recorded_at",array_merge($args,[(int)$lo,$bucket,$server]));
}
function gg_portal_history_summary(PDO $db,array $schema,string $server,string $mode): void {
 $cols=$schema['match_history']['columns']??[];if(!isset($cols['serverip'],$cols['ended_at'],$cols['played_map'],$cols['mode']))return;
 $where=['1=1'];$args=[];if(in_array($mode,['solo','team'],true)){$where[]='mode=?';$args[]=$mode==='team'?1:0;}[$gs,$ga]=gg_scope_table($db,$schema['match_history']['table'],$server);if($gs!==''){$where[]=substr($gs,5);$args=array_merge($args,$ga);}$w=implode(' AND ',$where);$table=$schema['match_history']['table'];
 try{$r=gg_chart_query($db,"SELECT COUNT(*) AS match_count,MIN(ended_at) AS first_match,MAX(ended_at) AS last_match FROM $table WHERE $w",$args)[0]??[];echo '<section class="panel"><h2>'.translate('chart.retained').'</h2><p class="muted">'.translate('chart.retained_note').'</p><div class="profile-grid">';foreach(($r?:[]) as $f=>$v)echo '<div><small>'.gg_stat_label($f).'</small><strong>'.h($v===null?'–':($f==='match_count'?num($v):dt($v))).'</strong></div>';echo '</div>'; gg_chart(translate('chart.maps'),gg_chart_query($db,"SELECT played_map,COUNT(*) AS match_count FROM $table WHERE $w GROUP BY played_map ORDER BY match_count DESC,played_map LIMIT 12",$args),'played_map',['match_count']);echo '</section>';}catch(PDOException $e){error_log('GunGame retained history query failed');}
}

/** Stream daily aggregates, keeping a bounded sample and the final observation. */
function gg_chart_fetch_sample(PDOStatement $st,int $limit=240): array {
 $limit=max(2,$limit);$rows=[];$stride=1;$i=0;$last=null;
 while(($r=$st->fetch(PDO::FETCH_ASSOC))!==false){$last=$r;if($i%$stride===0)$rows[]=$r;$i++;if(count($rows)>=$limit*2){$rows=array_values(array_filter($rows,fn($k)=>$k%2===0,ARRAY_FILTER_USE_KEY));$stride*=2;}}
 if($last!==null && end($rows)!==$last)$rows[]=$last;return gg_chart_sample($rows,$limit);
}
