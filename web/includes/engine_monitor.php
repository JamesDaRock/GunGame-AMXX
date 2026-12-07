<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
function gg_engine_monitor(PDO $db,array $schema,string $server,array $fields): void {
 echo '<section class="panel"><h2>'.h(translate('monitor.health_engine')).'</h2><p class="muted">'.h(translate('monitor.engine_note')).'</p>';
 try {
 $e=$schema['health_engine']??[]; $cols=$e['columns']??[];
 if(!isset($cols['serverip'],$cols['recorded_at'])) {echo '<p>'.h(translate('web02.missing')).'</p></section>';return;}
 $fields=array_values(array_intersect($fields,array_keys($cols))); $table=$e['table'];
 $rows=gg02_rows($db,$schema,'health_engine',$fields,['serverip'=>$server],'recorded_at',120);
 if(!$rows){echo '<p>'.h(translate('web02.empty')).'</p></section>';return;}
 $latest=$rows[0]; echo '<p>'.h(translate('monitor.freshness')).': '.h(dt($latest['recorded_at'])).'</p><div class="profile-grid">';
 foreach(['fps_avg','fps_min','fps_max_measured','frame_avg_ms','frame_p95_ms','frame_p99_ms','frame_spikes','sys_ticrate','slots_used','slots_free','cpu_pct','ram_mb','network_in_kbps','network_out_kbps'] as $f) if(array_key_exists($f,$latest))echo '<div><small>'.h(gg_chart_label($f)).'</small><strong>'.h(gg_stat_value($f,$latest[$f])).'</strong></div>';
 echo '</div>';
 $where='serverip=?';$args=[$server];if($d=gg_chart_days()){$where.=' AND recorded_at>=?';$args[]=gg_chart_cutoff($d);}
 $bounds=gg_chart_query($db,"SELECT MIN(recorded_at) AS lo,MAX(recorded_at) AS hi FROM $table WHERE $where",$args);$lo=$bounds[0]['lo']??null;$hi=$bounds[0]['hi']??null;
 if($lo!==null){$bucket=max(1,(int)ceil(((int)$hi-(int)$lo+1)/240));$chron=gg_chart_query($db,'SELECT '.implode(',',array_map(fn($f)=>'h.'.$f,$fields))." FROM $table h JOIN (SELECT MAX(recorded_at) AS t FROM $table WHERE $where GROUP BY FLOOR((recorded_at-?)/?)) b ON h.recorded_at=b.t WHERE h.serverip=? ORDER BY h.recorded_at",array_merge($args,[(int)$lo,$bucket,$server]));
 foreach(['engine_fps'=>['fps_avg','fps_min','fps_max_measured'],'engine_frame'=>['frame_avg_ms','frame_p50_ms','frame_p95_ms','frame_p99_ms'],'engine_extremes'=>['frame_min_ms','frame_max_ms'],'engine_spikes'=>['frame_spikes'],'engine_slots'=>['slots_used','slots_free','spectators'],'engine_activity'=>['spawns','level_ups','level_downs']] as $title=>$metrics){$metrics=array_values(array_intersect($metrics,$fields));if($metrics)gg_chart(translate('monitor.'.$title),$chron,'recorded_at',$metrics,true);}}
 echo '<div class="table-scroll gg-monitor-scroll" tabindex="0" role="region" aria-label="'.h(translate('monitor.health_engine')).'"><table class="gg-stat-table gg-monitor-table"><thead><tr>';foreach($fields as $f)echo '<th>'.h(gg_chart_label($f)).'</th>';echo '</tr></thead><tbody>';foreach($rows as $r){echo '<tr>';foreach($fields as $f)echo '<td>'.h(gg_stat_value($f,$r[$f]??null)).'</td>';echo '</tr>';}echo '</tbody></table></div>';
 }catch(PDOException $ex){error_log('GunGame engine monitoring query failed');echo '<p>'.h(translate('error.database')).'</p>';}
 echo '</section>';
}
