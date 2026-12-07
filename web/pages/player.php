<?php
/**
 * Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * This file is part of GunGame AMXX 3++ - pur3gaming Edition.
 *
 * See LICENSE for the full license text.
 */

/** Render the player content module. */
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
?>
<?php if ($profile): ?>
<?php $ggTabs=['overview','identity','combat','skill','activity','weapons','progression']; $ggTab=is_string($_GET['tab']??null)&&in_array($_GET['tab'],$ggTabs,true)?$_GET['tab']:'overview'; foreach (['weapons','progression'] as $k) if(isset($ggSchema[$k])) $ggProfile[$k]=[]; if (!in_array($ggTab,['overview','identity'],true) && !isset($ggProfile[$ggTab]) && !($ggTab==='skill' && isset($ggProfile['skill_history']))) $ggTab='overview'; ?>
<?php if ($profile): ?><section class="panel gg-profile-nav">
    <div class="section-title"><h2><?= gg_player_label($profile['name']===$profile['authid']?translate('player.pending_name'):$profile['name'],$profile['authid'],$profile['serverip']) ?></h2></div>
    <p class="gg-profile-server"><?= h($profile['serverip']?:gg_game_label(gg_scope_game())) ?><?php if($game=ggAssetServerGame($profile['serverip'])): ?> · <?= h(gg_game_label($game)) ?><?php endif; ?></p><details class="gg-profile-identity"><summary><?= translate('player.identity_details') ?></summary><p><?= h($profile['authid']) ?></p></details><p class="muted"><?= translate($profile['serverip']===''&&gg_scope_game()!==''?'scope.aggregate_note':'extended.scope') ?></p><?php if(gg_scope_game()!==''&&$profile['serverip']!==''): ?><a class="detail-button" href="<?= h(portal_url(array_merge($_GET,['view'=>'player','server'=>'']))) ?>"><?= h(gg_game_label(gg_scope_game())) ?> · All-Time</a><?php endif; ?><p><a href="<?= h(portal_url(portal_return_params(array_merge($_GET,['lang'=>$languagePreference])))) ?>"><?= translate('player.close') ?></a></p>
    <nav class="gg-tabs" aria-label="<?= translate('player.profile') ?>">
    <?php foreach ($ggTabs as $t): if (!in_array($t,['overview','identity'],true) && !isset($ggProfile[$t]) && !($t==='skill' && isset($ggProfile['skill_history']))) continue; ?>
    <a class="detail-button" <?= $ggTab===$t?'aria-current="page"':'' ?> href="<?= h(portal_url(array_merge($_GET,['view'=>'player','tab'=>$t,'server'=>$profile['serverip']]))) ?>"><?= translate('extended.'.$t) ?></a>
    <?php endforeach; ?></nav>
    <?php if (count($ggProfileServers??[])>1): ?><p><?= translate('filter.server') ?>:</p><nav class="gg-tabs"><?php foreach ($ggProfileServers as $s): ?><a class="detail-button" href="<?= h(portal_url(array_merge($_GET,['view'=>'player','server'=>$s,'tab'=>$ggTab]))) ?>"><?= h($s) ?></a><?php endforeach; ?></nav><?php endif; ?>
</section><?php endif; ?>
<?php if ($ggTab==='overview'): ?>
<?php gg_identity_render($db,$ggSchema,$profile['authid'],$profile['serverip'],false); ?>
                    <!-- Player profile -->
                    <section class="panel" id="profile">
                        <h2><?= translate('player.classic') ?></h2>
                        <div class="profile-grid">
                            <div>
                                <small><?= translate('player.solo_wins') ?></small>
                                <strong><?= (($profile['wins']??null)===null?'–':num($profile['wins'])) ?></strong>
                            </div>
                            <div>
                                <small><?= translate('player.solo_points') ?></small>
                                <strong><?= (($profile['points']??null)===null?'–':num($profile['points'])) ?></strong>
                            </div>
                            <div>
                                <small><?= translate('player.solo_streak') ?></small>
                                <strong><?= (($profile['streak']??null)===null?'–':num($profile['streak'])) ?></strong>
                            </div>
                            <div>
                                <small><?= translate('player.team_wins') ?></small>
                                <strong><?= (($profile['wins_tp']??null)===null?'–':num($profile['wins_tp'])) ?></strong>
                            </div>
                            <div>
                                <small><?= translate('player.team_points') ?></small>
                                <strong><?= (($profile['points_tp']??null)===null?'–':num($profile['points_tp'])) ?></strong>
                            </div>
                            <div>
                                <small><?= translate('player.team_streak') ?></small>
                                <strong><?= (($profile['streak_tp']??null)===null?'–':num($profile['streak_tp'])) ?></strong>
                            </div>
                        </div>
                        <p class="muted">
                            <?= translate('player.last_saved') ?>
                            <?= (($profile['timestamp']??null)===null?'–':dt($profile['timestamp'])) ?>
                        </p>
                    </section>
                <?php endif; ?>
<?php if($ggTab==='identity'){gg_identity_render($db,$ggSchema,$profile['authid'],$profile['serverip'],true);}elseif(in_array($ggTab,['weapons','progression'],true)){require_once __DIR__.'/../includes/web02_view.php';if($ggTab==='weapons' && $profile['serverip']==='' && gg_scope_game()!=='') { $entry=$ggSchema['weapons'];$fields=array_intersect(array_slice(gg02_specs()['weapons'],1),array_keys($entry['columns']));[$ws,$wa]=gg_scope_table($db,$entry['table']);$st=$db->prepare('SELECT weapon_id'.($fields?','.implode(',',array_map(fn($f)=>"SUM($f) AS $f",$fields)):'').' FROM '.$entry['table'].' WHERE authid=?'.$ws.' GROUP BY weapon_id ORDER BY weapon_id');$st->execute(array_merge([$profile['authid']],$wa));gg02_table('weapons',$st->fetchAll()); } else gg02_show($ggTab,['authid'=>$profile['authid']]+($profile['serverip']!==''?['serverip'=>$profile['serverip']]:[]),$ggTab==='weapons'?'kills':'level',500);}else require __DIR__.'/../includes/player_extended_view.php'; ?>
<?php else: ?><p class="panel"><?= translate('player.not_found') ?></p><?php endif; ?>
                
