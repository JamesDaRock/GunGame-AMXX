// ============================================================================
// GunGame AMXX 3++ - pur3gaming Edition
// ============================================================================
// Original Project : GunGame AMXX
// Original Author  : Avalanche
// Original Version : 2.13c
// Version           : 3.0.0-rc5-LT05-runtimefix06
// Development       : pur3gaming
// Developer         : JamesDaRock
// Maintainer        : JamesDaRock
// Project Website   : https://gungame.jamesdarock.com
// Developer Website : https://jamesdarock.com
// Repository        : https://github.com/JamesDaRock/GunGame-AMXX
//
// Independent continuation of GunGame AMXX 2.13c, not an official Avalanche
// release. The goal is to preserve gameplay while improving compatibility,
// stability, performance, maintainability and database functionality.
//
// Development targets: AMX Mod X 1.10, ReHLDS, ReGameDLL, YaPB fake SteamID
// support, MySQL/MariaDB optimization and improved statistics.
// ============================================================================
// ORIGINAL PROJECT CREDITS
// ============================================================================
// Avalanche - original development and maintenance.
// 3volution - bug fixes, testing and development suggestions.
// raa - crash investigation and respawn bug discovery.
// BAILOPAN - binary logging, CSDM spawn files and AMX Mod X.
// VEN - FakeMeta Utilities.
// SeNz0r - additional GunGame sounds.
//
// Community Supporters:
// 3volution, aligind4h0us3, arkshine, bmp, Curryking,
// Gunny, IdiotSavant, Mordekay, polakpolak, raa, Silver
// Dragon, Smileypt, Tomek Kalkowski, ToT | V!PER, and Vm|Mayhem.
//
// Translation Contributors:
// arkshine, b!orn, commonbullet, Curryking, Deviance,
// D o o m, eD., e-N-z, Fr3ak0ut, godlike, harbu, iggy_bus,
// jopmako, jozzz, KylixMynxAltoLAG, MeRcyLeZZ, Min2liz,
// Mordekay, Morpheus759, rpm, SAMURAI16, Simbad, TEG,
// ToT | V!PER, trawiator, Twilight Suzuka, webpsiho.
//
// Special thanks to all other original contributors and supporters.
// ============================================================================
// PUR3GAMING EDITION CREDITS
// ============================================================================
// Pascal 'JamesDaRock' Neumann (pur3gaming) - project maintainer.
// Thanks to the developers and contributors of AMX Mod X, Metamod,
// ReHLDS, ReGameDLL and YaPB.
// All original copyright notices and applicable license terms are retained.
// ============================================================================
// COPYRIGHT AND LICENSING
// ============================================================================
//
// GunGame AMXX 3++ - pur3gaming Edition
//
// Original GunGame AMXX 2.13c by Avalanche.
//
// Copyright (C) 2026 Pascal 'JamesDaRock' Neumann
// for the pur3gaming Edition contributions and modifications.
//
// License: GNU General Public License, version 2 or any later version.
// License identifier: GPL-2.0-or-later
//
// The pur3gaming Edition contributions are free software: you can
// redistribute them and/or modify them under the terms of the GNU
// General Public License as published by the Free Software Foundation,
// either version 2 of the License, or (at your option) any later version.
//
// This software is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
// See the GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this software. If not, see https://www.gnu.org/licenses/.
//
// See LICENSE for the complete license text.
//
// All original copyright notices, contributor acknowledgements
// and applicable third-party license terms remain unaffected.
//
// ============================================================================

// Both statistics backends are compiled into this plugin.

#pragma dynamic 32768 // RF06: headroom for nested snapshot and recovery paths

#include <amxmodx>
#include <amxmisc>
#include <fakemeta>
#include <fakemeta_util>
#include <cstrike>
#include <hamsandwich>
#include <geoip>
#include <sockets>

// pur3gaming: YaPB fake auth IDs observed through FakeMeta.
// No separate bridge module required.
#define GG_YAPB_MAX_CLIENTS 32
new gg_yapb_userid[GG_YAPB_MAX_CLIENTS + 1];
new gg_yapb_authid[GG_YAPB_MAX_CLIENTS + 1][32];
new gg_yapb_fake_cvar;
new gg_yapb_pending[GG_YAPB_MAX_CLIENTS + 1];


// ============================================================================
// PLUGIN INFORMATION
// ============================================================================

new const GG_NAME[]             = "GunGame AMXX";
new const GG_VERSION[]          = "3.0.0-rc5-LT05-runtimefix06";
new const GG_AUTHOR[]           = "JamesDaRock";
new const GG_MAINTAINER[]       = "JamesDaRock";
new const GG_DEVELOPMENT[]      = "pur3gaming";
new const GG_ORIGINAL_AUTHOR[]  = "Avalanche";
new const GG_ORIGINAL_VERSION[] = "2.13c";
new const GG_EDITION[]          = "pur3gaming Edition";
new const GG_PROJECT_URL[]      = "https://gungame.jamesdarock.com";
new const GG_DEVELOPER_URL[]    = "https://jamesdarock.com";
new const GG_URL[]              = "https://github.com/JamesDaRock/GunGame-AMXX";

// ============================================================================
// INTERNAL DEFINITIONS
// ============================================================================
#define LANG_PLAYER_C		-76 // for gungame_print (arbitrary number)
#define TNAME_SAVE		pev_noise3 // for blocking game_player_equip and player_weaponstrip
#define WINSOUNDS_SIZE		(MAX_WINSOUNDS*MAX_WINSOUND_LEN)+1 // for gg_sound_winner

// more customizable-friendly defines
#define TOP_PLAYERS		10 // for !top10
#define MAX_WEAPONS		36 // for gg_weapon_order
#define MAX_WINSOUNDS		12 // for gg_sound_winnner
#define MAX_WINSOUND_LEN	48 // for gg_sound_winner
#define TEMP_SAVES		32 // for gg_save_temp
#define MAX_WEAPON_ORDERS	11 // for random gg_weapon_order
#define LEADER_DISPLAY_RATE	10.0 // for gg_leader_display
#define MAX_SPAWNS		128 // for gg_dm_spawn_random
#define MAX_STATS_RANK		1000 // cap of 1000 = 0.0063495ish sec for longest stats_get_position, cap of 5000 = 0.0327655ish sec

// returns which of the two stats files we should be using currently (si stands for Stats Index)
#define get_gg_si() (get_pcvar_num(gg_stats_split) && get_pcvar_num(gg_teamplay))

// cs_set_user_money
#if cellbits == 32
#define OFFSET_CSMONEY	115
#else
#define OFFSET_CSMONEY	140
#endif
#define OFFSET_LINUX	5

// animations
#define USP_DRAWANIM	6
#define M4A1_DRAWANIM	5

// saves memory???
new const WEAPON_HEGRENADE[]	= "weapon_hegrenade";
new const WEAPON_KNIFE[]	= "weapon_knife";
new const WEAPON_GLOCK18[]	= "weapon_glock18";
new const HEGRENADE[]		= "hegrenade";
new const KNIFE[]			= "knife";
new const BRASS_BELL_SOUND[]	= "gungame/gg_brass_bell.wav";
new const KILL_DING_SOUND[]	= "buttons/bell1.wav";

// toggle_gungame
enum
{
	TOGGLE_FORCE = -1,
	TOGGLE_DISABLE,
	TOGGLE_ENABLE
};

// gg_status_display
enum
{
	STATUS_LEADERWPN = 1,
	STATUS_YOURWPN,
	STATUS_KILLSLEFT,
	STATUS_KILLSDONE
};

// value of bombStatus[3]
enum
{
	BOMB_PICKEDUP = -1,
	BOMB_DROPPED,
	BOMB_PLANTED
};

// for gg_messages
#define MSGS_CLASSIC	2
#define MSGS_NOCOLOR	4
#define MSGS_HIDETEXT	8
#define MSGS_HIDEHUD	16

// task ids
#define TASK_END_STAR			200
#define TASK_RESPAWN			300
#define TASK_CLEAR_SAVE			500
#define TASK_CHECK_DEATHMATCH		600
#define TASK_REMOVE_PROTECTION	700
#define TASK_TOGGLE_GUNGAME		800
#define TASK_WARMUP_CHECK		900
#define TASK_VERIFY_WEAPON		1000
#define TASK_DELAYED_SUICIDE		1100
#define TASK_REFRESH_NADE		1200
#define TASK_LEADER_DISPLAY		1300
#define TASK_PLAY_LEAD_SOUNDS		1400
#define TASK_CHECK_JOINCLASS		1500
#define TASK_AUTOVOTE_RESULT		1600
#define TASK_GET_TOP_PLAYERS		1700
#define TASK_YAPB_AUTH 1800
#define TASK_HANDICAP_DELAY 1900
#define TASK_SQL_RECONNECT 2000
#define TASK_RESPAWN_COUNTDOWN 2100
#define TASK_CZBOT_HOOK 2200

//**********************************************************************
// VARIABLE DEFINITIONS
//**********************************************************************

// pcvar holders
// Runtime debug controls.
new gg_debug_handicap_fault;
new gg_debug_handicap_delay;
new gg_sql_init_generation;
new bool:gg_sql_probe_pending;
new bool:gg_sql_init_pending;
new gg_handicap_delay_generation[33];
new gg_debug, gg_debug_sql, gg_debug_stats, gg_debug_ranking, gg_debug_handicap, gg_debug_spawn, gg_debug_motd, gg_debug_cache;

new gg_enabled, gg_ff_auto, gg_vote_setting, gg_map_setup, gg_join_msg,
gg_weapon_order, gg_max_lvl, gg_triple_on, gg_turbo, gg_knife_pro,
gg_worldspawn_suicide, gg_handicap_on, gg_top10_handicap, gg_warmup_timer_setting,
gg_warmup_weapon, gg_sound_levelup, gg_sound_leveldown, gg_sound_levelsteal,
gg_sound_nade, gg_sound_knife, gg_sound_welcome, gg_sound_triple, gg_sound_winner,
gg_kills_per_lvl, gg_vote_custom, gg_changelevel_custom, gg_ammo_amount,
gg_stats_prune, gg_refill_on_kill, gg_messages, gg_tk_penalty,
gg_save_temp, gg_stats_mode, gg_pickup_others, gg_stats_winbonus, gg_map_iterations,
gg_warmup_multi, gg_stats_ip, gg_extra_nades, gg_endmap_setup, gg_autovote_rounds,
gg_autovote_ratio, gg_autovote_delay, gg_autovote_time, gg_autovote_mode, gg_ignore_bots, gg_nade_refresh,
gg_block_equips, gg_leader_display, gg_leader_display_x, gg_leader_display_y,
gg_sound_takenlead, gg_sound_tiedlead, gg_sound_lostlead, gg_lead_sounds, gg_knife_elite,
gg_teamplay, gg_teamplay_knife_mod, gg_teamplay_nade_mod, gg_suicide_penalty, gg_winner_motd,
gg_bomb_defuse_lvl, gg_nade_glock, gg_nade_smoke, gg_nade_flash, gg_give_armor, gg_give_helmet,
gg_dm, gg_dm_sp_time, gg_dm_sp_mode, gg_dm_spawn_random, gg_dm_spawn_delay, gg_dm_corpses, gg_awp_oneshot,
gg_host_touch_reward, gg_host_rescue_reward, gg_host_kill_reward, gg_dm_countdown, gg_status_display,
gg_dm_spawn_afterplant, gg_block_objectives, gg_host_kill_penalty, gg_dm_start_random, gg_allow_changeteam,
gg_teamplay_timeratio, gg_disable_money, gg_kills_botmod, gg_bots_skipnade, gg_bots_knifeable,
gg_afk_protection, gg_stats_split, gg_top10_ppp;

// weapon information
new maxClip[31] = { -1, 13, -1, 10, 1, 7, -1, 30, 30, 1, 30, 20, 25, 30, 35, 25, 12, 20,
		10, 30, 100, 8, 30, 30, 20, 2, 7, 30, 30, -1, 50 };

new maxAmmo[31] = { -1, 52, -1, 90, -1, 32, 1, 100, 90, -1, 120, 100, 100, 90, 90, 90, 100, 100,
		30, 120, 200, 32, 90, 120, 60, -1, 35, 90, 90, -1, 100 };

new weaponSlots[31] = { -1, 2, -1, 1, 4, 1, 5, 1, 1, 4, 2, 2, 1, 1, 1, 1, 2, 2, 1, 1, 1, 1, 1, 1, 1,
		4, 2, 1, 1, 3, 1 };

enum statsData
{
	sdAuthid[32],
	sdWins[2],
	sdName[32],
	sdTimestamp, // [1]
	sdPoints[2],
	sdStreak[2]
}; // size = 71

enum saveData
{
	svAuthid[32],
	svLevel, // [1]
	svScore, // [1]
	svStatsPosition[2],
	svTeamTimes[2],
	svTime // [1]
}; // size = 39

// misc
new weapons_menu, scores_menu, level_menu, warmup = -1, warmupWeapon[24], voted, won, trailSpr, roundEnded,
menuText[512], dummy[2], tempSave[TEMP_SAVES][saveData], czero, maxPlayers, mapIteration = 1, cfgDir[32],
autovoted, autovotes[3], autovote_mode, roundsElapsed, gameCommenced, cycleNum = -1, czbot_hams, mp_friendlyfire,
winSounds[MAX_WINSOUNDS][MAX_WINSOUND_LEN+1], numWinSounds, currentWinSound, hudSyncWarmup, hudSyncReqKills,
hudSyncLDisplay, shouldWarmup, ggActive, teamLevel[3], teamLvlWeapon[3][24], teamScore[3], bombMap, hostageMap,
bombStatus[4], c4planter, Float:spawns[MAX_SPAWNS][9], spawnCount, csdmSpawnCount, hudSyncCountdown,
weaponName[MAX_WEAPONS+1][24], Float:weaponGoal[MAX_WEAPONS+1], weaponNum, initTeamplayStr[32], initTeamplayInt = -1,
bot_quota, spareName[32], sqlInit, galileoID = -1;

// stats file stuff
new sfStatsStruct[statsData], lastStatsMode = -909;

enum GGStatsState
{
	GG_STATS_UNLOADED = 0,
	GG_STATS_LOADING,
	GG_STATS_READY,
	GG_STATS_FAILED
};
new GGStatsState:gg_sql_load_state[33], gg_sql_load_generation[33];
new gg_sql_load_auth[33][32];
// Deferred first-spawn handicap decisions are bound to a connection and match.
new gg_handicap_pending[33], gg_handicap_userid[33], gg_handicap_generation[33];
new gg_handicap_spawn_serial[33], gg_handicap_match[33], gg_handicap_retry[33];
new gg_handicap_auth[33][32];
new gg_top_generation[33], gg_top_rows[33], gg_top_pages[33], gg_top_streak[33];
new gg_top_champ_name[33][32], gg_top_champ_auth[33][32];

// Match-end snapshot for the future threaded save pipeline.
enum GGSavePlayer
{
	ggSaveSlot,
	ggSaveUserid,
	ggSaveAuthid[32],
	ggSaveName[32],
	ggSaveTeam[10],
	ggSavePoints,
	ggSaveWins
};
new gg_sql_save_players[32][GGSavePlayer];
new gg_sql_save_count, gg_sql_save_time, gg_sql_save_mode, gg_sql_save_index;
new gg_sql_save_winner, gg_sql_save_teamplay;
new gg_sql_save_pending, gg_sql_save_generation;
// One-shot lifecycle guard: SQL callbacks and fallback paths must not finalize twice.
new bool:gg_match_finish_invoked;
// Match end provenance (no SQL schema change).
// The reason is frozen by win() and retained until the next iteration.
enum _:GG_END_REASON { GG_END_NORMAL = 0, GG_END_TIME_LIMIT, GG_END_INTERMISSION, GG_END_ADMIN };
// Match History: one immutable snapshot per win, separate from gg_winmotd.
new gg_history_match_id[48], gg_history_winner[32], gg_history_loser[32];
new gg_history_map[64], gg_history_reason[24], gg_history_mode;
new gg_history_team, gg_history_duration, gg_history_ended_at, gg_history_iteration;
new bool:gg_history_queued;
#define GG_HISTORY_QUEUE_SIZE 128
#define GG_HISTORY_DISK_SIZE 1024
#define GG_HISTORY_SQL_LENGTH 12000
#define TASK_HISTORY_RETRY 24793
new gg_history_sql[GG_HISTORY_QUEUE_SIZE][GG_HISTORY_SQL_LENGTH];
new gg_history_attempt[GG_HISTORY_QUEUE_SIZE];
new gg_history_queue_head, gg_history_queue_tail, gg_history_queue_count;
new bool:gg_history_write_pending;
new gg_history_generation;
new gg_history_disk_slot[GG_HISTORY_QUEUE_SIZE];
new bool:gg_history_rejected[GG_HISTORY_DISK_SIZE];
#define GG_MUTQ_MAX 1024
#define GG_MUTQ_IDLEN 40
#define GG_MUTQ_FIELDLEN 40
new gg_mutq_count, gg_mutq_nextseq=1;
new gg_mutq_seq[GG_MUTQ_MAX],gg_mutq_old[GG_MUTQ_MAX],gg_mutq_new[GG_MUTQ_MAX];
new gg_mutq_identity[GG_MUTQ_MAX][GG_MUTQ_IDLEN];
new gg_mutq_field[GG_MUTQ_MAX][GG_MUTQ_FIELDLEN];
new bool:gg_mutq_loaded;
new bool:gg_mutq_fault;
new gg_month_sql_reconcile_at;
new gg_history_recovery_last_log;


new gg_end_reason_requested = GG_END_NORMAL;
new gg_end_reason_final = GG_END_NORMAL;
stock gg_end_reason_name(reason, output[], len)
{
	switch(reason)
	{
		case GG_END_TIME_LIMIT: copy(output,len,"TIME_LIMIT");
		case GG_END_INTERMISSION: copy(output,len,"INTERMISSION");
		case GG_END_ADMIN: copy(output,len,"ADMIN_WIN");
		default: copy(output,len,"NORMAL_WIN");
	}
}

new bool:gg_restart_in_progress;
new bool:gg_mapchange_dispatched;
new bool:gg_lt_shutdown;

new Float:gg_debug_save_start, gg_debug_save_reads, gg_debug_save_writes;
new gg_sql_streak_queries[8][1536], gg_sql_streak_count, gg_sql_streak_cursor;
new gg_sql_stats_found[32], gg_sql_stats_cursor;
new gg_sql_save_record, gg_sql_save_record_exists, gg_sql_save_streaks[32];
new gg_sql_finish_loser, gg_sql_finish_restart, Float:gg_sql_finish_chattime;
new gg_sql_finish_winner_userid, gg_sql_finish_loser_userid;
new gg_sql_finish_userids[33], gg_sql_finish_authids[33][32];
new gg_win_sql_pending, gg_win_sql_generation, gg_win_sql_timestamp, gg_winner_motd_history;
// Frozen identity of the SQL MOTD batch; independent of later matches.
new gg_win_sql_match_id[48];
new Float:gg_match_started_at = -1.0;
// Trigger the final time-limit win before engine intermission.
new bool:gg_prelimit_finish_started = false;
// Original time-limit period for a new iteration on the same map.
new Float:gg_prelimit_period_minutes = 0.0;
new bool:gg_prelimit_intermediate = false;

new gg_match_duration = -1;
new gg_win_sql_insert[24576], gg_win_sql_url[64], gg_win_sql_name[32];
new gg_win_sql_userids[33], gg_win_sql_authids[33][32];


// event ids
new gmsgSayText, gmsgCurWeapon, gmsgStatusIcon, gmsgBombDrop, gmsgBombPickup, gmsgHideWeapon,
gmsgCrosshair, gmsgScenario;

// player values
new level[33], levelsThisRound[33], score[33], lvlWeapon[33][24], star[33], welcomed[33],
page[33], lastKilled[33], hosties[33][2], silenced[33], respawn_timeleft[33], Float:lastSwitch[33], lastTeam[33],
spawnSounds[33], spawnProtected[33], statsPosition[33][2], Float:teamTimes[33][2], pointsExtraction[33][5],
Float:spawnOrigin[33][3], Float:spawnAngles[33][3], afkCheck[33], playerStats[33][statsData];

	#include <sqlx>

	// flags for the "flags" field in the gg_sql_winmotd table
	#define WON		1
	#define LOST	2
	#define LASTKILL	4
	#define NEWRECORD	8

	new gg_sql_host, gg_sql_user, gg_sql_pass, gg_sql_db, gg_sql_table, gg_sql_combat_table, gg_sql_streak_table, gg_sql_winmotd_table,
	sqlTable[128], sqlCombatTable[128], sqlStreakTable[128], sqlPlayersTable[128], serverip[64], Handle:tuple, Handle:db, mkQuery[1536];
	new gg_stats_file, gg_stats_streak_file;

	new sfFile[256], sfLineData[112], sfAuthid[32], sfTimestamp[12], Array:statsArray, Array:statsPointers[2], statsSize[2];
new gg_stats_backend, gg_stats_refresh_on_join;
new gg_streak_path[256];
// Extended combat instrumentation (connection-local preview, no persistence).
enum _:GGCombatPreview
{
	GCP_KILLS, GCP_DEATHS, GCP_SUICIDES, GCP_TEAMKILLS,
	GCP_KNIFE, GCP_GRENADE, GCP_STOLEN, GCP_LOST,
	GCP_KILLRUN, GCP_DEATHRUN, GCP_BESTKILL, GCP_WORSTDEATH,
	GCP_TK_ALLOWED, GCP_TK_PENALIZED, GCP_HUMAN_KILLS, GCP_HUMAN_DEATHS, GCP_BOT_KILLS, GCP_BOT_DEATHS,
	GCP_HEADSHOTS, GCP_HITS, GCP_DAMAGE_DEALT, GCP_DAMAGE_TAKEN, GCP_SHOTS, GCP_SHOTS_HIT, GCP_SHOTS_MEASURED
};
new gg_combat_preview;
new gg_shot_entity[33], gg_shot_clip[33], gg_shot_weapon[33], gg_shot_consumed[33];
new gg_shot_hits[33], gg_shot_last_hit[33], gg_damage_shot[33];
new Float:gg_damage_before[33];
new gg_damage_attacker[33];
new gg_activity_auth[33][32], gg_activity_last[33], gg_activity_values[33][8];
new gg_activity_team[33];
new gg_activity_load_userid[33], gg_activity_load_retry[33];
new gg_weapon_extra[33][31][8], bool:gg_weapon_dirty[33][31];
new gg_rating_capture, gg_sql_rating_events_table, sqlRatingEventsTable[65];
new bool:gg_schema_apply;
new gg_extended_table_cvar[7], gg_extended_table[7][65];
new gg_rating_vweapon[33], gg_rating_vhealth[33], gg_rating_varmor[33];
new gg_rating_batch[8192], gg_rating_batch_count;
new gg_rating_sequence, gg_rating_session[48];
new gg_rating_sql_query[32768], gg_rating_sql_pending;
new gg_rating_sql_cursor[256];
new Trie:gg_rating_completed_files;
new gg_rating_scan_handle, gg_rating_scan_entry[128], gg_rating_selected[128];
new gg_weapon_projection_pending;
new gg_weapon_clock[33], gg_weapon_equipped[33];
enum _:GGProgressRow { GP_AUTH[32], GP_RULE[64], GP_ORDER[16], GP_WEAPON, GP_LEVEL, GP_GOAL, GP_PROGRESS, GP_ATTEMPTS, GP_COMPLETIONS, GP_KILLS, GP_DEATHS, GP_TIME, GP_STOLEN, GP_LOST, GP_DIRTY };
new Array:gg_progress_rows;
new gg_progress_datadir[192];
new gg_progress_slot[33], gg_progress_clock[33], gg_progress_steal[33];
new gg_skill_seed_pending;
new gg_skill_enabled;
new gg_wr_state[31][5];
new bool:gg_wr_loaded, bool:gg_wr_dirty;
new gg_skill_auth[33][32], gg_skill_state[33][10];
new bool:gg_skill_dirty[33];
new gg_history_day[33][11], gg_history_state[33][8];
new bool:gg_history_dirty[33];
new bool:gg_backend_dual;
new gg_stats_retention, gg_retention_pending, gg_debug_dev;
new gg_combat[33][GGCombatPreview];
new gg_combat_base[33][GGCombatPreview], gg_combat_auth[33][32];
new gg_combat_generation[33], bool:gg_combat_loaded[33], bool:gg_combat_loading[33];
// Per-slot baselines for the monthly match ledger; reset on disconnect/new identity.
new gg_month_combat_base[33][4], gg_month_time_base[33];
new gg_month_assists[33], gg_month_assist_base[33];
new gg_assist_last_attacker[33], gg_assist_last_userid[33], gg_assist_last_time[33];
new gg_month_auth[33][32];
new gg_month_replay_season[12];
// Durable month-close coordinator. Never destructively reset on a timer.
new gg_stats_season_reset;
new bool:gg_lt_season_coordinator_enabled = false; // LT build: not configurable
new bool:gg_season_inventory_busy;
new gg_season_inventory_count[2];
new gg_season_inventory_time;
new bool:gg_season_inventory_ok;
#define GG_SEASON_SNAPSHOT_PAGE 100
#define GG_SEASON_SNAPSHOT_TABLES 9
new bool:gg_season_snapshot_busy;
new bool:gg_season_snapshot_ready;
new gg_season_snapshot_table;
new gg_season_snapshot_offset;
new gg_season_snapshot_rows[GG_SEASON_SNAPSHOT_TABLES];
new gg_season_snapshot_month[12];
new gg_season_snapshot_last_error[160];
new bool:gg_season_verify_sql_busy;
new bool:gg_season_verify_sql_ok;
new gg_season_verify_sql_stage;
new gg_season_verify_sql_checked;
new gg_season_verify_sql_error[160];
#define GG_SEASON_FILE_GROUPS 9
new const gg_season_file_group_names[GG_SEASON_FILE_GROUPS][] = {
	"stats", "streaks", "combat", "skill", "skill_history", "weapons", "progression", "sessions", "rating"
};
new bool:gg_season_file_busy;
new bool:gg_season_file_ready;
new gg_season_file_group;
new gg_season_file_count;
new gg_season_file_bytes;
new gg_season_file_error[160];
new gg_season_file_month[12];
new gg_season_file_cursor[192];
new gg_season_file_manifest[380];
new bool:gg_season_verify_file_ok;
new gg_season_verify_file_checked;
new gg_season_verify_file_error[160];
#define GG_SEASON_DEFER_EMERGENCY (1<<0)
#define GG_SEASON_DEFER_SQL_REPLAY (1<<1)
#define GG_SEASON_DEFER_FILE_REBUILD (1<<2)
new gg_season_deferred_mask;
new bool:gg_season_deferred_loaded;
new bool:gg_season_deferred_journal_error;
new gg_season_deferred_ack_count;
new gg_season_deferred_ack_failures;
new gg_season_deferred_replayed;
new gg_season_deferred_dispatched_mask;
new gg_season_deferred_next_retry[3];
new gg_season_deferred_retry_count[3];
#define GG_SEASON_DEFER_RETRY_SECONDS 300
#define GG_SEASON_GAMEPLAY_FAMILIES 9
new gg_season_gameplay_counts[GG_SEASON_GAMEPLAY_FAMILIES];
new gg_season_gameplay_total;
#define GG_SEASON_MUTATION_FAMILIES 10
new gg_season_mutation_counts[GG_SEASON_MUTATION_FAMILIES];
new gg_season_mutation_last_family = -1;
new gg_season_mutation_total;
new bool:gg_season_admission_intent_loaded;
new bool:gg_season_admission_intent_error;
new gg_season_admission_intent_count;

new gg_season_active[12], gg_season_pending[12];
new bool:gg_season_close_blocked;
new bool:gg_season_state_fault;
new gg_season_phase; // 0 idle, 1 pending, 2 waiting SQL, 3 exporting, 4 evidence only
new gg_season_sql_retry_at, gg_season_sql_retry_count;
new bool:gg_season_sql_paused;
new gg_season_sql_pause_reason[160];
// Fail-closed quiescence gate. This is a DRAIN CHECK,
// not yet a complete cross-backend write barrier. Never authorize reset.
new gg_season_quiet_since;
new gg_season_quiet_failures;
new gg_season_quiet_reason[160];
new bool:gg_season_quiet_ready;
// A shared write-activity epoch for the known statistics writers.
// This is an invalidation barrier, NOT a mechanism that discards writes.
new gg_season_write_epoch;
new gg_season_write_last;
new gg_season_write_events;
new gg_season_write_snapshot_epoch;
new gg_season_write_reasons[160];
// Cooperative barrier for nonessential background archive writers.
// Gameplay/health persistence is NEVER discarded: any such writer revokes
// the barrier and forces a fresh snapshot. This is not a SQL transaction.
new bool:gg_season_archive_barrier;
new gg_season_archive_barrier_epoch;
new gg_season_sql_cut_epoch;
new gg_season_file_cut_epoch;
new bool:gg_season_file_inside_sql_cut;
new gg_season_cut_backend;
new bool:gg_season_cut_dual;
new gg_season_archive_barrier_revoked;
new gg_season_archive_deferred_jobs;




// Rotating, bounded scan of immutable File monthly ledgers for SQL reconciliation.
new gg_month_sql_last_path[384];
// Bounded, asynchronous historical File/SQL reconciliation.
new bool:gg_dual_history_pending;
new gg_dual_history_kind;
new gg_dual_history_last_path[2][384];
new gg_dual_history_next_kind;
new gg_dual_history_file[384],gg_dual_history_match[48];
// Bounded FIFO of independently pending match re-verifications.
// Every entry retains its immutable source path; scans can reconstruct work after restart.
#define GG_MATCH_REVERIFY_CAP 32
new gg_dual_match_verify_count;
new gg_dual_match_verify_files[GG_MATCH_REVERIFY_CAP][384];
new gg_dual_match_verify_ids[GG_MATCH_REVERIFY_CAP][48];
new gg_dual_match_verify_attempts[GG_MATCH_REVERIFY_CAP];
new gg_dual_match_verify_next[GG_MATCH_REVERIFY_CAP];
new gg_dual_match_verify_clock;
// Explicit, non-authoritative reconciliation audit counters.
// Counters reset on plugin/map restart and are NOT proof of a complete archive scan.
new gg_dual_audit_checked[3],gg_dual_audit_clean[3],gg_dual_audit_mismatch[3];
new gg_dual_audit_errors,gg_dual_audit_last_success;

new bool:gg_month_verify_pending;
new gg_month_verify_path[384],gg_month_verify_id[48],gg_month_verify_season[12];
new gg_month_verify_ended;
new const gg_combat_columns[][] = {"kills", "deaths", "suicides", "teamkills", "knife_kills", "grenade_kills", "levels_stolen", "levels_lost", "best_kill_streak", "worst_death_streak", "teamkills_allowed", "teamkills_penalized", "human_kills", "human_deaths", "bot_kills", "bot_deaths", "headshots", "hits", "damage_dealt", "damage_taken", "shots_fired", "shots_hit", "shots_measured"};
new const gg_combat_fields[] = {GCP_KILLS,GCP_DEATHS,GCP_SUICIDES,GCP_TEAMKILLS,GCP_KNIFE,GCP_GRENADE,GCP_STOLEN,GCP_LOST,GCP_BESTKILL,GCP_WORSTDEATH,GCP_TK_ALLOWED,GCP_TK_PENALIZED,GCP_HUMAN_KILLS,GCP_HUMAN_DEATHS,GCP_BOT_KILLS,GCP_BOT_DEATHS,GCP_HEADSHOTS,GCP_HITS,GCP_DAMAGE_DEALT,GCP_DAMAGE_TAKEN,GCP_SHOTS,GCP_SHOTS_HIT,GCP_SHOTS_MEASURED};
new gg_month_rebuild_pending[12];
new gg_backend = -1; // Locked after initial configuration.
new bool:gg_sql_missing;
new bool:gg_identity_geo_missing;
new bool:gg_rcon_missing;
new bool:gg_identity_server_geo_checked;
new gg_identity_server_country[3];
new gg_identity_uid[33], gg_identity_start[33], gg_identity_seq;
new gg_identity_auth[33][65], gg_identity_name[33][129], gg_identity_country[33][3], gg_identity_session[33][65];
new gg_identity_bot[33], gg_identity_name_time[33], gg_identity_last_write[33];
new gg_identity_join_name[33][129];
new gg_identity_closed_at[33], gg_identity_session_rev[33];
new gg_identity_name_order[33], gg_identity_name_second[33], gg_identity_order_second, gg_identity_order_counter;
new bool:gg_identity_order_loaded;

//**********************************************************************
// INITIATION FUNCTIONS
//**********************************************************************

// plugin load

// ============================================================================
// PLUGIN LIFECYCLE AND OPTIONAL MODULE INTEGRATION
// ============================================================================

/**
 * Handle plugin natives processing.
 */
public plugin_natives()
{
	set_module_filter("gg_module_filter");
	set_native_filter("gg_native_filter");
}

/**
 * Allow optional SQL-related modules to be absent.
 */
public gg_module_filter(const module[])
{
	if(equali(module,"sockets")) { gg_rcon_missing=true; return PLUGIN_HANDLED; }
	if(equali(module,"geoip")) { gg_identity_geo_missing=true; return PLUGIN_HANDLED; }
	if (equali(module, "sqlx") || equali(module, "mysql") || equali(module, "sqlite")) return PLUGIN_HANDLED;
	return PLUGIN_CONTINUE;
}

/**
 * Allow missing SQL natives during loading and mark SQL support as unavailable.
 */
public gg_native_filter(const name[], index, trap)
{
	if(!trap && equali(name,"socket_",7)) { gg_rcon_missing=true; return PLUGIN_HANDLED; }
	if(!trap && equali(name,"geoip_",6)) { gg_identity_geo_missing=true; return PLUGIN_HANDLED; }
	if (!trap && equali(name, "SQL_", 4))
	{
		gg_sql_missing = true;
		return PLUGIN_HANDLED;
	}
	return PLUGIN_CONTINUE;
}

/**
 * Evaluate the timestamp refresh policy against the active statistics backend.
 */
stock bool:gg_refresh_on_join()
{
	new mode = get_pcvar_num(gg_stats_refresh_on_join);
	return mode == 1 || (mode == 2 && gg_backend == 1);
}
/**
 * Write project metadata to the AMX Mod X log.
 */
stock gg_log_project_info()
{
	gg_log("gungame","%s 3++ - %s", GG_NAME, GG_EDITION);
	gg_log("gungame","Version           : %s", GG_VERSION);
	gg_log("gungame","Development       : %s", GG_DEVELOPMENT);
	gg_log("gungame","Developer         : %s", GG_AUTHOR);
	gg_log("gungame","Maintainer        : %s", GG_MAINTAINER);
	gg_log("gungame","Original Author   : %s", GG_ORIGINAL_AUTHOR);
	gg_log("gungame","Original Version  : %s", GG_ORIGINAL_VERSION);
	gg_log("gungame","Project Website   : %s", GG_PROJECT_URL);
	gg_log("gungame","Developer Website : %s", GG_DEVELOPER_URL);
	gg_log("gungame","Repository        : %s", GG_URL);
}

/**
 * Print project metadata to the server console.
 */
public gg_info()
{
	server_print("========================================");
	server_print(" %s 3++ - %s", GG_NAME, GG_EDITION);
	server_print(" Version           : %s", GG_VERSION);
	server_print(" Development       : %s", GG_DEVELOPMENT);
	server_print(" Developer         : %s", GG_AUTHOR);
	server_print(" Maintainer        : %s", GG_MAINTAINER);
	server_print(" Original Author   : %s", GG_ORIGINAL_AUTHOR);
	server_print(" Original Version  : %s", GG_ORIGINAL_VERSION);
	server_print(" Project Website   : %s", GG_PROJECT_URL);
	server_print(" Developer Website : %s", GG_DEVELOPER_URL);
	server_print(" Repository        : %s", GG_URL);
	server_print("========================================");
	return PLUGIN_HANDLED;
}

// Read-only runtime snapshot; never requests statistics from SQL.
/**
 * Print a read-only runtime snapshot to the server console without querying SQL.
 */
public gg_status()
{
	new leading, name[32], cache[12];
	for(new id=1;id<=maxPlayers;id++)
		if(is_user_connected(id) && level[id] > leading) leading = level[id];
	server_print("[GG-STATUS] iteration=%i stats_mode=%i teamplay=%i leading=%i backend=%i",mapIteration,get_pcvar_num(gg_stats_mode),get_pcvar_num(gg_teamplay),leading,gg_backend);
	for(new id=1;id<=maxPlayers;id++)
	{
		if(!is_user_connected(id)) continue;
		get_user_name(id,name,31);
		switch(gg_sql_load_state[id])
		{
			case GG_STATS_LOADING: copy(cache,11,"LOADING");
			case GG_STATS_READY: copy(cache,11,"READY");
			case GG_STATS_FAILED: copy(cache,11,"FAILED");
			default: copy(cache,11,"UNLOADED");
		}
		server_print("[GG-STATUS] slot=%i userid=%i name=^"%s^" level=%i weapon=%s solo=%i team=%i cache=%s pending=%i gen=%i spawn=%i",id,get_user_userid(id),name,level[id],lvlWeapon[id],statsPosition[id][0],statsPosition[id][1],cache,gg_handicap_pending[id],gg_sql_load_generation[id],gg_handicap_spawn_serial[id]);
	}
	return PLUGIN_HANDLED;
}

// Global and category thresholds are independent of other categories.
/**
 * Check global and category-specific diagnostic thresholds.
 */
stock bool:gg_debug_active(category, level)
{
	return (get_pcvar_num(gg_debug) >= level || get_pcvar_num(category) >= level);
}

new gg_log_enabled, gg_log_matches, gg_log_retention;
new gg_log_dir[192], gg_log_warned;

new gg_api_sv_restartround, gg_api_mp_chattime, gg_api_mp_winlimit, gg_api_mp_maxrounds, gg_api_mp_timelimit;

/**
 * Register plugin commands, hooks, events and runtime configuration.
 */

// SQL health. Counters track callback acknowledgements, not database row counts.
new gg_health_pending, gg_health_submitted, gg_health_success, gg_health_failed;
new Float:gg_health_latency_sum, Float:gg_health_latency_max;
new gg_health_match_submitted, gg_health_match_failed;
new Float:gg_health_match_started;
new bool:gg_health_match_active;
// Persistent health telemetry is intentionally independent of gg_health_track():
// otherwise monitoring its own INSERTs would recursively generate more metrics.
new gg_health_persist, gg_health_days;
new Array:gg_quality_pings;
new Trie:gg_quality_players;
new gg_quality_unique, gg_quality_unknown;
new gg_quality_loss_players, gg_quality_loss_unknown;
new gg_quality_next, gg_quality_count, gg_quality_ping_sum, gg_quality_ping_min, gg_quality_ping_max, gg_quality_loss_sum, gg_quality_loss_max;
new gg_entity_count, gg_entity_sum, gg_entity_min, gg_entity_peak, gg_entity_current, gg_entity_limit;
new gg_entity_grenades, gg_entity_weapons;
new gg_engine_frames, gg_engine_spikes, gg_engine_started, gg_engine_moving, gg_engine_samples;
new gg_engine_spawns, gg_engine_up, gg_engine_down;
new gg_engine_combat[7];
new Float:gg_engine_sum, Float:gg_engine_min, Float:gg_engine_max;
new const Float:gg_engine_bounds[] = {0.5,1.0,1.5,2.0,3.0,5.0,10.0,20.0,50.0,100.0,250.0,500.0,1000.0};
new gg_engine_hist[sizeof gg_engine_bounds + 1];
new gg_engine_ticrate, gg_engine_fps_limit;
new gg_rcon_enabled, gg_rcon_interval, gg_rcon_socket, gg_rcon_state, gg_rcon_deadline, gg_rcon_next, gg_rcon_seen;
new bool:gg_rcon_failed;
new Float:gg_rcon_cpu, Float:gg_rcon_in, Float:gg_rcon_out;
new gg_rcon_uptime;
new Float:gg_rcon_fps;
new gg_cpu_samples;
new Float:gg_cpu_sum, Float:gg_cpu_min, Float:gg_cpu_max;
new gg_net_samples, gg_net_covered, gg_net_cursor;
new Float:gg_net_in_sum, Float:gg_net_out_sum, Float:gg_net_in_max, Float:gg_net_out_max;
new Float:gg_net_in_total, Float:gg_net_out_total;
new gg_health_last_success, gg_health_last_failed;
new Float:gg_health_last_latency_sum;
new bool:gg_health_write_busy;
new gg_health_write_generation;
new gg_health_last_cleanup_attempt;
// Six bounded SQL routine groups. Aggregation stays in RAM; no per-query INSERT.
#define GG_HEALTH_GROUPS 6
new const gg_health_group_names[GG_HEALTH_GROUPS][] = {
	"combat", "rating", "player_stats", "match", "sql_core", "other"
};
new gg_health_group_calls[GG_HEALTH_GROUPS], gg_health_group_errors[GG_HEALTH_GROUPS];
new Float:gg_health_group_sum[GG_HEALTH_GROUPS], Float:gg_health_group_max[GG_HEALTH_GROUPS];
new Float:gg_health_interval_max;
new gg_health_group_days, gg_health_detail_enabled;
// Fixed-size latency histogram. Percentiles are approximate bucket bounds.
#define GG_HEALTH_BUCKETS 17
new const gg_health_bucket_limit[GG_HEALTH_BUCKETS]={1,2,5,10,20,50,100,250,500,1000,2000,4000,8000,16000,32000,60000,2147483647};
new gg_health_bucket_count[GG_HEALTH_BUCKETS];
new gg_health_pending_peak, gg_health_server_start;
// Per-interval recovery and journal diagnostics.
new gg_health_retry_total, gg_health_retry_last;
new gg_health_probe_total, gg_health_probe_last;
new gg_health_probe_ok_total, gg_health_probe_ok_last;
new gg_health_recovery_start, gg_health_recovery_ms;
new gg_health_journal_peak;

new gg_health_event_enabled, gg_health_event_days, gg_health_event_last_at;
new gg_health_file_cleanup_last;
// Bounded on-disk retry slots, scoped per server.
// A replay may duplicate a TSV line if a crash happens after append but
// before journal removal. This is at-least-once delivery, NOT exactly-once.
#define GG_HEALTH_FILE_RETRY_MAX 32
new gg_health_file_retry_dropped;

// Bounded durable SQL health spool for snapshots, routines and events (at-least-once).
// Every queued query is persisted before submission; successful callbacks
// remove the journal. Crash between SQL commit and callback can duplicate a row.
#define GG_HEALTH_SQL_RETRY_MAX 128
new gg_health_sql_spool_dropped;
stock gg_health_sql_retry_path(slot, path[], len)
{
	new directory[192], fingerprint = 216613626;
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame");
	if(!dir_exists(directory)) mkdir(directory);
	add(directory, charsmax(directory), "/health");
	if(!dir_exists(directory)) mkdir(directory);
	for(new i=0; serverip[i]; i++) fingerprint = (fingerprint ^ serverip[i]) * 16777619;
	formatex(path, len, "%s/sql_%08x_%02d.jrn", directory, fingerprint, slot);
}
stock bool:gg_health_sql_spool(const statement[])
{
	// The replay buffer is 4096 cells; reject overlong statements instead of
	// silently truncating SQL during journal replay.
	if(strlen(statement) >= 4094)
	{
		gg_health_sql_spool_dropped++;
		gg_log("critical", "[GG-HEALTH] SQL health statement exceeds replay buffer, lost=%d", gg_health_sql_spool_dropped);
		return false;
	}
	new path[256], temporary[272];
	for(new slot=0; slot<GG_HEALTH_SQL_RETRY_MAX; slot++)
	{
		gg_health_sql_retry_path(slot, path, charsmax(path));
		if(file_exists(path)) continue;
		formatex(temporary, charsmax(temporary), "%s.tmp", path);
		if(file_exists(temporary)) delete_file(temporary);
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		new handle=fopen(temporary, "wt");
		if(!handle) continue;
		new bool:ok=(fprintf(handle, "%s^n", statement)==strlen(statement)+1);
		fclose(handle);
		if(ok && file_size(temporary,0)==strlen(statement)+1 && rename_file(temporary,path,1)) return true;
		delete_file(temporary);
	}
	gg_health_sql_spool_dropped++;
	gg_log("critical", "[GG-HEALTH] SQL health spool full/unwritable, lost=%d", gg_health_sql_spool_dropped);
	return false;
}
// Health01/02 journals contain an unused NULL RAM column. Normalize only
// their exact engine INSERT layout before SQL replay; keep original journal on disk.
stock gg_health_replay_without_ram(statement[], capacity)
{
	if(contain(statement,"INSERT INTO `gg_health_engine` (serverip,recorded_at,interval_sec,map_uptime_sec,frames,fps_avg,fps_min,fps_max_measured,frame_avg_ms,frame_min_ms,frame_max_ms,frame_p50_ms,frame_p95_ms,frame_p99_ms,frame_spikes,sys_ticrate,fps_max_cvar,players,bots,spectators,slots_max,slots_used,slots_free,moving_samples,movement_samples,shots,hits,damage,kills,deaths,headshots,knife_kills,spawns,level_ups,level_downs,cpu_pct,ram_mb,network_in_kbps,network_out_kbps) VALUES (")!=0) return;
	new pos=contain(statement," VALUES (");
	if(pos<0) return;
	pos+=9;
	for(new field=0;field<36;field++)
	{
		while(statement[pos] && statement[pos]!=',') pos++;
		if(!statement[pos]) return;
		pos++;
	}
	if(!equal(statement[pos],"NULL,",5)) return;
	for(new i=pos; ;i++)
	{
		statement[i]=statement[i+5];
		if(!statement[i]) break;
	}
	replace(statement,capacity,"cpu_pct,ram_mb,network_in_kbps","cpu_pct,network_in_kbps");
}
stock gg_health_replay_normalize(statement[], capacity)
{
	if(contain(statement,"INSERT INTO `gg_health_engine` (")!=0) return;
	gg_health_replay_without_ram(statement, capacity);
	replace(statement,capacity,"network_in_kbps","network_in_kibps");
	replace(statement,capacity,"network_in_avg_kbps","network_in_avg_kibps");
	replace(statement,capacity,"network_in_max_kbps","network_in_max_kibps");
	replace(statement,capacity,"network_out_kbps","network_out_kibps");
	replace(statement,capacity,"network_out_avg_kbps","network_out_avg_kibps");
	replace(statement,capacity,"network_out_max_kbps","network_out_max_kibps");
	replace(statement,capacity,"network_in_est_kb","network_in_est_kib");
	replace(statement,capacity,"network_out_est_kb","network_out_est_kib");
}
stock gg_health_sql_retry_flush()
{

	if(gg_lt_shutdown || !gg_health_sql_active() || gg_health_write_busy) return;
	new path[256], statement[4096];
	for(new slot=0; slot<GG_HEALTH_SQL_RETRY_MAX; slot++)
	{
		gg_health_sql_retry_path(slot, path, charsmax(path));
		if(!file_exists(path)) continue;
		new handle=fopen(path, "rt");
		if(!handle) continue;
		statement[0]=0;
		if(!feof(handle)) fgets(handle, statement, charsmax(statement));
		fclose(handle);
		trim(statement);
		// Do not execute a partial statement if a journal is corrupt/oversized.
		if(strlen(statement) >= charsmax(statement) - 1)
		{
			gg_log("critical", "[GG-HEALTH] oversized SQL journal retained: %s", path);
			continue;
		}
		if(!statement[0])
		{
			gg_log("critical", "[GG-HEALTH] empty SQL journal retained: %s", path);
			continue;
		}
		gg_health_write_busy=true;

		new payload[2]; payload[0]=++gg_health_write_generation; payload[1]=slot;
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		gg_health_replay_normalize(statement, charsmax(statement));
		gg_health_track(); SQL_ThreadQuery(tuple, "gg_health_persist_done", statement, payload, sizeof payload);
		return;
	}
}
// Durable, recoverable dual delivery for snapshot/routine/event records.
// A journal is committed before either destination is touched. File is verified
// by exact record on replay, SQL is confirmed by its threaded callback.
// File + SQL cannot participate in a single ACID transaction: this is a
// recoverable two-destination protocol, not an atomic database transaction.
#define GG_HEALTH_DUAL_MAX 128
new bool:gg_health_dual_busy;
new gg_health_dual_slot = -1;
new gg_health_dual_generation;
new gg_health_dual_dropped;
stock bool:gg_health_dual_active()
{
	return gg_backend == 1 && gg_backend_dual;
}
stock gg_health_dual_path(slot, path[], len)
{
	new directory[192], fingerprint = 216613626;
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame");
	if(!dir_exists(directory)) mkdir(directory);
	add(directory, charsmax(directory), "/health");
	if(!dir_exists(directory)) mkdir(directory);
	for(new i=0; serverip[i]; i++) fingerprint = (fingerprint ^ serverip[i]) * 16777619;
	formatex(path, len, "%s/dual_%08x_%03d.jrn", directory, fingerprint, slot);
}
stock bool:gg_health_dual_enqueue(const filename[], const record[], const statement[])
{
	if(strlen(filename) >= 94 || strlen(record) >= 2046 || strlen(statement) >= 4094)
	{
		gg_health_dual_dropped++;
		gg_log("critical", "[GG-HEALTH] dual record exceeds replay buffer, lost=%d", gg_health_dual_dropped);
		return false;
	}
	new path[256], temporary[272];
	for(new slot=0; slot<GG_HEALTH_DUAL_MAX; slot++)
	{
		gg_health_dual_path(slot, path, charsmax(path));
		if(file_exists(path)) continue;
		formatex(temporary, charsmax(temporary), "%s.tmp", path);
		if(file_exists(temporary)) delete_file(temporary);
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		new handle=fopen(temporary, "wb");
		if(!handle) continue;
		new bool:ok=(fprintf(handle, "%s^n%s^n%s^nFRESH^n", filename, record, statement)==strlen(filename)+strlen(record)+strlen(statement)+9);
		fclose(handle);
		if(ok && file_size(temporary,0)==strlen(filename)+strlen(record)+strlen(statement)+9 && rename_file(temporary,path,1)) return true;
		delete_file(temporary);
	}
	gg_health_dual_dropped++;
	gg_log("critical", "[GG-HEALTH] dual journal full/unwritable; unsaved record total=%d", gg_health_dual_dropped);
	return false;
}
// New journals carry a pre-append byte offset. Legacy journals retain exact
// full-file recovery. Never append before the offset journal is committed.
stock gg_health_dual_prepare(const journal[], const filename[], const record[], const statement[], const marker[])
{
	new directory[192], target[256], temporary[272], line[2048];
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame/health");
	formatex(target, charsmax(target), "%s/%s", directory, filename);
	new bytes=0;
	if(file_exists(target))
	{
		bytes=file_size(target,0);
		if(bytes<0) return -1;
	}
	if(equal(marker,"OFFSET ",7))
	{
		if(!marker[7]) return -1;
		for(new i=7;marker[i];i++) if(marker[i]<'0' || marker[i]>'9') return -1;
		new offset=str_to_num(marker[7]);
		if(offset<0) return -1;
		if(offset<bytes)
		{
			new handle=fopen(target,"rb");
			if(!handle) return -1;
			if(fseek(handle,offset,SEEK_SET)==0)
			{
				line[0]=0;
				fgets(handle,line,charsmax(line));
				trim(line);
				if(equal(line,record)) { fclose(handle); return 1; }
			}
			fclose(handle);
		}
		if(offset==bytes) return 0;
		// File changed, was rotated, or another writer appended first.
		new present=gg_health_file_record_present(filename,record);
		if(present!=0) return present;
	}
	else if(!equal(marker,"FRESH"))
	{
		// Old three-line journals (and unknown markers) use exact replay.
		new present=gg_health_file_record_present(filename,record);
		if(present!=0) return present;
	}
	formatex(temporary,charsmax(temporary),"%s.tmp",journal);
	if(file_exists(temporary)) delete_file(temporary);
	new handle=fopen(temporary,"wb");
	if(!handle) return -1;
	new offset_line[32]; formatex(offset_line,charsmax(offset_line),"OFFSET %d",bytes);
	new bool:ok=(fprintf(handle,"%s^n%s^n%s^n%s^n",filename,record,statement,offset_line)==strlen(filename)+strlen(record)+strlen(statement)+strlen(offset_line)+4);
	fclose(handle);
	if(!ok || file_size(temporary,0)!=strlen(filename)+strlen(record)+strlen(statement)+strlen(offset_line)+4 || !rename_file(temporary,journal,1))
	{
		delete_file(temporary);
		gg_log("critical","[GG-HEALTH] dual offset commit failed: %s",journal);
		return -1;
	}
	return 0;
}
stock gg_health_dual_flush()
{

	if(gg_lt_shutdown || !gg_health_dual_active() || gg_health_dual_busy) return;
	new path[256], filename[96], record[2048], statement[4096], marker[32];
	for(new slot=0; slot<GG_HEALTH_DUAL_MAX; slot++)
	{
		gg_health_dual_path(slot, path, charsmax(path));
		if(!file_exists(path)) continue;
		new handle=fopen(path, "rt");
		if(!handle) continue;
		filename[0]=0; record[0]=0; statement[0]=0;
		if(!feof(handle)) fgets(handle, filename, charsmax(filename));
		if(!feof(handle)) fgets(handle, record, charsmax(record));
		if(!feof(handle)) fgets(handle, statement, charsmax(statement));
		marker[0]=0;
		if(!feof(handle)) fgets(handle, marker, charsmax(marker));
		fclose(handle);
		trim(marker); trim(filename); trim(record); trim(statement);
		if(!filename[0] || !record[0] || !statement[0] ||
			strlen(filename)>=charsmax(filename)-1 ||
			strlen(record)>=charsmax(record)-1 ||
			strlen(statement)>=charsmax(statement)-1)
		{
			gg_log("critical", "[GG-HEALTH] corrupt dual journal retained: %s", path);
			continue;
		}
		new present=gg_health_dual_prepare(path, filename, record, statement, marker);
		if(present<0) return;
		if(!present && !gg_health_file_append_raw(filename, record))
		{ gg_log("critical", "[GG-HEALTH] dual file append failed: %s", filename); return; }
		// SQL may be unavailable: leave the durable journal in place.
		if(!gg_health_sql_active()) return;
		gg_health_dual_busy=true;
		gg_health_dual_slot=slot;
		new payload[2]; payload[0]=++gg_health_dual_generation; payload[1]=slot;
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		gg_health_replay_normalize(statement, charsmax(statement));
		gg_health_track(); SQL_ThreadQuery(tuple, "gg_health_dual_done", statement, payload, sizeof payload);
		return;
	}
}
public gg_health_dual_done(failstate, Handle:query, error[], errnum, data[], size, Float:queuetime)
{
	gg_health_complete(failstate,queuetime); // WIP-10: release in-flight slot even on stale callback
	if(size!=2 || data[0]!=gg_health_dual_generation || data[1]!=gg_health_dual_slot) return;
	gg_health_dual_busy=false;
	gg_health_dual_slot=-1;
	if(failstate)
	{
		gg_log("sql", "[GG-HEALTH] dual SQL pending retry (%d): %s", errnum, error);
		return;
	}
	new path[256];
	gg_health_dual_path(data[1], path, charsmax(path));
	if(!delete_file(path))
	{
		gg_log("critical", "[GG-HEALTH] dual SQL confirmed; journal cleanup failed: %s", path);
		return;
	}
	gg_health_dual_flush();
}
public gg_health_dual_status(id)
{
	new path[256], pending=0;
	for(new slot=0; slot<GG_HEALTH_DUAL_MAX; slot++)
	{
		gg_health_dual_path(slot, path, charsmax(path));
		if(file_exists(path)) pending++;
	}
	console_print(id, "[GG-HEALTH] dual pending=%d active=%d dropped=%d", pending, gg_health_dual_busy, gg_health_dual_dropped);
	return PLUGIN_HANDLED;
}
// Independent file telemetry for File and Dual modes.
// This does not change the legacy SQL-primary backend selection.
stock bool:gg_health_file_active()
{
	return gg_backend == 0 || (gg_backend == 1 && gg_backend_dual);
}
stock bool:gg_health_sql_active()
{
	return gg_backend == 1 && sqlInit && tuple != Empty_Handle;
}
// Low-level append, also used by the retry flush to avoid recursive enqueue.
stock bool:gg_health_file_append_raw(const filename[], const record[])
{
	new directory[192], path[256];
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame");
	if(!dir_exists(directory)) mkdir(directory);
	add(directory, charsmax(directory), "/health");
	if(!dir_exists(directory)) mkdir(directory);
	formatex(path, charsmax(path), "%s/%s", directory, filename);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new bytes=file_exists(path) ? file_size(path,0) : 0;
	if(bytes<0) return false;
	new handle = fopen(path, "ab");
	if(!handle) return false;
	new bool:ok = (fprintf(handle, "%s^n", record) == strlen(record)+1);
	fclose(handle);
	return ok && file_size(path,0)==bytes+strlen(record)+1;
}
// Recovery-only duplicate check: the exact TSV record is the replay identity.
// A journal is retained if the destination cannot be inspected safely.
stock gg_health_file_record_present(const filename[], const record[])
{
	new directory[192], path[256], line[2048];
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame/health");
	formatex(path, charsmax(path), "%s/%s", directory, filename);
	if(!file_exists(path)) return 0;
	new handle = fopen(path, "rt");
	if(!handle) return -1;
	while(!feof(handle))
	{
		line[0] = 0;
		fgets(handle, line, charsmax(line));
		trim(line);
		if(equal(line, record))
		{
			fclose(handle);
			return 1;
		}
	}
	fclose(handle);
	return 0;
}
stock gg_health_retry_path(slot, path[], len)
{
	new directory[192], fingerprint = 216613626;
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame");
	if(!dir_exists(directory)) mkdir(directory);
	add(directory, charsmax(directory), "/health");
	if(!dir_exists(directory)) mkdir(directory);
	for(new i=0; serverip[i]; i++)
		fingerprint = (fingerprint ^ serverip[i]) * 16777619;
	formatex(path, len, "%s/retry_%08x_%02d.jrn", directory, fingerprint, slot);
}
stock gg_health_file_retry_flush()
{

	new path[256], filename[96], record[2048];
	for(new slot=0; slot<GG_HEALTH_FILE_RETRY_MAX; slot++)
	{
		gg_health_retry_path(slot, path, charsmax(path));
		if(!file_exists(path)) continue;
		new handle = fopen(path, "rt");
		if(!handle) continue;
		filename[0]=0;
		record[0]=0;
		if(!feof(handle)) fgets(handle, filename, charsmax(filename));
		if(!feof(handle)) fgets(handle, record, charsmax(record));
		fclose(handle);
		trim(filename);
		trim(record);
		if(strlen(filename) >= charsmax(filename)-1 || strlen(record) >= charsmax(record)-1)
		{
			gg_log("critical", "[GG-HEALTH] truncated file retry journal retained: %s", path);
			continue;
		}
		if(!filename[0] || !record[0])
		{
			gg_log("critical", "[GG-HEALTH] invalid retry journal retained: %s", path);
			continue;
		}
		// Crash after append but before journal deletion: avoid replaying the same row.
		new present = gg_health_file_record_present(filename, record);
		if(present < 0)
		{
			gg_log("critical", "[GG-HEALTH] cannot verify retry target; journal retained: %s", path);
			continue;
		}
		if(!present && !gg_health_file_append_raw(filename, record)) continue;
		if(!delete_file(path))
			gg_log("critical", "[GG-HEALTH] replay succeeded but journal removal failed: %s", path);
	}
}
stock bool:gg_health_file_append(const filename[], const record[])
{
	// Replay outstanding writes first; failed writes are persisted before return.
	gg_health_file_retry_flush();
	if(gg_health_file_append_raw(filename, record)) return true;
	new path[256], temporary[272];
	for(new slot=0; slot<GG_HEALTH_FILE_RETRY_MAX; slot++)
	{
		gg_health_retry_path(slot, path, charsmax(path));
		if(file_exists(path)) continue;
		formatex(temporary, charsmax(temporary), "%s.tmp", path);
		if(file_exists(temporary)) delete_file(temporary);
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		new handle = fopen(temporary, "wt");
		if(!handle) continue;
		new bool:ok = (fprintf(handle, "%s^n%s^n", filename, record) == strlen(filename)+strlen(record)+2);
		fclose(handle);
		if(!ok || file_size(temporary,0)!=strlen(filename)+strlen(record)+2 || !rename_file(temporary,path,1))
		{
			delete_file(temporary);
			continue;
		}
		gg_log("critical", "[GG-HEALTH] file write journaled for retry: %s (slot=%d)", filename, slot);
		return true; // durable retry journal accepted
	}
	gg_health_file_retry_dropped++;
	gg_log("critical", "[GG-HEALTH] retry journal full/unwritable; telemetry lost (%s), total=%d", filename, gg_health_file_retry_dropped);
	return false;
}
// Delete only entire monthly files older than the retention cutoff month.
// Keeping the cutoff month avoids deleting newer records from a shared file.
stock gg_health_file_prune(const prefix[], days, now)
{
	new directory[192], cutoff[16], filename[96], path[256];
	get_datadir(directory, charsmax(directory));
	add(directory, charsmax(directory), "/gungame/health");
	if(!dir_exists(directory)) return;
	format_time(cutoff, charsmax(cutoff), "%Y-%m", now - clamp(days, 1, 3650) * 86400);
	new prefix_len = strlen(prefix);
	new handle = open_dir(directory, filename, charsmax(filename));
	if(!handle) return;
	do
	{
		if(containi(filename, prefix) != 0 || strlen(filename) != prefix_len + 11) continue;
		if(!equal(filename[prefix_len + 7], ".tsv")) continue;
		new month[8];
		copy(month, charsmax(month), filename[prefix_len]);
		if(strcmp(month, cutoff) >= 0) continue;
		formatex(path, charsmax(path), "%s/%s", directory, filename);
		if(!delete_file(path)) gg_log("critical", "[GG-HEALTH] retention delete failed: %s", path);
	} while(next_file(handle, filename, charsmax(filename)));
	close_dir(handle);
}
stock gg_health_file_cleanup(now)
{
	if(!gg_health_file_active() || now - gg_health_file_cleanup_last < 86400) return;
	gg_health_file_cleanup_last = now;
	gg_health_file_prune("snapshots-", get_pcvar_num(gg_health_days), now);
	gg_health_file_prune("engine-", get_pcvar_num(gg_health_days), now);
	for(new version=2;version<=9;version++)
	{
		new prefix[24]; formatex(prefix,charsmax(prefix),"engine-v%d-",version);
		gg_health_file_prune(prefix,get_pcvar_num(gg_health_days),now);
	}
	gg_health_file_prune("routines-", get_pcvar_num(gg_health_group_days), now);
	gg_health_file_prune("events-", get_pcvar_num(gg_health_event_days), now);
}
stock gg_health_file_snapshot(now, successes, failures, Float:average, Float:maximum, players, humans, bots, const map_name[], retries, probes, probes_ok, journal_pending, journal_peak)
{
	new filename[64], record[768];
	format_time(filename, charsmax(filename), "%Y-%m", now);
	// Tab-separated, append-only telemetry; month-based files avoid oversized single logs.
	formatex(record, charsmax(record), "%s^t%d^t%d^t%d^t%.3f^t%.3f^t%d^t%d^t%d^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%d^t%d",
		serverip, now, successes, failures, average, maximum, players, humans, bots, map_name,
		gg_health_pending, retries, probes, probes_ok, journal_pending, journal_peak, gg_health_pending_peak, gg_health_recovery_ms);
	new file[96];
	formatex(file, charsmax(file), "snapshots-%s.tsv", filename);
	gg_health_file_append(file, record);
}
stock gg_health_dual_snapshot(now, successes, failures, Float:average, Float:maximum, players, humans, bots, const map_name[], retries, probes, probes_ok, journal_pending, journal_peak, const statement[])
{
	new filename[96], month[16], record[768];
	format_time(month, charsmax(month), "%Y-%m", now);
	formatex(filename, charsmax(filename), "snapshots-%s.tsv", month);
	formatex(record, charsmax(record), "%s^t%d^t%d^t%d^t%.3f^t%.3f^t%d^t%d^t%d^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%d^t%d",
		serverip, now, successes, failures, average, maximum, players, humans, bots, map_name,
		gg_health_pending, retries, probes, probes_ok, journal_pending, journal_peak, gg_health_pending_peak, gg_health_recovery_ms);
	gg_health_dual_enqueue(filename, record, statement);
}
stock gg_health_percentile(percentage)
{
	new total=0, running=0;
	for(new i=0;i<GG_HEALTH_BUCKETS;i++) total+=gg_health_bucket_count[i];
	if(total<=0) return 0;
	new target=(total*percentage+99)/100;
	for(new i=0;i<GG_HEALTH_BUCKETS;i++)
	{
		running+=gg_health_bucket_count[i];
		if(running>=target)
		{
			new observed_max=floatround(gg_health_interval_max*1000.0,floatround_ceil);
			return min(gg_health_bucket_limit[i],observed_max);
		}
	}
	return 0;
}
// Only trusted, static event strings; at most one event per server per minute.
stock gg_health_event(const category[],const detail[])
{
	if(!get_pcvar_num(gg_health_persist) || !get_pcvar_num(gg_health_event_enabled) || !serverip[0]) return;
	// SQL health events must be journaled even while SQL is disconnected.
	// gg_health_sql_active() is intentionally NOT required here.
	if(!gg_health_file_active() && gg_backend != 1) return;
	new now=get_systime();
	if(now-gg_health_event_last_at<60) return;
	gg_health_event_last_at=now;
	if(gg_health_file_active() && !gg_health_dual_active())
	{
		new record[384], file[64], month[16];
		format_time(month, charsmax(month), "%Y-%m", now);
		formatex(file, charsmax(file), "events-%s.tsv", month);
		formatex(record, charsmax(record), "%s^t%d^t%s^t%s", serverip, now, category, detail);
		gg_health_file_append(file, record);
	}
	if(gg_backend != 1) return;
	new statement[512];
	formatex(statement,charsmax(statement),
		"INSERT INTO `gg_health_events` (serverip,recorded_at,category,detail) SELECT '%s',%d,'%s','%s' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `gg_health_events` WHERE serverip='%s' AND recorded_at=%d AND category='%s' AND detail='%s')",
		serverip,now,category,detail,serverip,now,category,detail);
	if(gg_health_dual_active())
	{
		new record[384], file[64], month[16];
		format_time(month, charsmax(month), "%Y-%m", now);
		formatex(file, charsmax(file), "events-%s.tsv", month);
		formatex(record, charsmax(record), "%s^t%d^t%s^t%s", serverip, now, category, detail);
		gg_health_dual_enqueue(file, record, statement);
		gg_health_dual_flush();
	}
	else
	{
		gg_health_sql_spool(statement);
		gg_health_sql_retry_flush();
	}
}


stock gg_health_group_complete(group, failstate, Float:queuetime)
{
	if(group < 0 || group >= GG_HEALTH_GROUPS || !get_pcvar_num(gg_health_persist) || !get_pcvar_num(gg_health_detail_enabled)) return;
	gg_health_group_calls[group]++;
	if(failstate) gg_health_group_errors[group]++;
	gg_health_group_sum[group] += queuetime;
	if(queuetime > gg_health_group_max[group]) gg_health_group_max[group] = queuetime;
}


/**
 * Write one bounded snapshot per interval. Every row is scoped to the
 * existing serverip string (get_user_ip(..., withport=0) includes IP:port).
 * Telemetry failures never block gameplay and never enqueue a retry.
 */
public gg_health_start_sampling()
{
	gg_health_persist_tick();
	set_task(60.0,"gg_health_persist_tick",.flags="b");
}

public gg_health_persist_tick()
{
	if(!get_pcvar_num(gg_health_persist) || (!gg_health_file_active() && gg_backend != 1)) return;
	// File telemetry must continue even if the previous SQL callback is pending.
	if(gg_health_file_active()) gg_health_file_retry_flush();
	if(gg_health_dual_active()) gg_health_dual_flush();

	new now = get_systime();
	gg_engine_snapshot(now);
	gg_health_file_cleanup(now);
	new successes = gg_health_success - gg_health_last_success;
	new failures = gg_health_failed - gg_health_last_failed;
	new Float:elapsed = gg_health_latency_sum - gg_health_last_latency_sum;
	new Float:average = (successes + failures > 0) ? elapsed * 1000.0 / float(successes + failures) : 0.0;
	// Interval peak; the lifetime maximum is retained separately for Live Health.
	new Float:maximum = gg_health_interval_max * 1000.0;
	new players=get_playersnum(), humans=0, bots=0, map_name[64];
	new retries=gg_health_retry_total-gg_health_retry_last;
	new probes=gg_health_probe_total-gg_health_probe_last;
	new probes_ok=gg_health_probe_ok_total-gg_health_probe_ok_last;
	new journal_pending=gg_history_queue_count;
	new journal_peak=gg_health_journal_peak;
	if(journal_pending>journal_peak) journal_peak=journal_pending;
	get_mapname(map_name,charsmax(map_name));
	for(new id=1;id<=get_maxplayers();id++)
	{
		if(is_user_connected(id))
		{
			if(is_user_bot(id)) bots++;
			else humans++;
		}
	}
	new query[2048];
	formatex(query, charsmax(query),
		"INSERT INTO `gg_health_history` (serverip,recorded_at,successes,failures,avg_callback_ms,max_callback_ms,pending,pending_peak,p95_callback_ms,p99_callback_ms,players,humans,bots,map_name,uptime_sec,retries,recovery_probes,recovery_ok,recovery_last_ms,journal_pending,journal_peak) SELECT '%s',%d,%d,%d,%.3f,%.3f,%d,%d,%d,%d,%d,%d,%d,'%s',%d,%d,%d,%d,%d,%d,%d FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `gg_health_history` WHERE serverip='%s' AND recorded_at=%d)",
		serverip,now,successes,failures,average,maximum,gg_health_pending,gg_health_pending_peak,gg_health_percentile(95),gg_health_percentile(99),players,humans,bots,map_name,now-gg_health_server_start,retries,probes,probes_ok,gg_health_recovery_ms,journal_pending,journal_peak,serverip,now);
	if(gg_health_dual_active())
		gg_health_dual_snapshot(now, successes, failures, average, maximum, players, humans, bots, map_name, retries, probes, probes_ok, journal_pending, journal_peak, query);
	else
	{
		if(gg_health_file_active())
			gg_health_file_snapshot(now, successes, failures, average, maximum, players, humans, bots, map_name, retries, probes, probes_ok, journal_pending, journal_peak);
		if(gg_backend == 1) gg_health_sql_spool(query);
	}
	gg_health_sql_retry_flush();
	gg_health_last_success = gg_health_success;
	gg_health_last_failed = gg_health_failed;
	gg_health_last_latency_sum = gg_health_latency_sum;
	gg_health_interval_max = 0.0;
	gg_health_pending_peak=gg_health_pending;
	gg_health_retry_last=gg_health_retry_total;
	gg_health_probe_last=gg_health_probe_total;
	gg_health_probe_ok_last=gg_health_probe_ok_total;
	gg_health_journal_peak=gg_history_queue_count;
	for(new i=0;i<GG_HEALTH_BUCKETS;i++) gg_health_bucket_count[i]=0;

	// Optional per-routine summaries. Each active group emits at most one row
	// per minute, independent of the number of player events/SQL callbacks.
	if(get_pcvar_num(gg_health_detail_enabled))
	{
		new group_query[768], group_file[64], group_month[16];
		format_time(group_month, charsmax(group_month), "%Y-%m", now);
		formatex(group_file, charsmax(group_file), "routines-%s.tsv", group_month);
		for(new g=0; g<GG_HEALTH_GROUPS; g++)
		{
			if(gg_health_group_calls[g] > 0)
			{
				formatex(group_query,charsmax(group_query),
					"INSERT INTO `gg_health_routines` (serverip,recorded_at,routine,calls,failures,avg_callback_ms,max_callback_ms) SELECT '%s',%d,'%s',%d,%d,%.3f,%.3f FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `gg_health_routines` WHERE serverip='%s' AND recorded_at=%d AND routine='%s')",
					serverip,now,gg_health_group_names[g],gg_health_group_calls[g],gg_health_group_errors[g],
					gg_health_group_sum[g]*1000.0/float(gg_health_group_calls[g]),gg_health_group_max[g]*1000.0,serverip,now,gg_health_group_names[g]);
				new bool:accepted=false;
				if(gg_health_file_active())
				{
					new group_record[320];
					formatex(group_record, charsmax(group_record), "%s^t%d^t%s^t%d^t%d^t%.3f^t%.3f",
						serverip, now, gg_health_group_names[g], gg_health_group_calls[g], gg_health_group_errors[g],
						gg_health_group_sum[g]*1000.0/float(gg_health_group_calls[g]), gg_health_group_max[g]*1000.0);
					if(gg_health_dual_active()) accepted=gg_health_dual_enqueue(group_file, group_record, group_query);
					else accepted=gg_health_file_append(group_file, group_record);
				}
				if(gg_backend == 1 && !gg_health_dual_active()) accepted=gg_health_sql_spool(group_query);
				if(!accepted) continue;
				gg_health_group_calls[g] = 0;
				gg_health_group_errors[g] = 0;
				gg_health_group_sum[g] = 0.0;
				gg_health_group_max[g] = 0.0;
			}
		}
	}

	gg_health_sql_retry_flush();
	gg_health_dual_flush();

	// Live state is an idempotent UPSERT and cleanup is
	// idempotent DELETE. Both use the same durable SQL journal as telemetry.
	// Do not queue SQL statements in pure File mode.
	if(gg_backend == 1)
	{
		new live_query[512];
		formatex(live_query, charsmax(live_query),
			"INSERT INTO `gg_health_live` (serverip,updated_at,pending,total_success,total_failed,max_callback_ms) VALUES ('%s',%d,%d,%d,%d,%.3f) ON DUPLICATE KEY UPDATE updated_at=GREATEST(updated_at,VALUES(updated_at)),pending=IF(VALUES(updated_at)>=updated_at,VALUES(pending),pending),total_success=GREATEST(total_success,VALUES(total_success)),total_failed=GREATEST(total_failed,VALUES(total_failed)),max_callback_ms=GREATEST(max_callback_ms,VALUES(max_callback_ms))",
			serverip,now,gg_health_pending,gg_health_success,gg_health_failed,gg_health_latency_max * 1000.0);
		gg_health_sql_spool(live_query);
		if(now - gg_health_last_cleanup_attempt >= 86400)
		{
			new cleanup_query[512];
			new bool:all_queued = true;
			formatex(cleanup_query, charsmax(cleanup_query),
				"DELETE FROM `gg_health_history` WHERE serverip='%s' AND recorded_at < %d",
				serverip,now - clamp(get_pcvar_num(gg_health_days),1,3650) * 86400);
			if(!gg_health_sql_spool(cleanup_query)) all_queued = false;
			formatex(cleanup_query,charsmax(cleanup_query),"DELETE FROM `gg_health_engine` WHERE serverip='%s' AND recorded_at < %d",serverip,now-clamp(get_pcvar_num(gg_health_days),1,3650)*86400);
			if(!gg_health_sql_spool(cleanup_query)) all_queued=false;
			if(get_pcvar_num(gg_health_detail_enabled))
			{
				formatex(cleanup_query, charsmax(cleanup_query),
					"DELETE FROM `gg_health_routines` WHERE serverip='%s' AND recorded_at < %d",
					serverip,now - clamp(get_pcvar_num(gg_health_group_days),1,365) * 86400);
				if(!gg_health_sql_spool(cleanup_query)) all_queued = false;
			}
			if(get_pcvar_num(gg_health_event_enabled))
			{
				formatex(cleanup_query, charsmax(cleanup_query),
					"DELETE FROM `gg_health_events` WHERE serverip='%s' AND recorded_at < %d",
					serverip,now - clamp(get_pcvar_num(gg_health_event_days),1,365) * 86400);
				if(!gg_health_sql_spool(cleanup_query)) all_queued = false;
			}
			if(all_queued) gg_health_last_cleanup_attempt = now;
		}
		gg_health_sql_retry_flush();
	}
}

/** Acknowledge telemetry without counting it as a gameplay SQL callback. */
public gg_health_persist_done(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime); // WIP-10: release in-flight slot even on stale callback
	if(size != 2 || data[0] != gg_health_write_generation) return;
	gg_health_write_busy = false;

	if(!failstate)
	{
		new journal[256];
		gg_health_sql_retry_path(data[1], journal, charsmax(journal));
		if(!delete_file(journal)) gg_log("critical", "[GG-HEALTH] SQL committed but journal deletion failed: %s", journal);
	}
	if(failstate)
	{
		gg_log("sql","[GG-HEALTH] journaled SQL operation failed (%d): %s",errnum,error);
		return;
	}
	// Drain the next durable entry immediately after a confirmed write.
	// Without this, only one queued SQL operation is replayed per 60-second
	// Health tick, so a backlog of 128 entries needs over two hours to clear.
	// On failure keep the journal and retry on the next scheduled tick;
	// do not recurse into a tight failure/reconnect loop.
	gg_health_sql_retry_flush();
}

// Guard plugin-controlled map transitions while final writes drain.
new bool:gg_health_transition_logged;
new bool:gg_health_transition_timeout_logged;
// Callback-lifetime accounting for ALL threaded SQL calls.
// This includes health journals and season inventory/export/verification queries.
new gg_season_sql_dispatch_total, gg_season_sql_callback_total;
new gg_season_sql_callback_errors, gg_season_sql_accounting_underflow;
new gg_season_sql_inflight_peak;
stock gg_season_sql_accounting_check()
{
	if(gg_health_pending > gg_season_sql_inflight_peak)
		gg_season_sql_inflight_peak=gg_health_pending;
}
stock gg_health_track(bool:archive_read=false)
{
	if(!archive_read && gg_season_archive_barrier) gg_season_write_touch("nonarchive_sql_dispatch");
	gg_health_pending++;
	gg_season_sql_dispatch_total++;
	gg_season_sql_accounting_check();
	if(gg_health_pending>gg_health_pending_peak) gg_health_pending_peak=gg_health_pending;
	gg_health_submitted++;
}
stock gg_health_complete(failstate,Float:queuetime)
{
	if(gg_health_pending>0) gg_health_pending--;
	else gg_season_sql_accounting_underflow++;
	gg_season_sql_callback_total++;
	if(failstate) gg_season_sql_callback_errors++;
	if(failstate) { gg_health_failed++; gg_health_event("sql_callback","threaded_query_failed"); }
	else gg_health_success++;
	gg_health_latency_sum += queuetime;
	if(queuetime>gg_health_latency_max) gg_health_latency_max=queuetime;
	if(queuetime>gg_health_interval_max) gg_health_interval_max=queuetime;
	new ms=floatround(queuetime*1000.0,floatround_ceil);
	for(new i=0;i<GG_HEALTH_BUCKETS;i++)
	{
		if(ms<=gg_health_bucket_limit[i])
		{
			gg_health_bucket_count[i]++;
			break;
		}
	}
}
public gg_health_match_report()
{
	if(!gg_health_match_active) return;
	new failures=gg_health_failed-gg_health_match_failed;
	gg_log("sql","[GG-SQL-HEALTH] match_end elapsed=%.1f pending=%d errors=%d save_pending=%d rating_pending=%d winmotd_pending=%d",
		get_gametime()-gg_health_match_started,gg_health_pending,failures,
		gg_sql_save_pending,gg_rating_sql_pending,gg_win_sql_pending);
	if(gg_health_pending || gg_sql_save_pending || gg_rating_sql_pending || gg_win_sql_pending || gg_history_write_pending || gg_history_queue_count)
	{
		if(get_gametime()-gg_health_match_started<30.0) { set_task_ex(1.0,"gg_health_match_report"); return; }
	}
	if(gg_health_pending || gg_sql_save_pending || gg_rating_sql_pending || gg_win_sql_pending || gg_history_write_pending || gg_history_queue_count || failures)
		gg_log("critical","[GG-SQL-HEALTH] match completion NOT VERIFIED at drain deadline");
	else
		gg_log("sql","[GG-SQL-HEALTH] all tracked callbacks acknowledged; no callback errors in window");
	gg_health_match_active=false;
}
public gg_sql_health_cmd()
{
	new total=gg_health_success+gg_health_failed;
	server_print("[GG-SQL-HEALTH] submitted=%d pending=%d success=%d failed=%d avg_queue_ms=%.1f max_queue_ms=%.1f match_active=%d match_submitted=%d match_failures=%d save_pending=%d rating_pending=%d winmotd_pending=%d",
		gg_health_submitted,gg_health_pending,gg_health_success,gg_health_failed,
		total>0 ? gg_health_latency_sum*1000.0/float(total) : 0.0,
		gg_health_latency_max*1000.0,_:gg_health_match_active,
		gg_health_submitted-gg_health_match_submitted,gg_health_failed-gg_health_match_failed,
		gg_sql_save_pending,gg_rating_sql_pending,gg_win_sql_pending);
	server_print("[GG-SQL-HEALTH] history_queue=%d history_write_pending=%d pending_peak=%d retries=%d",gg_history_queue_count,gg_history_write_pending,gg_health_pending_peak,gg_health_retry_total);

	gg_health_dual_status(0);
	if(gg_health_match_active && gg_health_pending==0 && !gg_sql_save_pending && !gg_rating_sql_pending && !gg_win_sql_pending)
		server_print("[GG-SQL-HEALTH] match callbacks drained; errors_since_match_end=%d",gg_health_failed-gg_health_match_failed);
	return PLUGIN_HANDLED;
}

public plugin_init()
{
	gg_api_sv_restartround = get_cvar_pointer("sv_restartround");
	gg_api_mp_chattime = get_cvar_pointer("mp_chattime");
	gg_api_mp_winlimit = get_cvar_pointer("mp_winlimit");
	gg_api_mp_maxrounds = get_cvar_pointer("mp_maxrounds");
	gg_api_mp_timelimit = get_cvar_pointer("mp_timelimit");

	register_plugin(GG_NAME, GG_VERSION, GG_AUTHOR);
	gg_log_enabled = register_cvar("gg_log_enabled", "1");
	gg_log_matches = register_cvar("gg_log_matches", "1");
	gg_log_retention = register_cvar("gg_log_retention", "30");
	gg_combat_preview = register_cvar("gg_combat_preview", "1");
	gg_rating_capture = register_cvar("gg_rating_capture", "1");
	gg_sql_rating_events_table = create_cvar("gg_sql_rating_events_table", "gg_stats_rating_events", FCVAR_PROTECTED);
	gg_extended_table_cvar[0] = create_cvar("gg_sql_skill_table", "gg_stats_skill", FCVAR_PROTECTED);
	gg_extended_table_cvar[1] = create_cvar("gg_sql_skill_history_table", "gg_stats_skill_history", FCVAR_PROTECTED);
	gg_extended_table_cvar[2] = create_cvar("gg_sql_weapons_table", "gg_stats_weapons", FCVAR_PROTECTED);
	gg_extended_table_cvar[3] = create_cvar("gg_sql_weapon_rating_table", "gg_stats_weapon_rating", FCVAR_PROTECTED);
	gg_extended_table_cvar[4] = create_cvar("gg_sql_weapon_matchups_table", "gg_stats_weapon_matchups", FCVAR_PROTECTED);
	gg_extended_table_cvar[5] = create_cvar("gg_sql_progression_table", "gg_stats_progression", FCVAR_PROTECTED);
	gg_extended_table_cvar[6] = create_cvar("gg_sql_activity_table", "gg_stats_activity", FCVAR_PROTECTED);

	gg_skill_enabled = register_cvar("gg_skill_enabled", "0");


	gg_debug_dev = register_cvar("gg_debug_dev", "0");
	register_srvcmd("gg_dev_status", "gg_dev_status_cmd");
	register_srvcmd("gg_sql_health", "gg_sql_health_cmd");
	gg_health_persist = register_cvar("gg_health_persist", "0");
	gg_rcon_enabled=register_cvar("gg_health_rcon","0");
	gg_rcon_interval=register_cvar("gg_health_rcon_interval","10");
	if(!gg_rcon_missing) set_task(0.1,"gg_rcon_tick",.flags="b");
	gg_engine_ticrate=get_cvar_pointer("sys_ticrate");
	gg_engine_fps_limit=get_cvar_pointer("fps_max");
	register_forward(FM_StartFrame,"gg_engine_frame");
	set_task(1.0,"gg_engine_movement",.flags="b");
	gg_health_days = register_cvar("gg_health_history_days", "30");
	gg_health_detail_enabled = register_cvar("gg_health_detail", "1");
	gg_health_group_days = register_cvar("gg_health_detail_days", "7");
	gg_health_event_enabled = register_cvar("gg_health_events", "1");
	gg_health_event_days = register_cvar("gg_health_events_days", "90");
	gg_health_server_start = get_systime();
	register_srvcmd("gg_dev_compare", "gg_dev_compare_cmd");
	register_srvcmd("gg_dev_stats_flush", "gg_dev_flush_cmd");
	register_srvcmd("gg_info", "gg_info");
	register_srvcmd("gg_status", "gg_status");
	register_srvcmd("gg_dual_audit", "gg_dual_audit_cmd");
	gg_stats_season_reset = register_cvar("gg_stats_season_reset", "0");
	register_srvcmd("gg_season_status", "gg_season_status_cmd");
	log_amx("[GunGame] %s 3++ v%s initialized.", GG_NAME, GG_VERSION);
	new versionCvar = create_cvar("gg_version", GG_VERSION, FCVAR_SERVER);
	set_pcvar_string(versionCvar, GG_VERSION);

	// mehrsprachige unterst tzung (nein, spreche ich nicht Deutsches)
	register_dictionary("gungame.txt");
	register_dictionary("common.txt");
	register_dictionary("adminvote.txt");

	// event ids
	gmsgSayText = get_user_msgid("SayText");
	gmsgCurWeapon = get_user_msgid("CurWeapon");
	gmsgStatusIcon = get_user_msgid("StatusIcon");
	gmsgScenario = get_user_msgid("Scenario");
	gmsgBombDrop = get_user_msgid("BombDrop");
	gmsgBombPickup = get_user_msgid("BombPickup");
	gmsgHideWeapon = get_user_msgid("HideWeapon");
	gmsgCrosshair = get_user_msgid("Crosshair");

	// events
	register_event_ex("ResetHUD","event_resethud",RegisterEvent_Single | RegisterEvent_OnlyAlive);
	register_event_ex("HLTV","event_new_round",RegisterEvent_Global,"1=0","2=0");
	register_event_ex("CurWeapon","event_curweapon",RegisterEvent_Single | RegisterEvent_OnlyAlive,"1=1");
	register_event_ex("AmmoX","event_ammox",RegisterEvent_Single | RegisterEvent_OnlyAlive);
	register_event_ex("30","event_intermission",RegisterEvent_Global);
	register_event_ex("TextMsg","event_round_restart",RegisterEvent_Global,"2=#Game_Commencing","2=#Game_will_restart_in");
	register_event_ex("23","event_bomb_detonation",RegisterEvent_Global,"1=17","6=-105","7=17"); // planted bomb exploded

	// forwards
	register_forward(FM_SetModel,"fw_setmodel");
	register_forward(FM_ServerDeactivate,"gg_lt_server_deactivate");
	gg_yapb_fake_cvar = get_cvar_pointer("yb_enable_fake_steamids");
	register_forward(FM_GetPlayerAuthId,"gg_yapb_auth_post",1);
	register_forward(FM_EmitSound,"fw_emitsound");

	// logevents
	register_logevent("event_bomb_detonation",6,"3=Target_Bombed"); // another bomb exploded event, for security
	register_logevent("logevent_bomb_planted",3,"2=Planted_The_Bomb"); // bomb planted
	register_logevent("logevent_bomb_defused",3,"2=Defused_The_Bomb"); // bomb defused
	register_logevent("logevent_round_end",2,"1=Round_End"); // round ended
	register_logevent("logevent_hostage_touched",3,"2=Touched_A_Hostage");
	register_logevent("logevent_hostage_rescued",3,"2=Rescued_A_Hostage");
	register_logevent("logevent_hostage_killed",3,"2=Killed_A_Hostage");
	register_logevent("logevent_team_join",3,"1=joined team");

	// messages
	register_message(gmsgScenario,"message_scenario");
	register_message(get_user_msgid("ClCorpse"),"message_clcorpse");
	register_message(get_user_msgid("Money"),"message_money");
	register_message(gmsgBombDrop,"message_bombdrop");
	register_message(gmsgBombPickup,"message_bombpickup");
	register_message(get_user_msgid("WeapPickup"),"message_weappickup"); // for gg_block_objectives
	register_message(get_user_msgid("AmmoPickup"),"message_ammopickup"); // for gg_block_objectives
	register_message(get_user_msgid("TextMsg"),"message_textmsg"); // for gg_block_objectives
	register_message(get_user_msgid("HostagePos"),"message_hostagepos"); // for gg_block_objectives

	// hams
	RegisterHam(Ham_Touch,"weaponbox","ham_weapon_touch",0);
	RegisterHam(Ham_Touch,"armoury_entity","ham_weapon_touch",0);
	RegisterHam(Ham_Spawn,"player","ham_player_spawn",1);
	RegisterHam(Ham_Killed,"player","ham_player_killed_pre",0);
	RegisterHam(Ham_Killed,"player","ham_player_killed_post",1);
	RegisterHam(Ham_TakeDamage,"player","gg_damage_pre",0);
	RegisterHam(Ham_TakeDamage,"player","gg_damage_post",1);
	register_event("DeathMsg","gg_headshot_event","a","3=1");
	// Observe ammunition consumption in firearm primary attacks only.
	new shotClass[32];
	for(new weaponId=1;weaponId<=30;weaponId++)
	{
		if(weaponId==2 || weaponId==CSW_HEGRENADE || weaponId==CSW_C4 || weaponId==CSW_SMOKEGRENADE || weaponId==CSW_FLASHBANG || weaponId==CSW_KNIFE) continue;
		if(!get_weaponname(weaponId,shotClass,charsmax(shotClass))) continue;
		if(weaponId==CSW_GLOCK18 || weaponId==CSW_FAMAS)
		{
			// Burst follow-ups execute in ItemPostFrame, outside PrimaryAttack.
			RegisterHam(Ham_Item_PostFrame,shotClass,"gg_shot_pre",0);
			RegisterHam(Ham_Item_PostFrame,shotClass,"gg_shot_post",1);
			RegisterHam(Ham_Weapon_PrimaryAttack,shotClass,"gg_shot_burst_primary_pre",0);
		}
		else
		{
			RegisterHam(Ham_Weapon_PrimaryAttack,shotClass,"gg_shot_pre",0);
			RegisterHam(Ham_Weapon_PrimaryAttack,shotClass,"gg_shot_post",1);
		}
	}


	// commands
	register_clcmd("joinclass","cmd_joinclass"); // new menus
	register_menucmd(register_menuid("Terrorist_Select",1),511,"cmd_joinclass"); // old menus
	register_menucmd(register_menuid("CT_Select",1),511,"cmd_joinclass"); // old menus
	register_concmd("amx_gungame","cmd_gungame",ADMIN_CVAR,"<0|1> - toggles the functionality of GunGame.");
	register_concmd("gg_health_dual_status", "gg_health_dual_status", ADMIN_RCON, "Show durable dual health journal backlog");
	register_concmd("gg_dual_audit", "gg_dual_audit_cmd", ADMIN_RCON, "Show reconciliation status; add scan to request next asynchronous check");
	register_concmd("gg_season_status", "gg_season_status_cmd", ADMIN_RCON, "Show durable monthly rollover and reset gate");
	register_concmd("amx_gungame_level","cmd_gungame_level",ADMIN_BAN,"<target> <level> - sets target's level. use + or - for relative, otherwise it's absolute.");
	register_concmd("amx_gungame_score","cmd_gungame_score",ADMIN_BAN,"<target> <score> [dont_refill] - sets target's score. use + or - for relative, otherwise it's absolute.");
	register_concmd("amx_gungame_vote","cmd_gungame_vote",ADMIN_VOTE,"[mode] - starts a vote to toggle GunGame.");
	register_concmd("amx_gungame_win","cmd_gungame_win",ADMIN_BAN,"[target] - if target, forces target to win. if no target, forces highest level player to win.");
	register_concmd("amx_gungame_teamplay","cmd_gungame_teamplay",ADMIN_BAN,"<0|1> [killsperlvl] [suicidepenalty] - toggles teamplay mode. optionally specify new cvar values.");
	register_concmd("amx_gungame_restart","cmd_gungame_restart",ADMIN_BAN,"[delay] [full] - restarts GunGame. optionally specify a delay, in seconds. if full, reloads config and everything.");
	register_srvcmd("gg_reloadweapons","cmd_reloadweapons",ADMIN_CVAR,"- reloads the weapon order and kills per level from cvars");
	register_clcmd("say","cmd_say");
	register_clcmd("say_team","cmd_say");

	// menus
	register_menucmd(register_menuid("autovote_menu"),MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_0,"autovote_menu_handler");
	register_menucmd(register_menuid("welcome_menu"),1023,"welcome_menu_handler");
	register_menucmd(register_menuid("restart_menu"),MENU_KEY_1|MENU_KEY_0,"restart_menu_handler");
	weapons_menu = register_menuid("weapons_menu");
	register_menucmd(weapons_menu,MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_0,"weapons_menu_handler");
	register_menucmd(register_menuid("top10_menu"),MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_4|MENU_KEY_0,"top10_menu_handler");
	scores_menu = register_menuid("scores_menu");
	register_menucmd(scores_menu,MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_0,"scores_menu_handler");
	level_menu = register_menuid("level_menu");
	register_menucmd(level_menu,1023,"level_menu_handler");

	// Runtime debug controls
	gg_debug = create_cvar("gg_debug","0");
	gg_debug_sql = create_cvar("gg_debug_sql","0");
	gg_debug_stats = create_cvar("gg_debug_stats","0");
	gg_debug_ranking = create_cvar("gg_debug_ranking","0");
	gg_debug_handicap = create_cvar("gg_debug_handicap","0");
	gg_debug_handicap_fault = create_cvar("gg_debug_handicap_fault","0");
	gg_debug_handicap_delay = create_cvar("gg_debug_handicap_delay","0");
	gg_debug_spawn = create_cvar("gg_debug_spawn","0");
	gg_debug_motd = create_cvar("gg_debug_motd","0");
	gg_debug_cache = create_cvar("gg_debug_cache","0");

	// basic cvars
	gg_enabled = create_cvar("gg_enabled","1", FCVAR_SERVER);
	gg_vote_setting = create_cvar("gg_vote_setting","2");
	gg_vote_custom = create_cvar("gg_vote_custom","");
	gg_changelevel_custom = create_cvar("gg_changelevel_custom","");
	gg_map_setup = create_cvar("gg_map_setup","mp_timelimit 45; mp_winlimit 0; sv_alltalk 0; mp_chattime 10; mp_c4timer 25");
	gg_endmap_setup = create_cvar("gg_endmap_setup","");
	gg_join_msg = create_cvar("gg_join_msg","1");
	gg_messages = create_cvar("gg_messages","1");
	gg_save_temp = create_cvar("gg_save_temp","300"); // = 5 * 60 = 5 minutes
	gg_status_display = create_cvar("gg_status_display","1");
	gg_map_iterations = create_cvar("gg_map_iterations","1", FCVAR_SERVER);
	gg_ignore_bots = create_cvar("gg_ignore_bots","0", FCVAR_SERVER);
	gg_block_equips = create_cvar("gg_block_equips","2");
	gg_leader_display = create_cvar("gg_leader_display","1");
	gg_leader_display_x = create_cvar("gg_leader_display_x","-1.0");
	gg_leader_display_y = create_cvar("gg_leader_display_y","0.0");
	gg_allow_changeteam = create_cvar("gg_allow_changeteam","2");
	gg_disable_money = create_cvar("gg_disable_money","1");
	gg_winner_motd = create_cvar("gg_winner_motd","1");
	gg_winner_motd_history = create_cvar("gg_winner_motd_history","0");
	gg_afk_protection = create_cvar("gg_afk_protection","0");
	gg_top10_ppp = create_cvar("gg_top10_ppp","8");

	// autovote cvars
	gg_autovote_mode = create_cvar("gg_autovote_mode","0");
	gg_autovote_rounds = create_cvar("gg_autovote_rounds","1");
	gg_autovote_delay = create_cvar("gg_autovote_delay","8.0");
	gg_autovote_ratio = create_cvar("gg_autovote_ratio","0.51");
	gg_autovote_time = create_cvar("gg_autovote_time","10.0");

	// stats cvars
	gg_stats_backend = create_cvar("gg_stats_backend", "0");
	gg_stats_retention = create_cvar("gg_stats_retention", "365");
	gg_stats_refresh_on_join = create_cvar("gg_stats_refresh_on_join", "2");
	gg_stats_file = create_cvar("gg_stats_file","gungame.stats");
	gg_stats_streak_file = create_cvar("gg_stats_streak_file","gungame.streaks");
	gg_stats_ip = create_cvar("gg_stats_ip","0");
	gg_stats_prune = create_cvar("gg_stats_prune","2592000"); // = 60 * 60 * 24 * 30 = 30 days
	gg_stats_mode = create_cvar("gg_stats_mode","2", FCVAR_SERVER);
	gg_stats_split = create_cvar("gg_stats_split","0", FCVAR_SERVER);
	gg_stats_winbonus = create_cvar("gg_stats_winbonus","1.5", FCVAR_SERVER);

	// deathmatch cvars
	gg_dm = create_cvar("gg_dm","1", FCVAR_SERVER);
	gg_dm_sp_time = create_cvar("gg_dm_sp_time","1.0", FCVAR_SERVER);
	gg_dm_sp_mode = create_cvar("gg_dm_sp_mode","1", FCVAR_SERVER);
	gg_dm_spawn_random = create_cvar("gg_dm_spawn_random","2", FCVAR_SERVER);
	gg_dm_start_random = create_cvar("gg_dm_start_random","1");
	gg_dm_spawn_delay = create_cvar("gg_dm_spawn_delay","3.0", FCVAR_SERVER);
	gg_dm_spawn_afterplant = create_cvar("gg_dm_spawn_afterplant","1");
	gg_dm_corpses = create_cvar("gg_dm_corpses","1");
	gg_dm_countdown = create_cvar("gg_dm_countdown","2");

	// objective cvars
	gg_block_objectives = create_cvar("gg_block_objectives","0", FCVAR_SERVER);
	gg_bomb_defuse_lvl = create_cvar("gg_bomb_defuse_lvl","1");
	gg_host_touch_reward = create_cvar("gg_host_touch_reward","2");
	gg_host_rescue_reward = create_cvar("gg_host_rescue_reward","2");
	gg_host_kill_reward = create_cvar("gg_host_kill_reward","1");
	gg_host_kill_penalty = create_cvar("gg_host_kill_penalty","1");

	// teamplay cvars
	gg_teamplay = create_cvar("gg_teamplay","0", FCVAR_SERVER);
	gg_teamplay_knife_mod = create_cvar("gg_teamplay_knife_mod","0.33", FCVAR_SERVER);
	gg_teamplay_nade_mod = create_cvar("gg_teamplay_nade_mod","0.50", FCVAR_SERVER);
	gg_teamplay_timeratio = create_cvar("gg_teamplay_timeratio","1", FCVAR_SERVER);

	// gameplay cvars
	gg_ff_auto = create_cvar("gg_ff_auto","1", FCVAR_SERVER);
	gg_weapon_order = create_cvar("gg_weapon_order","glock18,usp,p228,deagle,fiveseven,elite,m3,xm1014,tmp,mac10,mp5navy,ump45,p90,galil,famas,ak47,scout,m4a1,sg552,aug,m249,hegrenade,knife");
	gg_max_lvl = create_cvar("gg_max_lvl","3", FCVAR_SERVER);
	gg_triple_on = create_cvar("gg_triple_on","0", FCVAR_SERVER);
	gg_turbo = create_cvar("gg_turbo","1", FCVAR_SERVER);
	gg_knife_pro = create_cvar("gg_knife_pro","1", FCVAR_SERVER);
	gg_knife_elite = create_cvar("gg_knife_elite","0", FCVAR_SERVER);
	gg_suicide_penalty = create_cvar("gg_suicide_penalty","1", FCVAR_SERVER);
	gg_worldspawn_suicide = create_cvar("gg_worldspawn_suicide","1");
	gg_pickup_others = create_cvar("gg_pickup_others","0", FCVAR_SERVER);
	gg_handicap_on = create_cvar("gg_handicap_on","1", FCVAR_SERVER);
	gg_top10_handicap = create_cvar("gg_top10_handicap","1", FCVAR_SERVER);
	gg_warmup_timer_setting = create_cvar("gg_warmup_timer_setting","60", FCVAR_SERVER);
	gg_warmup_weapon = create_cvar("gg_warmup_weapon",KNIFE);
	gg_warmup_multi = create_cvar("gg_warmup_multi","0");
	gg_nade_glock = create_cvar("gg_nade_glock","1");
	gg_nade_smoke = create_cvar("gg_nade_smoke","0");
	gg_nade_flash = create_cvar("gg_nade_flash","0");
	gg_extra_nades = create_cvar("gg_extra_nades","1");
	gg_nade_refresh = create_cvar("gg_nade_refresh","5.0");
	gg_kills_per_lvl = create_cvar("gg_kills_per_lvl","2", FCVAR_SERVER);
	gg_kills_botmod = create_cvar("gg_kills_botmod","1.0", FCVAR_SERVER);
	gg_give_armor = create_cvar("gg_give_armor","100", FCVAR_SERVER);
	gg_give_helmet = create_cvar("gg_give_helmet","1", FCVAR_SERVER);
	gg_ammo_amount = create_cvar("gg_ammo_amount","200");
	gg_refill_on_kill = create_cvar("gg_refill_on_kill","1");
	gg_tk_penalty = create_cvar("gg_tk_penalty","1", FCVAR_SERVER);
	gg_awp_oneshot = create_cvar("gg_awp_oneshot","1", FCVAR_SERVER);
	gg_bots_skipnade = create_cvar("gg_bots_skipnade","0", FCVAR_SERVER);
	gg_bots_knifeable = create_cvar("gg_bots_knifeable","1", FCVAR_SERVER);

	// SQL cvars
	gg_sql_host = create_cvar("gg_sql_host","",FCVAR_PROTECTED);
	gg_sql_user = create_cvar("gg_sql_user","",FCVAR_PROTECTED);
	gg_sql_pass = create_cvar("gg_sql_pass","",FCVAR_PROTECTED);
	gg_sql_db = create_cvar("gg_sql_db","",FCVAR_PROTECTED);
	gg_sql_table = create_cvar("gg_sql_table","gg_stats",FCVAR_PROTECTED);
	gg_sql_combat_table = create_cvar("gg_sql_combat_table","gg_stats_combat",FCVAR_PROTECTED);
	gg_sql_streak_table = create_cvar("gg_sql_streak_table","gg_streaks",FCVAR_PROTECTED);
	gg_sql_winmotd_table = create_cvar("gg_sql_winmotd_table","gg_winmotd",FCVAR_PROTECTED);

	get_user_ip(0,serverip,63,0); // with port

	// sound cvars done in plugin_precache now

	// random weapon order cvars
	new i, cvar[20];
	for(i=1;i<=MAX_WEAPON_ORDERS;i++)
	{
		formatex(cvar,19,"gg_weapon_order%i",i);
		create_cvar(cvar,"");
	}

	// update status immediately
	ggActive = get_pcvar_num(gg_enabled);

	// make sure to setup amx_nextmap incase nextmap.amxx isn't running
	if(!cvar_exists("amx_nextmap")) create_cvar("amx_nextmap","",FCVAR_SERVER|FCVAR_EXTDLL|FCVAR_SPONLY);

	// make sure we have this to trick mapchooser.amxx into working
	if(!cvar_exists("mp_maxrounds")) create_cvar("mp_maxrounds","0",FCVAR_SERVER|FCVAR_EXTDLL|FCVAR_SPONLY);

	// collect some other information that would be handy
	maxPlayers = get_maxplayers();

	// create hud sync objects
	hudSyncWarmup = CreateHudSyncObj();
	hudSyncReqKills = CreateHudSyncObj();
	hudSyncLDisplay = CreateHudSyncObj();
	hudSyncCountdown = CreateHudSyncObj();

	// remember the mod
	new modName[7];
	get_modname(modName,6);
	if(equal(modName,"czero"))
	{
		czero = 1;
		bot_quota = get_cvar_pointer("bot_quota");
	}

	// identify this as a bomb map
	if(fm_find_ent_by_class(maxPlayers,"info_bomb_target") || fm_find_ent_by_class(1,"func_bomb_target"))
		bombMap = 1;

	// identify this as a hostage map
	if(fm_find_ent_by_class(maxPlayers,"hostage_entity"))
		hostageMap = 1;

	// get spawns for deathmatch
	init_spawns();

	// delay for server.cfg
	set_task_ex(1.0,"toggle_gungame",TASK_TOGGLE_GUNGAME + TOGGLE_FORCE);

	// manage pruning (longer delay for toggle_gungame)
	set_task_ex(2.0,"manage_pruning");

	// map configs take 6.1 seconds to load
	set_task_ex(6.2,"setup_weapon_order");
	set_task_ex(6.2,"stats_get_top_players",TASK_GET_TOP_PLAYERS);
}

// plugin precache
/**
 * Prepare resources required by the plugin before gameplay begins.
 */
public plugin_precache()
{
	// used in precache_sounds_from_config()
	get_configsdir(cfgDir,31);

	// sound cvars
	gg_sound_levelup = create_cvar("gg_sound_levelup","sound/gungame/gg_levelup.wav");
	gg_sound_leveldown = create_cvar("gg_sound_leveldown","sound/ambience/xtal_down1(e70)");
	gg_sound_levelsteal = create_cvar("gg_sound_levelsteal","sound/turret/tu_die.wav");
	gg_sound_nade = create_cvar("gg_sound_nade","sound/gungame/gg_nade_level.wav");
	gg_sound_knife = create_cvar("gg_sound_knife","sound/gungame/gg_knife_level.wav");
	gg_sound_welcome = create_cvar("gg_sound_welcome","sound/gungame/gg_welcome.wav");
	gg_sound_triple = create_cvar("gg_sound_triple","sound/gungame/gg_triple.wav");
	gg_sound_winner = create_cvar("gg_sound_winner","media/Half-Life03.mp3;media/Half-Life08.mp3;media/Half-Life11.mp3;media/Half-Life17.mp3");
	gg_sound_takenlead = create_cvar("gg_sound_takenlead","sound/gungame/gg_takenlead.wav");
	gg_sound_tiedlead = create_cvar("gg_sound_tiedlead","sound/gungame/gg_tiedlead.wav");
	gg_sound_lostlead = create_cvar("gg_sound_lostlead","sound/gungame/gg_lostlead.wav");
	gg_lead_sounds = create_cvar("gg_lead_sounds","0.9");

	mp_friendlyfire = get_cvar_pointer("mp_friendlyfire");

	// precache everything in the config (regular and teamplay) -- we might need them
	precache_sounds_from_config();

	// also precache what we have now, in case the server doesn't have a GunGame config
	precache_sound_by_cvar(gg_sound_levelup);
	precache_sound_by_cvar(gg_sound_leveldown);
	precache_sound_by_cvar(gg_sound_levelsteal);
	precache_sound_by_cvar(gg_sound_nade);
	precache_sound_by_cvar(gg_sound_knife);
	precache_sound_by_cvar(gg_sound_welcome);
	precache_sound_by_cvar(gg_sound_triple);
	precache_sound_by_cvar(gg_sound_takenlead);
	precache_sound_by_cvar(gg_sound_tiedlead);
	precache_sound_by_cvar(gg_sound_lostlead);

	get_pcvar_string(gg_sound_winner,dummy,1);
	if(dummy[0]) // win sounds enabled
	{
		// gg_sound_winner might contain multiple sounds
		new buffer[WINSOUNDS_SIZE], temp[MAX_WINSOUND_LEN+1], pos;
		get_pcvar_string(gg_sound_winner,buffer,WINSOUNDS_SIZE-1);

		while(numWinSounds < MAX_WINSOUNDS)
		{
			pos = contain_char(buffer,';');

			// no more after this, precache what we have left
			if(pos == -1)
			{
				if(buffer[0])
				{
					precache_sound_special(buffer);
					copy(winSounds[numWinSounds++],MAX_WINSOUND_LEN,buffer);
				}
				break;
			}

			// copy up to the semicolon and precache that
			copy(temp,pos,buffer);

			if(temp[0])
			{
				precache_sound_special(temp);
				copy(winSounds[numWinSounds++],MAX_WINSOUND_LEN,temp);
			}

			// copy everything after the semicolon
			copy(buffer,WINSOUNDS_SIZE-1,buffer[pos+1]);
		}
	}

	// some generic, non-changing things
	precache_sound(BRASS_BELL_SOUND);
	precache_sound(KILL_DING_SOUND);
	precache_sound("common/null.wav");

	// for the star
	trailSpr = precache_model("sprites/laserbeam.spr");
}

/**
 * Handle plugin cfg processing.
 */
public plugin_cfg()
{
	get_datadir(gg_progress_datadir,charsmax(gg_progress_datadir));
	set_task(2.0,"gg_identity_tick",.flags="b");
	// ID18: spread periodic player checkpoints across the minute.
	set_task(1.0, "gg_combat_checkpoint_tick", .flags="b");
	set_task(300.0, "gg_weapon_projection_tick", .flags="b");
	set_task(300.0, "gg_progression_tick", .flags="b");
	set_task(300.0, "gg_skill_seed_tick", .flags="b");
	set_task(300.0, "gg_retention_tick", .flags="b");
	set_task(5.0, "gg_rating_sql_tick", .flags="b");
	set_task(0.5, "gg_prelimit_finish_tick", .flags="b");
	// ID18: backend comparison is an explicit test command, not a periodic workload.
	galileoID = is_plugin_loaded("Galileo");
	gg_history_replay();
	gg_dual_audit_checkpoint_load();
	// Experimental season coordinator intentionally not scheduled.
	// Existing state and journals remain untouched.
	set_task(20.0,"gg_month_emergency_replay");
	set_task(300.0,"gg_month_emergency_replay",.flags="b");
	set_task(60.0,"gg_history_recovery_tick",.flags="b");
	set_task(35.0,"gg_month_file_rebuild_all");
	set_task(600.0,"gg_month_file_rebuild_all",.flags="b");
	set_task(45.0,"gg_month_sql_replay_files");
	set_task(60.0,"gg_month_sql_replay_files",.flags="b");
	// Offset sampling from the 60s combat checkpoint and 300s projection bursts.
	set_task(30.0,"gg_health_start_sampling");
}

/**
 * Perform plugin shutdown processing.
 */
public gg_lt_server_deactivate()
{
	gg_lt_shutdown=true;
	return FMRES_IGNORED;
}

public plugin_end()
{
	if(gg_quality_pings) ArrayDestroy(gg_quality_pings);
	if(gg_quality_players) TrieDestroy(gg_quality_players);
	gg_rcon_close();
	gg_lt_shutdown=true;
	for(new id=1;id<=32;id++) gg_identity_close(id);
	gg_dual_audit_checkpoint_save();
	gg_progression_tick();
	gg_rating_flush();
	if(gg_rating_scan_handle) { close_dir(gg_rating_scan_handle); gg_rating_scan_handle=0; }
	if(gg_rating_completed_files) TrieDestroy(gg_rating_completed_files);
	gg_wr_save();
	for(new id=1;id<=32;id++) { gg_activity_save(id); gg_skill_save(id); gg_combat_save(id); }
	// Durable history journals are replayed asynchronously on the next map.
	// External changelevel commands bypass goto_nextmap(); never claim
	// their pending writes have been verified or drained.
	if(gg_health_pending > 0 || gg_sql_save_pending || gg_rating_sql_pending
		|| gg_win_sql_pending || gg_history_write_pending || gg_history_queue_count > 0)
	{
		gg_log("sql", "[GG-SQL-HEALTH] shutdown/mapchange pending (not verified)=%d save=%d rating=%d motd=%d history=%d",
			gg_health_pending, gg_sql_save_pending, gg_rating_sql_pending,
			gg_win_sql_pending, gg_history_queue_count);
	}
	if(gg_history_queue_count > 0)
		gg_log("sql","[GG-HISTORY] shutdown with %d queued SQL statements; disk journals retained for next map",gg_history_queue_count);
	gg_log("sql","[GG-SHUTDOWN] threaded_pending=%d history=%d",gg_health_pending,gg_history_queue_count);
	if (gg_backend == 1 && !gg_sql_missing) sql_uninit();

	// run endmap setup on plugin close
	if(ggActive)
	{
		// reset random teamplay
		if(initTeamplayInt != -1) set_pcvar_string(gg_teamplay,initTeamplayStr);

		new setup[512];
		get_pcvar_string(gg_endmap_setup,setup,511);
		if(setup[0]) server_cmd(setup);
	}
}

//**********************************************************************
// FORWARDS
//**********************************************************************

// client gets a steamid

// ============================================================================
// CLIENT AUTHORIZATION, CONNECTION AND IDENTITY LIFECYCLE
// ============================================================================

/**
 * Handle client authorized processing.
 */
public client_authorized(id)
{
	clear_values(id);
	if(get_pcvar_num(gg_stats_ip) == 0 && is_user_bot(id) && gg_yapb_fake_cvar && get_pcvar_num(gg_yapb_fake_cvar))
	{
		new auth[32];
		get_gg_authid(id,auth,31);
		if(equal(auth,"BOT"))
		{
			gg_yapb_pending[id] = get_user_userid(id);
			set_task_ex(1.0,"gg_yapb_finish_auth",TASK_YAPB_AUTH+id);
			return;
		}
	}
	gg_finish_authorized(id);
}

/**
 * Complete YaPB auth.
 */
public gg_yapb_finish_auth(taskid)
{
	new id = taskid-TASK_YAPB_AUTH;
	if(id < 1 || id > maxPlayers) return;
	if(!is_user_connected(id) || !gg_yapb_pending[id] || gg_yapb_pending[id] != get_user_userid(id)) return;
	gg_yapb_pending[id] = 0;
	new authid[32];
	get_gg_authid(id,authid,31);
	// Preserve a completed SQL load for the same connection and identity.
	if(gg_backend == 1 && gg_sql_load_state[id] == GG_STATS_READY && authid[0] && equal(playerStats[id][sdAuthid],authid) && equal(gg_sql_load_auth[id],authid))
	{
	}
	else
	{
		statsPosition[id][0] = 0;
		statsPosition[id][1] = 0;
		// YaPB identity transition clears loaded persistent state.
		gg_season_mutation_admit(0, "yapb_identity_state_clear");
		gg_sql_invalidate_player(id);
		stats_clear_struct(playerStats[id]);
	}
	gg_finish_authorized(id);
}

/**
 * Complete authorized.
 */
stock gg_finish_authorized(id)
{
	// Invalidate pending season snapshot before direct player-state changes.
	gg_season_mutation_admit(0, "finish_authorized_state_restore");
	static authid[32];
	get_gg_authid(id,authid,31);
	gg_combat_load(id,authid);
	gg_activity_start(id,authid);
	gg_identity_observe(id);

	// load temporary save
	if(ggActive && get_pcvar_num(gg_save_temp))
	{
		new i, save = -1;

		// find our possible temp save
		for(i=0;i<TEMP_SAVES;i++)
		{
			if(equal(authid,tempSave[i][svAuthid],31))
			{
				save = i;
				break;
			}
		}

		// we found a save
		if(save > -1)
		{
			if(!get_pcvar_num(gg_teamplay))
			{
				// these are solo-only
				level[id] = tempSave[save][svLevel];
				score[id] = tempSave[save][svScore];
				get_level_weapon(level[id],lvlWeapon[id],23);
			}

			statsPosition[id][0] = tempSave[save][svStatsPosition][0];
			statsPosition[id][1] = tempSave[save][svStatsPosition][1];
			teamTimes[id][0] = Float:tempSave[save][svTeamTimes][0];
			teamTimes[id][1] = Float:tempSave[save][svTeamTimes][1];

			// clear it
			clear_save(TASK_CLEAR_SAVE+save);
		}
	}

	if (gg_backend == 1)
	{
		// Prefetch player statistics and ranking together.
		gg_sql_prefetch_player(id,authid);
	}
	else
	{
		// cache our position if we didn't get it from a save
		if(!statsPosition[id][0] || !statsPosition[id][1])
		{
			if(statsArray) // we've set up the stats array
			{
				recheck_stats_sorting(); // see if anything changed

				// if nothing happened, get my position
				if(!statsPosition[id][0]) stats_get_position(id,authid,0);
				if(!statsPosition[id][1]) stats_get_position(id,authid,1);
			}
		}
	}

	if (sqlInit && gg_refresh_on_join())
	{
		stats_refresh_timestamp(authid);
	}
}

// client leaves, reset values
/**
 * Handle client disconnected processing.
 */
public client_disconnected(id, bool:drop, message[], maxlen)
{
	gg_identity_close(id);
	gg_season_mutation_admit(0, "wip28_03_client_disconnected");
	// Persist the leaving player before activity/combat state and identity are cleared.
	gg_month_disconnect_capture(id);
	gg_progress_close(id);
	gg_weapon_time_switch(id,0);
	gg_activity_save(id);
	gg_skill_save(id);
	gg_history_day[id][0]=0;
	gg_history_dirty[id]=false;
	gg_skill_auth[id][0]=0;
	gg_skill_dirty[id]=false;
	gg_activity_auth[id][0]=0;
	gg_combat_save(id, true);
	gg_combat_generation[id]++;
	gg_combat_auth[id][0] = 0;
	gg_top_generation[id]++;
	remove_task(TASK_YAPB_AUTH+id);
	// remove certain tasks
	remove_task(TASK_VERIFY_WEAPON+id);
	remove_task(TASK_REFRESH_NADE+id);
	remove_task(TASK_RESPAWN+id);
	remove_task(TASK_CHECK_DEATHMATCH+id);
	remove_task(TASK_REMOVE_PROTECTION+id);
	remove_task(TASK_DELAYED_SUICIDE+id);
	remove_task(TASK_RESPAWN_COUNTDOWN+id);
	remove_task(TASK_CZBOT_HOOK+id);
	remove_task(TASK_CHECK_JOINCLASS+id);
	remove_task(TASK_PLAY_LEAD_SOUNDS+id);
	remove_task(TASK_END_STAR+id);
	remove_task(TASK_HANDICAP_DELAY+id);

	// don't bother saving if in winning period or warmup
	if(!won && warmup <= 0)
	{
		new save_temp = get_pcvar_num(gg_save_temp);

		// temporarily save values
		if(ggActive && save_temp && (level[id] > 1 || score[id] > 0))
		{
			// keep track of times
			new team = get_user_team(id);
			if(team == 1 || team == 2) teamTimes[id][team-1] += get_gametime() - lastSwitch[id];

			new freeSave = -1, oldestSave = -1, i;

			for(i=0;i<TEMP_SAVES;i++)
			{
				// we found a free one
				if(!tempSave[i][svAuthid][0])
				{
					freeSave = i;
					break;
				}

				// keep track of one soonest to expire
				if(oldestSave == -1 || tempSave[i][svTime] < tempSave[oldestSave][svTime])
					oldestSave = i;
			}

			// no free, use oldest
			if(freeSave == -1) freeSave = oldestSave;

			get_gg_authid(id,tempSave[freeSave][svAuthid],31);

			tempSave[freeSave][svLevel] = level[id];
			tempSave[freeSave][svScore] = score[id];
			tempSave[freeSave][svStatsPosition][0] = statsPosition[id][0];
			tempSave[freeSave][svStatsPosition][1] = statsPosition[id][1];
			tempSave[freeSave][svTeamTimes][0] = _:teamTimes[id][0];
			tempSave[freeSave][svTeamTimes][1] = _:teamTimes[id][1];
			tempSave[freeSave][svTime] = _:get_gametime();

			remove_task(TASK_CLEAR_SAVE+freeSave);
			set_task_ex(float(save_temp),"clear_save",TASK_CLEAR_SAVE+freeSave);
		}
	}

	gg_handicap_pending[id] = 0;
	clear_values(id);
	statsPosition[id][0] = 0;
	statsPosition[id][1] = 0;
	gg_sql_invalidate_player(id);
	stats_clear_struct(playerStats[id]);
	gg_yapb_clear(id);
}

// someone joins, monitor ham hooks
/**
 * Handle client connect processing.
 */
public client_connect(id)
{
	// Retain an unsaved closing identity until its durable write succeeds.
	gg_identity_close(id);
	gg_season_mutation_admit(0, "wip28_03_client_connect");
	// Defensive cleanup if a slot was reused before delayed tasks fired.
	remove_task(TASK_RESPAWN_COUNTDOWN+id);
	remove_task(TASK_CZBOT_HOOK+id);
	remove_task(TASK_CHECK_JOINCLASS+id);
	remove_task(TASK_PLAY_LEAD_SOUNDS+id);
	remove_task(TASK_END_STAR+id);
	remove_task(TASK_HANDICAP_DELAY+id);
	// A reused slot must never inherit monthly baselines from its predecessor.
	gg_month_auth[id][0]=0;
	arrayset(gg_month_combat_base[id],0,4);
	gg_month_time_base[id]=0;
	gg_month_assists[id]=0; gg_month_assist_base[id]=0;
	gg_assist_last_attacker[id]=0; gg_assist_last_userid[id]=0; gg_assist_last_time[id]=0;
	gg_activity_auth[id][0]=0;
	gg_activity_last[id]=0;
	gg_activity_load_userid[id]=0; gg_activity_load_retry[id]=0;
	gg_weapon_clock[id]=0; gg_weapon_equipped[id]=0;
	arrayset(gg_activity_values[id],0,8);
	gg_activity_team[id]=0;
	for(new w=0;w<31;w++) { arrayset(gg_weapon_extra[id][w],0,8); gg_weapon_dirty[id][w]=false; }
	gg_shot_entity[id]=0; gg_shot_hits[id]=0; gg_shot_last_hit[id]=-1; gg_shot_consumed[id]=0; gg_shot_weapon[id]=0;
	arrayset(gg_combat[id], 0, GGCombatPreview);
	arrayset(gg_combat_base[id],0,GGCombatPreview);
	gg_combat_generation[id]++;
	gg_combat_auth[id][0]=0;
	gg_combat_loaded[id]=false;
	gg_combat_loading[id]=false;
	gg_handicap_pending[id] = 0;
	gg_handicap_retry[id] = 0;
	gg_sql_invalidate_player(id);
	gg_yapb_clear(id);
}

/**
 * Handle client putinserver processing.
 */
public client_putinserver(id)
{
	gg_identity_observe(id);
	// Retry a prefetch deferred until the player is fully connected.
	if(gg_backend == 1 && !gg_yapb_pending[id])
	{
		new authid[32];
		get_gg_authid(id,authid,31);
		if(authid[0] && !equal(authid,"STEAM_ID_PENDING") && !equal(authid,"VALVE_ID_PENDING"))
			gg_sql_prefetch_player(id,authid);
	}

	if(czero && !czbot_hams && is_user_bot(id) && get_pcvar_num(bot_quota) > 0)
		set_task_ex(0.1,"czbot_hook_ham",TASK_CZBOT_HOOK+id);

	// bots don't call joinclass
	if(is_user_bot(id)) cmd_joinclass(id);
}

// delay for private data to initialize --
// here is the problem: registering a ham hook for "player" won't
// register it for CZ bots, for some reason. so we have to register
// it by entity. so we do this ridiculous thing in order to do so.
/**
 * Handle czbot hook ham processing.
 */
public czbot_hook_ham(taskid)
{
	new id = taskid-TASK_CZBOT_HOOK;
	if(id < 1 || id > maxPlayers || czbot_hams || !is_user_connected(id)) return;

	// probably a czero bot
	if(is_user_bot(id) && get_pcvar_num(bot_quota) > 0)
	{
		RegisterHamFromEntity(Ham_Spawn,id,"ham_player_spawn",1);
		RegisterHamFromEntity(Ham_Killed,id,"ham_player_killed_pre",0);
		RegisterHamFromEntity(Ham_Killed,id,"ham_player_killed_post",1);
		RegisterHamFromEntity(Ham_TakeDamage,id,"gg_damage_pre",0);
		RegisterHamFromEntity(Ham_TakeDamage,id,"gg_damage_post",1);

		czbot_hams = 1;

		// bug fix for mid-round spawning, thanks to MeRcyLeZZ
		if(is_user_alive(id)) ham_player_spawn(id);
	}
}

// remove a save
/**
 * Clear save.
 */
public clear_save(taskid)
{
	if(taskid < TASK_CLEAR_SAVE || taskid >= TASK_CLEAR_SAVE+TEMP_SAVES) return;
	remove_task(taskid);
	tempSave[taskid-TASK_CLEAR_SAVE][svAuthid][0] = 0;
}

// my info... it's changed!
/**
 * Handle client infochanged processing.
 */
public client_infochanged(id)
{
	// Invalidate pending season snapshot before direct player-state changes.
	gg_season_mutation_admit(0, "client_infochanged_team_state");
	if(!ggActive || !is_user_connected(id))
		return PLUGIN_CONTINUE;

	new oldTeam = lastTeam[id], newTeam = _:cs_get_user_team(id);

	// this means it was caught by logevent_team_join, or wasn't a team change
	if(oldTeam == newTeam) return PLUGIN_CONTINUE;

	player_teamchange(id,oldTeam,newTeam);

	// invalid team
	if((newTeam != 1 && newTeam != 2) || !get_pcvar_num(gg_teamplay))
		return PLUGIN_CONTINUE;

	// something is out of synch
	if(teamLevel[newTeam] && (level[id] != teamLevel[newTeam] || score[id] != teamScore[newTeam] || !equal(lvlWeapon[id],teamLvlWeapon[newTeam])))
	{
		// set them directly
		gg_progress_close(id);
		level[id] = teamLevel[newTeam];
		lvlWeapon[id] = teamLvlWeapon[newTeam];
		score[id] = teamScore[newTeam];

		// gimme mah weapon!
		if(is_user_alive(id)) give_level_weapon(id);
	}

	return PLUGIN_CONTINUE;
}

//**********************************************************************
// FORWARD HOOKS
//**********************************************************************

// an entity is given a model, check for silenced/burst status

// ============================================================================
// ENGINE FORWARDS AND GAMEPLAY EVENTS
// ============================================================================

/**
 * Handle the setmodel engine forward.
 */
public fw_setmodel(ent,model[])
{
	if(!ggActive) return FMRES_IGNORED;

	new owner = pev(ent,pev_owner);

	// no owner
	if(!is_user_connected(owner)) return FMRES_IGNORED;

	static classname[24]; // the extra space is used later
	pev(ent,pev_classname,classname,10);

	// not a weapon
	// checks for weaponbox, weapon_shield
	if(classname[8] != 'x' && !(classname[6] == '_' && classname[7] == 's' && classname[8] == 'h'))
		return FMRES_IGNORED;

	// makes sure we don't get memory access error,
	// but also helpful to narrow down matches
	new len = strlen(model);

	// ignore weaponboxes whose models haven't been set to correspond with their weapon types yet
	// checks for models/w_weaponbox.mdl
	if(len == 22 && model[17] == 'x') return FMRES_IGNORED;

	// ignore C4
	// checks for models/w_backpack.mdl
	if(len == 21 && model[9] == 'b') return FMRES_IGNORED;

	// checks for models/w_usp.mdl, usp, models/w_m4a1.mdl, m4a1
	if((len == 16 && model[10] == 's' && lvlWeapon[owner][1] == 's')
	|| (len == 17 && model[10] == '4' && lvlWeapon[owner][1] == '4') )
	{
		copyc(model,len-1,model[contain_char(model,'_')+1],'.'); // strips off models/w_ and .mdl
		formatex(classname,23,"weapon_%s",model);

		// remember silenced status
		new wEnt = fm_find_ent_by_owner(maxPlayers,classname,ent);
		if(pev_valid(wEnt)) silenced[owner] = cs_get_weapon_silen(wEnt);
	}

	// checks for models/w_glock18.mdl, glock18, models/w_famas.mdl, famas
	else if((len == 20 && model[15] == '8' && lvlWeapon[owner][6] == '8')
	|| (len == 18 && model[9] == 'f' && model[10] == 'a' && lvlWeapon[owner][0] == 'f' && lvlWeapon[owner][1] == 'a') )
	{
		copyc(model,len-1,model[contain_char(model,'_')+1],'.'); // strips off models/w_ and .mdl
		formatex(classname,23,"weapon_%s",model);

		// remember burst status
		new wEnt = fm_find_ent_by_owner(maxPlayers,classname,ent);
		if(pev_valid(wEnt)) silenced[owner] = cs_get_weapon_burst(wEnt);
	}

	// if owner is dead, remove it if we need to
	if(get_user_health(owner) <= 0 && get_pcvar_num(gg_dm) && !get_pcvar_num(gg_pickup_others))
	{
		dllfunc(DLLFunc_Think,ent);
		return FMRES_SUPERCEDE;
	}

	return FMRES_IGNORED;
}

// HELLO HELLo HELlo HEllo Hello hello
/**
 * Handle the emitsound engine forward.
 */
public fw_emitsound(ent,channel,sample[],Float:volume,Float:atten,flags,pitch)
{
	if(!ggActive || !is_user_connected(ent) || !get_pcvar_num(gg_dm) || spawnSounds[ent])
		return FMRES_IGNORED;

	// used to stop spawn sounds in deathmatch
	return FMRES_SUPERCEDE;
}

//**********************************************************************
// EVENT HOOKS
//**********************************************************************

// our HUD gets reset (obviously)
/**
 * Handle the resethud game event.
 */
public event_resethud(id)
{
	if(ggActive && is_user_connected(id))
		set_task_ex(0.1,"reset_hud",id);
}

// fix the leader display and hide money
/**
 * Handle reset hud processing.
 */
public reset_hud(id)
{
	if(is_user_connected(id))
	{
		status_display(id);
		if(get_pcvar_num(gg_disable_money)) hide_money(id);
	}
}

// someone changes weapons
/**
 * Handle the curweapon game event.
 */
public event_curweapon(id)
{
	gg_weapon_time_switch(id,read_data(2));
	if(!ggActive || !is_user_connected(id)) return;

	// keep star speed
	if(star[id]) fm_set_user_maxspeed(id,fm_get_user_maxspeed(id)*1.5);

	// monitor weapon activity
	if(afkCheck[id] && is_user_alive(id)) afkCheck[id]++;

	// have at least one bullet in AWP clip
	if(get_pcvar_num(gg_awp_oneshot) && read_data(2) == CSW_AWP && read_data(3) > 1)
	{
		new wEnt = get_weapon_ent(id,CSW_AWP);
		if(pev_valid(wEnt))
		{
			gg_shot_before_refill(id,wEnt,1);
			cs_set_weapon_ammo(wEnt,1);
		}

		message_begin(MSG_ONE,gmsgCurWeapon,_,id);
		write_byte(1); // current?
		write_byte(CSW_AWP); // weapon
		write_byte(1); // clip
		message_end();
	}
}

// a new round has begun
/**
 * Handle the new round game event.
 */
public event_new_round()
{
	static armourysHidden = 0;

	roundEnded = 0;
	roundsElapsed++;

	c4planter = 0;
	bombStatus[3] = BOMB_PICKEDUP;

	if(gameCommenced && !autovoted)
	{
		// don't check mode until vote starts, so map configs have chance to execute
		if(/*autovote_mode &&*/ roundsElapsed >= get_pcvar_num(gg_autovote_rounds))
		{
			autovoted = 1;
			autovote_mode = -1; // signal to check in autovote_start
			set_task_ex(get_pcvar_float(gg_autovote_delay),"autovote_start");
		}
	}

	// game_player_equip
	manage_equips();

	if(!ggActive) return;

	// we should probably warmup...
	// don't ask me where I'm getting this from.
	if(shouldWarmup)
	{
		shouldWarmup = 0;
		start_warmup();
	}

	// Start timing on the first live round after warmup or a full reset.
	if(gameCommenced && !won && warmup <= 0 && gg_match_started_at < 0.0)
	{
		gg_match_started_at = get_gametime();
		if(get_pcvar_num(gg_log_matches)) { new map[32]; get_mapname(map, charsmax(map)); gg_log("gungame", "Match started: %s iteration=%d", map, mapIteration); }
	}

	if(warmup <= 0)
	{
		new leader = get_leader();

		if(equal(lvlWeapon[leader],HEGRENADE)) play_sound_by_cvar(0,gg_sound_nade);
		else if(equal(lvlWeapon[leader],KNIFE)) play_sound_by_cvar(0,gg_sound_knife);
	}

	// reset leader display
	remove_task(TASK_LEADER_DISPLAY);
	set_task_ex(0.5,"show_leader_display"); // wait to initialize levels

	new pickup_others = get_pcvar_num(gg_pickup_others);
	if(!pickup_others /*&& !armourysHidden*/) // they show up again on new round
	{
		set_task_ex(0.1,"hide_armory_entitys");
		armourysHidden = 1;
	}
	else if(pickup_others && armourysHidden)
	{
		set_task_ex(0.1,"show_armory_entitys");
		armourysHidden = 0;
	}

	// block hostages
	if(hostageMap)
	{
		// block hostages
		if(get_pcvar_num(gg_block_objectives))
			set_task_ex(0.1,"move_hostages");
		else
		{
			// reset hostage info
			new i;
			for(i=0;i<33;i++)
			{
				hosties[i][0] = 0;
				hosties[i][1] = 0;
			}
		}
	}

	// start in random positions at round start
	if(get_pcvar_num(gg_dm) && get_pcvar_num(gg_dm_start_random))
		set_task_ex(0.1,"randomly_place_everyone");
}

// hide the armoury_entity's so players cannot pick them up
/**
 * Hide armory entitys.
 */
public hide_armory_entitys()
{
	new ent = maxPlayers;
	while((ent = fm_find_ent_by_class(ent,"armoury_entity")))
	{
		set_pev(ent,pev_solid,SOLID_NOT);
		fm_set_entity_visibility(ent,0);
	}
}

// reveal the armoury_entity's so players CAN pick them up
/**
 * Display armory entitys.
 */
public show_armory_entitys()
{
	new ent = maxPlayers;
	while((ent = fm_find_ent_by_class(ent,"armoury_entity")))
	{
		set_pev(ent,pev_solid,SOLID_TRIGGER);
		fm_set_entity_visibility(ent,1);
	}
}

// move the hostages so that CTs can't get to them
/**
 * Move hostages.
 */
public move_hostages()
{
	new ent = maxPlayers;
	while((ent = fm_find_ent_by_class(ent,"hostage_entity")))
		set_pev(ent,pev_origin,Float:{8192.0,8192.0,8192.0});
}

// round is restarting (TAG: sv_restartround)
/**
 * Handle the round restart game event.
 */
public event_round_restart()
{
	// re-entrancy fix
	static Float:lastThis;
	new Float:now = get_gametime();
	if(now == lastThis) return;
	lastThis = now;

	static message[17];
	read_data(2,message,16);

	if(equal(message,"#Game_Commencing"))
	{
		// don't reset values on game commencing,
		// if it has already commenced once
		if(gameCommenced) return;
		gameCommenced = 1;

		// start warmup
		if(ggActive)
		{
			clear_all_values();

			shouldWarmup = 0;
			start_warmup();

			return;
		}
	}
	/*else if(ggActive) // #Game_will_restart_in
	{
		read_data(3,message,4); // time to restart in
		new Float:time = floatstr(message) - 0.1;
		set_task_ex((time < 0.1) ? 0.1 : time,"clear_all_values");
	}*/
}

// a delayed clearing
/**
 * Clear all values.
 */
public clear_all_values()
{
	gg_match_started_at = -1.0;
	new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player)) clear_values(player,1);
	}

	clear_team_values(1);
	clear_team_values(2);
}

// the bomb explodes
/**
 * Handle the bomb detonation game event.
 */
public event_bomb_detonation()
{
	if(!ggActive || get_pcvar_num(gg_bomb_defuse_lvl) != 2 || !c4planter)
		return;

	// re-entrancy fix
	static Float:lastThis;
	new Float:now = get_gametime();
	if(now == lastThis) return;
	lastThis = now;

	new id = c4planter;
	c4planter = 0;

	if(!is_user_connected(id)) return;

	if(!equal(lvlWeapon[id],HEGRENADE) && !equal(lvlWeapon[id],KNIFE) && level[id] < weaponNum)
	{
		change_level(id,1);
		//score[id] = 0;
	}
	else if(is_user_alive(id)) refill_ammo(id);
}

// ammo amount changes
/**
 * Handle the ammox game event.
 */
public event_ammox(id)
{
	new type = read_data(1);

	// not HE grenade ammo, or not on the grenade level
	if(type != 12 || !equal(lvlWeapon[id],HEGRENADE)) return;

	new amount = read_data(2);

	// still have some left, ignore
	if(amount > 0)
	{
		remove_task(TASK_REFRESH_NADE+id);
		return;
	}

	new Float:refresh = get_pcvar_float(gg_nade_refresh);

	// refreshing is disabled, or we are already giving one out
	if(refresh <= 0.0 || task_exists(TASK_REFRESH_NADE+id)) return;

	// start the timer for the new grenade
	set_task_ex(refresh,"refresh_nade",TASK_REFRESH_NADE+id);
}

// Final-map time-limit watchdog. The engine's Intermission event
// is too late to guarantee the MOTD window, so resolve the winner first.
// Intermediate iterations are resumed by restart_gungame().
public gg_prelimit_finish_tick()
{
	if(gg_prelimit_finish_started || !ggActive || won || gg_sql_save_pending ||
	   warmup > 0 || !gameCommenced || gg_match_started_at < 0.0)
		return;

	new iterations = get_pcvar_num(gg_map_iterations);
	if(iterations <= 0)
		return;
	if(!gg_api_mp_timelimit || get_pcvar_float(gg_api_mp_timelimit) <= 0.0)
		return;

	new remaining = get_timeleft();
	// Never interpret zero as an active countdown (e.g. timelimit disabled).
	if(remaining <= 0 || remaining > 12)
		return;

	gg_prelimit_finish_started = true;
	gg_prelimit_intermediate = (mapIteration < iterations);
	gg_prelimit_period_minutes = get_pcvar_float(gg_api_mp_timelimit);
	// Prevent engine from changing maps while GunGame shows the winner MOTD
	// and drains tracked SQL callbacks. GunGame's own guarded changelevel
	// remains responsible for the transition.
	set_pcvar_float(gg_api_mp_timelimit, 0.0);
	gg_log("gungame", "[GG-MATCH-END] pre-time-limit finish triggered: remaining=%d iteration=%d final=%d", remaining, mapIteration, !gg_prelimit_intermediate);
	gg_end_reason_requested = GG_END_TIME_LIMIT;
	event_intermission();
	// If intermission could not produce a winner, its fallback resets reason.

	// A missing eligible winner must not leave the map running forever.
	// event_intermission() schedules goto_nextmap() in that case.
}

// A forced time-limit finish can occur between GunGame iterations.
// Do not change the map just because the current iteration has no eligible winner.
stock gg_intermission_fallback()
{
	gg_end_reason_requested = GG_END_NORMAL;
	if(gg_prelimit_finish_started && gg_prelimit_intermediate)
	{
		gg_log("gungame", "[GG-LIFECYCLE] no eligible time-limit winner; restarting intermediate iteration");
		set_task_ex(10.0,"restart_gungame",czero ? get_cvar_num("bot_stop") : 0);
		return;
	}
	if(set_nextmap()) set_task_ex(1.0,"goto_nextmap");
}

// map is changing
/**
 * Handle the intermission game event.
 */
public event_intermission()
{
	// Natural engine intermission is not a weapon-level victory.
	// Pre-limit and admin callers set their provenance explicitly.
	if(!ggActive)
	{
		gg_end_reason_requested = GG_END_NORMAL;
		return;
	}
	if(gg_end_reason_requested == GG_END_NORMAL)
		gg_end_reason_requested = GG_END_INTERMISSION;

	if(won)
	{
		gg_end_reason_requested = GG_END_NORMAL;
		// The win handler already schedules the map transition after saving.
		return;
	}

	new player, found;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && on_valid_team(player) && can_score(player))
		{
			found = 1;
			break;
		}
	}

	if(!found)
	{
		if(get_pcvar_num(gg_log_matches)) gg_log("gungame", "Intermission: no eligible winner; map change without win");
		gg_intermission_fallback();
		return;
	}

	if(get_pcvar_num(gg_teamplay))
	{
		new winningTeam;
		if(teamLevel[1] > teamLevel[2]) winningTeam = 1;
		else if(teamLevel[2] > teamLevel[1]) winningTeam = 2;
		else if(teamScore[1] > teamScore[2]) winningTeam = 1;
		else if(teamScore[2] > teamScore[1]) winningTeam = 2;
		else
		{
			// Deterministic tie: total eligible team frags, then fewer deaths,
			// then CT (team 2). No random winner at the time limit.
			new teamFrags[3], teamDeaths[3], teamEligible[3];
			for(new p=1;p<=maxPlayers;p++)
			{
				if(!is_user_connected(p) || !on_valid_team(p) || !can_score(p)) continue;
				new t = _:cs_get_user_team(p);
				if(t != 1 && t != 2) continue;
				teamEligible[t]++;
				teamFrags[t] += get_user_frags(p);
				teamDeaths[t] += cs_get_user_deaths(p);
			}
			if(!teamEligible[1]) winningTeam = 2;
			else if(!teamEligible[2]) winningTeam = 1;
			else if(teamFrags[1] > teamFrags[2]) winningTeam = 1;
			else if(teamFrags[2] > teamFrags[1]) winningTeam = 2;
			else if(teamDeaths[1] < teamDeaths[2]) winningTeam = 1;
			else winningTeam = 2;
		}

		new plWinner, plLoser, team;
		for(player=1;player<=maxPlayers;player++)
		{
			if(!is_user_connected(player) || !on_valid_team(player)) continue;
			team = _:cs_get_user_team(player);
			if(!plWinner && team == winningTeam && can_score(player)) plWinner = player;
			if(!plLoser && team != winningTeam) plLoser = player;
		}

		// A team with no eligible players cannot supply a valid win() winner.
		if(!plWinner)
		{
			winningTeam = 3-winningTeam;
			plLoser = 0;
			for(player=1;player<=maxPlayers;player++)
			{
				if(!is_user_connected(player) || !on_valid_team(player)) continue;
				team = _:cs_get_user_team(player);
				if(!plWinner && team == winningTeam && can_score(player)) plWinner = player;
				if(!plLoser && team != winningTeam) plLoser = player;
			}
		}

		if(plWinner) win(plWinner,plLoser);
		if(!won && !gg_sql_save_pending)
		{
			if(get_pcvar_num(gg_log_matches)) gg_log("gungame", "Intermission: team winner could not be finalized");
			gg_intermission_fallback();
		}
		return;
	}

	// Solo: eligible players only; level, frags, fewest deaths, then lowest slot.
	new winner, bestLevel = -1, bestFrags = -2147483647, bestDeaths = 2147483647;
	new frags, deaths;
	for(player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player) || !on_valid_team(player) || !can_score(player)) continue;
		frags = get_user_frags(player);
		deaths = cs_get_user_deaths(player);
		if(!winner || level[player] > bestLevel ||
			(level[player] == bestLevel && frags > bestFrags) ||
			(level[player] == bestLevel && frags == bestFrags && deaths < bestDeaths))
		{
			winner = player;
			bestLevel = level[player];
			bestFrags = frags;
			bestDeaths = deaths;
		}
	}

	if(winner) win(winner,0);
	// Never schedule a second map change after a successful win():
	// gg_finish_match() waits for the SQL completion before changing maps.
	if(!won && !gg_sql_save_pending)
	{
		if(get_pcvar_num(gg_log_matches)) gg_log("gungame", "Intermission: solo winner could not be finalized");
		gg_intermission_fallback();
	}
}

//**********************************************************************
// MESSAGE HOOKS
//**********************************************************************

// bomb is dropped, remember for DM

// ============================================================================
// GAME MESSAGE INTERCEPTION
// ============================================================================

/**
 * Handle the bombdrop game message.
 */
public message_bombdrop(msg_id,msg_dest,msg_entity)
{
	if(ggActive && get_pcvar_num(gg_block_objectives))
		return PLUGIN_HANDLED;

	// you can't simply get_msg_arg_int the coords
	bombStatus[0] = floatround(get_msg_arg_float(1));
	bombStatus[1] = floatround(get_msg_arg_float(2));
	bombStatus[2] = floatround(get_msg_arg_float(3));
	bombStatus[3] = get_msg_arg_int(4);

	return PLUGIN_CONTINUE;
}

// bomb is picked up, remember for DM
/**
 * Handle the bombpickup game message.
 */
public message_bombpickup(msg_id,msg_dest,msg_entity)
{
	bombStatus[3] = BOMB_PICKEDUP;
	return PLUGIN_CONTINUE;
}

// scenario changes
/**
 * Handle the scenario game message.
 */
public message_scenario(msg_id,msg_dest,msg_entity)
{
	// disabled
	if(!ggActive) return PLUGIN_CONTINUE;

	// don't override our custom display, if we have one
	if(get_pcvar_num(gg_status_display))
		return PLUGIN_HANDLED;

	// block hostage display if we disabled objectives
	else if(get_msg_args() > 1 && get_pcvar_num(gg_block_objectives))
	{
		new sprite[8];
		get_msg_arg_string(2,sprite,7);

		if(equal(sprite,"hostage"))
			return PLUGIN_HANDLED;
	}

	return PLUGIN_CONTINUE;
}

// remove c4 if we disabled objectives
/**
 * Handle the weappickup game message.
 */
public message_weappickup(msg_id,msg_dest,msg_entity)
{
	if(!bombMap || !ggActive || !get_pcvar_num(gg_block_objectives))
		return PLUGIN_CONTINUE;

	if(get_msg_arg_int(1) == CSW_C4)
	{
		set_task_ex(0.1,"strip_c4",msg_entity);
		return PLUGIN_HANDLED;
	}

	return PLUGIN_CONTINUE;
}

// delay, since weappickup is slightly before we actually get the weapon
/**
 * Strip c4.
 */
public strip_c4(id)
{
	if(!is_user_connected(id)) return;

	ham_strip_weapon(id,"weapon_c4");

	// remove it from HUD
	message_begin(MSG_ONE,gmsgStatusIcon,_,id);
	write_byte(0);
	write_string("c4");
	message_end();
}

// block c4 ammo message if we disabled objectives
/**
 * Handle the ammopickup game message.
 */
public message_ammopickup(msg_id,msg_dest,msg_entity)
{
	if(!bombMap || !ggActive || !get_pcvar_num(gg_block_objectives))
		return PLUGIN_CONTINUE;

	if(get_msg_arg_int(1) == 14) // C4
		return PLUGIN_HANDLED;

	return PLUGIN_CONTINUE;
}

// block dropped the bomb message if we disabled objectives
/**
 * Handle the textmsg game message.
 */
public message_textmsg(msg_id,msg_dest,msg_entity)
{
	if(!bombMap || !ggActive || !get_pcvar_num(gg_block_objectives))
		return PLUGIN_CONTINUE;

	static message[16];
	get_msg_arg_string(2,message,15);

	if(equal(message,"#Game_bomb_drop"))
		return PLUGIN_HANDLED;

	return PLUGIN_CONTINUE;
}

// block hostages from appearing on radar if we disabled objectives
/**
 * Handle the hostagepos game message.
 */
public message_hostagepos(msg_id,msg_dest,msg_entity)
{
	if(!ggActive || !get_pcvar_num(gg_block_objectives))
		return PLUGIN_CONTINUE;

	return PLUGIN_HANDLED;
}

// a corpse is to be set, stop player shells bug (thanks sawce)
/**
 * Handle the clcorpse game message.
 */
public message_clcorpse(msg_id,msg_dest,msg_entity)
{
	if(!ggActive || get_msg_args() < 12)
		return PLUGIN_CONTINUE;

	if(get_pcvar_num(gg_dm) && !get_pcvar_num(gg_dm_corpses))
		return PLUGIN_HANDLED;

	return PLUGIN_CONTINUE;
}

// money money money!
/**
 * Handle the money game message.
 */
public message_money(msg_id,msg_dest,msg_entity)
{
	if(!ggActive || !is_user_connected(msg_entity) || !is_user_alive(msg_entity) || !get_pcvar_num(gg_disable_money))
		return PLUGIN_CONTINUE;

	// this now just changes the value of the message, passes it along,
	// and then modifies the pdata, instead of calling another cs_set_user_money
	// and sending out more messages than needed.

	set_msg_arg_int(1,ARG_LONG,0); // money
	set_msg_arg_int(2,ARG_BYTE,0); // flash

	set_pdata_int(msg_entity,OFFSET_CSMONEY,0,OFFSET_LINUX);
	return PLUGIN_CONTINUE;
}

//**********************************************************************
// LOG EVENT HOOKS
//**********************************************************************

// someone planted the bomb

// ============================================================================
// OBJECTIVE AND TEAM LOG EVENTS
// ============================================================================

/**
 * Handle the bomb planted log event.
 */
public logevent_bomb_planted()
{
	if(!ggActive || !get_pcvar_num(gg_bomb_defuse_lvl) || roundEnded)
		return;

	new id = get_loguser_index();
	if(!is_user_connected(id)) return;

	if(get_pcvar_num(gg_bomb_defuse_lvl) == 2) c4planter = id;
	else
	{
		if(!equal(lvlWeapon[id],HEGRENADE) && !equal(lvlWeapon[id],KNIFE) && level[id] < weaponNum)
		{
			change_level(id,1);
		}
		else refill_ammo(id);
	}

}

// someone defused the bomb
/**
 * Handle the bomb defused log event.
 */
public logevent_bomb_defused()
{
	if(!ggActive || !get_pcvar_num(gg_bomb_defuse_lvl))
		return;

	new id = get_loguser_index();
	if(!is_user_connected(id)) return;

	if(!equal(lvlWeapon[id],HEGRENADE) && !equal(lvlWeapon[id],KNIFE) && level[id] < weaponNum)
	{
		change_level(id,1);
	}
	else refill_ammo(id);
}

// the round ends
/**
 * Handle the round end log event.
 */
public logevent_round_end()
{
	roundEnded = 1;
}

// hostage is touched
/**
 * Handle the hostage touched log event.
 */
public logevent_hostage_touched()
{
	new reward = get_pcvar_num(gg_host_touch_reward);

	if(!ggActive || !reward || roundEnded)
		return;

	new id = get_loguser_index();
	if(!is_user_connected(id) || hosties[id][0] == -1) return;

	hosties[id][0]++;

	if(hosties[id][0] >= reward)
	{
		if((!equal(lvlWeapon[id],HEGRENADE) && !equal(lvlWeapon[id],KNIFE) && level[id] < weaponNum)
			|| score[id] + 1 < get_level_goal(level[id],id))
		{		
			// didn't level off of it
			if(!change_score(id,1)) show_required_kills(id);
		}
		else refill_ammo(id);

		hosties[id][0] = -1;

		if(get_pcvar_num(gg_teamplay))
		{
			new CsTeams:team = cs_get_user_team(id), i;
			for(i=1;i<=maxPlayers;i++)
			{
				// one per team
				if(is_user_connected(i) && cs_get_user_team(i) == team)
					hosties[i][0] = -1;
			}
		}
	}
}

// hostage is rescued
/**
 * Handle the hostage rescued log event.
 */
public logevent_hostage_rescued()
{
	new reward = get_pcvar_num(gg_host_rescue_reward);

	if(!ggActive || !reward || roundEnded)
		return;

	new id = get_loguser_index();
	if(!is_user_connected(id) || hosties[id][1] == -1) return;

	hosties[id][1]++;

	if(hosties[id][1] >= reward)
	{
		if(!equal(lvlWeapon[id],HEGRENADE) && !equal(lvlWeapon[id],KNIFE) && level[id] < weaponNum)
			change_level(id,1);
		else
			refill_ammo(id);

		hosties[id][1] = -1;

		if(get_pcvar_num(gg_teamplay))
		{
			new CsTeams:team = cs_get_user_team(id), i;
			for(i=1;i<=maxPlayers;i++)
			{
				// one per team
				if(is_user_connected(i) && cs_get_user_team(i) == team)
					hosties[i][1] = -1;
			}
		}
	}
}

// hostage is killed
/**
 * Handle the hostage killed log event.
 */
public logevent_hostage_killed()
{
	new penalty = get_pcvar_num(gg_host_kill_penalty);

	if(!ggActive || !penalty)
		return;

	new id = get_loguser_index();
	if(!is_user_connected(id)) return;

	new teamplay = get_pcvar_num(gg_teamplay), name[32];

	if(teamplay) get_user_team(id,name,9);
	else get_user_name(id,name,31);

	if(score[id] - penalty < 0)
		gungame_print(0,id,1,"%L",LANG_PLAYER_C,(teamplay) ? "HK_LEVEL_DOWN_TEAM" : "HK_LEVEL_DOWN",name,(level[id] > 1) ? level[id]-1 : level[id]);
	else
		gungame_print(0,id,1,"%L",LANG_PLAYER_C,(teamplay) ? "HK_SCORE_DOWN_TEAM" : "HK_SCORE_DOWN",name,penalty);

	change_score(id,-penalty);
}

// someone joins a team
/**
 * Handle the team join log event.
 */
public logevent_team_join()
{
	if(!ggActive) return;

	new id = get_loguser_index();
	if(!is_user_connected(id)) return;

	new oldTeam = get_user_team(id), newTeam = _:cs_get_user_team(id);
	player_teamchange(id,oldTeam,newTeam);

	// teamplay, team switch allowed
	if(get_pcvar_num(gg_teamplay))
	{
		remove_task(TASK_DELAYED_SUICIDE+id);

		// I was the one who planted the bomb
		if(c4planter == id)
		{
			// clear in case we don't find anyone
			c4planter = 0;

			new player;
			for(player=1;player<=maxPlayers;player++)
			{
				if(player != id && is_user_connected(player) && cs_get_user_team(player) == CS_TEAM_T)
				{
					// assign it to someone else so terrorists get points
					c4planter = player;
					break;
				}
			}
		}

		return;
	}

	// no (valid) previous team or didn't switch teams, ignore (suicide)
	if(oldTeam < 1 || oldTeam > 2 || newTeam < 1 || newTeam > 2 || oldTeam == newTeam)
		return;

	// check to see if the team change was beneficial
	if(get_pcvar_num(gg_allow_changeteam) == 2)
	{
		new teamCount[2], i;
		for(i=1;i<=maxPlayers;i++)
		{
			if(!is_user_connected(i))
				continue;

			switch(cs_get_user_team(i))
			{
				case CS_TEAM_T: teamCount[0]++;
				case CS_TEAM_CT: teamCount[1]++;
			}
		}

		if(teamCount[newTeam-1] <= teamCount[oldTeam-1])
			remove_task(TASK_DELAYED_SUICIDE+id);
	}
	else remove_task(TASK_DELAYED_SUICIDE+id);
}

//**********************************************************************
// HAM HOOKS
//**********************************************************************

// a player respawned

// ============================================================================
// HAMSANDWICH PLAYER AND WEAPON HOOKS
// ============================================================================

/**
 * Handle the player spawn HamSandwich hook.
 */
public ham_player_spawn(id)
{
	if(gg_engine_started && is_user_alive(id)) gg_engine_spawns++;
	gg_weapon_time_switch(id,is_user_alive(id) ? get_user_weapon(id) : 0);
	if(ggActive && is_user_alive(id) && cs_get_user_team(id)) // do team check here for bots
		spawned(id);

	return HAM_IGNORED;
}

// what do you think happened here?
/**
 * Handle the player killed pre HamSandwich hook.
 */
public ham_player_killed_pre(victim,killer,gib)
{
	if(!ggActive || won || !is_user_connected(victim)) return HAM_IGNORED;

	gg_rating_vweapon[victim] = get_user_weapon(victim);
	gg_rating_vhealth[victim] = get_user_health(victim);
	gg_rating_varmor[victim] = get_user_armor(victim);
	// stops defusal kits from dropping in deathmatch mode
	if(bombMap && get_pcvar_num(gg_dm)) cs_set_user_defuse(victim,0);

	// remember victim's silenced status
	if(equal(lvlWeapon[victim],"usp") || equal(lvlWeapon[victim],"m4a1"))
	{
		new wEnt = get_weapon_ent(victim,_,lvlWeapon[victim]);
		if(pev_valid(wEnt)) silenced[victim] = cs_get_weapon_silen(wEnt);
	}

	// or, remember burst status
	else if(equal(lvlWeapon[victim],"glock18") || equal(lvlWeapon[victim],"famas"))
	{
		new wEnt = get_weapon_ent(victim,_,lvlWeapon[victim]);
		if(pev_valid(wEnt)) silenced[victim] = cs_get_weapon_burst(wEnt);
	}

	// some sort of death that we don't want to count
	if(killer == victim || !is_user_connected(killer) || cs_get_user_team(killer) == cs_get_user_team(victim))
		return HAM_IGNORED;

	// award for killing hostage carrier
	new host_kill_reward = get_pcvar_num(gg_host_kill_reward);

	// note that this doesn't work with CZ hostages
	if(hostageMap && !czero && host_kill_reward && !equal(lvlWeapon[killer],HEGRENADE) && !equal(lvlWeapon[killer],KNIFE))
	{
		// check for hostages following this player
		new hostage = maxPlayers;
		while((hostage = fm_find_ent_by_class(hostage,"hostage_entity")))
		{
			if(cs_get_hostage_foll(hostage) == victim && pev(hostage,pev_deadflag) == DEAD_NO)
				break;
		}

		// award bonus score if victim had hostages
		if(hostage)
		{
			if(!equal(lvlWeapon[killer],HEGRENADE) && !equal(lvlWeapon[killer],KNIFE) && level[killer] < weaponNum)
			{
				// didn't level off of it
				if(!change_score(killer,host_kill_reward) || score[killer])
					show_required_kills(killer);
			}
		}
	}

	return HAM_IGNORED;
}

// it's just that easy (multiplay_gamerules.cpp, ln 709)
/**
 * Handle the player killed post HamSandwich hook.
 */
public ham_player_killed_post(victim,killer,gib)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(1, "wip28_ham_player_killed_post");
	gg_weapon_time_switch(victim,0);
	if(!ggActive || won) return HAM_IGNORED;
	gg_season_gameplay_mutation(2, "player_killed_post");

	// log in bounds
	if(killer > 0 && killer < 33 && victim > 0 && victim < 33)
		lastKilled[killer] = victim;

	if(!is_user_connected(victim)) return HAM_IGNORED;

	// moved the below from killed_pre to killed_post because sometimes user is still alive in pre.
	// don't know why this wasn't here before, but just in case I need to change it back... (thanks addam)

	// allow us to join in on deathmatch
	if(!get_pcvar_num(gg_dm))
	{
		remove_task(TASK_CHECK_DEATHMATCH+victim);
		set_task_ex(10.0,"check_deathmatch",TASK_CHECK_DEATHMATCH+victim);
	}

	// respawn us
	else
	{
		remove_task(TASK_RESPAWN+victim);
		remove_task(TASK_REMOVE_PROTECTION+victim);
		begin_respawn(victim);
		fm_set_user_rendering(victim); // clear spawn protection
	}

	remove_task(TASK_VERIFY_WEAPON+victim);

	star[victim] = 0;
	remove_task(TASK_END_STAR+victim);

	static wpnName[24];
	get_killer_weapon(killer,pev(victim,pev_dmg_inflictor),wpnName,23);

	// grenade death
	if(equal(wpnName,"grenade"))
	{
		new inflictor = pev(victim,pev_dmg_inflictor);

		if(pev_valid(inflictor))
		{
			new Float:dmgtime;
			pev(inflictor,pev_dmgtime,dmgtime);

			// a C4 kill will be reported as hegrenade. however, C4 has no
			// pev_dmgtime, while a real hegrenade does. so distinguish between hegrenade
			// and C4, and ignore C4 kills. also note that we can't compare models,
			// because at this stage both an hegrenade and C4 have no model.
			if(!dmgtime)
			{
				afkCheck[victim] = 0;
				return HAM_IGNORED;
			}
		}

		// fix name
		formatex(wpnName,23,HEGRENADE);
	}

	// killed self with world
	if(killer == victim && equal(wpnName,"world") && is_user_connected(killer))
	{
		// this might be a valid team switch, wait it out
		if(!roundEnded && get_pcvar_num(gg_allow_changeteam))
		{
			set_task_ex(0.1,"delayed_suicide",TASK_DELAYED_SUICIDE+victim);
			afkCheck[victim] = 0;

			return HAM_IGNORED; // in the meantime, don't penalize the suicide
		}

		gg_combat_death(victim, victim, wpnName);
		player_suicided(killer);
		afkCheck[victim] = 0;

		return HAM_IGNORED; 
	}

	// afk checker
	if(afkCheck[victim] && afkCheck[victim] < 3) // 0 = no afk check, 3+ = they did something with a weapon (it is set to 1, and it goes to 2 when they get their new weapon)
	{
		new Float:origin[3], Float:angles[3], afk;
		pev(victim,pev_origin,origin);
		pev(victim,pev_v_angle,angles);

		if(get_pcvar_num(gg_afk_protection) == 2)
		{
			// this mode requires that your origin and angles be exactly as they were when you spawned,
			// but it ignores the z-component because often players spawn a few units above ground
			afk = (origin[0] == spawnOrigin[victim][0]) && (origin[1] == spawnOrigin[victim][1]) && (angles[0] == spawnAngles[victim][0]) && (angles[1] == spawnAngles[victim][1]) && (angles[2] == spawnAngles[victim][2]);
		}
		else
		{
			// this mode allows a slight XY shift due to pushback from getting shot by certain weapons,
			// and also ignores the Y-component of the angle, because it sometimes inexplicably doesn't match up
			origin[2] = spawnOrigin[victim][2]; // ignore Z-component, they fall
			afk = (vector_distance(origin,spawnOrigin[victim]) < 28.0) && (angles[0] == spawnAngles[victim][0]) && (angles[2] == spawnAngles[victim][2]);
		}

		if(afk)
		{
			new name[32];
			get_user_name(victim,name,31);

			gungame_print(killer,victim,1,"%L",killer,"AFK_KILL",name);
			afkCheck[victim] = 0;

			return HAM_IGNORED;
		}
	}

	afkCheck[victim] = 0;

	// other player had spawn protection
	if(spawnProtected[victim])
	{
		new name[32];
		get_user_name(victim,name,31);
		gungame_print(killer,victim,1,"%L",killer,"SPAWNPROTECTED_KILL",name,floatround(get_pcvar_float(gg_dm_sp_time)));

		spawnProtected[victim] = 0;
		return HAM_IGNORED;
	}

	// killed self with worldspawn (fall damage usually)
	if(equal(wpnName,"worldspawn"))
	{
		if(get_pcvar_num(gg_worldspawn_suicide))
		{
			gg_combat_death(victim, victim, wpnName);
			player_suicided(victim);
		}
		else gg_combat_death(victim, 0, wpnName);
		return HAM_IGNORED;
	}

	// killed self not with worldspawn
	if(!killer || killer == victim)
	{
		gg_combat_death(victim, victim, wpnName);
		player_suicided(victim);
		return HAM_IGNORED;
	}

	// a non-player entity killed this man!
	if(!is_user_connected(killer))
	{
		// not linked so return is hit either way
		if(pev_valid(killer))
		{
			static classname[14];
			pev(killer,pev_classname,classname,13);

			// killed by a trigger_hurt, count as suicide
			if(equal(classname,"trigger_hurt"))
			{
				gg_combat_death(victim, victim, wpnName);
				player_suicided(victim);
			}
			else gg_combat_death(victim, 0, wpnName);
		}

		return HAM_IGNORED;
	}

	gg_combat_death(victim, killer, wpnName);
	new teamplay = get_pcvar_num(gg_teamplay), penalty = get_pcvar_num(gg_tk_penalty);
	gg_rating_event(killer,victim,wpnName,teamplay,penalty);
	if(gg_combat_enabled())
	{
		if(cs_get_user_team(killer)==cs_get_user_team(victim))
		{
			if(penalty<0) gg_mutq_write_combat(killer,GCP_TK_ALLOWED,gg_combat[killer][GCP_TK_ALLOWED] + 1);
			else if(penalty>0) gg_mutq_write_combat(killer,GCP_TK_PENALIZED,gg_combat[killer][GCP_TK_PENALIZED] + 1);
		}
		else
		{
			gg_mutq_write_combat(killer,is_user_bot(victim)?GCP_BOT_KILLS:GCP_HUMAN_KILLS,gg_combat[killer][is_user_bot(victim)?GCP_BOT_KILLS:GCP_HUMAN_KILLS] + 1);
			gg_mutq_write_combat(victim,is_user_bot(killer)?GCP_BOT_DEATHS:GCP_HUMAN_DEATHS,gg_combat[victim][is_user_bot(killer)?GCP_BOT_DEATHS:GCP_HUMAN_DEATHS] + 1);
		}
	}

	// team kill
	if(is_user_connected(victim) && cs_get_user_team(killer) == cs_get_user_team(victim) && penalty >= 0)
	{
		if(penalty > 0)
		{
			new name[32];
			if(teamplay) get_user_team(killer,name,9);
			else get_user_name(killer,name,31);

			if(warmup <= 0 || !warmupWeapon[0])
			{
				if(score[killer] - penalty < 0)
					gungame_print(0,killer,1,"%L",LANG_PLAYER_C,(teamplay) ? "TK_LEVEL_DOWN_TEAM" : "TK_LEVEL_DOWN",name,(level[killer] > 1) ? level[killer]-1 : level[killer]);
				else
					gungame_print(0,killer,1,"%L",LANG_PLAYER_C,(teamplay) ? "TK_SCORE_DOWN_TEAM" : "TK_SCORE_DOWN",name,penalty);
			}

			change_score(killer,-penalty);
		}

		return HAM_IGNORED;
	}

	new canLevel = 1, scored;

	// already reached max levels this round
	new max_lvl = get_pcvar_num(gg_max_lvl);
	if(!teamplay && !get_pcvar_num(gg_turbo) && max_lvl > 0 && levelsThisRound[killer] >= max_lvl) canLevel = 0;

	new nade = equal(lvlWeapon[killer],HEGRENADE), knife_pro = get_pcvar_num(gg_knife_pro),
	victimIsBot = is_user_bot(victim), knifeLevel = equal(lvlWeapon[killer],KNIFE), bots_knifeable = get_pcvar_num(gg_bots_knifeable);

	// knife_pro:
	//			0 - nothing
	//			1 - killer +1 level, victim -1 level
	//			2 - killer +1 level, victim stays
	//			3 - killer +1 point, victim -1 level

	// was it a melee kill, and does it matter?
	if( !(victimIsBot && !bots_knifeable) && !knifeLevel && knife_pro && equal(wpnName,KNIFE))
	{
		static killerName[32], victimName[32], authid[24], teamName[10];
		get_user_name(killer,killerName,31);
		get_user_name(victim,victimName,31);
		get_user_authid(killer,authid,23);
		get_user_team(killer,teamName,9);

		log_message("^"%s<%i><%s><%s>^" triggered ^"Stole_Level^"",killerName,get_user_userid(killer),authid,teamName);

		new previewKillerLevel = level[killer], previewVictimLevel = level[victim];
		gg_progress_steal[killer]=1; gg_progress_steal[victim]=1;
		new tpGainPoints, tpLosePoints, tpOverride;
		if(teamplay)
		{
			tpGainPoints = (knife_pro == 3) ? 1 : get_level_goal(level[killer],0);
			tpLosePoints = (knife_pro == 2) ? 0 : get_level_goal(level[victim],0);

			if(warmup <= 0 || !warmupWeapon[0]) gungame_print(0,killer,1,"%L",LANG_PLAYER_C,"STOLE_LEVEL_TEAM",killerName,tpLosePoints,victimName,tpGainPoints);

			// allow points awarded on nade or final level if it won't level us
			tpOverride = (score[killer] + tpGainPoints < get_level_goal(level[killer],killer));
		}
		else // solo play
		{
			if(warmup <= 0 || !warmupWeapon[0]) gungame_print(0,killer,1,"%L",LANG_PLAYER_C,"STOLE_LEVEL",killerName,victimName); // not a knife warmup
			if(nade && knife_pro == 3 && score[killer] + 1 < get_level_goal(level[killer],killer)) tpOverride = 1; // if I'm just getting 1 point and it won't level me, it's okay for the nade level
		}

		if(tpOverride || (canLevel && !nade))
		{
			if(tpOverride || level[killer] < weaponNum)
			{
				if(teamplay)
				{
					if(!change_score(killer,tpGainPoints,_,0)) show_required_kills(killer); // don't play sounds
				}
				else
				{
					if(knife_pro == 3)
					{
						if(!change_score(killer,1,_,0)) show_required_kills(killer); // don't play sounds
					}
					else
					{
						change_level(killer,1,_,_,_,0); // don't play sounds
					}
				}
			}
		}

		play_sound_by_cvar(killer,gg_sound_levelsteal); // use this one instead!

		// knife pro 2 = victim doesn't lose a level
		if(knife_pro != 2 && (level[victim] > 1 || teamplay))
		{
			if(teamplay) change_score(victim,-tpLosePoints);
			else change_level(victim,-1);
		}
		if (gg_combat_enabled() && cs_get_user_team(killer) != cs_get_user_team(victim))
		{
			gg_mutq_write_combat(killer,GCP_STOLEN,gg_combat[killer][GCP_STOLEN] + (max(0, level[killer] - previewKillerLevel)));
			gg_mutq_write_combat(victim,GCP_LOST,gg_combat[victim][GCP_LOST] + (max(0, previewVictimLevel - level[victim])));
		}
		gg_progress_steal[killer]=0; gg_progress_steal[victim]=0;
	}

	// otherwise, if he killed with his appropiate weapon, give him a point
	else if( !(victimIsBot && !bots_knifeable && knifeLevel) && canLevel && equal(lvlWeapon[killer],wpnName))
	{
		scored = 1;

		// didn't level off of it
		if(!change_score(killer,1)) show_required_kills(killer);
	}

	// refresh grenades
	if(nade && get_pcvar_num(gg_extra_nades))
	{
		remove_task(TASK_REFRESH_NADE+killer);

		// instant refresh, and refresh_nade makes sure we don't already have a nade
		refresh_nade(TASK_REFRESH_NADE+killer);
	}

	if((!scored || !get_pcvar_num(gg_turbo)) && get_pcvar_num(gg_refill_on_kill))
		refill_ammo(killer,1);

	return HAM_IGNORED;
}

// a player is touching a weaponbox or armoury_entity, possibly disallow
/**
 * Handle the weapon touch HamSandwich hook.
 */
public ham_weapon_touch(weapon,other)
{
	// gungame off and non-player or dead-player
	if(!ggActive || !is_user_alive(other)) return HAM_IGNORED;

	new knife_elite = get_pcvar_num(gg_knife_elite);

	// pickup others enabled, and no conflict with knife elite, stop here
	if(get_pcvar_num(gg_pickup_others) && (!knife_elite || !levelsThisRound[other])) return HAM_IGNORED;

	static model[24];
	pev(weapon,pev_model,model,23);

	// strips off models/w_ and .mdl
	copyc(model,23,model[contain_char(model,'_')+1],'.');

	// weaponbox model is no good, but C4 is okay
	// checks for weaponbox, backpack
	if(model[8] == 'x' || model[0] == 'b') return HAM_IGNORED;

	// now that we allowed C4, check for knife elite again
	if(knife_elite && levelsThisRound[other]) return HAM_SUPERCEDE;

	// weapon is weapon_mp5navy, but model is w_mp5.mdl
	// checks for mp5
	if(model[1] == 'p' && model[2] == '5') model = "mp5navy";

	// check hegrenade exceptions
	// checks for hegrenade
	if(lvlWeapon[other][0] == 'h')
	{
		// checks for glock18, smokegrenade, flashbang
		if((model[6] == '8' && get_pcvar_num(gg_nade_glock))
			|| (model[0] == 's' && model[1] == 'm' && get_pcvar_num(gg_nade_smoke))
			|| (model[0] == 'f' && model[1] == 'l' && get_pcvar_num(gg_nade_flash)))
			return HAM_IGNORED;
	}

	// this is our weapon, don't mess with it
	if(equal(lvlWeapon[other],model)) return HAM_IGNORED;

	return HAM_SUPERCEDE;
}

//**********************************************************************
// COMMAND HOOKS
//**********************************************************************

// turning GunGame on or off

// ============================================================================
// ADMINISTRATIVE AND PLAYER COMMANDS
// ============================================================================

/**
 * Handle the gungame command.
 */
public cmd_gungame(id,level,cid)
{
	// no access, or GunGame ending anyway
	if(!cmd_access(id,level,cid,2) || won)
		return PLUGIN_HANDLED;

	// already working on toggling GunGame
	if(task_exists(TASK_TOGGLE_GUNGAME + TOGGLE_FORCE)
	|| task_exists(TASK_TOGGLE_GUNGAME + TOGGLE_DISABLE)
	|| task_exists(TASK_TOGGLE_GUNGAME + TOGGLE_ENABLE))
	{
		console_print(id,"[GunGame] GunGame is already being turned on or off");
		return PLUGIN_HANDLED;
	}

	new arg[32], oldStatus = ggActive, newStatus;
	read_argv(1,arg,31);

	if(equali(arg,"on") || str_to_num(arg))
		newStatus = 1;

	// no change
	if((!oldStatus && !newStatus) || (oldStatus && newStatus))
	{
		console_print(id,"[GunGame] GunGame is already %s!",(newStatus) ? "on" : "off");
		return PLUGIN_HANDLED;
	}

	restart_round(5);
	set_task_ex(4.8,"toggle_gungame",TASK_TOGGLE_GUNGAME+newStatus);

	if(!newStatus)
	{
		set_pcvar_num(gg_enabled,0);
		ggActive = 0;
	}

	console_print(id,"[GunGame] Turned GunGame %s",(newStatus) ? "on" : "off");

	return PLUGIN_HANDLED;
}

// voting for GunGame
/**
 * Handle the gungame vote command.
 */
public cmd_gungame_vote(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,1))
		return PLUGIN_HANDLED;

	if(autovotes[0] || autovotes[1] || autovotes[2] || task_exists(TASK_AUTOVOTE_RESULT))
	{
		console_print(id,"[GunGame] Could not start vote: another vote is already in progress!");
		return PLUGIN_HANDLED;
	}

	new arg[8];
	read_argv(1,arg,7);

	// override our autovote mode, but default to our autovote setting, then to 1
	autovote_mode = str_to_num(arg);
	//if(autovote_mode < 1 || autovote_mode > 3) autovote_mode = get_pcvar_num(gg_autovote_mode); // won't work with autovote rotation, so forget it for now
	if(autovote_mode < 1 || autovote_mode > 3) autovote_mode = 1;

	console_print(id,"[GunGame] Started a vote to play GunGame (mode %i)",autovote_mode);
	autovote_start();

	return PLUGIN_HANDLED;
}

// setting players levels
/**
 * Handle the gungame level command.
 */
public cmd_gungame_level(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,3))
		return PLUGIN_HANDLED;
	// Admin-driven state transition; invalidate pending archive lease.
	gg_season_mutation_admit(0, "admin_cmd_gungame_level");

	new arg1[32], arg2[8], targets[32], name[32], tnum, i;
	read_argv(1,arg1,31);
	read_argv(2,arg2,7);

	if(equali(arg1,"@T")) arg1 = "@TERRORIST";

	// get player list
	if(equali(arg1,"*") || equali(arg1,"@ALL"))
	{
		get_players_ex(targets,tnum);
		name = "ALL PLAYERS";
	}
	else if(arg1[0] == '@')
	{
		new players[32], team[10], pnum;
		get_players_ex(players,pnum);

		for(i=0;i<pnum;i++)
		{
			get_user_team(players[i],team,9);
			if(equali(team,arg1[1])) targets[tnum++] = players[i];
		}

		formatex(name,31,"ALL %s",arg1[1]);
	}
	else
	{
		targets[tnum++] = cmd_target(id,arg1,2);
		if(!targets[0]) return PLUGIN_HANDLED;

		get_user_name(targets[0],name,31);
	}

	new intval = str_to_num(arg2);

	// relative
	if(arg2[0] == '+' || arg2[0] == '-')
		for(i=0;i<tnum;i++) change_level(targets[i],intval,_,_,1); // always score

	// absolute
	else
		for(i=0;i<tnum;i++) change_level(targets[i],intval-level[targets[i]],_,_,1); // always score

	console_print(id,"[GunGame] Changed %s's level to %s",name,arg2);

	return PLUGIN_HANDLED;
}

// setting players score
/**
 * Handle the gungame score command.
 */
public cmd_gungame_score(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,3))
		return PLUGIN_HANDLED;
	// Admin-driven state transition; invalidate pending archive lease.
	gg_season_mutation_admit(0, "admin_cmd_gungame_score");

	new arg1[32], arg2[8], arg3[8], targets[32], name[32], tnum, i;
	read_argv(1,arg1,31);
	read_argv(2,arg2,7);
	read_argv(3,arg3,7);

	if(equali(arg1,"@T")) arg1 = "@TERRORIST";

	// get player list
	if(equali(arg1,"*") || equali(arg1,"@ALL"))
	{
		get_players_ex(targets,tnum);
		name = "ALL PLAYERS";
	}
	else if(arg1[0] == '@')
	{
		new players[32], team[10], pnum;
		get_players_ex(players,pnum);

		for(i=0;i<pnum;i++)
		{
			get_user_team(players[i],team,9);
			if(equali(team,arg1[1])) targets[tnum++] = players[i];
		}

		formatex(name,31,"ALL %s",arg1[1]);
	}
	else
	{
		targets[tnum++] = cmd_target(id,arg1,2);
		if(!targets[0]) return PLUGIN_HANDLED;

		get_user_name(targets[0],name,31);
	}

	new intval = str_to_num(arg2), dont_refill = str_to_num(arg3);

	// relative
	if(arg2[0] == '+' || arg2[0] == '-')
		for(i=0;i<tnum;i++) change_score(targets[i],intval,!dont_refill,_,_,1); // always score

	// absolute
	else
		for(i=0;i<tnum;i++) change_score(targets[i],intval-score[targets[i]],!dont_refill,_,_,1); // always score

	console_print(id,"[GunGame] Changed %s's score to %s",name,arg2);

	return PLUGIN_HANDLED;
}

// forcing a win
/**
 * Handle the gungame win command.
 */
public cmd_gungame_win(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,1))
		return PLUGIN_HANDLED;
	// Admin-driven state transition; invalidate pending archive lease.
	gg_season_mutation_admit(0, "admin_cmd_gungame_win");

	new arg[32];
	read_argv(1,arg,31);

	// no target given, select best player
	if(!arg[0])
	{
		console_print(id,"[GunGame] Forcing the best player to win...");
		gg_end_reason_requested = GG_END_ADMIN;
		event_intermission();
		return PLUGIN_HANDLED;
	}

	new target = cmd_target(id,arg,2);
	if(!target) return PLUGIN_HANDLED;

	new name[32];
	get_user_name(target,name,31);
	console_print(id,"[GunGame] Forcing %s to win (cheater)...",name);
	gg_end_reason_requested = GG_END_ADMIN;

	// make our target win (oh, we're dirty!)
	win(target,0);
	// Invalid/blocked admin win must not taint the next legitimate victory.
	gg_end_reason_requested = GG_END_NORMAL;

	return PLUGIN_HANDLED;
}

// turn teamplay on or off
/**
 * Handle the gungame teamplay command.
 */
public cmd_gungame_teamplay(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,2))
		return PLUGIN_HANDLED;
	// Admin-driven state transition; invalidate pending archive lease.
	gg_season_mutation_admit(0, "admin_cmd_gungame_teamplay");

	new oldValue = get_pcvar_num(gg_teamplay);

	new arg1[8], arg2[8], arg3[8];
	read_argv(1,arg1,7);
	read_argv(2,arg2,7);
	read_argv(3,arg3,7);

	new teamplay = str_to_num(arg1);
	new Float:killsperlvl = floatstr(arg2);
	new suicideloselvl = str_to_num(arg3);

	if(teamplay != oldValue)
	{
		restart_round(1);

		// rerun configs if teamplay changes, and don't allow toggling of GunGame on/off
		exec_gg_config_file(0,0);
		if(teamplay) exec_gg_config_file(1,0);

		set_pcvar_num(gg_teamplay,teamplay);
		map_start_cvars(1); // keepTeamplay
	}

	//server_cmd("gg_teamplay %i",teamplay);

	new result[128];
	new len = formatex(result,127,"[GunGame] Turned Teamplay Mode %s",(teamplay) ? "on" : "off");

	// important to run these after the config above

	if(killsperlvl > 0.0)
	{
		server_cmd("gg_kills_per_lvl %f",killsperlvl);
		len += formatex(result[len],127-len,", set kills per level to %f",killsperlvl);
	}
	if(arg3[0])
	{
		server_cmd("gg_suicide_penalty %i",suicideloselvl);
		len += formatex(result[len],127-len,", set suicide penalty to %i",suicideloselvl);
	}

	console_print(id,"%s",result);

	return PLUGIN_HANDLED;
}

// restarts GunGame
/**
 * Handle the gungame restart command.
 */
public cmd_gungame_restart(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,1))
		return PLUGIN_HANDLED;
	// Admin-driven state transition; invalidate pending archive lease.
	gg_season_mutation_admit(0, "admin_cmd_gungame_restart");

	new arg[8];
	read_argv(1,arg,7);

	new Float:time = floatstr(arg);
	if(time < 0.2) time = 0.2;

	restart_round(floatround(time,floatround_ceil));
	console_print(id,"[GunGame] Restarting GunGame in %i seconds",floatround(time,floatround_ceil));

	read_argv(2,arg,1);
	if(str_to_num(arg)) set_task_ex(time-0.1,"toggle_gungame",TASK_TOGGLE_GUNGAME+TOGGLE_ENABLE);

	return PLUGIN_HANDLED;
}

// reload weapon order
/**
 * Handle the reloadweapons command.
 */
public cmd_reloadweapons(id,lvl,cid)
{
	if(!cmd_access(id,lvl,cid,1))
		return PLUGIN_HANDLED;

	setup_weapon_order();
	console_print(id,"* Reloaded the weapon order");

	return PLUGIN_HANDLED;
}

// hook say
/**
 * Handle the say command.
 */
public cmd_say(id)
{
	if (get_pcvar_num(gg_combat_preview))
	{
		static previewCommand[32];
		read_argv(1, previewCommand, charsmax(previewCommand));
		if (equali(previewCommand, "/ggcombat") || equali(previewCommand, "/ggstats"))
		{
			gg_combat_show(id);
			return PLUGIN_HANDLED;
		}
	}
	if(!ggActive) return PLUGIN_CONTINUE;

	static message[10];
	read_argv(1,message,9);

	// doesn't begin with !, ignore
	if(message[0] != '!') return PLUGIN_CONTINUE;

	if(equali(message,"!rules") || equali(message,"!help"))
	{
		new num = 1, max_lvl = get_pcvar_num(gg_max_lvl), turbo = get_pcvar_num(gg_turbo);

		console_print(id,"-----------------------------");
		console_print(id,"-----------------------------");
		console_print(id, "*** %L %s - %s - %L ***",
			id, "GUNGAME", GG_VERSION, GG_EDITION, id, "RULES");
		console_print(id,"%L",id,"RULES_CONSOLE_LINE1",num++);
		console_print(id,"%L",id,"RULES_CONSOLE_LINE2",num++);
		if(get_pcvar_num(gg_bomb_defuse_lvl)) console_print(id,"%L",id,"RULES_CONSOLE_LINE3",num++);
		console_print(id,"%L",id,"RULES_CONSOLE_LINE4",num++);
		if(get_pcvar_num(gg_ff_auto)) console_print(id,"%L",id,"RULES_CONSOLE_LINE5",num++);
		if(turbo || !max_lvl) console_print(id,"%L",id,"RULES_CONSOLE_LINE6A",num++);
		else if(max_lvl == 1) console_print(id,"%L",id,"RULES_CONSOLE_LINE6B",num++);
		else if(max_lvl > 1) console_print(id,"%L",id,"RULES_CONSOLE_LINE6C",num++,max_lvl);
		console_print(id,"%L",id,"RULES_CONSOLE_LINE7",num++);
		if(get_pcvar_num(gg_knife_pro)) console_print(id,"%L",id,"RULES_CONSOLE_LINE8",num++);
		if(turbo) console_print(id,"%L",id,"RULES_CONSOLE_LINE9",num++);
		if(get_pcvar_num(gg_knife_elite)) console_print(id,"%L",id,"RULES_CONSOLE_LINE10",num++);
		if(get_pcvar_num(gg_dm) || get_cvar_num("csdm_active")) console_print(id,"%L",id,"RULES_CONSOLE_LINE11",num++);
		if(get_pcvar_num(gg_teamplay)) console_print(id,"%L",id,"RULES_CONSOLE_LINE12",num++);
		console_print(id,"****************************************************************");
		console_print(id,"%L",id,"RULES_CONSOLE_LINE13");
		console_print(id,"%L",id,"RULES_CONSOLE_LINE14");
		console_print(id,"%L",id,"RULES_CONSOLE_LINE15");
		console_print(id,"%L",id,"RULES_CONSOLE_LINE16");
		console_print(id,"%L",id,"RULES_CONSOLE_LINE17");
		console_print(id,"-----------------------------");
		console_print(id,"-----------------------------");

		new len = formatex(menuText,511,"%L^n",id,"RULES_MESSAGE_LINE1");
		len += formatex(menuText[len],511-len,"\d----------\w^n");
		len += formatex(menuText[len],511-len,"%L^n",id,"RULES_MESSAGE_LINE2");
		len += formatex(menuText[len],511-len,"\d----------\w^n");
		len += formatex(menuText[len],511-len,"%L^n",id,"RULES_MESSAGE_LINE3");
		len += formatex(menuText[len],511-len,"\d----------\w^n%L",id,"PRESS_KEY_TO_CONTINUE");

		show_menu(id,1023,menuText);

		return PLUGIN_HANDLED;
	}
	else if(equali(message,"!weapons") || equali(message,"!guns"))
	{
		page[id] = 1;
		//show_weapons_menu(id);
		weapons_menu_handler(id,2); // jump to me

		return PLUGIN_HANDLED;
	}
	else if(equali(message,"!top",4) && !str_count(message,' ')) // !topANYTHING
	{
		if(!sqlInit || !get_pcvar_num(gg_stats_mode))
		{
			client_print(id,print_chat,"%L",id,"NO_WIN_LOGGING");
			return PLUGIN_HANDLED;
		}

		page[id] = 1;

		if(get_pcvar_num(gg_stats_split) && get_pcvar_num(gg_teamplay))
			page[id] *= -1; // use negative page numbers to denote teamplay stats

		show_top10_menu(id);
		//top10_menu_handler(id,2); // jump to me

		return PLUGIN_HANDLED;
	}
	else if(equali(message,"!score") || equali(message,"!scores"))
	{
		page[id] = 1;
		//show_scores_menu(id);
		scores_menu_handler(id,2); // jump to me

		return PLUGIN_HANDLED;
	}
	else if(equali(message,"!level"))
	{
		show_level_menu(id);

		return PLUGIN_HANDLED;
	}
	else if(equali(message,"!restart") || equali(message,"!reset"))
	{
		if(level[id] <= 1)
		{
			client_print(id,print_chat,"%L",id,"STILL_LEVEL_ONE");
			return PLUGIN_HANDLED;
		}

		new len = formatex(menuText,511,"%L^n^n",id,"RESET_QUERY");
		len += formatex(menuText[len],511-len,"1. %L^n",id,"YES");
		len += formatex(menuText[len],511-len,"0. %L",id,"CANCEL");
		show_menu(id,MENU_KEY_1|MENU_KEY_0,menuText,-1,"restart_menu");

		return PLUGIN_HANDLED;
	}

	return PLUGIN_CONTINUE;
}

// joining a team
/**
 * Handle the joinclass command.
 */
public cmd_joinclass(id)
{
	if(!ggActive) return PLUGIN_CONTINUE;

	// allow us to join in on deathmatch
	if(!get_pcvar_num(gg_dm))
	{
		remove_task(TASK_CHECK_DEATHMATCH+id);
		set_task_ex(10.0,"check_deathmatch",TASK_CHECK_DEATHMATCH+id);
		return PLUGIN_CONTINUE;
	}

	if(roundEnded || (bombStatus[3] == BOMB_PLANTED && !get_pcvar_num(gg_dm_spawn_afterplant)))
		return PLUGIN_CONTINUE;

	set_task_ex(5.0,"check_joinclass",TASK_CHECK_JOINCLASS+id);
	return PLUGIN_CONTINUE;
}

// wait a bit after joinclass to see if we should jump in
/**
 * Check joinclass.
 */
public check_joinclass(taskid)
{
	new id = taskid-TASK_CHECK_JOINCLASS;

	if(!is_user_connected(id)) return;

	// already respawning
	if(task_exists(TASK_RESPAWN+id) || is_user_alive(id) || !on_valid_team(id))
		return;

	respawn(TASK_RESPAWN+id);
}

//**********************************************************************
// RESPAWN FUNCTIONS
//**********************************************************************

// get all of our spawns into their arrays

// ============================================================================
// DEATHMATCH SPAWNING AND PROTECTION
// ============================================================================

/**
 * Initialize spawns.
 */
init_spawns()
{
	// grab CSDM file
	new mapName[32], csdmFile[64], lineData[64];
	get_configsdir(cfgDir,31);
	get_mapname(mapName,31);
	formatex(csdmFile,63,"%s/csdm/%s.spawns.cfg",cfgDir,mapName);

	// collect CSDM spawns
	if(file_exists(csdmFile))
	{
		new csdmData[10][6];

		new file = fopen(csdmFile,"rt");
		while(file && !feof(file))
		{
			fgets(file,lineData,63);

			// invalid spawn
			if(!lineData[0] || str_count(lineData,' ') < 2)
				continue;

			// BREAK IT UP!
			parse(lineData,csdmData[0],5,csdmData[1],5,csdmData[2],5,csdmData[3],5,csdmData[4],5,csdmData[5],5,csdmData[6],5,csdmData[7],5,csdmData[8],5,csdmData[9],5);

			// origin
			spawns[spawnCount][0] = floatstr(csdmData[0]);
			spawns[spawnCount][1] = floatstr(csdmData[1]);
			spawns[spawnCount][2] = floatstr(csdmData[2]);

			// angles
			spawns[spawnCount][3] = floatstr(csdmData[3]);
			spawns[spawnCount][4] = floatstr(csdmData[4]);
			spawns[spawnCount][5] = floatstr(csdmData[5]);

			// team, csdmData[6], unused

			// vangles
			spawns[spawnCount][6] = floatstr(csdmData[7]);
			spawns[spawnCount][7] = floatstr(csdmData[8]);
			spawns[spawnCount][8] = floatstr(csdmData[9]);

			spawnCount++;
			csdmSpawnCount++;
			if(spawnCount >= MAX_SPAWNS) break;
		}
		if(file) fclose(file);
	}

	// collect regular, boring spawns
	else
	{
		collect_spawns("info_player_deathmatch");
		collect_spawns("info_player_start");
	}
}

// collect boring spawns into our spawn data
/**
 * Collect spawns.
 */
collect_spawns(classname[])
{
	new ent = maxPlayers, Float:spawnData[3];
	while((ent = fm_find_ent_by_class(ent,classname)))
	{
		// origin
		pev(ent,pev_origin,spawnData);
		spawns[spawnCount][0] = spawnData[0];
		spawns[spawnCount][1] = spawnData[1];
		spawns[spawnCount][2] = spawnData[2];

		// angles
		pev(ent,pev_angles,spawnData);
		spawns[spawnCount][3] = spawnData[0];
		spawns[spawnCount][4] = spawnData[1];
		spawns[spawnCount][5] = spawnData[2];

		// vangles
		spawns[spawnCount][6] = spawnData[0];
		spawns[spawnCount][7] = spawnData[1];
		spawns[spawnCount][8] = spawnData[2];

		spawnCount++;
		if(spawnCount >= MAX_SPAWNS) break;
	}
}

// bring someone back to life
/**
 * Handle begin respawn processing.
 */
public begin_respawn(id)
{
	if(!ggActive || !get_pcvar_num(gg_dm) || !is_user_connected(id))
		return;

	// now on spectator
	if(!on_valid_team(id)) return;

	// alive, and not in the broken sort of way
	if(is_user_alive(id) && !pev(id,pev_iuser1))
		return;

	// round is over, or bomb is planted
	if(roundEnded || (bombStatus[3] == BOMB_PLANTED && !get_pcvar_num(gg_dm_spawn_afterplant)))
		return;

	new Float:delay = get_pcvar_float(gg_dm_spawn_delay);
	if(delay < 0.1) delay = 0.1;

	new dm_countdown = get_pcvar_num(gg_dm_countdown);

	if((dm_countdown & 1) || (dm_countdown & 2))
	{
		respawn_timeleft[id] = floatround(delay);
		remove_task(TASK_RESPAWN_COUNTDOWN+id);
		respawn_countdown(TASK_RESPAWN_COUNTDOWN+id);
	}

	remove_task(TASK_RESPAWN+id);
	set_task_ex(delay,"respawn",TASK_RESPAWN+id);
}

// show the respawn countdown to a player
/**
 * Handle respawn countdown processing.
 */
public respawn_countdown(taskid)
{
	new id = taskid-TASK_RESPAWN_COUNTDOWN;
	if(id < 1 || id > maxPlayers) return;
	if(won || roundEnded || !ggActive) { respawn_timeleft[id] = 0; return; }
	if(!is_user_connected(id) || is_user_alive(id))
	{
		respawn_timeleft[id] = 0;
		return;
	}

	new dm_countdown = get_pcvar_num(gg_dm_countdown);

	if(dm_countdown & 1)
		client_print(id,print_center,"%L",id,"RESPAWN_COUNTDOWN",respawn_timeleft[id]);

	if(dm_countdown & 2)
	{
		set_hudmessage(255,255,255,-1.0,0.75,0,6.0,1.0,0.1,0.5);
		ShowSyncHudMsg(id,hudSyncCountdown,"%L",id,"RESPAWN_COUNTDOWN",respawn_timeleft[id]);
	}

	if(--respawn_timeleft[id] >= 1) set_task_ex(1.0,"respawn_countdown",TASK_RESPAWN_COUNTDOWN+id);
}

// REALLY bring someone back to life
/**
 * Handle respawn processing.
 */
public respawn(taskid)
{
	new id = taskid-TASK_RESPAWN;
	if(id < 1 || id > maxPlayers) return;
	if(!is_user_connected(id) || !ggActive) return;

	// round is over, or bomb is planted
	if(roundEnded || (bombStatus[3] == BOMB_PLANTED && !get_pcvar_num(gg_dm_spawn_afterplant)))
		return;

	// now on spectator
	if(!on_valid_team(id)) return;

	// clear countdown
	new dm_countdown = get_pcvar_num(gg_dm_countdown);
	if(dm_countdown & 1) client_print(id,print_center," ");
	if(dm_countdown & 2) ClearSyncHud(id,hudSyncCountdown);

	// alive, and not in the broken sort of way
	if(is_user_alive(id)) return;

	static model[22];

	// remove his dropped weapons from before
	new ent = maxPlayers;
	while((ent = fm_find_ent_by_class(ent,"weaponbox")))
	{
		pev(ent,pev_model,model,21);

		// don't remove the bomb!! (thanks ToT | V!PER)
		if(equal(model,"models/w_c4.mdl",15) || equal(model,"models/w_backpack.mdl"))
			continue;

		// this is mine
		if(pev(ent,pev_owner) == id) dllfunc(DLLFunc_Think,ent);
	}

	new spawn_random = get_pcvar_num(gg_dm_spawn_random);
	if(spawn_random) spawnSounds[id] = 0;

	ExecuteHamB(Ham_CS_RoundRespawn,id); // note the B

	if(spawn_random)
	{
		do_random_spawn(id,spawn_random);
		spawnSounds[id] = 1;

		// to be fair, play a spawn noise at new location
		engfunc(EngFunc_EmitSound,id,CHAN_ITEM,"items/gunpickup2.wav",VOL_NORM,ATTN_NORM,0,PITCH_NORM);
	}

	new Float:time = get_pcvar_float(gg_dm_sp_time);
	new mode = get_pcvar_num(gg_dm_sp_mode);

	// spawn protection
	if(time > 0.0 && mode)
	{
		spawnProtected[id] = 1;
		if(mode == 2)
		{
			fm_set_user_godmode(id,1);
			fm_set_rendering(id,kRenderFxGlowShell,200,200,100,kRenderNormal,8); // goldenish
		}
		else fm_set_rendering(id,kRenderFxGlowShell,100,100,100,kRenderNormal,8); // gray/white

		set_task_ex(time,"remove_spawn_protection",TASK_REMOVE_PROTECTION+id);
	}
}

// place a user at a random spawn
/**
 * Handle do random spawn processing.
 */
do_random_spawn(id,spawn_random)
{
	// not even alive, don't bother
	if(!is_user_alive(id)) return;

	// no spawns???
	if(spawnCount <= 0) return;

	// no CSDM spawns, mode 2
	if(spawn_random == 2 && !csdmSpawnCount)
		return;

	static Float:vecHolder[3];
	new sp_index = random_num(0,spawnCount-1);

	// get origin for comparisons
	vecHolder[0] = spawns[sp_index][0];
	vecHolder[1] = spawns[sp_index][1];
	vecHolder[2] = spawns[sp_index][2];

	// this one is taken
	if(!is_hull_vacant(vecHolder,HULL_HUMAN) && spawnCount > 1)
	{
		// attempt to pick another random one up to three times
		new i;
		for(i=0;i<3;i++)
		{
			sp_index = random_num(0,spawnCount-1);

			vecHolder[0] = spawns[sp_index][0];
			vecHolder[1] = spawns[sp_index][1];
			vecHolder[2] = spawns[sp_index][2];

			if(is_hull_vacant(vecHolder,HULL_HUMAN)) break;
		}

		// we made it through the entire loop, no free spaces
		if(i == 3)
		{
			// just find the first available
			for(i=sp_index+1;i!=sp_index;i++)
			{
				// start over when we reach the end
				if(i >= spawnCount) i = 0;

				vecHolder[0] = spawns[i][0];
				vecHolder[1] = spawns[i][1];
				vecHolder[2] = spawns[i][2];

				// free space! office space!
				if(is_hull_vacant(vecHolder,HULL_HUMAN))
				{
					sp_index = i;
					break;
				}
			}
		}
	}

	// origin
	vecHolder[0] = spawns[sp_index][0];
	vecHolder[1] = spawns[sp_index][1];
	vecHolder[2] = spawns[sp_index][2];
	engfunc(EngFunc_SetOrigin,id,vecHolder);

	// angles
	vecHolder[0] = spawns[sp_index][3];
	vecHolder[1] = spawns[sp_index][4];
	vecHolder[2] = spawns[sp_index][5];
	set_pev(id,pev_angles,vecHolder);

	// vangles
	vecHolder[0] = spawns[sp_index][6];
	vecHolder[1] = spawns[sp_index][7];
	vecHolder[2] = spawns[sp_index][8];
	set_pev(id,pev_v_angle,vecHolder);

	set_pev(id,pev_fixangle,1);
}

// get rid of the spawn protection effects
/**
 * Remove spawn protection.
 */
public remove_spawn_protection(taskid)
{
	new id = taskid-TASK_REMOVE_PROTECTION;
	spawnProtected[id] = 0;

	if(!is_user_connected(id)) return;

	if(get_pcvar_num(gg_dm_sp_mode) == 2) fm_set_user_godmode(id,0);
	fm_set_rendering(id); // reset back to normal
}

// keep checking if a player needs to rejoin
/**
 * Check deathmatch.
 */
public check_deathmatch(taskid)
{
	new id = taskid-TASK_CHECK_DEATHMATCH;

	// Never respawn a player after a match has been decided.
	// Guard the slot before accessing player natives.
	if(id < 1 || id > maxPlayers || won) return;

	// left the game, or gungame is now disabled
	if(!is_user_connected(id) || !ggActive) return;

	// now on spectator, or spawned already
	if(!on_valid_team(id) || is_user_alive(id)) return;

	// DM still not enabled, keep waiting (or: we are still on choose-a-class screen)
	if(!get_pcvar_num(gg_dm) || !pev(id,pev_iuser1))
	{
		set_task_ex(10.0,"check_deathmatch",taskid);
		return;
	}

	// DM is enabled, respawn
	respawn(TASK_RESPAWN+id);
}

// what do you think??
/**
 * Handle randomly place everyone processing.
 */
public randomly_place_everyone()
{
	// count number of legitimate players
	new player, validNum;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && on_valid_team(player))
			validNum++;
	}

	// not enough CSDM spawns for everyone
	if(validNum > csdmSpawnCount)
		return;

	// now randomly place them
	for(player=1;player<=maxPlayers;player++)
	{
		// not spectator or unassigned
		if(is_user_connected(player) && on_valid_team(player))
			do_random_spawn(player,2);
	}
}

//**********************************************************************
// MENU FUNCTIONS
//**********************************************************************

// handle the welcome menu

// ============================================================================
// MENUS AND RANKING PRESENTATION
// ============================================================================

/**
 * Handle input for the welcome menu menu.
 */
public welcome_menu_handler(id,key)
{
	// just save welcomed status and let menu close
	welcomed[id] = 1;
	return PLUGIN_HANDLED;
}

// this menu does nothing but display stuff
/**
 * Handle input for the level menu menu.
 */
public level_menu_handler(id,key)
{
	return PLUGIN_HANDLED;
}

// handle the reset level menu
/**
 * Handle input for the restart menu menu.
 */
public restart_menu_handler(id,key)
{
	if(get_pcvar_num(gg_teamplay))
	{
		client_print(id,print_chat,"%L",id,"RESET_NOT_ALLOWED");
		return PLUGIN_HANDLED;
	}

	if(level[id] <= 1)
	{
		client_print(id,print_chat,"%L",id,"STILL_LEVEL_ONE");
		return PLUGIN_HANDLED;
	}

	// 1. Yes
	if(key == 0)
	{
		new name[32];
		get_user_name(id,name,31);

		change_level(id,-(level[id]-1),_,_,1); // back to level 1 -- always score
		gungame_print(0,id,1,"%L",LANG_PLAYER_C,"PLAYER_RESET",name);
	}

	return PLUGIN_HANDLED;
}

// show the level display
/**
 * Display level menu.
 */
show_level_menu(id)
{
	if (gg_backend == 0)
	{
		recheck_stats_sorting();
	}

	new goal, tied, leaderNum, leaderList[128], name[32];

	new leaderLevel, numLeaders, leader, runnerUp, len;
	new teamplay = get_pcvar_num(gg_teamplay), team;

	if(teamplay) leader = teamplay_get_lead_team(leaderLevel,numLeaders,runnerUp);
	else leader = get_leader(leaderLevel,numLeaders,runnerUp);

	if(numLeaders > 1) tied = 1;

	if(teamplay)
	{
		team = _:cs_get_user_team(id);

		if(numLeaders == 1)
		{
			new team1[10];
			get_team_name(CsTeams:leader,team1,9);
			len += formatex(leaderList[len],127-len,"%s %L",team1,id,"TEAM");
		}
		else
		{
			new team1[10], team2[10];
			get_team_name(CS_TEAM_T,team1,9);
			get_team_name(CS_TEAM_CT,team2,9);
			len += formatex(leaderList[len],127-len,"%s %L, %s %L",team1,id,"TEAM",team2,id,"TEAM");
		}
	}
	else
	{
		new players[32], num, i, player;
		get_players_ex(players,num);

		// check for multiple leaders
		for(i=0;i<num;i++)
		{
			player = players[i];

			if(level[player] == leaderLevel)
			{
				if(++leaderNum == 5)
				{
					len += formatex(leaderList[len],127-len,", ...");
					break;
				}

				if(leaderList[0]) len += formatex(leaderList[len],127-len,", ");
				get_user_name(player,name,31);
				len += formatex(leaderList[len],127-len,"%s",name);
			}
		}
	}

	goal = get_level_goal(level[id],id);

	new displayWeapon[16];
	if(level[id]) copy(displayWeapon,15,lvlWeapon[id]);
	else formatex(displayWeapon,15,"%L",id,"NONE");

	len = formatex(menuText,511,"%L %i (%s)^n",id,(teamplay) ? "ON_LEVEL_TEAM" : "ON_LEVEL",level[id],displayWeapon);
	len += formatex(menuText[len],511-len,"%L^n",id,(teamplay) ? "LEVEL_MESSAGE_LINE1B" : "LEVEL_MESSAGE_LINE1A",score[id],goal);

	// winning
	if(!tied && ((teamplay && leader == team) || (!teamplay && leader == id)))
	{
		if(teamplay) len += formatex(menuText[len],511-len,"%L^n",id,"PROGRESS_DISPLAY_TEAM1",teamLevel[leader]-teamLevel[runnerUp]);
		else len += formatex(menuText[len],511-len,"%L^n",id,"PROGRESS_DISPLAY1",level[id]-level[runnerUp]);
	}

	// tied
	else if(tied)
	{
		if(teamplay) len += formatex(menuText[len],511-len,"%L^n",id,"PROGRESS_DISPLAY_TEAM2");
		else len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE2B");
	}

	// losing
	else
	{
		if(teamplay) len += formatex(menuText[len],511-len,"%L^n",id,"PROGRESS_DISPLAY_TEAM3",teamLevel[leader]-teamLevel[runnerUp]);
		else len += formatex(menuText[len],511-len,"%L^n",id,"PROGRESS_DISPLAY4",leaderLevel-level[id]);
	}

	len += formatex(menuText[len],511-len,"\d----------\w^n");

	new authid[32];
	get_gg_authid(id,authid,31);

	new stats_mode = get_pcvar_num(gg_stats_mode);

	if(sqlInit && stats_mode && (gg_backend != 1 || gg_sql_menu_cache(id,authid)))
	{
		new stats_split = get_pcvar_num(gg_stats_split);

		// decide which sentences we should be using based on current split/teamplay settings
		new keyLINE3A[25], keyLINE3B[25], keyLINE4[24]; // should I rename these? nah, too long
		if(stats_split)
		{
			keyLINE3A = "LEVEL_MESSAGE_LINE3A_REG";
			keyLINE3B = "LEVEL_MESSAGE_LINE3B_REG";
			keyLINE4  = "LEVEL_MESSAGE_LINE4_REG";
		}
		else
		{
			keyLINE3A = "LEVEL_MESSAGE_LINE3A";
			keyLINE3B = "LEVEL_MESSAGE_LINE3B";
			keyLINE4  = "LEVEL_MESSAGE_LINE4";
		}

		if(gg_backend == 0) stats_get_data(authid,playerStats[id],id);

		if(statsPosition[id][0] > 0) // show rank
		{
			new statsSuffix[3];
			get_number_suffix(statsPosition[id][0],statsSuffix,2);

			if(stats_mode == 1) len += formatex(menuText[len],511-len,"%L (%i%s)^n",id,keyLINE3A,playerStats[id][sdWins][0],statsPosition[id][0],statsSuffix);
			else len += formatex(menuText[len],511-len,"%L (%i%s)^n",id,keyLINE3B,playerStats[id][sdPoints][0],playerStats[id][sdWins][0],statsPosition[id][0],statsSuffix);
		}
		else // don't show rank
		{
			if(stats_mode == 1) len += formatex(menuText[len],511-len,"%L^n",id,keyLINE3A,playerStats[id][sdWins][0]);
			else len += formatex(menuText[len],511-len,"%L^n",id,keyLINE3B,playerStats[id][sdPoints][0],playerStats[id][sdWins][0]);
		}

		len += formatex(menuText[len],511-len,"%L^n",id,keyLINE4,playerStats[id][sdStreak][0]);

		// now show teamplay if we can/should
		if(stats_split)
		{
			if(statsPosition[id][1] > 0) // show rank
			{
				new statsSuffix[3];
				get_number_suffix(statsPosition[id][1],statsSuffix,2);

				if(stats_mode == 1) len += formatex(menuText[len],511-len,"%L (%i%s)^n",id,"LEVEL_MESSAGE_LINE3A_TP",playerStats[id][sdWins][1],statsPosition[id][1],statsSuffix);
				else len += formatex(menuText[len],511-len,"%L (%i%s)^n",id,"LEVEL_MESSAGE_LINE3B_TP",playerStats[id][sdPoints][1],playerStats[id][sdWins][1],statsPosition[id][1],statsSuffix);
			}
			else // don't show rank
			{
				if(stats_mode == 1) len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE3A_TP",playerStats[id][sdWins][1]);
				else len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE3B_TP",playerStats[id][sdPoints][1],playerStats[id][sdWins][1]);
			}

			len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE4_TP",playerStats[id][sdStreak][1]);
		}

		len += formatex(menuText[len],511-len,"\d----------\w^n");
	}

	if(leaderNum > 1) len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE5A",leaderList);
	else len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE5B",leaderList);

	if(teamplay)
	{
		if(teamLevel[leader]) copy(displayWeapon,15,teamLvlWeapon[leader]);
		else formatex(displayWeapon,15,"%L",id,"NONE");
	}
	else
	{
		if(level[leader]) copy(displayWeapon,15,lvlWeapon[leader]);
		else formatex(displayWeapon,15,"%L",id,"NONE");
	}

	len += formatex(menuText[len],511-len,"%L^n",id,"LEVEL_MESSAGE_LINE6",leaderLevel,displayWeapon);
	len += formatex(menuText[len],511-len,"\d----------\w^n");

	len += formatex(menuText[len],511-len,"%L",id,"PRESS_KEY_TO_CONTINUE");

	show_menu(id,1023,menuText,-1,"level_menu");
}

// show the top10 list menu
/**
 * Display top10 menu.
 */
show_top10_menu(id)
{
	if (!sqlInit) return;
	if (gg_backend == 1) show_top10_menu_sql(id);
	else if (gg_backend == 0) show_top10_menu_file(id);
}

/**
 * Display top10 menu SQL.
 */
show_top10_menu_sql(id)
{
	gg_top_generation[id]++;
	if(!is_user_connected(id) || tuple == Empty_Handle) return;
	new pppString[74], len = get_pcvar_string(gg_top10_ppp,pppString,63);
	if(pppString[0] && !isdigit(pppString[0]))
	{
		new header[32], lang[3];
		formatex(header,31,"%L %L",id,"GUNGAME",id,"STATS");
		gg_get_effective_language(id,lang);
		formatex(pppString[len],73-len,"?i=%i&l=%s",id,lang);
		show_motd(id,pppString,header);
		return;
	}
	new si = (page[id] < 0), stats_mode = get_pcvar_num(gg_stats_mode);
	new winsColumn[8], pointsColumn[10], statement[1024];
	copy(winsColumn,charsmax(winsColumn),si ? "wins_tp" : "wins");
	copy(pointsColumn,charsmax(pointsColumn),si ? "points_tp" : "points");
	if(stats_mode == 2)
		formatex(statement,charsmax(statement),"SELECT COUNT(*) FROM `%s` WHERE serverip='%s' AND (%s > 0 OR %s > 0);",sqlTable,serverip,winsColumn,pointsColumn);
	else
		formatex(statement,charsmax(statement),"SELECT COUNT(*) FROM `%s` WHERE serverip='%s' AND %s > 0;",sqlTable,serverip,winsColumn);
	gg_top_send(id,0,statement);
}

/**
 * Submit top.
 */
stock gg_top_send(id,stage,const statement[])
{
	if(!is_user_connected(id) || tuple == Empty_Handle) return;
	new payload[6];
	payload[0] = id;
	payload[1] = get_user_userid(id);
	payload[2] = gg_top_generation[id];
	payload[3] = page[id];
	payload[4] = get_pcvar_num(gg_stats_mode);
	payload[5] = stage;
	if(gg_debug_active(gg_debug_ranking,3)) gg_log("ranking","[GG-SQL-DEBUG] top10 request slot=%i userid=%i generation=%i stage=%i page=%i",id,payload[1],payload[2],stage,payload[3]);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb20",statement,payload,sizeof payload);
}

/**
 * Process an asynchronous ranking menu query response.
 */
public gg_top_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(size != 6) return;
	new id = data[0], stage = data[5];
	if(gg_debug_active(gg_debug_ranking,3)) gg_log("ranking","[GG-SQL-DEBUG] top10 callback slot=%i userid=%i generation=%i stage=%i state=%i queue=%.3f",id,data[1],data[2],stage,failstate,queuetime);
	if(id < 1 || id > 32 || !is_user_connected(id) || get_user_userid(id) != data[1]) return;
	if(gg_top_generation[id] != data[2] || page[id] != data[3] || get_pcvar_num(gg_stats_mode) != data[4] || !sqlInit || gg_backend != 1) return;
	if(failstate != 0)
	{
		gg_sql_handle_connection_error(failstate,errnum);
		gg_log("error","Threaded top10 query failed (stage %i, state %i, error #%i): %s",stage,failstate,errnum,error);
		return;
	}
	new si = (page[id] < 0), statement[1024];
	if(stage == 0)
	{
		gg_top_rows[id] = SQL_NumResults(result) ? SQL_ReadResult(result,0) : 0;
		gg_top_streak[id] = 0;
		gg_top_champ_name[id][0] = 0;
		gg_top_champ_auth[id][0] = 0;
		new ppp = get_pcvar_num(gg_top10_ppp);
		if(ppp < 1) return;
		gg_top_pages[id] = floatround(float(gg_top_rows[id]+1) / float(ppp),floatround_ceil);
		if(gg_top_pages[id] < 1) gg_top_pages[id] = 1;
		if(abs(page[id]) > gg_top_pages[id]) page[id] = (page[id] < 0) ? -gg_top_pages[id] : gg_top_pages[id];
		if(abs(page[id]) == 1)
		{
			formatex(statement,charsmax(statement),"SELECT authid,streak,name FROM `%s` WHERE type='%iR' AND serverip='%s' LIMIT 1;",sqlStreakTable,si,serverip);
			gg_top_send(id,1,statement);
		}
		else gg_top_prepare_page(id);
	}
	else if(stage == 1)
	{
		if(SQL_NumResults(result))
		{
			SQL_ReadResult(result,0,gg_top_champ_auth[id],31);
			gg_top_streak[id] = SQL_ReadResult(result,1);
			SQL_ReadResult(result,2,gg_top_champ_name[id],31);
		}
		gg_top_prepare_page(id);
	}
	else if(stage == 2) gg_top_render_page(id,result);
	else if(stage == 3)
	{
		new authid[32], rowAuthid[32], position = statsPosition[id][si], found;
		get_gg_authid(id,authid,31);
		while(SQL_NumResults(result)>0 && SQL_MoreResults(result))
		{
			SQL_ReadResult(result,0,rowAuthid,31);
			if(equal(authid,rowAuthid)) { found = 1; break; }
			position++;
			SQL_NextRow(result);
		}
		if(!found) { if(gg_debug_active(gg_debug_ranking,2)) gg_log("ranking","[GG-SQL-DEBUG] top10 jump identity not found slot=%i",id); return; }
		new ppp = get_pcvar_num(gg_top10_ppp);
		if(ppp < 1) return;
		page[id] = floatround(float(position) / float(ppp),floatround_floor) + 1;
		if(si) page[id] *= -1;
		show_top10_menu_sql(id);
	}
}

/**
 * Prepare top page.
 */
stock gg_top_prepare_page(id)
{
	new ppp = get_pcvar_num(gg_top10_ppp);
	if(ppp < 1) return;
	if(!gg_top_rows[id]) { gg_top_render_page(id,Empty_Handle); return; }
	new si = (page[id] < 0), stats_mode = get_pcvar_num(gg_stats_mode);
	new winsColumn[8], pointsColumn[10], streakColumn[10], statement[2048];
	copy(winsColumn,charsmax(winsColumn),si ? "wins_tp" : "wins");
	copy(pointsColumn,charsmax(pointsColumn),si ? "points_tp" : "points");
	copy(streakColumn,charsmax(streakColumn),si ? "streak_tp" : "streak");
	new start = ppp * (abs(page[id])-1), count = ppp;
	if(abs(page[id]) == 1) count--;
	else start--;
	if(stats_mode == 2)
		formatex(statement,charsmax(statement),"SELECT authid,name,%s,%s,%s,(SELECT COUNT(*)+1 FROM `%s` y WHERE y.%s > x.%s AND serverip='%s' AND (y.%s > 0 OR y.%s > 0) LIMIT 1) AS ranking FROM `%s` x WHERE x.serverip='%s' AND (x.%s > 0 OR x.%s > 0) ORDER BY %s DESC, %s DESC LIMIT %i, %i;",winsColumn,pointsColumn,streakColumn,sqlTable,pointsColumn,pointsColumn,serverip,winsColumn,pointsColumn,sqlTable,serverip,winsColumn,pointsColumn,pointsColumn,winsColumn,start,count);
	else
		formatex(statement,charsmax(statement),"SELECT authid,name,%s,%s,%s,(SELECT COUNT(*)+1 FROM `%s` y WHERE y.%s > x.%s AND serverip='%s' AND y.%s > 0 LIMIT 1) AS ranking FROM `%s` x WHERE x.serverip='%s' AND x.%s > 0 ORDER BY %s DESC LIMIT %i, %i;",winsColumn,pointsColumn,streakColumn,sqlTable,winsColumn,winsColumn,serverip,winsColumn,sqlTable,serverip,winsColumn,winsColumn,start,count);
	gg_top_send(id,2,statement);
}

/**
 * Render top page.
 */
stock gg_top_render_page(id,Handle:result)
{
	new ppp = get_pcvar_num(gg_top10_ppp);
	if(ppp < 1) return;
	new absPage = abs(page[id]), stats_split = get_pcvar_num(gg_stats_split), si = (page[id] < 0);
	new playersPerPage = ppp, stats_mode = get_pcvar_num(gg_stats_mode);
	new numRows = gg_top_rows[id], pageTotal = gg_top_pages[id];
	new totalPlayers = playersPerPage * pageTotal;
	new len;
	if(stats_split) len = formatex(menuText,511,"\y%L %L (%i/%i)^n",id,"GUNGAME",id,(page[id] < 0) ? "STATS_TEAMPLAY" : "STATS_REGULAR",absPage,pageTotal);
	else len = formatex(menuText,511,"\y%L %L (%i/%i)^n",id,"GUNGAME",id,"STATS",absPage,pageTotal);

	new start = (playersPerPage * (absPage-1));

	// show the top streak for the first page
	new topStreak = gg_top_streak[id], champName[32], champAuthid[32];
	copy(champName,31,gg_top_champ_name[id]);
	copy(champAuthid,31,gg_top_champ_auth[id]);
	if(absPage == 1 && !champName[0]) formatex(champName,31,"%L",id,"NO_ONE");

	//len += formatex(menuText[len],511-len,"\d-----------\w^n");

	new authid[32];
	get_gg_authid(id,authid,31);	

	gg_top_render_rows(id,result,numRows,absPage,pageTotal,totalPlayers,playersPerPage,stats_mode,si,start,len,champName,champAuthid,topStreak,authid);
}
/**
 * Render top rows.
 */
stock gg_top_render_rows(id,Handle:query,numRows,absPage,pageTotal,totalPlayers,playersPerPage,stats_mode,si,start,len,champName[],champAuthid[],topStreak,authid[])
{
	new stats_split = get_pcvar_num(gg_stats_split);
	new ranking, moreResults, lastRanking = start;
	if(numRows) moreResults = SQL_MoreResults(query);

	for(new i=start;i<start+playersPerPage;i++)
	{
		if(i >= totalPlayers) break;

		// use the first slot to display the record streak
		if(i == 0)
		{
			len += formatex(menuText[len],511-len,"%s%L^n",(equal(authid,champAuthid)) ? "\r" : "\w",id,"RECORD_STREAK",champName,topStreak);
			continue;
		}

		// all out of rows
		if(!moreResults)
		{
			lastRanking++;
			len += formatex(menuText[len],511-len,"\w#%i \d%L^n",lastRanking,id,"NONE");
			continue;
		}

		SQL_ReadResult(query,0,sfStatsStruct[sdAuthid],31);
		SQL_ReadResult(query,1,sfStatsStruct[sdName],31);
		sfStatsStruct[sdWins][si] = SQL_ReadResult(query,2);
		sfStatsStruct[sdPoints][si] = SQL_ReadResult(query,3);
		sfStatsStruct[sdStreak][si] = SQL_ReadResult(query,4);
		ranking = SQL_ReadResult(query,5);

		if(stats_mode == 1)
		{
			if(sfStatsStruct[sdStreak][si] > 1) len += formatex(menuText[len],511-len,"%s#%i %s (%i %L, %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",ranking,sfStatsStruct[sdName],sfStatsStruct[sdWins][si],id,"WINS",id,"IN_A_ROW",sfStatsStruct[sdStreak][si]);
			else len += formatex(menuText[len],511-len,"%s#%i %s (%i %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",ranking,sfStatsStruct[sdName],sfStatsStruct[sdWins][si],id,"WINS");
		}
		else
		{
			if(sfStatsStruct[sdStreak][si] > 1) len += formatex(menuText[len],511-len,"%s#%i %s (%i %L, %i %L, %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",ranking,sfStatsStruct[sdName],sfStatsStruct[sdPoints][si],id,"POINTS",sfStatsStruct[sdWins][si],id,"WINS",id,"IN_A_ROW",sfStatsStruct[sdStreak][si]);
			else len += formatex(menuText[len],511-len,"%s#%i %s (%i %L, %i %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",ranking,sfStatsStruct[sdName],sfStatsStruct[sdPoints][si],id,"POINTS",sfStatsStruct[sdWins][si],id,"WINS");
		}

		SQL_NextRow(query);
		moreResults = SQL_MoreResults(query);

		lastRanking = ranking;
	}



	len += formatex(menuText[len],511-len,"\d-----------\w^n");

	new keys = MENU_KEY_0;

	if(absPage > 1)
	{
		len += formatex(menuText[len],511-len,"1. %L^n",id,"PREVIOUS");
		keys |= MENU_KEY_1;
	}
	if(absPage < pageTotal)
	{
		len += formatex(menuText[len],511-len,"2. %L^n",id,"NEXT");
		keys |= MENU_KEY_2;
	}
	if(statsPosition[id][si] > 0)
	{
		len += formatex(menuText[len],511-len,"3. %L^n",id,"JUMP_TO_ME");
		keys |= MENU_KEY_3;
	}
	if(stats_split)
	{
		len += formatex(menuText[len],511-len,"4. %L^n",id,(page[id] < 0) ? "STATS_REGULAR" : "STATS_TEAMPLAY");
		keys |= MENU_KEY_4;
	}
	len += formatex(menuText[len],511-len,"0. %L",id,"CLOSE");

	show_menu(id,keys,menuText,-1,"top10_menu");
}

/**
 * Display top10 menu file.
 */
show_top10_menu_file(id)
{
	new pppString[74], len = get_pcvar_string(gg_top10_ppp,pppString,63);

	// URL specified
	if(pppString[0] && !isdigit(pppString[0]))
	{
		new header[32], lang[3];
		formatex(header,31,"%L %L",id,"GUNGAME",id,"STATS");
		gg_get_effective_language(id,lang);

		formatex(pppString[len],73-len,"?i=%i&l=%s",id,lang);
		show_motd(id,pppString,header);

		return;
	}

	recheck_stats_sorting();

	new absPage = abs(page[id]), stats_split = get_pcvar_num(gg_stats_split), si = (page[id] < 0);

	new playersPerPage = str_to_num(pppString), stats_mode = get_pcvar_num(gg_stats_mode);
	//if(stats_split == 2) playersPerPage = 7;

	new totalPlayers = playersPerPage * floatround(float(statsSize[si]+1) / float(playersPerPage),floatround_ceil); // +1 for streak display

	new pageTotal = floatround(float(totalPlayers) / float(playersPerPage),floatround_ceil);

	if(pageTotal < 1) pageTotal = 1;
	if(totalPlayers < playersPerPage) totalPlayers = playersPerPage;

	if(absPage > pageTotal)
	{
		new negative = (page[id] < 0);
		page[id] = absPage = pageTotal;
		if(negative) page[id] *= -1;
	}

	if(stats_split) len = formatex(menuText,511,"\y%L %L (%i/%i)^n",id,"GUNGAME",id,(page[id] < 0) ? "STATS_TEAMPLAY" : "STATS_REGULAR",absPage,pageTotal);
	else len = formatex(menuText,511,"\y%L %L (%i/%i)^n",id,"GUNGAME",id,"STATS",absPage,pageTotal);

	new start = (playersPerPage * (absPage-1)), i;

	// show the top streak for the first page
	new topStreak, champName[32], champAuthid[32];
	if(absPage == 1)
	{
		new sfStreak[4], stats_streak_file[256];
		copy(stats_streak_file,charsmax(stats_streak_file),gg_streak_path);

		if(file_exists(stats_streak_file))
		{
			new file = fopen(stats_streak_file,"rt");
			while(file && !feof(file))
			{
				fgets(file,sfLineData,82);

				// blank, not for our stats mode, or not the record
				if(!sfLineData[0] || str_to_num(sfLineData[0]) != si || sfLineData[1] != 'R') continue;

				strtok2(sfLineData[3],champAuthid,31,sfLineData,82,'^t'); // cut off prefix and authid from the left
				strtok2(sfLineData,sfStreak,3,champName,31,'^t'); // get our streak, and the name as well

				new pos = contain_char(champName,'^t');
				if(pos != -1) champName[pos] = 0; // cut off the name at the tab

				topStreak = str_to_num(sfStreak);
			}
			if(file) fclose(file);
		}

		if(!champName[0]) formatex(champName,31,"%L",id,"NO_ONE");
	}

	//len += formatex(menuText[len],511-len,"\d-----------\w^n");

	new authid[32];
	get_gg_authid(id,authid,31);	

	for(i=start;i<start+playersPerPage;i++)
	{
		if(i >= totalPlayers) break;

		// use the first slot to display the record streak
		if(i == 0)
		{
			len += formatex(menuText[len],511-len,"%s%L^n",(equal(authid,champAuthid)) ? "\r" : "\w",id,"RECORD_STREAK",champName,topStreak);
			continue;
		}

		// blank
		if(i-1 >= statsSize[si])
		{
			len += formatex(menuText[len],511-len,"\w#%i \d%L^n",i/*+1-1*/,id,"NONE");
			continue;
		}

		ArrayGetArray(statsArray,ArrayGetCell(statsPointers[si],i-1),sfStatsStruct);

		if(stats_mode == 1)
		{
			if(sfStatsStruct[sdStreak][si] > 1) len += formatex(menuText[len],511-len,"%s#%i %s (%i %L, %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",i/*+1-1*/,sfStatsStruct[sdName],sfStatsStruct[sdWins][si],id,"WINS",id,"IN_A_ROW",sfStatsStruct[sdStreak][si]);
			else len += formatex(menuText[len],511-len,"%s#%i %s (%i %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",i/*+1-1*/,sfStatsStruct[sdName],sfStatsStruct[sdWins][si],id,"WINS");
		}
		else
		{
			if(sfStatsStruct[sdStreak][si] > 1) len += formatex(menuText[len],511-len,"%s#%i %s (%i %L, %i %L, %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",i/*+1-1*/,sfStatsStruct[sdName],sfStatsStruct[sdPoints][si],id,"POINTS",sfStatsStruct[sdWins][si],id,"WINS",id,"IN_A_ROW",sfStatsStruct[sdStreak][si]);
			else len += formatex(menuText[len],511-len,"%s#%i %s (%i %L, %i %L)^n",(equal(authid,sfStatsStruct[sdAuthid])) ? "\r" : "\w",i/*+1-1*/,sfStatsStruct[sdName],sfStatsStruct[sdPoints][si],id,"POINTS",sfStatsStruct[sdWins][si],id,"WINS");
		}
	}

	len += formatex(menuText[len],511-len,"\d-----------\w^n");

	new keys = MENU_KEY_0;

	if(absPage > 1)
	{
		len += formatex(menuText[len],511-len,"1. %L^n",id,"PREVIOUS");
		keys |= MENU_KEY_1;
	}
	if(absPage < pageTotal)
	{
		len += formatex(menuText[len],511-len,"2. %L^n",id,"NEXT");
		keys |= MENU_KEY_2;
	}
	if(statsPosition[id][si] > 0)
	{
		len += formatex(menuText[len],511-len,"3. %L^n",id,"JUMP_TO_ME");
		keys |= MENU_KEY_3;
	}
	if(stats_split)
	{
		len += formatex(menuText[len],511-len,"4. %L^n",id,(page[id] < 0) ? "STATS_REGULAR" : "STATS_TEAMPLAY");
		keys |= MENU_KEY_4;
	}
	len += formatex(menuText[len],511-len,"0. %L",id,"CLOSE");

	show_menu(id,keys,menuText,-1,"top10_menu");
}

// someone pressed a key on the top10 list menu page
/**
 * Handle input for the top10 menu menu.
 */
public top10_menu_handler(id,key)
{
	if (!sqlInit) return;
	if (gg_backend == 1) top10_menu_handler_sql(id,key);
	else if (gg_backend == 0) top10_menu_handler_file(id,key);
}

/**
 * Handle top10 menu handler sql processing.
 */
top10_menu_handler_sql(id,key)
{
	if(!is_user_connected(id)) return;
	new si = (page[id] < 0), ppp = get_pcvar_num(gg_top10_ppp);
	if(ppp < 1 || !page[id] || abs(page[id]) > gg_top_pages[id]) return;
	gg_top_generation[id]++;
	if(key == 0)
	{
		if(abs(page[id]) <= 1) return;
		if(si) page[id]++; else page[id]--;
		show_top10_menu_sql(id);
	}
	else if(key == 1)
	{
		if(abs(page[id]) >= gg_top_pages[id]) return;
		if(si) page[id]--; else page[id]++;
		show_top10_menu_sql(id);
	}
	else if(key == 2)
	{
		if(statsPosition[id][si] <= 0) return;
		new authid[32], escaped[64], statement[1024], myPoints;
		get_gg_authid(id,authid,31);
		if(gg_sql_quote(escaped,charsmax(escaped),authid) < 0) return;
		if(!gg_sql_menu_cache(id,authid))
		{
			show_top10_menu_sql(id);
			return;
		}
		new winsColumn[8], pointsColumn[10];
		copy(winsColumn,charsmax(winsColumn),si ? "wins_tp" : "wins");
		copy(pointsColumn,charsmax(pointsColumn),si ? "points_tp" : "points");
		if(get_pcvar_num(gg_stats_mode) == 2)
		{
			myPoints = playerStats[id][sdPoints][si];
			formatex(statement,charsmax(statement),"SELECT authid FROM `%s` WHERE %s='%i' AND serverip='%s' ORDER BY %s, %s DESC;",sqlTable,pointsColumn,myPoints,serverip,pointsColumn,winsColumn);
		}
		else
		{
			myPoints = playerStats[id][sdWins][si];
			formatex(statement,charsmax(statement),"SELECT authid FROM `%s` WHERE %s='%i' AND serverip='%s' ORDER BY %s DESC;",sqlTable,winsColumn,myPoints,serverip,winsColumn);
		}
		gg_top_send(id,3,statement);
	}
	else if(key == 3 && get_pcvar_num(gg_stats_split))
	{
		page[id] *= -1;
		show_top10_menu_sql(id);
	}
}

/**
 * Handle top10 menu handler file processing.
 */
top10_menu_handler_file(id,key)
{
	recheck_stats_sorting();

	new si = (page[id] < 0);

	new playersPerPage = get_pcvar_num(gg_top10_ppp);
	//if(get_pcvar_num(gg_stats_split) == 2) playersPerPage = 7;

	new totalPlayers = playersPerPage * floatround(float(statsSize[si]+1) / float(playersPerPage),floatround_ceil); // +1 for streak display

	new pageTotal = floatround(float(totalPlayers) / float(playersPerPage),floatround_ceil);
	if(pageTotal < 1) pageTotal = 1;

	if(!page[id] || page[id] > pageTotal) return;

	// 1. Previous
	if(key == 0)
	{
		if(page[id] < 0) page[id]++;
		else page[id]--;

		show_top10_menu(id);
	}

	// 2. Next
	else if(key == 1)
	{
		if(page[id] < 0) page[id]--;
		else page[id]++;

		show_top10_menu(id);
	}

	// 3. Jump to me
	else if(key == 2)
	{
		if(statsPosition[id][si] > 0)
		{
			// this method of finding the page is slightly different from the weapons and scores menu because
			// this listing is 0-based, because we use the 0th index to display the record win streak. also,
			// because we use negative numbers for the teamplay stats index.

			new negative = (page[id] < 0);
			page[id] = floatround(float(statsPosition[id][si]) / float(playersPerPage),floatround_floor) + 1;
			if(negative) page[id] *= -1;
		}
		show_top10_menu(id);
	}

	// 4. Regular Stats / Teamplay Stats
	else if(key == 3)
	{
		page[id] *= -1;
		show_top10_menu(id);
	}

	// 0. Close
	// do nothing, menu closes automatically
}

// show the weapon list menu
/**
 * Display weapons menu.
 */
show_weapons_menu(id)
{
	new totalWeapons = weaponNum, wpnsPerPage = 10;
	new pageTotal = floatround(float(totalWeapons) / float(wpnsPerPage),floatround_ceil);

	if(page[id] < 1) page[id] = 1;
	if(page[id] > pageTotal) page[id] = pageTotal;

	new len = formatex(menuText,511,"\y%L %L (%i/%i)\w^n",id,"GUNGAME",id,"WEAPONS",page[id],pageTotal);
	//len += formatex(menuText[len],511-len,"\d-----------\w^n");

	new start = (wpnsPerPage * (page[id]-1)) + 1, i;

	// are there any custom kill requirements?
	new customKills, Float:expected, Float:killsperlvl = get_pcvar_float(gg_kills_per_lvl);
	for(i=0;i<weaponNum;i++)
	{
		if(equal(weaponName[i],KNIFE) || equal(weaponName[i],HEGRENADE)) expected = 1.0;
		else expected = killsperlvl;

		if(weaponGoal[i] != expected)
		{
			customKills = 1;
			break;
		}
	}

	for(i=start;i<start+wpnsPerPage;i++)
	{
		if(i > totalWeapons) break;

		if(customKills)
			len += formatex(menuText[len],511-len,"%s%L %i: %s (%i)^n",(i == level[id]) ? "\r" : "\w",id,"LEVEL",i,weaponName[i-1],get_level_goal(i));
		else
			len += formatex(menuText[len],511-len,"%s%L %i: %s^n",(i == level[id]) ? "\r" : "\w",id,"LEVEL",i,weaponName[i-1]);
	}

	len += formatex(menuText[len],511-len,"\d-----------\w^n");

	new keys = MENU_KEY_0;

	if(page[id] > 1)
	{
		len += formatex(menuText[len],511-len,"1. %L^n",id,"PREVIOUS");
		keys |= MENU_KEY_1;
	}
	if(page[id] < pageTotal)
	{
		len += formatex(menuText[len],511-len,"2. %L^n",id,"NEXT");
		keys |= MENU_KEY_2;
	}

	len += formatex(menuText[len],511-len,"3. %L^n",id,"JUMP_TO_ME");
	keys |= MENU_KEY_3;

	len += formatex(menuText[len],511-len,"0. %L",id,"CLOSE");

	show_menu(id,keys,menuText,-1,"weapons_menu");
}

// someone pressed a key on the weapon list menu page
/**
 * Handle input for the weapons menu menu.
 */
public weapons_menu_handler(id,key)
{
	new wpnsPerPage = 10, pageTotal = floatround(float(weaponNum) / float(wpnsPerPage),floatround_ceil);

	if(page[id] < 1 || page[id] > pageTotal) return;

	// 1. Previous
	if(key == 0)
	{
		page[id]--;
		show_weapons_menu(id);
		return;
	}

	// 2. Next
	else if(key == 1)
	{
		page[id]++;
		show_weapons_menu(id);
		return;
	}

	// 3. Jump to me
	else if(key == 2)
	{
		page[id] = clamp(floatround(float(level[id]) / float(wpnsPerPage),floatround_ceil),1,pageTotal);
		show_weapons_menu(id);
	}

	// 0. Close
	// do nothing, menu closes automatically
}

// show the score list menu
/**
 * Display scores menu.
 */
show_scores_menu(id)
{
	if (gg_backend == 0)
	{
		recheck_stats_sorting();
	}

	new keys, len, teamplay = get_pcvar_num(gg_teamplay);

	if(teamplay)
	{
		if(page[id] != 1) page[id] = 1;

		new leader = teamplay_get_lead_team(), otherTeam = (leader == 1) ? 2 : 1;
		new displayWeapon[24], teamName[10];

		len = formatex(menuText,511,"\y%L %L (%i/%i)\w^n",id,"GUNGAME",id,"SCORES",page[id],1);

		new team, myTeam = _:cs_get_user_team(id);
		for(team=leader;team>0;team=otherTeam)
		{
			if(teamLevel[team] && teamLvlWeapon[team][0]) copy(displayWeapon,23,teamLvlWeapon[team]);
			else formatex(displayWeapon,23,"%L",id,"NONE");

			get_team_name(CsTeams:team,teamName,9);
			len += formatex(menuText[len],511-len,"%s#%i %s %L, %L %i (%s) %i/%i^n",(team == myTeam) ? "\r" : "\w",(team == leader) ? 1 : 2,teamName,id,"TEAM",id,"LEVEL",teamLevel[team],displayWeapon,teamScore[team],teamplay_get_team_goal(team));

			// finished
			if(team == otherTeam) break;
		}

		// nice separator!
		len += formatex(menuText[len],511-len,"\d-----------\w^n");

		keys = MENU_KEY_0;
		len += formatex(menuText[len],511-len,"0. %L",id,"CLOSE");
	}
	else
	{
		new totalPlayers = get_playersnum_ex(), playersPerPage = 7, stats_mode = get_pcvar_num(gg_stats_mode);
		new pageTotal = floatround(float(totalPlayers) / float(playersPerPage),floatround_ceil);

		if(page[id] < 1) page[id] = 1;
		if(page[id] > pageTotal) page[id] = pageTotal;

		new players[32], num;
		get_players_ex(players,num);

		// order by highest level first
		SortCustom1D(players,num,"score_custom_compare");

		if(get_pcvar_num(gg_stats_split)) len = formatex(menuText,511,"\y%L %L (%i/%i) %L\w^n",id,"GUNGAME",id,"SCORES",page[id],pageTotal,id,"STATS_REGULAR");
		else len = formatex(menuText,511,"\y%L %L (%i/%i)\w^n",id,"GUNGAME",id,"SCORES",page[id],pageTotal);
		//len += formatex(menuText[len],511-len,"\d-----------\w^n");

		new start = (playersPerPage * (page[id]-1)), i, name[32], player, authid[32];
		new stats_ip = get_pcvar_num(gg_stats_ip), displayWeapon[24], statsSuffix[3];
		new si = get_gg_si();

		for(i=start;i<start+playersPerPage;i++)
		{
			if(i >= totalPlayers) break;

			player = players[i];
			get_user_name(player,name,31);

			if(level[player] && lvlWeapon[player][0]) copy(displayWeapon,23,lvlWeapon[player]);
			else formatex(displayWeapon,23,"%L",id,"NONE");

			if(sqlInit && stats_mode)
			{
				get_gg_authid(player,authid,31,stats_ip);
				if(gg_backend == 1 && !gg_sql_menu_cache(player,authid))
				{
					len += formatex(menuText[len],511-len,"#%i %s, %L %i (%s) %i/%i^n",i+1,name,id,"LEVEL",level[player],displayWeapon,score[player],get_level_goal(level[player],player));
					continue;
				}
				if(gg_backend == 0) stats_get_data(authid,playerStats[player],player);

				if(statsPosition[player][si] > 0)
				{
					get_number_suffix(statsPosition[player][si],statsSuffix,2);
					len += formatex(menuText[len],511-len,"%s#%i %s, %L %i (%s) %i/%i, %i %L (%i%s)^n",(player == id) ? "\r" : "\w",i+1,name,id,"LEVEL",level[player],displayWeapon,score[player],get_level_goal(level[player],player),(stats_mode == 1) ? playerStats[player][sdWins][si] : playerStats[player][sdPoints][si],id,(stats_mode == 1) ? "WINS" : "POINTS_ABBR",statsPosition[player][si],statsSuffix);
				}
				else len += formatex(menuText[len],511-len,"%s#%i %s, %L %i (%s) %i/%i, %i %L^n",(player == id) ? "\r" : "\w",i+1,name,id,"LEVEL",level[player],displayWeapon,score[player],get_level_goal(level[player],player),(stats_mode == 1) ? playerStats[player][sdWins][si] : playerStats[player][sdPoints][si],id,(stats_mode == 1) ? "WINS" : "POINTS_ABBR");
			}
			else len += formatex(menuText[len],511-len,"#%i %s, %L %i (%s) %i/%i^n",i+1,name,id,"LEVEL",level[player],displayWeapon,score[player],get_level_goal(level[player],player));
		}

		len += formatex(menuText[len],511-len,"\d-----------\w^n");

		keys = MENU_KEY_0;

		if(page[id] > 1)
		{
			len += formatex(menuText[len],511-len,"1. %L^n",id,"PREVIOUS");
			keys |= MENU_KEY_1;
		}
		if(page[id] < pageTotal)
		{
			len += formatex(menuText[len],511-len,"2. %L^n",id,"NEXT");
			keys |= MENU_KEY_2;
		}

		len += formatex(menuText[len],511-len,"3. %L^n",id,"JUMP_TO_ME");
		keys |= MENU_KEY_3;

		len += formatex(menuText[len],511-len,"0. %L",id,"CLOSE");
	}

	show_menu(id,keys,menuText,-1,"scores_menu");
}

// sort list of players with their level first
/**
 * Handle score custom compare processing.
 */
public score_custom_compare(elem1,elem2)
{
	// invalid players
	if(elem1 < 1 || elem1 > 32 || elem2 < 1 || elem2 > 32)
		return 0;

	// tied levels, compare scores
	if(level[elem1] == level[elem2])
	{
		if(score[elem1] > score[elem2]) return -1;
		else if(score[elem1] < score[elem2]) return 1;
		else return 0;
	}

	// compare levels
	else if(level[elem1] > level[elem2]) return -1;
	else if(level[elem1] < level[elem2]) return 1;

	return 0; // equal
}

// someone pressed a key on the score list menu page
/**
 * Handle input for the scores menu menu.
 */
public scores_menu_handler(id,key)
{
	new totalPlayers = get_playersnum_ex(), playersPerPage = 7;
	new pageTotal = floatround(float(totalPlayers) / float(playersPerPage),floatround_ceil);

	if(page[id] < 1 || page[id] > pageTotal) return;

	// 1. Previous
	if(key == 0)
	{
		page[id]--;
		show_scores_menu(id);
		return;
	}

	// 2. Next
	else if(key == 1)
	{
		page[id]++;
		show_scores_menu(id);
		return;
	}

	// 3. Jump to me
	else if(key == 2)
	{
		new players[32], num, i;
		get_players_ex(players,num);
		SortCustom1D(players,num,"score_custom_compare");

		for(i=0;i<num;i++)
		{
			if(players[i] == id) break;
		}

		page[id] = floatround(float(i+1) / float(playersPerPage),floatround_ceil);
		show_scores_menu(id);
	}

	// 0. Close
	// do nothing, menu closes automatically
}

//**********************************************************************
// MAIN FUNCTIONS
//**********************************************************************

// toggle the status of gungame

// ============================================================================
// GUNGAME ACTIVATION, CONFIGURATION AND GAMEPLAY TASKS
// ============================================================================

/**
 * Toggle gungame.
 */
public toggle_gungame(taskid)
{
	new status = taskid-TASK_TOGGLE_GUNGAME, i;

	// clear player tasks and values
	for(i=1;i<=32;i++) clear_values(i);

	clear_team_values(1);
	clear_team_values(2);

	// clear temp saves
	for(i=0;i<TEMP_SAVES;i++) clear_save(TASK_CLEAR_SAVE+i);

	if(status == TOGGLE_FORCE || status == TOGGLE_ENABLE)
	{
		// these allow toggling of GunGame on/off
		exec_gg_config_file(0,1); // run the regular config file
		if(get_pcvar_num(gg_teamplay)) exec_gg_config_file(1,1); // if teamplay, run the teamplay config file also
		if (gg_backend == -1)
		{
			gg_backend = get_pcvar_num(gg_stats_backend);
			gg_backend_dual = (gg_backend == 2);
			if(gg_backend_dual) gg_backend = 1; // SQL primary; combat mirror
			if (gg_backend != 0 && gg_backend != 1)
			{
				gg_log("critical","Invalid gg_stats_backend; statistics disabled for this map");
				gg_backend = -2;
			}
			if (gg_backend == 0)
			{
				gg_log("gungame","Statistics backend: Local file storage");
				sqlInit = gg_file_init();
			}
			else if (gg_backend == 1 && !gg_sql_missing)
			{
				gg_log("sql","Statistics backend: MySQL / MariaDB");
				sql_init();
			}
			else if (gg_backend == 1) gg_log("critical","SQL natives unavailable; statistics disabled (no file fallback)");
			if (sqlInit && gg_refresh_on_join())
			{
				new authid[32];
				for (new client = 1; client <= maxPlayers; client++)
					if (is_user_connected(client))
					{
						get_gg_authid(client, authid, charsmax(authid));
						stats_refresh_timestamp(authid);
					}
			}
		}
	}

	// set to what we chose from amx_gungame
	if(status != TOGGLE_FORCE)
	{
		set_pcvar_num(gg_enabled,status);
		ggActive = status;
	}
	else ggActive = get_pcvar_num(gg_enabled); // otherwise see what this is after the configs have been run

	// run appropiate cvars
	map_start_cvars(0); // this sets up weapon order
	gg_log_project_info();
	gg_log_prune();
	gg_log("gungame", "Game mode: %s", get_pcvar_num(gg_teamplay) ? "Teamplay" : "Solo");

	// reset some things
	if(!ggActive)
	{
		// set armouries to be solid again
		show_armory_entitys();

		// clear HUD message
		if(warmup > 0) ClearSyncHud(0,hudSyncWarmup);

		gg_match_started_at = -1.0;
		warmup = -1;
		warmupWeapon[0] = 0;
		voted = 0;
		won = 0;

		remove_task(TASK_WARMUP_CHECK);
	}

	// we need to get these stats (GunGame is on, we don't have them, and we aren't in the process of getting them)
	if (gg_backend == 1)
	{
		if(ggActive && !task_exists(TASK_GET_TOP_PLAYERS)) stats_get_top_players(); // there is no statsArray for SQL
	}
	else
	{
		if(ggActive && !statsArray && !task_exists(TASK_GET_TOP_PLAYERS)) stats_get_top_players();
	}

	// game_player_equip
	manage_equips();

	// start (or stop) the leader display
	remove_task(TASK_LEADER_DISPLAY);
	show_leader_display();

	// warmup weapon may've change
	if(warmup > 0) get_pcvar_string(gg_warmup_weapon,warmupWeapon,23);

}

// run cvars that should be run on map start
//
// see declaration of d_rOrder for explanation of keepTeamplay
/**
 * Start map cvars.
 */
public map_start_cvars(keepTeamplay)
{
	new setup[512];

	// gungame is disabled, run endmap_setup
	if(!ggActive)
	{
		get_pcvar_string(gg_endmap_setup,setup,511);
		if(setup[0]) server_cmd(setup);
	}
	else
	{
		// run map setup
		get_pcvar_string(gg_map_setup,setup,511);
		if(setup[0]) server_cmd(setup);

		do_rOrder(keepTeamplay); // also does random teamplay
		setup_weapon_order();

		// random win sounds
		currentWinSound = do_rWinSound();
	}
}

/**
 * Handle precache sounds from config processing.
 */
precache_sounds_from_config()
{
	new cfgFile[64], command[WINSOUNDS_SIZE+32], cvar[32], value[WINSOUNDS_SIZE], file, i, pos, len;
	for(i=0;i<2;i++)
	{
		get_gg_config_file(i,cfgFile,63);

		if(cfgFile[0] && file_exists(cfgFile))
		{
			file = fopen(cfgFile,"rt");
			while(file && !feof(file))
			{
				fgets(file,command,WINSOUNDS_SIZE+31);
				len = strlen(command) - 2;

				// stop at coding-style (//) comments
				for(pos=0;pos<len;pos++)
				{
					if(command[pos] == '/' && command[pos+1] == '/')
					{
						copy(command,pos,command);
						break;
					}
				}

				// this is a sound
				if(equal(command,"gg_sound_",9))
				{
					parse(command,cvar,31,value,WINSOUNDS_SIZE-1);

					// gg_sound_winner might contain multiple sounds
					if(command[9] == 'w' && command[10] == 'i' && value[0]) // check w AND i, thanks Tomek Kalkowski
					{
						new temp[MAX_WINSOUND_LEN+1];
						while(numWinSounds < MAX_WINSOUNDS)
						{
							pos = contain_char(value,';');

							// no more after this, precache what we have left
							if(pos == -1)
							{
								if(value[0])
								{
									precache_sound_special(value);
									copy(winSounds[numWinSounds++],MAX_WINSOUND_LEN,value);
								}
								break;
							}

							// copy up to the semicolon and precache that
							copy(temp,pos,value);

							if(temp[0])
							{
								precache_sound_special(temp);
								copy(winSounds[numWinSounds++],MAX_WINSOUND_LEN,temp);
							}

							// copy everything after the semicolon
							copy(value,WINSOUNDS_SIZE-1,value[pos+1]);
						}
					}
					else precache_sound_special(value);
				}
			}
			if(file) fclose(file);
		}
	}
}

// manage stats pruning
/**
 * Manage pruning.
 */
public manage_pruning()
{
	// stats disabled/file doesn't exist/pruning disabled
	if(!sqlInit || !get_pcvar_num(gg_stats_mode) || !get_pcvar_num(gg_stats_prune)) return;

	if (gg_backend == 0)
	{
		// Statistics path resolved during backend initialization.
		if(!file_exists(sfFile)) return; // no existy
	}

	// get how many plugin loads more until we prune
	new prune_in_str[3], prune_in;
	get_localinfo("gg_prune_in",prune_in_str,2);
	prune_in = str_to_num(prune_in_str);

	// localinfo not set yet
	if(prune_in <= 0)
	{
		set_localinfo("gg_prune_in","9");
		return;
	}

	// time to prune
	if(prune_in == 1)
	{
		// result is -1 for a threaded query, so wait for results until we display
		new result = stats_prune();
		if(result != -1)
		{
if (gg_backend == 1)
{
			gg_log("gungame","%L",LANG_SERVER,"PRUNING",sqlTable,result);
}
else
{
			gg_log("gungame","%L",LANG_SERVER,"PRUNING",sfFile,result);
}
		}

		set_localinfo("gg_prune_in","10"); // reset our prune count
		return;
	}

	// decrement our count
	num_to_str(prune_in-1,prune_in_str,2);
	set_localinfo("gg_prune_in",prune_in_str);
}

// manage warmup mode
/**
 * Check warmup.
 */
public warmup_check(taskid)
{
	warmup--;
	set_hudmessage(255,255,255,-1.0,0.4,0,6.0,1.0,0.1,0.2);

	if(warmup <= 0)
	{
		warmup = -13;
		warmupWeapon[0] = 0;

		ShowSyncHudMsg(0,hudSyncWarmup,"%L",LANG_PLAYER,"WARMUP_ROUND_OVER");
		restart_round(1);

		return;
	}

	ShowSyncHudMsg(0,hudSyncWarmup,"%L",LANG_PLAYER,"WARMUP_ROUND_DISPLAY",warmup);
	set_task_ex(1.0,"warmup_check",taskid);
}

// show the leader display
/**
 * Display leader display.
 */
public show_leader_display()
{
	static Float:lastDisplay, lastLeader, lastLevel, leaderName[32];

	if(!ggActive || !get_pcvar_num(gg_leader_display))
	{
		remove_task(TASK_LEADER_DISPLAY);
		return 0;
	}

	// keep it going
	if(!task_exists(TASK_LEADER_DISPLAY))
		set_task_ex(LEADER_DISPLAY_RATE,"show_leader_display",TASK_LEADER_DISPLAY,_,_,SetTask_Repeat);

	// don't show during warmup or game over
	if(warmup > 0 || won) return 0;

	new leaderLevel, numLeaders, leader, teamplay = get_pcvar_num(gg_teamplay);

	if(teamplay) leader = teamplay_get_lead_team(leaderLevel,numLeaders);
	else leader = get_leader(leaderLevel,numLeaders);

	if(!leader || leaderLevel <= 0) return 0;

	// we just displayed the same message, don't flood
	new Float:now = get_gametime();
	if(lastLevel == leaderLevel &&  lastLeader == leader && lastDisplay == now) return 0;

	// remember for later
	lastDisplay = now;
	lastLeader = leader;
	lastLevel = leaderLevel;

	if(teamplay) get_team_name(CsTeams:leader,leaderName,9);
	else get_user_name(leader,leaderName,31);

	set_hudmessage(200,200,200,get_pcvar_float(gg_leader_display_x),get_pcvar_float(gg_leader_display_y),_,_,LEADER_DISPLAY_RATE+0.5,0.0,0.0);

	if(numLeaders > 1)
	{
		if(teamplay)
		{
			static otherName[10];
			get_team_name((leader == 1) ? CS_TEAM_CT : CS_TEAM_T,otherName,9);

			ShowSyncHudMsg(0,hudSyncLDisplay,"%L: %s + %s (%i - %s)",LANG_PLAYER,"LEADER",leaderName,otherName,leaderLevel,teamLvlWeapon[leader])
		}
		else ShowSyncHudMsg(0,hudSyncLDisplay,"%L: %s +%i (%i - %s)",LANG_PLAYER,"LEADER",leaderName,numLeaders-1,leaderLevel,lvlWeapon[leader]);
	}
	else ShowSyncHudMsg(0,hudSyncLDisplay,"%L: %s (%i - %s)",LANG_PLAYER,"LEADER",leaderName,leaderLevel,(teamplay) ? teamLvlWeapon[leader] : lvlWeapon[leader]);

	return 1;
}

// show the nice HUD progress display
/**
 * Display progress display.
 */
show_progress_display(id)
{
	static statusString[48];

	// weapon-specific warmup
	if(warmup > 0 && warmupWeapon[0]) return;

	new teamplay = get_pcvar_num(gg_teamplay);

	// old-school: sweet and simple
	if((get_pcvar_num(gg_messages) & MSGS_CLASSIC))
	{
		new goal;
		if(teamplay) goal = get_level_goal(teamLevel[_:cs_get_user_team(id)],id);
		else goal = get_level_goal(level[id],id);

		gungame_print(id,0,1,"%L %%n%i%%e :: %%n%s%%e",id,(teamplay) ? "ON_LEVEL_TEAM" : "ON_LEVEL",level[id],lvlWeapon[id]);
		gungame_print(id,0,1,"%L",id,"PROGRESS_DISPLAY",goal-score[id],score[id],goal);

		return;
	}

	if(teamplay)
	{
		new team = _:cs_get_user_team(id), otherTeam = (team == 1) ? 2 : 1;
		if(team != 1 && team != 2) return;

		new leaderLevel, numLeaders, leader = teamplay_get_lead_team(leaderLevel,numLeaders);

		// tied
		if(numLeaders > 1) formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY_TEAM2");

		// leading
		else if(leader == team) formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY_TEAM1",teamLevel[team]-teamLevel[otherTeam]);

		// losing
		else formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY_TEAM3",teamLevel[otherTeam]-teamLevel[team]);
	}
	else
	{
		new leaderLevel, numLeaders, runnerUp;
		new leader = get_leader(leaderLevel,numLeaders,runnerUp);

		if(level[id] == leaderLevel)
		{
			if(numLeaders == 1) formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY1",leaderLevel-level[runnerUp]);
			else if(numLeaders == 2)
			{
				new otherLeader;
				if(leader != id) otherLeader = leader;
				else
				{
					new player;
					for(player=1;player<=maxPlayers;player++)
					{
						if(is_user_connected(player) && level[player] == leaderLevel && player != id)
						{
							otherLeader = player;
							break;
						}
					}
				}

				static otherName[32];
				get_user_name(otherLeader,otherName,31);

				formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY2",otherName);
			}
			else
			{
				static numWord[16], lang[3];

				// if english, use words, otherwise use digits
				gg_get_effective_language(id,lang);
				if(equali(lang,"en"))
				{
					num_to_word(numLeaders-1,numWord,15);
					trim(numWord);
				}
				else formatex(numWord,15,"%i",numLeaders-1);

				formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY3",numWord);
			}
		}
		else formatex(statusString,47,"%L",id,"PROGRESS_DISPLAY4",leaderLevel-level[id]);
	}

	gungame_hudmessage(id,5.0,"%L %i (%s)^n%s",id,(teamplay) ? "ON_LEVEL_TEAM" : "ON_LEVEL",level[id],lvlWeapon[id],statusString);
}

// play the taken/tied/lost lead sounds
/**
 * Play lead sounds.
 */
public play_lead_sounds(id,oldLevel,Float:playDelay)
{
	// id: the player whose level changed
	// oldLevel: his level before it changed
	// playDelay: how long to wait until we play id's sounds

	if(get_pcvar_num(gg_teamplay))
	{
		// redirect to other function
		teamplay_play_lead_sounds(id,oldLevel,Float:playDelay);
		return;
	}

	// warmup or game over, no one cares
	if(warmup > 0 || won) return;

	// no level change
	if(level[id] == oldLevel) return;

	//
	// monitor MY stuff first
	//

	new leaderLevel, numLeaders;
	get_leader(leaderLevel,numLeaders);

	// I'm now on the leader level
	if(level[id] == leaderLevel)
	{
		// someone else here?
		if(numLeaders > 1)
		{
			new params[2];
			params[0] = id;
			params[1] = gg_sound_tiedlead;

			remove_task(TASK_PLAY_LEAD_SOUNDS+id);
			set_task_ex(playDelay,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+id,params,2);
		}

		// just me, I'm the winner!
		else
		{
			// did I just pass someone?
			if(level[id] > oldLevel && num_players_on_level(oldLevel))
			{
				new params[2];
				params[0] = id;
				params[1] = gg_sound_takenlead;

				remove_task(TASK_PLAY_LEAD_SOUNDS+id);
				set_task_ex(playDelay,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+id,params,2);
			}
		}
	}

	// WAS I on the leader level?
	else if(oldLevel == leaderLevel)
	{
		new params[2];
		params[0] = id;
		params[1] = gg_sound_lostlead;

		remove_task(TASK_PLAY_LEAD_SOUNDS+id);
		set_task_ex(playDelay,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+id,params,2);

		//return; // will not effect other players
	}

	// nothing of importance
	else return; // will not effect other players

	//
	// now monitor other players.
	// if we get this far, id is now in the lead level
	//

	new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player) || player == id) continue;

		// PLAYER tied with ID
		if(level[player] == level[id])
		{
			// don't tell him if he already got it from another player
			if(num_players_on_level(level[id]) <= 2
			|| (oldLevel > level[id] && leaderLevel == level[id])) // dropped into tied position
			{
				new params[2];
				params[0] = player;
				params[1] = gg_sound_tiedlead;

				remove_task(TASK_PLAY_LEAD_SOUNDS+player);
				set_task_ex(0.1,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+player,params,2);
			}

			continue;
		}

		// PLAYER passed by ID
		else if(level[id] > level[player] && level[player] == oldLevel)
		{
			// don't tell him if he already got it from another player
			if(num_players_on_level(level[id]) <= 1)
			{
				new params[2];
				params[0] = player;
				params[1] = gg_sound_lostlead;

				remove_task(TASK_PLAY_LEAD_SOUNDS+player);
				set_task_ex(0.1,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+player,params,2);
			}

			continue;
		}

		// ID passed by PLAYER
		else if(level[player] > level[id] && leaderLevel == level[player])
		{		
			// I stand alone!
			if(num_players_on_level(level[player]) <= 1)
			{
				new params[2];
				params[0] = player;
				params[1] = gg_sound_takenlead;

				remove_task(TASK_PLAY_LEAD_SOUNDS+player);
				set_task_ex(0.1,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+player,params,2);
			}

			continue;
		}
	}
}

// manage game_player_equip and player_weaponstrip entities
/**
 * Manage equips.
 */
public manage_equips()
{
	static classname[20], targetname[24];
	new ent, i, block_equips = get_pcvar_num(gg_block_equips), enabled = ggActive;

	// go through both entities to monitor
	for(i=0;i<4;i++)
	{
		// get classname for current iteration
		switch(i)
		{
			case 0: classname = "game_player_equip";
			case 1: classname = "game_player_equip2";
			case 2: classname = "player_weaponstrip";
			default: classname = "player_weaponstrip2";
		}

		// go through whatever entity
		ent = 0;
		while((ent = fm_find_ent_by_class(ent,classname)))
		{
			// allowed to have this, reverse possible changes
			if(!enabled || !block_equips || (i >= 2 && block_equips < 2)) // player_weaponstrip switch
			{
				pev(ent,pev_targetname,targetname,23);

				// this one was blocked
				if(equal(targetname,"gg_block_equips"))
				{
					pev(ent,TNAME_SAVE,targetname,23);

					set_pev(ent,pev_targetname,targetname);
					set_pev(ent,TNAME_SAVE,"");

					switch(i)
					{
						case 0, 1: set_pev(ent,pev_classname,"game_player_equip");
						default: set_pev(ent,pev_classname,"player_weaponstrip");
					}
				}
			}

			// not allowed to pickup others, make possible changes
			else
			{
				pev(ent,pev_targetname,targetname,23);

				// needs to be blocked, but hasn't been yet
				if(targetname[0] && !equal(targetname,"gg_block_equips"))
				{
					set_pev(ent,TNAME_SAVE,targetname);
					set_pev(ent,pev_targetname,"gg_block_equips");

					// classname change is required sometimes for some reason
					switch(i)
					{
						case 0, 1: set_pev(ent,pev_classname,"game_player_equip2");
						default: set_pev(ent,pev_classname,"player_weaponstrip2");
					}
				}
			}
		}
	}
}

// Apply the original handicap formula without re-entering the spawn handler.

// ============================================================================
// HANDICAP CALCULATION AND DEFERRED SPAWN PROCESSING
// ============================================================================

/**
 * Apply handicap.
 */
stock gg_handicap_apply(id,handicapMode,rcvHandicap)
{
	if(rcvHandicap)
	{
		new player;

		// find lowest level (don't use bots unless we have to)
		if(handicapMode == 2)
		{
			new isBot, myLevel, lowestLevel, lowestBotLevel;
			for(player=1;player<=maxPlayers;player++)
			{
				if(!is_user_connected(player) || player == id)
					continue;

				isBot = is_user_bot(player);
				myLevel = level[player];

				if(!myLevel) continue;

				if(!isBot && (!lowestLevel || myLevel < lowestLevel))
					lowestLevel = myLevel;
				else if(isBot && (!lowestBotLevel || myLevel < lowestBotLevel))
					lowestBotLevel = myLevel;
			}

			// CLAMP!
			if(!lowestLevel) lowestLevel = 1;
			if(!lowestBotLevel) lowestBotLevel = 1;

			change_level(id,(lowestLevel > 1) ? lowestLevel : lowestBotLevel,1,_,1); // just joined, always score
		}

		// find average level
		else
		{
			new Float:average, num;
			for(player=1;player<=maxPlayers;player++)
			{
				if(is_user_connected(player) && level[player])
				{
					average += float(level[player]);
					num++;
				}
			}

			if(num > 0) average /= float(num);
			change_level(id,(average >= 0.5) ? floatround(average) : 1,1,_,1); // just joined, always score
		}
	}

	// not eligible for handicap (in top10 with gg_top10_handicap disabled)
	else change_level(id,1,1,_,1); // just joined, always score
	if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap applied slot=%i mode=%i eligible=%i level=%i",id,handicapMode,rcvHandicap,level[id]);
}

// A pending first spawn is resumed only for its original connection and match.
/**
 * Defer handicap.
 */
stock gg_handicap_defer(id,authid[])
{
	gg_season_mutation_admit(0, "wip28_03_gg_handicap_defer");
	if(!gg_handicap_pending[id] || gg_handicap_userid[id] != get_user_userid(id) || !equal(gg_handicap_auth[id],authid) || gg_handicap_match[id] != mapIteration)
	{
		gg_handicap_retry[id] = 0;
		gg_handicap_userid[id] = get_user_userid(id);
		gg_handicap_match[id] = mapIteration;
		copy(gg_handicap_auth[id],31,authid);
	}
	gg_handicap_pending[id] = 1;
	if(gg_sql_load_state[id] != GG_STATS_LOADING)
		gg_sql_prefetch_player(id,authid);
	gg_handicap_generation[id] = gg_sql_load_generation[id];
	if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap deferred slot=%i userid=%i generation=%i spawn=%i",id,gg_handicap_userid[id],gg_handicap_generation[id],gg_handicap_spawn_serial[id]);
	if(gg_sql_load_state[id] == GG_STATS_FAILED) gg_handicap_resume(id,1);
}

// Delay only the decision, never retain a SQL result handle outside its callback.
/**
 * Dispatch handicap.
 */
stock gg_handicap_dispatch(id,failed)
{
	new Float:delay = get_pcvar_float(gg_debug_handicap_delay);
	if(delay <= 0.0 || is_user_bot(id) || !gg_handicap_pending[id])
	{
		gg_handicap_resume(id,failed);
		return;
	}
	if(delay > 30.0) delay = 30.0;
	new args[37];
	args[0] = id;
	args[1] = gg_handicap_userid[id];
	args[2] = gg_handicap_generation[id];
	args[3] = gg_handicap_match[id];
	args[4] = failed;
	copy(args[5],31,gg_handicap_auth[id]);
	remove_task(TASK_HANDICAP_DELAY+id);
	gg_handicap_delay_generation[id] = args[2];
	set_task_ex(delay,"gg_handicap_delayed",TASK_HANDICAP_DELAY+id,args,sizeof args);
	if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap delay scheduled slot=%i userid=%i generation=%i match=%i seconds=%.2f failed=%i",id,args[1],args[2],args[3],delay,failed);
}

/**
 * Handle handicap delayed processing.
 */
public gg_handicap_delayed(args[],taskid)
{
	new id = taskid-TASK_HANDICAP_DELAY;
	if(id < 1 || id > maxPlayers || id != args[0]) return;
	new authid[32];
	if(is_user_connected(id)) get_gg_authid(id,authid,31);
	if(!is_user_connected(id) || get_user_userid(id) != args[1] || mapIteration != args[3] || gg_sql_load_generation[id] != args[2] || !gg_handicap_pending[id] || gg_handicap_generation[id] != args[2] || !equal(authid,args[5]))
	{
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap delay discarded slot=%i userid=%i generation=%i match=%i",id,args[1],args[2],args[3]);
		return;
	}
	if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap delay released slot=%i userid=%i generation=%i",id,args[1],args[2]);
	gg_handicap_resume(id,args[4]);
}

/**
 * Resume handicap.
 */
stock gg_handicap_resume(id,failed)
{
	// Invalidate pending season snapshot before direct player-state changes.
	gg_season_mutation_admit(0, "handicap_resume_state");
	if(id < 1 || id > maxPlayers || !gg_handicap_pending[id]) return;
	if(!is_user_connected(id) || get_user_userid(id) != gg_handicap_userid[id] || gg_handicap_match[id] != mapIteration || gg_handicap_generation[id] != gg_sql_load_generation[id])
	{
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap discarded slot=%i reason=connection_match_generation level=%i",id,level[id]);
		gg_handicap_pending[id] = 0;
		return;
	}
	new authid[32];
	get_gg_authid(id,authid,31);
	if(!equal(authid,gg_handicap_auth[id]))
	{
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap discarded slot=%i reason=identity level=%i",id,level[id]);
		gg_handicap_pending[id] = 0;
		return;
	}
	if(!ggActive || won || !on_valid_team(id) || level[id] || !is_user_alive(id))
	{
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap discarded slot=%i reason=spawn_state level=%i",id,level[id]);
		gg_handicap_pending[id] = 0;
		return;
	}
	// A changed mode is handled conservatively rather than applying stale ranking.
	if(failed || !sqlInit || gg_backend != 1 || !get_pcvar_num(gg_stats_mode) || get_pcvar_num(gg_top10_handicap) || get_pcvar_num(gg_teamplay) || warmup > 0)
	{
		gg_handicap_pending[id] = 0;
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap fallback slot=%i failed=%i",id,failed);
		change_level(id,1,1,_,1);
	}
	else
	{
		if(gg_sql_load_state[id] != GG_STATS_READY) return;
		new si = get_gg_si();
		new eligible = !(statsPosition[id][si] > 0 && statsPosition[id][si] <= TOP_PLAYERS);
		gg_handicap_pending[id] = 0;
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap resolved slot=%i rank=%i eligible=%i",id,statsPosition[id][si],eligible);
		if(!eligible && gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap excluded slot=%i reason=top10",id);
		gg_handicap_apply(id,get_pcvar_num(gg_handicap_on),eligible);
	}
	if(level[id] > 0 && is_user_alive(id)) gg_spawn_finalize(id);
}

// someone respawned
/**
 * Handle spawned processing.
 */
spawned(id)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(0, "wip28_spawned");
	gg_handicap_spawn_serial[id]++;
	// should be filtered in ham hook
	if(/*!ggActive || !is_user_connected(id) ||*/ !on_valid_team(id))
		return;

	remove_task(TASK_CHECK_DEATHMATCH+id);

	// should be frozen?
	if(won)
	{
		new iterations = get_pcvar_num(gg_map_iterations);
		if(mapIteration < iterations || !iterations)
		{
			// not done yet, just freeze players
			set_pev(id,pev_flags,pev(id,pev_flags) | FL_FROZEN);
			fm_set_user_godmode(id,1);
		}

		// done, make sure HUD is hidden
		emessage_begin(MSG_ALL,gmsgHideWeapon);
		ewrite_byte((1<<0)|(1<<1)|(1<<3)|(1<<4)|(1<<5)|(1<<6)); // can't use (1<<2) or text disappears
		emessage_end();

		emessage_begin(MSG_ALL,gmsgCrosshair);
		ewrite_byte(0); // hide
		emessage_end();

		return;
	}

	if(get_pcvar_num(gg_pickup_others)) strip_starting_pistols(id);

	afkCheck[id] = 0;
	levelsThisRound[id] = 0;

	// just joined
	if(!level[id])
	{
		new teamplay = get_pcvar_num(gg_teamplay);

		// warming up
		if(warmup > 0 && !teamplay)
		{
			change_level(id,1,1,_,1); // just joined, always score
		}
		else
		{
			// handicap
			new handicapMode = get_pcvar_num(gg_handicap_on);
			if(handicapMode && !teamplay)
			{
				new rcvHandicap = 1;

				// SQL ranking must be resolved asynchronously before first-level selection.
				if(sqlInit && !get_pcvar_num(gg_top10_handicap) && get_pcvar_num(gg_stats_mode))
				{
					static authid[32];
					get_gg_authid(id,authid,31);
					new si = get_gg_si();
					if(gg_backend == 1)
					{
						// A respawn must not bypass a delayed first-level decision.
						if(gg_handicap_pending[id] && task_exists(TASK_HANDICAP_DELAY+id) && gg_handicap_delay_generation[id] == gg_sql_load_generation[id])
						{
							if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap delay waiting slot=%i spawn=%i",id,gg_handicap_spawn_serial[id]);
							return;
						}
						// Force a fresh asynchronous read for a human first-spawn debug test.
						if(!is_user_bot(id) && (get_pcvar_float(gg_debug_handicap_delay) > 0.0 || get_pcvar_num(gg_debug_handicap_fault) == 1 || get_pcvar_num(gg_debug_handicap_fault) == 2) && !gg_handicap_pending[id] && gg_sql_load_state[id] == GG_STATS_READY)
							gg_sql_invalidate_player(id);
						if(gg_sql_load_state[id] != GG_STATS_READY || !equal(gg_sql_load_auth[id],authid) || !equal(playerStats[id][sdAuthid],authid))
						{
							gg_handicap_defer(id,authid);
							return;
						}
						if(0 < statsPosition[id][si] && statsPosition[id][si] <= TOP_PLAYERS) rcvHandicap = 0;
						if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap cache hit slot=%i rank=%i eligible=%i generation=%i",id,statsPosition[id][si],rcvHandicap,gg_sql_load_generation[id]);
						if(!rcvHandicap && gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap excluded slot=%i reason=top10",id);
					}
					else
					{
						for(new i=0;i<TOP_PLAYERS;i++)
						{
							if(i >= statsSize[si]) continue;
							ArrayGetArray(statsArray,ArrayGetCell(statsPointers[si],i),sfStatsStruct);
							if(equal(authid,sfStatsStruct[sdAuthid])) { rcvHandicap = 0; break; }
						}
					}
				}
				gg_handicap_apply(id,handicapMode,rcvHandicap);
			}

			// no handicap enabled or playing teamplay
			else
			{
				if(teamplay)
				{
					new team = _:cs_get_user_team(id);

					if(team == 1 || team == 2)
					{
						// my team has a level already
						if(teamLevel[team])
						{						
							change_level(id,teamLevel[team],1,_,1,_,0); // just joined, always score, don't effect team
							if(score[id] != teamScore[team]) change_score(id,teamScore[team]-score[id],_,_,0); // don't effect team
						}

						// my team just started
						else
						{						
							// initialize its values
							teamplay_update_level(team,1,id);
							teamplay_update_score(team,0,id);

							change_level(id,teamLevel[team],1,_,1,_,0); // just joined, always score, don't effect team
						}
					}
				}

				// solo-play
				else change_level(id,1,1,_,1); // just joined, always score
			}
		}
	}

	// didn't just join
	else
	{
		if(gg_debug_active(gg_debug_handicap,3)) gg_log("handicap","[GG-SQL-DEBUG] handicap skipped slot=%i reason=already_initialized level=%i",id,level[id]);
		if(star[id])
		{
			end_star(TASK_END_STAR+id);
			remove_task(TASK_END_STAR+id);
		}

		if(get_pcvar_num(gg_teamplay))
		{
			new team = _:cs_get_user_team(id);

			// my team just started
			if((team == 1 || team == 2) && !teamLevel[team])
			{
				// initialize its values
				teamplay_update_level(team,1,id);
				teamplay_update_score(team,0,id);

				change_level(id,teamLevel[team]-level[id],_,_,1,_,0); // always score, don't effect team
				change_score(id,teamScore[team]-score[id],_,_,0); // don't effect team
			}
		}

		give_level_weapon(id);
		refill_ammo(id);
	}

	if(level[id] > 0) gg_spawn_finalize(id);
}

// Complete spawn-only effects without restarting the spawn handler.
/**
 * Handle spawn finalize processing.
 */
stock gg_spawn_finalize(id)
{
	// show welcome message
	if(!welcomed[id] && get_pcvar_num(gg_join_msg))
		show_welcome(id);

	// update bomb for DM
	if(cs_get_user_team(id) == CS_TEAM_T && !get_pcvar_num(gg_block_objectives) && get_pcvar_num(gg_dm))
	{
		if(bombStatus[3] == BOMB_PICKEDUP)
		{
			message_begin(MSG_ONE,gmsgBombPickup,_,id);
			message_end();
		}
		else if(bombStatus[0] || bombStatus[1] || bombStatus[2])
		{
			message_begin(MSG_ONE,gmsgBombDrop,_,id);
			write_coord(bombStatus[0]);
			write_coord(bombStatus[1]);
			write_coord(bombStatus[2]);
			write_byte(bombStatus[3]);
			message_end();
		}
	}

	if(get_pcvar_num(gg_disable_money)) hide_money(id);

	// switch to our appropiate weapon, for those without the switch to new weapon option
	if((warmup > 0 && warmupWeapon[0] && equal(warmupWeapon,KNIFE)) || equal(lvlWeapon[id],KNIFE) /* || (get_pcvar_num(gg_knife_elite) && levelsThisRound[id] > 0)*/)
	{
		engclient_cmd(id,WEAPON_KNIFE);
		client_cmd(id,WEAPON_KNIFE);
	}
	else if(get_pcvar_num(gg_nade_glock) && equal(lvlWeapon[id],HEGRENADE))
	{
		engclient_cmd(id,WEAPON_GLOCK18);
		client_cmd(id,WEAPON_GLOCK18);
	}
	else if(lvlWeapon[id][0])
	{
		static wpnName[24];
		formatex(wpnName,23,"weapon_%s",lvlWeapon[id]);

		engclient_cmd(id,wpnName);
		client_cmd(id,wpnName);
	}

	// remember spawn info for AFK protection
	if(get_pcvar_num(gg_afk_protection))
	{
		pev(id,pev_origin,spawnOrigin[id]);
		pev(id,pev_v_angle,spawnAngles[id]);
		afkCheck[id] = 1;
	}
	if(gg_debug_active(gg_debug_spawn,3)) gg_log("spawn","[GG-SQL-DEBUG] spawn finalized slot=%i userid=%i level=%i weapon=%s spawn=%i",id,get_user_userid(id),level[id],lvlWeapon[id],gg_handicap_spawn_serial[id]);
}

// player changed his team
/**
 * Handle player teamchange processing.
 */
player_teamchange(id,oldTeam,newTeam)
{
	// Invalidate pending season snapshot before direct player-state changes.
	gg_season_mutation_admit(0, "team_change_progress");
	if(oldTeam!=newTeam) gg_progress_close(id);
	if(!ggActive) return 0;

	// remember for crazy team switches
	gg_activity_account(id);
	gg_activity_team[id]=newTeam;
	lastTeam[id] = newTeam;

	// allow us to join in on deathmatch
	if(oldTeam == 0 && (newTeam == 1 || newTeam == 2) && !roundEnded && get_pcvar_num(gg_dm) && !task_exists(TASK_CHECK_JOINCLASS+id))
	{
		remove_task(TASK_CHECK_DEATHMATCH+id);
		set_task_ex(5.0,"check_deathmatch",TASK_CHECK_DEATHMATCH+id);
	}

	// keep track of time
	new Float:now = get_gametime();
	if(oldTeam == 1 || oldTeam == 2) teamTimes[id][oldTeam-1] += now - lastSwitch[id];
	lastSwitch[id] = now;

	// we already have a level, set our values to our new team's
	if(level[id] && get_pcvar_num(gg_teamplay) && (newTeam == 1 || newTeam == 2))
	{
		// set them directly
		gg_progress_close(id);
		level[id] = teamLevel[newTeam];
		lvlWeapon[id] = teamLvlWeapon[newTeam];
		score[id] = teamScore[newTeam];
	}

	return 1;
}

// restart the round
/**
 * Restart round.
 */
public restart_round(delay)
{
	// clear values
	/*new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player)) clear_values(player,1); // ignore welcome
	}

	// reset teams as well
	clear_team_values(1);
	clear_team_values(2);*/

	if(delay < 1) delay = 1;

	set_pcvar_num(gg_api_sv_restartround,delay);
	set_task_ex(float(delay)-0.1,"clear_all_values");
}

// select a random weapon order
//
// in cmd_gungame_teamplay we call map_start_cvars which leads to d_rOrder.
// when called this way we don't want to let it change teamplay or run teamplay
// configs, so we added the keepTeamplay parameter.

// ============================================================================
// RANDOM WEAPON ORDERS AND WINNER SOUNDS
// ============================================================================

/**
 * Handle do rOrder processing.
 */
do_rOrder(keepTeamplay)
{
	// manage random teamplay
	if(initTeamplayInt == -1)
	{
		get_pcvar_string(gg_teamplay,initTeamplayStr,31);
		initTeamplayInt = str_to_num(initTeamplayStr[0]);
	}

	new amount;

	// if we are allowed to change teamplay, and our initial teamplay value was either a
	// sequence, or it was just 2 (so select one randomly), then sort through it and pick a value
	if(!keepTeamplay && ((amount = str_count(initTeamplayStr,',')+1) > 1 || initTeamplayInt == 2))
	{
		new info[6], rotation[32];
		get_localinfo("gg_tp_iter",info,5);
		copy(rotation,31,initTeamplayStr); // store initTeamplayStr in a variable that we can break apart, so on map end we can set gg_teamplay back to initTeamplayStr

		new iter = str_to_num(info), teamplay;

		if(iter <= 0 || iter > amount)
		{
			iter = 1;
			set_localinfo("gg_tp_iter","1");
		}

		// no rotation, just use the given value
		if(amount <= 1)
		{
			if(iter != 1) set_localinfo("gg_tp_iter","1");
			// initTeamplayInt should still be set to the one we want to use
		}
		else
		{
			for(new i=1;i<=amount;i++)
			{
				if(contain(rotation,",") != -1)
				{
					strtok2(rotation,info,5,rotation,31,',');
					if(i == iter) // this is the one we're looking for
					{
						initTeamplayInt = str_to_num(info);
						break;
					}
				}
				else // we've stripped away everything else and are left with the last one, so use it
				{
					initTeamplayInt = str_to_num(rotation);
					break;
				}
			}

			iter++;
			if(iter > amount) iter = 1;
			num_to_str(iter,info,5);
			set_localinfo("gg_tp_iter",info);
		}

		if(initTeamplayInt == 2) teamplay = random_num(0,1);
		else teamplay = initTeamplayInt;

		set_pcvar_num(gg_teamplay,teamplay);

		// re-run config files based on teamplay, don't allow toggling
		exec_gg_config_file(0,0);
		if(teamplay) exec_gg_config_file(1,0);
	}

	new i, maxRandom, cvar[20], weaponOrder[(MAX_WEAPONS*16)+1];
	for(i=1;i<=MAX_WEAPON_ORDERS+1;i++) // +1 so we can detect final
	{
		formatex(cvar,19,"gg_weapon_order%i",i);
		get_cvar_string(cvar,weaponOrder,MAX_WEAPONS*16);
		trim(weaponOrder);

		// found a blank one, stop here
		if(!weaponOrder[0])
		{
			maxRandom = i - 1;
			break;
		}
	}

	// there is just one
	if(maxRandom == 1)
	{
		// get its weapon order and set as current
		formatex(cvar,19,"gg_weapon_order1");
		get_cvar_string(cvar,weaponOrder,MAX_WEAPONS*16);
		set_pcvar_string(gg_weapon_order,weaponOrder);
		return;
	}

	// we found some random ones
	if(maxRandom)
	{
		new randomOrder[48], lastOIstr[6], lastOI, orderAmt;
		get_localinfo("gg_rand_order",randomOrder,47);
		get_localinfo("gg_last_oi",lastOIstr,5);
		lastOI = str_to_num(lastOIstr);
		orderAmt = get_rOrder_amount(randomOrder);

		// no random order yet, or amount of random orders changed
		if(!randomOrder[0] || orderAmt != maxRandom)
		{
			shuffle_rOrder(randomOrder,47,maxRandom);
			lastOI = 0;
		}

		// reached the end, reshuffle while avoiding this one
		else if(lastOI >= orderAmt)
		{
			shuffle_rOrder(randomOrder,47,maxRandom,get_rOrder_index_val(lastOI,randomOrder));
			lastOI = 0;
		}

		new choice = get_rOrder_index_val(lastOI+1,randomOrder);

		// get its weapon order
		formatex(cvar,19,"gg_weapon_order%i",choice);
		get_cvar_string(cvar,weaponOrder,MAX_WEAPONS*16);

		// set as current
		set_pcvar_string(gg_weapon_order,weaponOrder);

		// remember for next time
		num_to_str(lastOI+1,lastOIstr,5);
		set_localinfo("gg_last_oi",lastOIstr);
	}
}

// get the value of an order index in an order string
/**
 * Retrieve rOrder index val.
 */
get_rOrder_index_val(index,randomOrder[])
{
	// only one listed
	if(str_count(randomOrder,',') < 1)
		return str_to_num(randomOrder);

	// find preceding comma
	new search = str_find_num(randomOrder,',',index-1);

	// go until succeeding comma
	new extract[6];
	copyc(extract,5,randomOrder[search+1],',');

	return str_to_num(extract);
}

// gets the amount of orders in an order string
/**
 * Retrieve rOrder amount.
 */
get_rOrder_amount(randomOrder[])
{
	return str_count(randomOrder,',')+1;
}

// shuffle up our random order
/**
 * Shuffle rOrder.
 */
stock shuffle_rOrder(randomOrder[],len,maxRandom,avoid=-1)
{
	randomOrder[0] = 0;

	// fill up array with order indexes
	new order[MAX_WEAPON_ORDERS], i;
	for(i=0;i<maxRandom;i++) order[i] = i+1;

	// shuffle it
	SortCustom1D(order,maxRandom,"sort_shuffle");

	// avoid a specific number as the starting number
	// Avoid an unbounded reshuffle loop: swap with a different entry.
	if(maxRandom > 1 && avoid > 0 && order[0] == avoid)
	{
		for(new swapIndex=1;swapIndex<maxRandom;swapIndex++)
		{
			if(order[swapIndex] == avoid) continue;
			new swapValue = order[0];
			order[0] = order[swapIndex];
			order[swapIndex] = swapValue;
			break;
		}
	}

	// get them into a string
	for(i=0;i<maxRandom;i++)
	{
		format(randomOrder,len,"%s%s%i",randomOrder,(i>0) ? "," : "",order[i]);
		set_localinfo("gg_rand_order",randomOrder);
	}
}

// play a random win sound
/**
 * Handle do rWinSound processing.
 */
do_rWinSound()
{
	// just one, no one cares
	if(numWinSounds <= 1)
	{
		return 0; // 1 minus 1
	}

	new randomOrder[30], lastWSIstr[6], lastWSI, orderAmt;
	get_localinfo("gg_winsound_order",randomOrder,29);
	get_localinfo("gg_last_wsi",lastWSIstr,5);
	lastWSI = str_to_num(lastWSIstr);
	orderAmt = get_rWinSound_amount(randomOrder);

	// no random order yet, or amount of random orders changed
	if(!randomOrder[0] || orderAmt != numWinSounds)
	{
		shuffle_rWinSound(randomOrder,29);
		lastWSI = 0;
	}

	// reached the end, reshuffle while avoiding this one
	else if(get_rWinSound_index_val(orderAmt,randomOrder) == get_rWinSound_index_val(lastWSI,randomOrder))
	{
		shuffle_rWinSound(randomOrder,29,lastWSI);
		lastWSI = 0;
	}

	new choice = get_rWinSound_index_val(lastWSI+1,randomOrder);

	// remember for next time
	num_to_str(lastWSI+1,lastWSIstr,5);
	set_localinfo("gg_last_wsi",lastWSIstr);

	return choice-1;
}

// get the value of an order index in an order string
/**
 * Retrieve rWinSound index val.
 */
get_rWinSound_index_val(index,randomOrder[])
{
	// only one listed
	if(str_count(randomOrder,',') < 1)
		return str_to_num(randomOrder);

	// find preceding comma
	new search = str_find_num(randomOrder,',',index-1);

	// go until succeeding comma
	new extract[6];
	copyc(extract,5,randomOrder[search+1],',');

	return str_to_num(extract);
}

// gets the amount of orders in an order string
/**
 * Retrieve rWinSound amount.
 */
get_rWinSound_amount(randomOrder[])
{
	return str_count(randomOrder,',')+1;
}

// shuffle up our random order
/**
 * Shuffle rWinSound.
 */
stock shuffle_rWinSound(randomOrder[],len,avoid=-1)
{
	randomOrder[0] = 0;

	// fill up array with order indexes
	new order[MAX_WINSOUNDS], i;
	for(i=0;i<numWinSounds;i++) order[i] = i+1;

	// shuffle it
	SortCustom1D(order,numWinSounds,"sort_shuffle");

	// avoid a specific number as the starting number
	while(avoid > 0 && order[0] == avoid)
		SortCustom1D(order,numWinSounds,"sort_shuffle");

	// get them into a string
	for(i=0;i<numWinSounds;i++)
	{
		format(randomOrder,len,"%s%s%i",randomOrder,(i>0) ? "," : "",order[i]);
		set_localinfo("gg_winsound_order",randomOrder);
	}
}

// shuffle an array
/**
 * Sort shuffle.
 */
public sort_shuffle(elem1,elem2)
{
	return random_num(-1,1);
}

// clear all saved values

// ============================================================================
// PLAYER STATE, WARMUP AND AMMUNITION
// ============================================================================

/**
 * Clear values.
 */
clear_values(id,ignoreWelcome=0)
{
	// Invalidate pending season snapshot before direct player-state changes.
	gg_season_mutation_admit(0, "clear_values_progress");
	gg_progress_close(id);
	level[id] = 0;
	levelsThisRound[id] = 0;
	score[id] = 0;
	lvlWeapon[id][0] = 0;
	star[id] = 0;
	if(!ignoreWelcome) welcomed[id] = 0;
	page[id] = 0;
	lastKilled[id] = 0;
	respawn_timeleft[id] = 0;
	silenced[id] = 0;
	spawnSounds[id] = 1;
	spawnProtected[id] = 0;
	teamTimes[id][0] = 0.0;
	teamTimes[id][1] = 0.0;
	lastSwitch[id] = get_gametime();
	lastTeam[id] = 0;

	if(c4planter == id) c4planter = 0;

	remove_task(TASK_RESPAWN+id);
	remove_task(TASK_CHECK_DEATHMATCH+id);
	remove_task(TASK_REMOVE_PROTECTION+id);

	if(is_user_connected(id)) fm_set_rendering(id);

	return 1;
}

// clears a TEAM's values
/**
 * Clear team values.
 */
clear_team_values(team)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(0, "wip28_clear_team_values");
	if(team != 1 && team != 2) return;

	teamLevel[team] = 0;
	teamLvlWeapon[team][0] = 0;
	teamScore[team] = 0;
}

// possibly start a warmup round
/**
 * Start warmup.
 */
start_warmup()
{
	new warmup_value = get_pcvar_num(gg_warmup_timer_setting);

	// warmup is set to -13 after its finished if gg_warmup_multi is 0,
	// so this stops multiple warmups for multiple map iterations
	if(warmup_value > 0 && warmup != -13)
	{
		gg_match_started_at = -1.0;
		warmup = warmup_value;
		get_pcvar_string(gg_warmup_weapon,warmupWeapon,23);
		set_task_ex(0.1,"warmup_check",TASK_WARMUP_CHECK);

		// now that warmup is in effect, reset player weapons
		new player;
		for(player=1;player<=maxPlayers;player++)
		{
			if(is_user_connected(player))
			{
				// just joined for all intents and purposes
				change_level(player,-MAX_WEAPONS,1,_,1,0,0); // just joined, always score, don't play sounds, don't effect team
			}
		}

		// a single team update instead of for everyone
		if(get_pcvar_num(gg_teamplay))
		{
			teamplay_update_score(1,0);
			teamplay_update_score(2,0);
			teamplay_update_level(1,1);
			teamplay_update_level(2,1);
		}

		// clear leader display for warmup
		if(warmup > 0) ClearSyncHud(0,hudSyncLDisplay);
	}
}

// refresh a player's hegrenade stock
/**
 * Refresh nade.
 */
public refresh_nade(taskid)
{
	new id = taskid-TASK_REFRESH_NADE;

	// player left, player died, or GunGame turned off
	if(!is_user_connected(id) || !is_user_alive(id) || !ggActive) return;

	// on the grenade level, and lacking that aforementioned thing
	if(equal(lvlWeapon[id],HEGRENADE) && !user_has_weapon(id,CSW_HEGRENADE))
		ham_give_weapon(id,WEAPON_HEGRENADE);

	// get bots to use the grenade (doesn't work very well)
	if(is_user_bot(id))
	{
		engclient_cmd(id,WEAPON_HEGRENADE);
		client_cmd(id,WEAPON_HEGRENADE);
	}
}

// refill a player's ammo
/**
 * Refill ammo.
 */
stock refill_ammo(id,current=0)
{
	if(!is_user_alive(id)) return 0;

	// weapon-specific warmup, no ammo for knives only
	if(warmup > 0 && warmupWeapon[0] && equal(warmupWeapon,KNIFE))
		return 0;

	// get weapon name and index
	static fullName[24], curWpnName[24];
	new wpnid, curWpnMelee, curweapon = get_user_weapon(id);

	// re-init start of strings
	fullName[0] = 0;
	curWpnName[0] = 0;

	// we have a valid current weapon (stupid runtime errors)
	if(curweapon)
	{
		get_weaponname(curweapon,curWpnName,23);
		curWpnMelee = equal(curWpnName,WEAPON_KNIFE);
	}

	// if we are refilling our current weapon instead of our level weapon,
	// we actually have a current weapon, and this isn't a melee weapon or the
	// other alternative, our level weapon, is a melee weapon
	if(current && curweapon && (!curWpnMelee || equal(lvlWeapon[id],KNIFE)))
	{
		// refill our current weapon
		get_weaponname(curweapon,fullName,23);
		wpnid = curweapon;
	}
	else
	{
		// refill our level weapon
		formatex(fullName,23,"weapon_%s",lvlWeapon[id]);
		wpnid = get_weaponid(fullName);

		// so that we know for sure
		current = 0;
	}

	new armor = get_pcvar_num(gg_give_armor), helmet = get_pcvar_num(gg_give_helmet);

	// giving armor and helmets away like candy
	if(helmet) cs_set_user_armor(id,armor,CS_ARMOR_VESTHELM);
	else cs_set_user_armor(id,armor,CS_ARMOR_KEVLAR);

	// didn't find anything valid to refill somehow
	if(wpnid < 1 || wpnid > 30 || !fullName[0])
		return 0;

	// no reason to refill a melee weapon, or a bomb.
	// make use of our curWpnMelee cache here
	if((current && curWpnMelee) || wpnid == CSW_KNIFE || wpnid == CSW_C4)
		return 1;

	new ammo, wEnt;
	ammo = get_pcvar_num(gg_ammo_amount);

	// don't give away hundreds of grenades
	if(wpnid != CSW_HEGRENADE)
	{
		// set clip ammo
		wEnt = get_weapon_ent(id,wpnid);
		if(pev_valid(wEnt))
		{
			gg_shot_before_refill(id,wEnt,maxClip[wpnid]);
			cs_set_weapon_ammo(wEnt,maxClip[wpnid]);
		}

		// glock on the nade level
		if(wpnid == CSW_GLOCK18 && equal(lvlWeapon[id],HEGRENADE))
			cs_set_user_bpammo(id,CSW_GLOCK18,50);
		else
		{
			// set backpack ammo
			if(ammo > 0) cs_set_user_bpammo(id,wpnid,ammo);
			else cs_set_user_bpammo(id,wpnid,maxAmmo[wpnid]);
		}

		// update display if we need to
		if(curweapon == wpnid)
		{
			message_begin(MSG_ONE,gmsgCurWeapon,_,id);
			write_byte(1);
			write_byte(wpnid);
			write_byte(maxClip[wpnid]);
			message_end();
		}
	}

	// now do stupid grenade stuff
	else
	{
		// we don't have this nade yet
		if(!user_has_weapon(id,wpnid))
		{
			ham_give_weapon(id,fullName);
			remove_task(TASK_REFRESH_NADE+id);
		}

		if(get_pcvar_num(gg_nade_glock))
		{
			// set clip ammo
			new wEnt = get_weapon_ent(id,CSW_GLOCK18);
			if(pev_valid(wEnt))
			{
				gg_shot_before_refill(id,wEnt,20);
				cs_set_weapon_ammo(wEnt,20);
			}

			// set backpack ammo
			cs_set_user_bpammo(id,CSW_GLOCK18,50);

			new curweapon = get_user_weapon(id);

			// update display if we need to
			if(curweapon == CSW_GLOCK18)
			{
				message_begin(MSG_ONE,gmsgCurWeapon,_,id);
				write_byte(1);
				write_byte(CSW_GLOCK18);
				write_byte(20);
				message_end();
			}
		}

		if(get_pcvar_num(gg_nade_smoke) && !cs_get_user_bpammo(id,CSW_SMOKEGRENADE))
			ham_give_weapon(id,"weapon_smokegrenade");

		if(get_pcvar_num(gg_nade_flash) && !cs_get_user_bpammo(id,CSW_FLASHBANG))
			ham_give_weapon(id,"weapon_flashbang");
	}

	// keep melee weapon out if we had it out
	if(curweapon && curWpnMelee)
	{
		engclient_cmd(id,curWpnName);
		client_cmd(id,curWpnName);
	}

	return 1;
}

// show someone a welcome message
/**
 * Display welcome.
 */
public show_welcome(id)
{
	if(welcomed[id]) return;

	new menuid, keys;
	get_user_menu(id,menuid,keys);

	// another old-school menu opened
	if(menuid > 0)
	{
		// wait and try again
		set_task_ex(3.0,"show_welcome",id);
		return;
	}

	play_sound_by_cvar(id,gg_sound_welcome);

	new len = formatex(menuText,511,"\y%L\w^n",id,"WELCOME_MESSAGE_LINE1",GG_VERSION);
	len += formatex(menuText[len],511-len,"\d---------------\w^n");

	new special;
	if(get_pcvar_num(gg_knife_pro))
	{
		len += formatex(menuText[len],511-len,"%L^n",id,"WELCOME_MESSAGE_LINE2");
		special = 1;
	}
	if(get_pcvar_num(gg_turbo))
	{
		len += formatex(menuText[len],511-len,"%L^n",id,"WELCOME_MESSAGE_LINE3");
		special = 1;
	}
	if(get_pcvar_num(gg_knife_elite))
	{
		len += formatex(menuText[len],511-len,"%L^n",id,"WELCOME_MESSAGE_LINE4");
		special = 1;
	}
	if(get_pcvar_num(gg_dm) || get_cvar_num("csdm_active"))
	{
		len += formatex(menuText[len],511-len,"%L^n",id,"WELCOME_MESSAGE_LINE5");
		special = 1;
	}
	if(get_pcvar_num(gg_teamplay))
	{
		len += formatex(menuText[len],511-len,"%L^n",id,"WELCOME_MESSAGE_LINE6");
		special = 1;
	}

	if(special) len += formatex(menuText[len],511-len,"\d---------------\w^n");
	len += formatex(menuText[len],511-len,"%L^n",id,"WELCOME_MESSAGE_LINE7",weaponNum);
	len += formatex(menuText[len],511-len,"\d---------------\w^n");
	len += formatex(menuText[len],511-len,"%L",id,"WELCOME_MESSAGE_LINE8");
	len += formatex(menuText[len],511-len,"\d---------------\w^n");
	len += formatex(menuText[len],511-len,"%L",id,"PRESS_KEY_TO_CONTINUE");

	show_menu(id,1023,menuText,-1,"welcome_menu");
}

// show the required kills message
/**
 * Display required kills.
 */
stock show_required_kills(id,always_individual=0)
{
	// weapon-specific warmup, who cares
	if(warmup > 0 && warmupWeapon[0]) return 0;

	if(always_individual || !get_pcvar_num(gg_teamplay))
		return gungame_hudmessage(id,3.0,"%L: %i / %i",id,"REQUIRED_KILLS",score[id],get_level_goal(level[id],id));

	new player, myTeam = _:cs_get_user_team(id), goal = get_level_goal(teamLevel[myTeam],id);
	for(player=1;player<=maxPlayers;player++)
	{
		if(player == id || (is_user_connected(player) && _:cs_get_user_team(player) == myTeam))
			gungame_hudmessage(player,3.0,"%L: %i / %i",player,"REQUIRED_KILLS",teamScore[myTeam],goal);
	}

	return 1;
}

// player killed himself
/**
 * Handle player suicided processing.
 */
player_suicided(id)
{
	static name[32];

	// we still have protection (round ended, new one hasn't started yet)
	// or, suicide level downs are disabled
	if(roundEnded) return 0;

	// weapon-specific warmup, no one cares
	if(warmup > 0 && warmupWeapon[0]) return 0;

	// Independent rating penalty; do not record an additional rated death.
	gg_skill_suicide(id);
	if(!get_pcvar_num(gg_suicide_penalty)) return 0;

	if(!get_pcvar_num(gg_teamplay))
	{
		get_user_name(id,name,31);

		gungame_print(0,id,1,"%L",LANG_PLAYER_C,"SUICIDE_LEVEL_DOWN",name);

		// this is going to start a respawn counter HUD message
		if(get_pcvar_num(gg_dm) && (get_pcvar_num(gg_dm_countdown) & 2))
			return change_level(id,-1,_,0,1); // don't show message, always score

		// show with message
		return change_level(id,-1,_,_,1); // always score
	}
	else
	{
		new team = _:cs_get_user_team(id);
		if(team != 1 && team != 2) return 0;

		new penalty = get_level_goal(teamLevel[team],0);
		if(penalty > 0)
		{
			get_user_team(id,name,9);

			if(teamScore[team] - penalty < 0)
				gungame_print(0,id,1,"%L",LANG_PLAYER_C,"SUICIDE_LEVEL_DOWN_TEAM",name,(teamLevel[team] > 1) ? teamLevel[team]-1 : teamLevel[team]);
			else
				gungame_print(0,id,1,"%L",LANG_PLAYER_C,"SUICIDE_SCORE_DOWN_TEAM",name,penalty);

			return change_score(id,-penalty);
		}
	}

	return 0;
}

// player scored or lost a point

// ============================================================================
// SCORE AND LEVEL PROGRESSION
// ============================================================================

/**
 * Change score.
 */
stock change_score(id,value,refill=1,play_sounds=1,effect_team=1,always_score=0)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(0, "wip28_change_score");
	// don't bother scoring up on weapon-specific warmup
	if(warmup > 0 && warmupWeapon[0] && value > 0)
		return 0;

	// can't score!
	if(!always_score && !can_score(id))
		return 0;

	// already won, isn't important
	if(level[id] > weaponNum) return 0;

	gg_season_gameplay_mutation(0, "change_score");
	new oldScore = score[id], goal = get_level_goal(level[id],id);

	new teamplay = get_pcvar_num(gg_teamplay), team;
	if(teamplay) team = _:cs_get_user_team(id);

	// if this is going to level us
	if(score[id] + value >= goal)
	{
		new max_lvl = get_pcvar_num(gg_max_lvl);

		// already reached max levels this round
		if(!teamplay && !get_pcvar_num(gg_turbo) && max_lvl > 0 && levelsThisRound[id] >= max_lvl)
		{
			// put it as high as we can without leveling
			if(!gg_mutq_set_score(id,goal - 1)) return 0;
		}
		else if(!gg_mutq_set_score(id,score[id] + (value))) return 0;
	}
	else if(!gg_mutq_set_score(id,score[id] + (value))) return 0;

	gg_progress_add(gg_progress_open(id),GP_PROGRESS,max(0,min(score[id],goal)-oldScore));
	// check for level up
	if(score[id] >= goal)
	{
		if(!gg_mutq_set_score(id,0)) return 0;

		if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
			teamplay_update_score(team,score[id],id,1); // direct

		change_level(id,1,_,_,always_score,play_sounds);
		return 1;
	}

	// check for level down
	if(score[id] < 0)
	{
		// can't go down below level 1
		if(level[id] <= 1)
		{
			if(!gg_mutq_set_score(id,0)) return 0;

			if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
				teamplay_update_score(team,score[id],id,1); // direct

			new sdisplay = get_pcvar_num(gg_status_display);
			if(sdisplay == STATUS_KILLSLEFT || sdisplay == STATUS_KILLSDONE)
				status_display(id);

			if(value < 0) show_required_kills(id);
			return 0;
		}
		else
		{
			goal = get_level_goal(level[id] > 1 ? level[id]-1 : 1,id);

			if(!gg_mutq_set_score(id,(oldScore + value) + goal)) return 0; // carry over points
			if(score[id] < 0 && !gg_mutq_set_score(id,0)) return 0;

			if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
				teamplay_update_score(team,score[id],id,1); // direct

			change_level(id,-1,_,_,always_score);
			return -1;
		}
	}

	// refresh menus
	new menu;
	get_user_menu(id,menu,dummy[0]);
	if(menu == level_menu) show_level_menu(id);

	if(refill && get_pcvar_num(gg_refill_on_kill)) refill_ammo(id);

	if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
		teamplay_update_score(team,score[id],id,1); // direct

	if(value < 0) show_required_kills(id);
	else if(play_sounds) client_cmd(id,"spk ^"%s^"",KILL_DING_SOUND);

	new sdisplay = get_pcvar_num(gg_status_display);
	if(sdisplay == STATUS_KILLSLEFT || sdisplay == STATUS_KILLSDONE)
		status_display(id);

	return 0;
}

// player gained or lost a level
/**
 * Change level.
 */
stock change_level(id,value,just_joined=0,show_message=1,always_score=0,play_sounds=1,effect_team=1)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(0, "wip28_change_level");
	// can't score
	if(level[id] > 0 && !always_score && !can_score(id))
		return 0;

	// don't bother leveling up on weapon-specific warmup
	if(level[id] > 0 && warmup > 0 && warmupWeapon[0] && value > 0)
		return 0;

	gg_season_gameplay_mutation(1, "change_level");
	new oldLevel = level[id], oldValue = value;

	new teamplay = get_pcvar_num(gg_teamplay), team;
	if(teamplay) team = _:cs_get_user_team(id);

	// teamplay, on a valid team
	if(teamplay && (team == 1 || team == 2) && value != -MAX_WEAPONS) // ignore warmup reset
	{
		// not effecting team, but setting me to something that doesn't match team
		// OR
		// effecting team, and not even starting on same thing as team
		if((!effect_team && level[id] + value != teamLevel[team]) || (effect_team && level[id] != teamLevel[team]))
		{
			gg_log("error","MISSYNCH -- id: %i, value: %i, just_joined: %i, show_message: %i, always_score: %i, play_sounds: %i, effect_team: %i, team: %i, level: %i, teamlevel: %i, usertime: %i, score: %i, teamscore: %i, lvlweapon: %s, teamlvlweapon: %s",
				id,value,just_joined,show_message,always_score,play_sounds,effect_team,team,level[id],teamLevel[team],get_user_time(id,1),score[id],teamScore[team],lvlWeapon[id],teamLvlWeapon[team]);
		}
	}

	// this will put us below level 1
	if(level[id] + value < 1)
	{
		value = 1 - level[id]; // go down only to level 1

		// bottom out the score
		if(!gg_mutq_set_score(id,0)) return 0;

		if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
			teamplay_update_score(team,score[id],id,1); // direct
	}

	// going up
	if(value > 0)
	{
		new max_lvl = get_pcvar_num(gg_max_lvl);

		// already reached max levels for this round
		if(!teamplay && !get_pcvar_num(gg_turbo) && max_lvl > 0 && levelsThisRound[id] >= max_lvl)
			return 0;
	}

	// can't win on the warmup round
	if(level[id] + value > weaponNum && warmup > 0)
	{
		if(!gg_mutq_set_score(id,get_level_goal(level[id],id) - 1)) return 0;

		if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
			teamplay_update_score(team,score[id],id,1); // direct

		return 0;
	}

	gg_progress_transition(id,level[id]+value,!just_joined && !always_score);
	if(!gg_mutq_set_level(id,level[id] + value)) return 0;
	if(!just_joined)	levelsThisRound[id] += value;

	silenced[id] = 0; // for going to Glock->USP, for example

	// win???
	if(level[id] > weaponNum)
	{
		// already won, ignore this
		if(won) return 1;

		// bot, and not allowed to win
		if(is_user_bot(id) && get_pcvar_num(gg_ignore_bots) == 2 && !only_bots())
		{
			change_level(id,-value,just_joined,_,1); // always score
			return 1;
		}

		// cap out score
		if(!gg_mutq_set_score(id,get_level_goal(level[id],id))) return 0;

		if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
			teamplay_update_score(team,score[id],id,1); // direct

		if(teamplay && effect_team && (team == 1 || team == 2) && teamLevel[team] != level[id])
			teamplay_update_level(team,level[id],id,1); // direct

		// crown the winner
		win(id,lastKilled[id]);

		return 1;
	}

	// set weapon based on it
	get_level_weapon(level[id],lvlWeapon[id],23);
	gg_progress_open(id);

	// update the status display
	new sdisplay = get_pcvar_num(gg_status_display);
	if(sdisplay == STATUS_LEADERWPN) status_display(0); // to all
	else if(sdisplay) status_display(id); // only to me

	new nade = equal(lvlWeapon[id],HEGRENADE);

	// I'm a leader!
	if(warmup <= 0 && level[get_leader()] == level[id])
	{
		new sound_cvar;
		if(nade) sound_cvar = gg_sound_nade;
		else if(equal(lvlWeapon[id],KNIFE)) sound_cvar = gg_sound_knife;

		if(sound_cvar)
		{
			// only play sound if we reached this level first
			if(num_players_on_level(level[id]) == 1) play_sound_by_cvar(0,sound_cvar);
		}
	}

	// NOW play level up sounds, so that they potentially
	// override the global "Player is on X level" sounds

	if(play_sounds)
	{
		// level up!
		if(oldValue >= 0) play_sound_by_cvar(id,gg_sound_levelup);

		// level down :(
		else play_sound_by_cvar(id,gg_sound_leveldown);
	}

	// remember to modify changes
	new oldTeamLevel;
	if(team == 1 || team == 2) oldTeamLevel = teamLevel[team];

	if(teamplay && effect_team && (team == 1 || team == 2) && teamLevel[team] != level[id])
		teamplay_update_level(team,level[id],id);

	// refresh menus
	new player, menu;
	for(player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player)) continue;
		get_user_menu(player,menu,dummy[0]);

		if(menu == scores_menu) show_scores_menu(player);
		else if(menu == level_menu) show_level_menu(player);
		else if(player == id && menu == weapons_menu) show_weapons_menu(player);
	}

	// make sure we don't have more than required now
	new goal = get_level_goal(level[id],id);
	if(score[id] >= goal)
	{
		if(!gg_mutq_set_score(id,goal-1)) return 0; // 1 under

		if(teamplay && effect_team && (team == 1 || team == 2) && teamScore[team] != score[id])
			teamplay_update_score(team,score[id],id,1); // direct
	}

	new turbo = get_pcvar_num(gg_turbo);

	// give weapon right away?
	if((turbo || just_joined) && is_user_alive(id)) give_level_weapon(id);
	else show_progress_display(id); // still show display anyway

	// update the leader display (cvar check done in that function)
	if(!just_joined)
	{
		remove_task(TASK_LEADER_DISPLAY);
		show_leader_display();

		new Float:lead_sounds = get_pcvar_float(gg_lead_sounds);
		if(lead_sounds > 0.0 && (!teamplay || effect_team)) play_lead_sounds(id,oldLevel,lead_sounds);
	}

	new vote_setting = get_pcvar_num(gg_vote_setting), map_iterations = get_pcvar_num(gg_map_iterations);

	// the level to start a map vote on
	if(!voted && warmup <= 0 && vote_setting > 0
	&& level[id] >= weaponNum - (vote_setting - 1)
	&& mapIteration >= map_iterations && map_iterations > 0)
	{
		new mapCycleFile[64];
		get_gg_mapcycle_file(mapCycleFile,63);

		// start map vote?
		if(!mapCycleFile[0] || !file_exists(mapCycleFile))
		{
			voted = 1;

			// check for a custom vote
			new custom[256];
			get_pcvar_string(gg_vote_custom,custom,255);

			if(custom[0]) server_cmd(custom);
			else start_mapvote();
		}
	}

	// grab my name
	static name[32];
	if(!teamplay) get_user_name(id,name,31);

	// only calculate position if we didn't just join
	if(!just_joined && show_message)
	{
		if(teamplay)
		{
			// is the first call for this level change
			if((team == 1 || team == 2) && teamLevel[team] != oldTeamLevel)
			{
				new leaderLevel, numLeaders, leader = teamplay_get_lead_team(leaderLevel,numLeaders);

				// tied
				if(numLeaders > 1) gungame_print(0,id,1,"%L",LANG_PLAYER_C,"TIED_LEADER_TEAM",leaderLevel,teamLvlWeapon[team]);

				// leading
				else if(leader == team)
				{
					get_user_team(id,name,9);
					gungame_print(0,id,1,"%L",LANG_PLAYER_C,"LEADING_ON_LEVEL_TEAM",name,leaderLevel,teamLvlWeapon[team]);
				}

				// trailing
				else
				{
					get_user_team(id,name,9);
					gungame_print(0,id,1,"%L",LANG_PLAYER_C,"TRAILING_ON_LEVEL_TEAM",name,teamLevel[team],teamLvlWeapon[team]);
				}
			}
		}
		else
		{
			new leaderLevel, numLeaders, leader = get_leader(leaderLevel,numLeaders);

			// tied
			if(level[id] == leaderLevel && numLeaders > 1 && level[id] > 1)
			{
				if(numLeaders == 2)
				{
					new otherLeader;
					if(leader != id) otherLeader = leader;
					else
					{
						new player;
						for(player=1;player<=maxPlayers;player++)
						{
							if(is_user_connected(player) && level[player] == leaderLevel && player != id)
							{
								otherLeader = player;
								break;
							}
						}
					}

					static otherName[32];
					get_user_name(otherLeader,otherName,31);

					gungame_print(0,id,1,"%L",LANG_PLAYER_C,"TIED_LEADER_ONE",name,leaderLevel,lvlWeapon[id],otherName);
				}
				else
				{
					static numWord[16], digiWord[3], lang[3];
					num_to_word(numLeaders-1,numWord,15);
					trim(numWord);
					formatex(digiWord,2,"%i",numLeaders-1);

					new player;
					for(player=1;player<=maxPlayers;player++)
					{
						if(is_user_connected(player))
						{
							// use word for english, digit otherwise
							gg_get_effective_language(player,lang);
							gungame_print(player,id,1,"%L",player,"TIED_LEADER_MULTI",name,leaderLevel,lvlWeapon[id],equali(lang,"en") ? numWord : digiWord);	
						}
					}
				}
			}

			// I'M THE BEST!!!!!!!
			else if(leader == id && level[id] > 1)
			{
				gungame_print(0,id,1,"%L",LANG_PLAYER_C,"LEADING_ON_LEVEL",name,level[id],lvlWeapon[id]);
			}
		}
	}

	// teamplay, didn't grab name yet
	if(teamplay) get_user_name(id,name,31);

	// triple bonus!
	if(levelsThisRound[id] == 3)
	{
		new triple_on = get_pcvar_num(gg_triple_on);

		if(triple_on == 2 || (triple_on && !turbo))
		{
			star[id] = 1;

			new sound[64];
			get_pcvar_string(gg_sound_triple,sound,63);

			fm_set_user_maxspeed(id,fm_get_user_maxspeed(id)*1.5);

			if(sound[0]) engfunc(EngFunc_EmitSound,id,CHAN_VOICE,sound[6],VOL_NORM,ATTN_NORM,0,PITCH_NORM); // ignore sound/ prefix
			else engfunc(EngFunc_EmitSound,id,CHAN_VOICE,sound,VOL_NORM,ATTN_NORM,0,PITCH_NORM);

			set_pev(id,pev_effects,pev(id,pev_effects) | EF_BRIGHTLIGHT);
			fm_set_rendering(id,kRenderFxGlowShell,255,255,100,kRenderNormal,1);
			fm_set_user_godmode(id,1);

			message_begin(MSG_BROADCAST,SVC_TEMPENTITY);
			write_byte(22); // TE_BEAMFOLLOW
			write_short(id); // entity
			write_short(trailSpr); // sprite
			write_byte(20); // life
			write_byte(10); // width
			write_byte(255); // r
			write_byte(255); // g
			write_byte(100); // b
			write_byte(100); // brightness
			message_end();

			gungame_print(0,id,1,"%L",LANG_PLAYER_C,"TRIPLE_LEVELED",name);
			set_task_ex(10.0,"end_star",TASK_END_STAR+id);
		}
	}

	new ff_auto = get_pcvar_num(gg_ff_auto), ff = get_pcvar_num(mp_friendlyfire);

	// turn on FF?
	if(ff_auto && !ff && nade)
	{
		server_cmd("mp_friendlyfire 1"); // so console is notified
		set_pcvar_num(mp_friendlyfire,1); // so it changes instantly

		gungame_print(0,0,1,"%L",LANG_PLAYER_C,"FRIENDLYFIRE_ON");

		client_cmd(0,"spk ^"%s^"",BRASS_BELL_SOUND);
	}

	// turn off FF?
	else if(ff_auto && ff)
	{
		new keepFF, player;

		for(player=1;player<=maxPlayers;player++)
		{
			if(equal(lvlWeapon[player],HEGRENADE) || equal(lvlWeapon[player],KNIFE))
			{
				keepFF = 1;
				break;
			}
		}

		// no one is on nade or knife level anymore
		if(!keepFF)
		{
			server_cmd("mp_friendlyfire 0"); // so console is notified
			set_pcvar_num(mp_friendlyfire,0); // so it changes instantly
		}
	}

	// some bots are actually allergic to the chemicals used in HE grenades
	// Only skip the HE level when a following level exists. Never attempt
	// to advance beyond the configured weapon progression.
	if(!won && ggActive && is_user_bot(id) && get_pcvar_num(gg_bots_skipnade) && !get_pcvar_num(gg_teamplay) && equal(lvlWeapon[id],HEGRENADE))
	{
		if(level[id] < weaponNum)
			change_level(id,1);
		else if(get_pcvar_num(gg_log_matches))
			gg_log("gungame", "Bot HE skip ignored at final weapon level: slot=%d level=%d", id, level[id]);
	}

	return 1;
}

// forces a player to a level, skipping a lot of important stuff.
// it's assumed that this is used as a result of "id" being leveled
// up because his teammate leveled up in teamplay.
/**
 * Set level noifandsorbuts.
 */
stock set_level_noifandsorbuts(id,newLevel,play_sounds=1)
{
	// Invalidate pending season snapshot before direct player-state changes.
	gg_season_mutation_admit(0, "team_level_direct_progress");
	// okay, this is our only but
	if(!is_user_connected(id)) return 0;

	new oldLevel = level[id];

	gg_progress_transition(id,newLevel,true);
	gg_mutq_capture_player_field(id,"level",level[id],newLevel);
	level[id] = newLevel;
	gg_progress_open(id);
	get_level_weapon(level[id],lvlWeapon[id],23);

	if(play_sounds)
	{
		// level up!
		if(newLevel >= oldLevel) play_sound_by_cvar(id,gg_sound_levelup);

		// level down :(
		else play_sound_by_cvar(id,gg_sound_leveldown);
	}

	// refresh menus
	new player, menu;
	for(player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player)) continue;
		get_user_menu(player,menu,dummy[0]);

		if(menu == scores_menu) show_scores_menu(player);
		else if(menu == level_menu) show_level_menu(player);
	}

	// give weapon right away?
	if(get_pcvar_num(gg_turbo) && is_user_alive(id)) give_level_weapon(id);
	else show_progress_display(id); // still show display anyway

	return 1;
}

// get rid of a player's star
/**
 * Handle end star processing.
 */
public end_star(taskid)
{
	new id = taskid - TASK_END_STAR;
	if(id < 1 || id > maxPlayers || !is_user_connected(id)) return;
	if(!star[id]) return;

	star[id] = 0;
	//gungame_print(id,0,1,"Your star has run out!");

	if(is_user_alive(id))
	{
		fm_set_user_maxspeed(id,fm_get_user_maxspeed(id)/1.5);
		engfunc(EngFunc_EmitSound,id,CHAN_VOICE,"common/null.wav",VOL_NORM,ATTN_NORM,0,PITCH_NORM); // stop sound
		set_pev(id,pev_effects,pev(id,pev_effects) & ~EF_BRIGHTLIGHT);
		fm_set_rendering(id);
		fm_set_user_godmode(id,0);

		message_begin(MSG_BROADCAST,SVC_TEMPENTITY);
		write_byte(99); // TE_KILLBEAM
		write_short(id); // entity
		message_end();
	}
}

// give a player a weapon based on his level
/**
 * Give level weapon.
 */
stock give_level_weapon(id,notify=1,verify=1)
{
	if(!level[id]) { if(gg_debug_active(gg_debug_spawn,2)) gg_log("spawn","[GG-SQL-DEBUG] spawn weapon blocked slot=%i level=0",id); return 0; }
	if(!is_user_alive(id) || level[id] <= 0) return 0;

	// not warming up, didn't just win
	if(notify && warmup <= 0 && level[id] > 0 && level[id] <= weaponNum)
		show_progress_display(id);

	// stop attacks from bleeding over into the new weapon
	//client_cmd(id,"-attack;-attack2");

	// give CTs defuse kits on bomb maps
	if(bombMap && !get_pcvar_num(gg_block_objectives) && cs_get_user_team(id) == CS_TEAM_CT)
		cs_set_user_defuse(id,1);

	new armor = get_pcvar_num(gg_give_armor), helmet = get_pcvar_num(gg_give_helmet);

	// giving armor and helmets away like candy
	if(helmet) cs_set_user_armor(id,armor,CS_ARMOR_VESTHELM);
	else cs_set_user_armor(id,armor,CS_ARMOR_KEVLAR);

	new oldWeapon = get_user_weapon(id);

	static wpnName[24];
	new weapons = pev(id,pev_weapons), wpnid, alright, myCategory, hasMain;

	new ammo = get_pcvar_num(gg_ammo_amount),
	knife_elite = get_pcvar_num(gg_knife_elite),
	pickup_others = (get_pcvar_num(gg_pickup_others) && (!knife_elite || !levelsThisRound[id])),
	mainCategory = get_weapon_category(_,lvlWeapon[id]);

	new hasGlock, hasSmoke, hasFlash,
	nade_level = (equal(lvlWeapon[id],HEGRENADE)),
	nade_glock = get_pcvar_num(gg_nade_glock),
	nade_smoke = get_pcvar_num(gg_nade_smoke),
	nade_flash = get_pcvar_num(gg_nade_flash);

	new melee_only = ((warmup > 0 && warmupWeapon[0] && equal(warmupWeapon,KNIFE)) || (knife_elite && levelsThisRound[id] > 0));

	// remove stuff first
	for(wpnid=1;wpnid<31;wpnid++)
	{
		// don't have this, or it's the C4
		if(!(weapons & (1<<wpnid)) || wpnid == CSW_C4) continue;

		alright = 0;
		get_weaponname(wpnid,wpnName,23);

		if(melee_only)
		{
			if(wpnid == CSW_KNIFE)
			{
				alright = 1;
				hasMain = 1;
			}
		}
		else
		{
			replace_stringex(wpnName,23,"weapon_","");

			// this is our designated weapon
			if(equal(lvlWeapon[id],wpnName))
			{
				alright = 1;
				hasMain = 1;
			}

			// nade extras
			else if(nade_level)
			{
				if(nade_glock && wpnid == CSW_GLOCK18)
				{
					alright = 1;
					hasGlock = 1;
				}
				else if(nade_smoke && wpnid == CSW_SMOKEGRENADE)
				{
					alright = 1;
					hasSmoke = 1;
				}
				else if(nade_flash && wpnid == CSW_FLASHBANG)
				{
					alright = 1;
					hasFlash = 1;
				}
			}

			// get the tag back on there
			format(wpnName,23,"weapon_%s",wpnName);
		}

		// don't do anything about the knife
		if(wpnid != CSW_KNIFE)
		{
			// was it alright?
			if(alright)
			{
				// reset ammo
				if(wpnid != CSW_HEGRENADE && wpnid != CSW_FLASHBANG && wpnid != CSW_SMOKEGRENADE)
				{
					if(nade_level && nade_glock && wpnid == CSW_GLOCK18)
						cs_set_user_bpammo(id,CSW_GLOCK18,50);
					else
					{
						if(ammo > 0) cs_set_user_bpammo(id,wpnid,ammo);
						else cs_set_user_bpammo(id,wpnid,maxAmmo[wpnid]);
					}
				}
				else cs_set_user_bpammo(id,wpnid,1); // grenades
			}

			// we should probably remove this weapon
			else
			{
				myCategory = get_weapon_category(wpnid);

				// pistol in the way of glock, remove it
				if(nade_level && nade_glock && myCategory == 2) ham_strip_weapon(id,wpnName);
				else
				{
					// we aren't allowed to have any other weapons,
					// or this is in the way of the weapon that I want.
					if(!pickup_others || myCategory == mainCategory)
						ham_strip_weapon(id,wpnName);
				}
			}/*not alright*/
		}/*not a knife*/
	}/*wpnid for-loop*/

	// I should have a weapon but don't
	if(lvlWeapon[id][0] && !hasMain)
	{
		formatex(wpnName,23,"weapon_%s",lvlWeapon[id]);

		// give a player his weapon
		ham_give_weapon(id,wpnName);

		remove_task(TASK_REFRESH_NADE+id);

		if(!equal(lvlWeapon[id],HEGRENADE) && !equal(lvlWeapon[id],KNIFE))
		{
			wpnid = get_weaponid(wpnName);

			if(!wpnid) gg_log("error","INVALID WEAPON ID FOR ^"%s^"",lvlWeapon[id]);
			else
			{
				if(ammo > 0) cs_set_user_bpammo(id,wpnid,ammo);
				else cs_set_user_bpammo(id,wpnid,maxAmmo[wpnid]);
			}
		}
	}

	if(nade_level)
	{
		if(nade_glock && !hasGlock)
		{
			ham_give_weapon(id,WEAPON_GLOCK18);
			cs_set_user_bpammo(id,CSW_GLOCK18,50);
		}
		if(nade_smoke && !hasSmoke) ham_give_weapon(id,"weapon_smokegrenade");
		if(nade_flash && !hasFlash) ham_give_weapon(id,"weapon_flashbang");
	}

	new weapon = get_user_weapon(id);

	// using a knife probably
	if(melee_only || equal(lvlWeapon[id],KNIFE))
	{
		// draw knife on knife warmup and knife level... this is so that
		// the terrorist that spawns with the C4 won't be spawned with his
		// C4 selected, but instead his knife
		engclient_cmd(id,WEAPON_KNIFE);
		client_cmd(id,WEAPON_KNIFE);
	}

	// switch back to knife if we had it out. also don't do this when called
	// by the verification check, because their old weapon will obviously be
	// a knife and they will want to use their new one.
	else if(verify /*&& !notify*/ && oldWeapon)
	{
		get_weaponname(oldWeapon,wpnName,23);
		if(wpnName[0] && equal(wpnName,WEAPON_KNIFE))
		{
			engclient_cmd(id,wpnName);
			client_cmd(id,wpnName);
		}
		else if(lvlWeapon[id][0])
		{
			formatex(wpnName,23,"weapon_%s",lvlWeapon[id]);
			engclient_cmd(id,wpnName);
			client_cmd(id,wpnName);
		}
	}

	// switch to glock for nade level
	else if(weapon != CSW_KNIFE && equal(lvlWeapon[id],HEGRENADE) && nade_glock)
	{
		engclient_cmd(id,WEAPON_GLOCK18);
		client_cmd(id,WEAPON_GLOCK18);
	}

	// otherwise, switch to our new weapon
	else if(lvlWeapon[id][0])
	{
		formatex(wpnName,23,"weapon_%s",lvlWeapon[id]);
		engclient_cmd(id,wpnName);
		client_cmd(id,wpnName);
	}

	// make sure that we get this...
	if(verify)
	{
		remove_task(TASK_VERIFY_WEAPON+id);
		set_task_ex(1.0,"verify_weapon",TASK_VERIFY_WEAPON+id);
	}

	// remember burst or silenced status
	if(silenced[id])
	{
		if(equal(lvlWeapon[id],"usp") || equal(lvlWeapon[id],"m4a1"))
		{
			new wEnt = get_weapon_ent(id,_,lvlWeapon[id]);
			if(pev_valid(wEnt))
			{
				cs_set_weapon_silen(wEnt,1,0);

				// play draw with silencer animation
				if(lvlWeapon[id][0] == 'u') set_pev(id,pev_weaponanim,USP_DRAWANIM);
				else set_pev(id,pev_weaponanim,M4A1_DRAWANIM);
			}
		}
		else if(equal(lvlWeapon[id],"glock18") || equal(lvlWeapon[id],"famas"))
		{
			new wEnt = get_weapon_ent(id,_,lvlWeapon[id]);
			if(pev_valid(wEnt)) cs_set_weapon_burst(wEnt,1);
		}

		silenced[id] = 0;
	}

	return 1;
}

// verify that we have our stupid weapon
/**
 * Verify weapon.
 */
public verify_weapon(taskid)
{
	new id = taskid-TASK_VERIFY_WEAPON;

	// Weapon verification must not re-equip a player during winner display.
	if(id < 1 || id > maxPlayers || won || !ggActive) return;
	if(!is_user_alive(id)) return;

	static wpnName[24];
	formatex(wpnName,23,"weapon_%s",lvlWeapon[id]);
	new wpnid = get_weaponid(wpnName);

	if(!wpnid) return;

	// we don't have it, but we want it
	if(!user_has_weapon(id,wpnid)) give_level_weapon(id,0,0);
}

// ============================================================================
// MATCH LIFECYCLE
//
// win() freezes identities, duration and end reason before async SQL work.
// gg_finish_match() is guarded against duplicate completion.
// Mapchange/restart handlers are responsible for draining pending writes.
// ============================================================================

// ============================================================================
// MATCH COMPLETION AND WINNER PRESENTATION
// ============================================================================

/**
 * Handle win processing.
 */
win(winner,loser)
{
	gg_season_mutation_admit(0, "wip28_03_win");
	// we have an invalid winner here
	if(won || gg_sql_save_pending || !is_user_connected(winner) || !can_score(winner))
		return;

	// Freeze duration before asynchronous statistics and MOTD processing.
	// Capture identities BEFORE threaded SQL callbacks or reconnects.
	formatex(gg_history_match_id,charsmax(gg_history_match_id),"%d-%d-%d",
		get_systime(),random_num(1,2147483646),random_num(1,2147483646));
	get_gg_authid(winner,gg_history_winner,charsmax(gg_history_winner));
	gg_history_loser[0]=0;
	if(loser>0 && is_user_connected(loser))
		get_gg_authid(loser,gg_history_loser,charsmax(gg_history_loser));
	get_mapname(gg_history_map,charsmax(gg_history_map));
	gg_history_mode = get_pcvar_num(gg_teamplay) ? 1 : 0;
	gg_history_team = 0;
	if (gg_history_mode)
		gg_history_team = _:cs_get_user_team(winner);
	gg_history_ended_at = get_systime();
	gg_history_iteration = mapIteration;
	gg_history_queued = false;
	gg_end_reason_final = gg_end_reason_requested;
	gg_end_reason_requested = GG_END_NORMAL;
	new gg_reason_label[24];
	gg_end_reason_name(gg_end_reason_final,gg_reason_label,charsmax(gg_reason_label));
	copy(gg_history_reason,charsmax(gg_history_reason),gg_reason_label);
	gg_log("gungame","[GG-MATCH-END] reason=%s winner_slot=%d loser_slot=%d iteration=%d",gg_reason_label,winner,loser,mapIteration);
	gg_match_duration = -1;
	if(gg_match_started_at >= 0.0)
		gg_match_duration = floatround(get_gametime() - gg_match_started_at,floatround_floor);
	gg_history_duration = gg_match_duration;
	gg_match_started_at = -1.0;
	gg_match_finish_invoked = false;
	gg_restart_in_progress = false;
	gg_mapchange_dispatched = false;
	won = 1;
	roundEnded = 1;
	gg_health_match_active=true;
	gg_health_transition_logged=false;
	gg_health_transition_timeout_logged=false;
	gg_health_match_submitted=gg_health_submitted;
	gg_health_match_failed=gg_health_failed;
	gg_health_match_started=get_gametime();
	set_task_ex(9.5,"gg_health_match_report");

	server_cmd("sv_alltalk 1");
	client_cmd(0,"stopsound;speak null;mp3 stop");
	play_sound(0,winSounds[currentWinSound]);

	new map_iterations = get_pcvar_num(gg_map_iterations), restart,
	player, Float:chattime = floatmax(get_pcvar_float(gg_api_mp_chattime),10.0);

	// final playthrough, get ready for next map
	if(mapIteration >= map_iterations && map_iterations > 0)
	{
		set_nextmap();
		// Map change is scheduled after the match statistics have completed.

		// as of GG1.16, we always send a non-emessage intermission, because
		// other map changing plugins (as well as StatsMe) intercepting it
		// was causing problems.

		// as of GG1.20, we no longer do this because it closes the MOTD.

		// as of GG2.10, we use finale, which freezes players like the
		// intermission but doesn't otherwise do any intermission stuff.
		message_begin(MSG_ALL,SVC_FINALE);
		write_string(""); // although you could put a nice typewrite-style centersay here
		message_end();

		// godmode everyone
		new fullName[32];
		for(player=1;player<=maxPlayers;player++)
		{
			if(!is_user_alive(player)) continue;

			// finale won't stop players from shooting technically
			formatex(fullName,31,"weapon_%s",lvlWeapon[player]);
			ham_strip_weapon(player,fullName);

			fm_set_user_godmode(player,1);
		}
	}

	// get ready to go again!!
	else
	{
		restart = 1;

		// freeze and godmode everyone
		for(player=1;player<=maxPlayers;player++)
		{
			if(!is_user_connected(player)) continue;

			client_cmd(player,"-attack;-attack2");
			set_pev(player,pev_flags,pev(player,pev_flags) | FL_FROZEN);
			fm_set_user_godmode(player,1);
			set_pev(player,pev_viewmodel2,"");
		}
	}

	emessage_begin(MSG_ALL,gmsgHideWeapon);
	ewrite_byte((1<<0)|(1<<1)|(1<<3)|(1<<4)|(1<<5)|(1<<6)); // can't use (1<<2) or text disappears
	emessage_end();

	emessage_begin(MSG_ALL,gmsgCrosshair);
	ewrite_byte(0); // hide
	emessage_end();

	new winnerName[32], i, teamplay = get_pcvar_num(gg_teamplay);
	if(teamplay) get_user_team(winner,winnerName,9);
	else get_user_name(winner,winnerName,31);

	if(get_pcvar_num(gg_log_matches)) gg_log("gungame", "Match winner: %s iteration=%d", winnerName, mapIteration);
	// old-fashioned
	for(i=0;i<5;i++)
	{
		if(teamplay) gungame_print(0,winner,1,"%L!!",LANG_PLAYER_C,"WON_TEAM",winnerName);
		else gungame_print(0,winner,1,"%L!",LANG_PLAYER_C,"WON",winnerName);
	}

	// Preserve the end-of-match context until the SQL continuation completes.
	gg_sql_finish_loser = loser;
	gg_sql_finish_restart = restart;
	gg_sql_finish_chattime = chattime;
	gg_sql_finish_winner_userid = get_user_userid(winner);
	gg_sql_finish_loser_userid = (loser > 0 && is_user_connected(loser)) ? get_user_userid(loser) : 0;
	if(gg_backend == 1)
	{
		for(new slot=1;slot<=maxPlayers;slot++)
		{
			gg_sql_finish_userids[slot] = 0;
			gg_sql_finish_authids[slot][0] = 0;
			if(!is_user_connected(slot)) continue;
			gg_sql_finish_userids[slot] = get_user_userid(slot);
			get_gg_authid(slot,gg_sql_finish_authids[slot],31);
		}
	}
	for(new slot=1;slot<=maxPlayers;slot++)
	{
		if(!is_user_connected(slot) || !gg_activity_auth[slot][0]) continue;
		new CsTeams:activityTeam=cs_get_user_team(slot);
		if(activityTeam!=CS_TEAM_T && activityTeam!=CS_TEAM_CT) continue;
		gg_activity_values[slot][6]++;
		gg_activity_values[slot][7]++;
		gg_activity_save(slot);
	}
	stats_award_points(winner);
	if(!gg_sql_save_pending) gg_finish_match(winner,loser,restart,chattime);
}

/**
 * MATCH-HISTORY JOURNAL
 *
 * Each match produces an immutable SQL statement, written to a bounded
 * per-server disk journal before it is sent through SQL_ThreadQuery.
 * Journal entries are deleted only after a successful SQL callback.
 *
 * Important limitations:
 * - Journal uses connection-independent SQL string escaping.
 * - Temporary-file rename protects against partial final files, but no
 *   fsync is available and crash-proof durability is not guaranteed.
 * - Each AMXX server needs a stable serverip value for journal recovery.
 */
// mkdir returns a status code, not a boolean success value.
stock bool:gg_ensure_directory(const path[])
{
	if(!dir_exists(path)) mkdir(path);
	return dir_exists(path) != 0;
}

// Legacy root files remain readable until their SQL acknowledgement.
stock gg_match_journal_path(slot, path[], len)
{
	new datadir[192];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint = 216613626;
	for(new j=0;serverip[j];j++)
		fingerprint = (fingerprint ^ serverip[j]) * 16777619;
	formatex(path,len,"%s/gg_match_history_%08x_%d.txt",datadir,fingerprint,slot);
	if(file_exists(path)) return;
	formatex(path,len,"%s/gungame/sql_journal/gg_match_history_%08x_%d.txt",datadir,fingerprint,slot);
}
// Keep the canonical journal location; a fallback directory could hide
// occupied slots and break acknowledgement/replay ordering.
stock bool:gg_history_ensure_root()
{
	new datadir[192],root[256],journal[256];
	get_datadir(datadir,charsmax(datadir));
	if(!datadir[0] || strlen(datadir)>=charsmax(datadir))
	{
		gg_log("critical","[GG-HISTORY] invalid or truncated AMXX data directory");
		return false;
	}
	formatex(root,charsmax(root),"%s/gungame",datadir);
	formatex(journal,charsmax(journal),"%s/sql_journal",root);
	// Recheck the entire hierarchy once if a transient creation fails.
	for(new attempt=0;attempt<2;attempt++)
	{
		if(!gg_ensure_directory(datadir)) continue;
		if(!gg_ensure_directory(root)) continue;
		if(gg_ensure_directory(journal)) return true;
	}
	gg_log("critical","[GG-HISTORY] directory unavailable after retry: %s (data=%d root=%d journal=%d)",journal,dir_exists(datadir),dir_exists(root),dir_exists(journal));
	return false;
}
stock gg_history_kind(const statement[])
{
	if(contain(statement,"INSERT INTO `gg_players` ")==0) return 6;
	if(contain(statement,"INSERT INTO `gg_player_names` ")==0) return 7;
	if(contain(statement,"INSERT INTO `gg_player_countries` ")==0) return 8;
	if(contain(statement,"INSERT INTO `gg_player_sessions` ")==0) return 9;
	if(contain(statement,"INSERT INTO `gg_match_history` ")==0) return 1;
	if(contain(statement,"INSERT INTO `gg_stats_season_awards` ")==0) return 2;
	if(contain(statement,"INSERT INTO `gg_stats_season_players` ")==0) return 3;
	if(contain(statement,"INSERT INTO `gg_stats_seasons` ")==0) return 4;
	for(new i=0;i<2;i++)
	{
		if(!gg_extended_table[i][0]) continue;
		new prefix[96];
		formatex(prefix,charsmax(prefix),"INSERT INTO `%s` ",gg_extended_table[i]);
		if(contain(statement,prefix)==0) return 10+i;
	}
	for(new i=2;i<=3;i++)
	{
		if(!gg_extended_table[i][0]) continue;
		new prefix[96];
		formatex(prefix,charsmax(prefix),"INSERT INTO `%s` ",gg_extended_table[i]);
		if(contain(statement,prefix)==0) return 13+i-2;
	}
	if(gg_extended_table[5][0])
	{
		new prefix[96];
		formatex(prefix,charsmax(prefix),"INSERT INTO `%s` ",gg_extended_table[5]);
		if(contain(statement,prefix)==0) return 12;
	}
	if(sqlPlayersTable[0])
	{
		new prefix[160];
		formatex(prefix,charsmax(prefix),"INSERT INTO `%s` ",sqlPlayersTable);
		if(contain(statement,prefix)==0) return 5;
		formatex(prefix,charsmax(prefix),"DELETE FROM `%s` WHERE serverip=",sqlPlayersTable);
		if(contain(statement,prefix)==0) return 5;
	}
	return 0;
}
// Read the entire journal, not a read_file line (which has a native line limit).
stock bool:gg_history_read(const path[], statement[], capacity)
{
	new bytes=file_size(path,0);
	if(bytes<2 || bytes>capacity) return false;
	new file=fopen(path,"rb");
	if(!file) return false;
	new count=fread_blocks(file,statement,bytes,BLOCK_CHAR);
	fclose(file);
	if(count!=bytes || (statement[bytes-1]&255)!=10) return false;
	// BLOCK_CHAR may sign-extend bytes above 127 into Pawn cells.
	// Normalize to unsigned bytes without changing the UTF-8 byte stream.
	for(new i=0;i<bytes-1;i++)
	{
		statement[i]&=255;
		if(!statement[i]) return false;
	}
	statement[bytes-1]=0;
	return gg_history_kind(statement)!=0;
}
stock gg_history_persist(slot, const statement[])
{
	gg_season_mutation_admit(9, "gg_history_persist");
	if(!gg_history_ensure_root()) { gg_log("critical","[GG-HISTORY] cannot create SQL journal directory"); return 0; }
	new path[256];
	gg_match_journal_path(slot,path,charsmax(path));
	if(file_exists(path)) { gg_log("error","[GG-HISTORY] journal slot occupied: %s",path); return 0; }
	// Write to a temporary file in the same directory, then rename it.
	// This prevents replay from seeing a partially written final journal.
	new temporary[272];
	formatex(temporary,charsmax(temporary),"%s.tmp",path);
	if(file_exists(temporary)) delete_file(temporary);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new file = fopen(temporary,"wb");
	if(!file) { gg_log("error","[GG-HISTORY] journal open failed: %s",temporary); return 0; }
	new length=strlen(statement);
	new written=fwrite_blocks(file,statement,length,BLOCK_CHAR);
	new newline=fwrite(file,10,BLOCK_CHAR);
	fclose(file);
	static verified[GG_HISTORY_SQL_LENGTH];
	new bytes=file_size(temporary,0), mismatch=-1;
	new bool:read_ok=false;
	if(bytes==length+1) read_ok=gg_history_read(temporary,verified,sizeof verified);
	if(read_ok)
	{
		for(new i=0;i<length;i++)
		{
			if((statement[i]&255)!=verified[i]) { mismatch=i; break; }
		}
	}
	if(written!=length || !newline || bytes!=length+1 || !read_ok || mismatch!=-1)
	{
		gg_log("error","[GG-HISTORY] journal write failed: %s (kind=%d expected=%d written=%d newline=%d bytes=%d read=%d mismatch=%d)",temporary,gg_history_kind(statement),length,written,newline,bytes,read_ok,mismatch);
		delete_file(temporary);
		return 0;
	}
	if(!rename_file(temporary,path,1))
	{
		gg_log("error","[GG-HISTORY] journal rename failed: %s -> %s",temporary,path);
		return 0;
	}
	return file_exists(path);
}
/**
 * Escape a bounded match snapshot without a live SQL connection.
 * MySQL/MariaDB string-literal escaping for the supported SQL backend.
 * SQL_QuoteString is intentionally not used: a disconnected database
 * must not prevent a match from reaching its disk journal.
 */
stock gg_match_history_escape(output[], maxlen, const input[])
{
	new pos=0;
	for(new i=0;input[i];i++)
	{
		new c=input[i];
		if(c == 39 || c == 34 || c == 92 || c == 10 || c == 13 || c == 26)
		{
			if(pos+2 > maxlen) return -1;
			output[pos++] = 92;
			switch(c)
			{
				case 10: output[pos++] = 'n';
				case 13: output[pos++] = 'r';
				case 26: output[pos++] = 'Z';
				default: output[pos++] = c;
			}
		}
		else
		{
			if(pos+1 > maxlen) return -1;
			output[pos++] = c;
		}
	}
	output[pos] = 0;
	return pos;
}

stock gg_history_free_slot()
{
	new path[256];
	for(new i=0;i<GG_HISTORY_DISK_SIZE;i++)
	{
		gg_match_journal_path(i,path,charsmax(path));
		if(!file_exists(path)) return i;
	}
	return -1;
}
/**
 * Recover outstanding statements from a previous map/plugin instance.
 * The UNIQUE(serverip, match_id) SQL key makes replay idempotent.
 */
stock gg_history_replay()
{
	// Called at startup and periodically. Refill only when FIFO is empty:
	// this avoids queuing the same journal slot twice while a query is active.
	if(gg_history_write_pending || gg_history_queue_count > 0) return;
	if(!serverip[0] || gg_backend!=1 || !sqlInit || tuple==Empty_Handle) return;

	new path[256];
	static line[GG_HISTORY_SQL_LENGTH];
	for(new i=0;i<GG_HISTORY_DISK_SIZE;i++)
	{
		gg_match_journal_path(i,path,charsmax(path));
		if(!file_exists(path) || gg_history_rejected[i]) continue;
		if(gg_history_queue_count >= GG_HISTORY_QUEUE_SIZE) break;
		if(!gg_history_read(path,line,sizeof line))
		{
			gg_history_rejected[i]=true;
			gg_log("critical","[GG-HISTORY] invalid journal slot=%d; retained for inspection",i);
			continue;
		}
		new q=gg_history_queue_tail;
		copy(gg_history_sql[q],GG_HISTORY_SQL_LENGTH-1,line);
		gg_history_disk_slot[q]=i;
		gg_history_attempt[q]=0;
		gg_history_queue_tail=(gg_history_queue_tail+1)%GG_HISTORY_QUEUE_SIZE;
		gg_history_queue_count++;
	}
	if(gg_history_queue_count)
		gg_log("sql","[GG-HISTORY] replayed %d pending disk entries",gg_history_queue_count);
	gg_history_submit();
}
/**
 * Dispatch only the queue head. The callback validates generation and
 * queue position before acknowledging or advancing the FIFO.
 */
stock gg_history_submit()
{
	if(gg_lt_shutdown || gg_mapchange_dispatched || gg_history_write_pending || gg_history_queue_count <= 0) return;
	if(gg_backend != 1 || !sqlInit || tuple == Empty_Handle) return;
	new payload[2];
	payload[0] = gg_history_generation;
	payload[1] = gg_history_queue_head;
	remove_task(TASK_HISTORY_RETRY);
	gg_history_write_pending = true;
	gg_health_track();
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	SQL_ThreadQuery(tuple,"gghcb25",gg_history_sql[gg_history_queue_head],payload,sizeof payload);
}
public gg_history_retry()
{
	gg_history_submit();
}
public gg_history_recovery_tick()
{
	if(gg_backend != 1 || !sqlInit || tuple == Empty_Handle || !serverip[0]) return;
	if(gg_history_write_pending || gg_history_queue_count > 0) return;
	// Recover durable SQL statements left on disk after retry exhaustion,
	// temporary SQL failures or a partially full startup FIFO.
	gg_history_replay();
	if(gg_history_write_pending || gg_history_queue_count > 0) return;
	// Reconcile materialized monthly rows periodically, not just at startup.
	// Never queue a new reconciliation while pending journal work exists.
	new now=get_systime();
	if(now >= gg_month_sql_reconcile_at)
	{
		if(gg_month_reconcile_sql()) gg_month_sql_reconcile_at=now+600;
		else if(now-gg_history_recovery_last_log >= 60)
		{
			gg_history_recovery_last_log=now;
			gg_log("critical","[GG-MONTH] SQL reconciliation deferred; see journal diagnostics");
		}
	}
}
/**
 * Capture a single finalized match as a disk-backed SQL statement.
 * The snapshot was frozen in win(), before asynchronous callbacks.
 */
/**
 * Immutable File match snapshot, shared match_id with SQL history.
 * One file per completed match avoids append replay duplication. The file
 * is created before the SQL enqueue, so File and Dual do not depend on SQL.
 * A stable server fingerprint isolates independent game servers.
 * The ended_at timestamp determines the calendar month.
 */
stock bool:gg_history_write_file()
{
	if(!gg_history_match_id[0] || !gg_history_winner[0]) return false;
	new datadir[192], dir[240], path[320], temporary[336];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++)
		fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(dir,charsmax(dir),"%s/gungame",datadir);
	if(!gg_ensure_directory(dir)) return false;
	formatex(dir,charsmax(dir),"%s/gungame/match_history",datadir);
	if(!gg_ensure_directory(dir)) return false;
	new date[16];
	format_time(date,charsmax(date),"%Y-%m",gg_history_ended_at);
	formatex(dir,charsmax(dir),"%s/gungame/match_history/%08x",datadir,fingerprint);
	if(!gg_ensure_directory(dir)) return false;
	new monthdir[280];
	formatex(monthdir,charsmax(monthdir),"%s/%s",dir,date);
	if(!gg_ensure_directory(monthdir)) return false;
	formatex(path,charsmax(path),"%s/%s.tsv",monthdir,gg_history_match_id);
	// Do not accept an empty or truncated snapshot as a successful commit.
	if(file_exists(path))
	{
		new existing = fopen(path,"rt");
		if(existing)
		{
			new line[512];
			new bool:valid = (fgets(existing,line,charsmax(line)) > 0 && contain(line,gg_history_match_id) != -1);
			fclose(existing);
			if(valid) return true;
		}
		gg_log("critical","[GG-HISTORY] invalid existing match snapshot: %s",path);
		return false;
	}
	formatex(temporary,charsmax(temporary),"%s.tmp",path);
	if(file_exists(temporary)) delete_file(temporary);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(temporary,"wt");
	if(!fp) return false;
	// Snapshot fields are bounded by their capture buffers.
	fprintf(fp,"%s^t%s^t%d^t%s^t%d^t%s^t%s^t%s^t%d^t%d^t%d^n",
		serverip,gg_history_match_id,gg_history_iteration,gg_history_map,
		gg_history_mode,gg_history_reason,gg_history_winner,gg_history_loser,
		gg_history_team,gg_history_duration,gg_history_ended_at);
	fclose(fp);
	if(!rename_file(temporary,path,1))
	{
		delete_file(temporary);
		gg_log("critical","[GG-HISTORY] rename failed match=%s",gg_history_match_id);
		return false;
	}
	new verify=fopen(path,"rt");
	if(!verify) return false;
	new record[512];
	new bool:committed=(fgets(verify,record,charsmax(record))>0 && contain(record,gg_history_match_id)!=-1);
	fclose(verify);
	return committed;
}

/**
 * Immutable per-match monthly award ledger.
 * These are match award deltas, NOT complete monthly combat/rating totals.
 * The disk snapshot is authoritative for retry/reconciliation.
 */
/** Queue one idempotent SQL statement per completed match, using the existing
 * disk-backed SQL history FIFO and its restart replay mechanism. */
/**
 * Queue a journaled SQL statement. Each statement is replayed in FIFO
 * order after restart; SQL must be idempotent (INSERT ... SELECT recomputes
 * totals from the immutable awards ledger).
 */
stock bool:gg_month_sql_queue(const statement[])
{
	if(strlen(statement)>=GG_HISTORY_SQL_LENGTH || !gg_history_kind(statement)) return false;
	new disk=gg_history_free_slot();
	if(disk < 0) { gg_log("error","[GG-HISTORY] disk slots exhausted"); return false; }
	if(!gg_history_persist(disk,statement)) return false;
	// Disk overflow is durable; the existing recovery tick refills the FIFO.
	if(gg_history_queue_count >= GG_HISTORY_QUEUE_SIZE) return true;
	new slot=gg_history_queue_tail;
	copy(gg_history_sql[slot],GG_HISTORY_SQL_LENGTH-1,statement);
	gg_history_disk_slot[slot]=disk;
	gg_history_attempt[slot]=0;
	gg_history_queue_tail=(gg_history_queue_tail+1)%GG_HISTORY_QUEUE_SIZE;
	gg_history_queue_count++;
	if(gg_history_queue_count>gg_health_journal_peak) gg_health_journal_peak=gg_history_queue_count;
	gg_history_submit();
	return true;
}

/**
 * Crash-safe SQL reconciliation. All monthly materialized wins/points
 * are reconstructed from immutable, idempotent award rows after journal replay.
 * This query is journaled as well, so a failed reconnect cannot lose it.
 * It intentionally does not touch combat, rating or historic snapshots.
 */
stock bool:gg_month_reconcile_sql()
{
	if(gg_backend != 1 || !serverip[0]) return false;
	new escaped[140];
	if(gg_match_history_escape(escaped,charsmax(escaped),serverip)<0) return false;
	static query[GG_HISTORY_SQL_LENGTH];
	formatex(query,charsmax(query),
		"INSERT INTO `gg_stats_season_players` (serverip,season,authid,player_name,wins,points,kills,deaths,headshots,play_time,skill,rating,assists) SELECT serverip,season,authid,MAX(player_name),SUM(wins),SUM(points),SUM(kills),SUM(deaths),SUM(headshots),SUM(play_time),CAST(SUBSTRING_INDEX(GROUP_CONCAT(skill ORDER BY recorded_at DESC,match_id DESC),',',1) AS DECIMAL(16,5)),(SUM(kills)+0.5*SUM(assists))/GREATEST(1,SUM(deaths)),SUM(assists) FROM `gg_stats_season_awards` WHERE serverip='%s' GROUP BY serverip,season,authid ON DUPLICATE KEY UPDATE player_name=VALUES(player_name),wins=VALUES(wins),points=VALUES(points),kills=VALUES(kills),deaths=VALUES(deaths),headshots=VALUES(headshots),play_time=VALUES(play_time),skill=VALUES(skill),rating=VALUES(rating),assists=VALUES(assists)",escaped);




	if(!gg_month_sql_queue(query))
	{
		gg_log("critical","[GG-MONTH] cannot journal startup monthly reconciliation; retry on next initialization");
		return false;
	}
	formatex(query,charsmax(query),
		"INSERT INTO `gg_stats_seasons` (serverip,season,started_at,status) SELECT serverip,season,MIN(0),'open' FROM `gg_stats_season_awards` WHERE serverip='%s' GROUP BY serverip,season ON DUPLICATE KEY UPDATE season=VALUES(season)",escaped);



	if(!gg_month_sql_queue(query))
	{
		gg_log("critical","[GG-MONTH] cannot journal monthly season index; retry on next initialization");
		return false;
	}
	return true;
}

stock gg_month_player_snapshot(player, const auth[], &kills, &deaths, &headshots, &seconds, &Float:skill, &assists, &Float:rating)
{
	gg_season_mutation_admit(0, "wip28_03_gg_month_player_snapshot");
	kills=0; deaths=0; headshots=0; seconds=0; skill=0.0; assists=0; rating=0.0;
	if(player<1 || player>32 || !is_user_connected(player)) return;
	if(!equal(gg_month_auth[player],auth))
	{
		copy(gg_month_auth[player],31,auth);
		// Session counters start at zero on player initialization.
		arrayset(gg_month_combat_base[player],0,4);
		gg_month_time_base[player]=0;
		gg_month_assist_base[player]=0;
	}
	// The gg_combat array tracks this connection, independently of SQL/file persistence.
	new currentK=gg_combat[player][GCP_KILLS];
	new currentD=gg_combat[player][GCP_DEATHS];
	new currentH=gg_combat[player][GCP_HEADSHOTS];
	if(currentK<gg_month_combat_base[player][0] || currentD<gg_month_combat_base[player][1])
		arrayset(gg_month_combat_base[player],0,4);
	kills=max(0,currentK-gg_month_combat_base[player][0]);
	deaths=max(0,currentD-gg_month_combat_base[player][1]);
	headshots=max(0,currentH-gg_month_combat_base[player][2]);
	gg_month_combat_base[player][0]=currentK;
	gg_month_combat_base[player][1]=currentD;
	gg_month_combat_base[player][2]=currentH;
	if(gg_activity_auth[player][0])
	{
		gg_activity_account(player);
		new currentT=gg_activity_values[player][4];
		if(currentT<gg_month_time_base[player]) gg_month_time_base[player]=0;
		seconds=max(0,currentT-gg_month_time_base[player]);
		gg_month_time_base[player]=currentT;
	}
	assists=max(0,gg_month_assists[player]-gg_month_assist_base[player]);
	gg_month_assist_base[player]=gg_month_assists[player];
	// Performance rating (K+A/2)/max(1,D), NOT Elo skill.
	rating=float(kills)*1.0/float(max(1,deaths)) + float(assists)*0.5/float(max(1,deaths));
	if(gg_skill_auth[player][0]) skill=Float:gg_skill_state[player][0];
}

stock bool:gg_month_awards_sql(count,authids[][32],names[][32],wins[],points[],kills[],deaths[],hs[],seconds[],Float:skills[],assists[],Float:ratings[])
{
	if(gg_backend != 1 || !gg_history_match_id[0]) return true;
	if(gg_history_queue_count >= GG_HISTORY_QUEUE_SIZE-1) return false;
	new month[12],srv[140],mid[110],length;
	static sql[GG_HISTORY_SQL_LENGTH];
	format_time(month,charsmax(month),"%Y-%m",gg_history_ended_at);
	if(gg_month_replay_season[0]) copy(month,charsmax(month),gg_month_replay_season);
	if(gg_match_history_escape(srv,charsmax(srv),serverip)<0 || gg_match_history_escape(mid,charsmax(mid),gg_history_match_id)<0) return false;
	length=formatex(sql,charsmax(sql),"INSERT INTO `gg_stats_season_awards` (serverip,season,match_id,authid,player_name,wins,points,kills,deaths,headshots,play_time,skill,rating,assists,recorded_at) VALUES ");
	new rows=0;
	for(new i=0;i<count;i++)
	{
		if(!authids[i][0]) continue;
		new aid[80],name[80];
		if(gg_match_history_escape(aid,charsmax(aid),authids[i])<0 || gg_match_history_escape(name,charsmax(name),names[i])<0) return false;
		if(length+390>=charsmax(sql)) return false;
		length+=formatex(sql[length],charsmax(sql)-length,"%s('%s','%s','%s','%s','%s',%d,%d,%d,%d,%d,%d,%.5f,%.5f,%d,%d)",rows?",":"",srv,month,mid,aid,name,wins[i],points[i],kills[i],deaths[i],hs[i],seconds[i],skills[i],ratings[i],assists[i],gg_history_ended_at);
		rows++;
	}
	if(!rows) return true;
	add(sql,charsmax(sql)," ON DUPLICATE KEY UPDATE player_name=VALUES(player_name),wins=VALUES(wins),points=VALUES(points),kills=VALUES(kills),deaths=VALUES(deaths),headshots=VALUES(headshots),play_time=VALUES(play_time),skill=VALUES(skill),rating=VALUES(rating),assists=VALUES(assists),recorded_at=VALUES(recorded_at)");
	// First journal the immutable awards. Only after it has been acknowledged
	// will the FIFO send the second, idempotent materialization query.
	if(!gg_month_sql_queue(sql)) return false;
	static totals[GG_HISTORY_SQL_LENGTH];
	formatex(totals,charsmax(totals),
		"INSERT INTO `gg_stats_season_players` (serverip,season,authid,player_name,wins,points,kills,deaths,headshots,play_time,skill,rating,assists) SELECT serverip,season,authid,MAX(player_name),SUM(wins),SUM(points),SUM(kills),SUM(deaths),SUM(headshots),SUM(play_time),CAST(SUBSTRING_INDEX(GROUP_CONCAT(skill ORDER BY recorded_at DESC,match_id DESC),',',1) AS DECIMAL(16,5)),(SUM(kills)+0.5*SUM(assists))/GREATEST(1,SUM(deaths)),SUM(assists) FROM `gg_stats_season_awards` WHERE serverip='%s' AND season='%s' GROUP BY serverip,season,authid ON DUPLICATE KEY UPDATE player_name=VALUES(player_name),wins=VALUES(wins),points=VALUES(points),kills=VALUES(kills),deaths=VALUES(deaths),headshots=VALUES(headshots),play_time=VALUES(play_time),skill=VALUES(skill),rating=VALUES(rating),assists=VALUES(assists)",srv,month);




	if(!gg_month_sql_queue(totals))
	{
		// The awards insert is already journaled; never pretend the monthly
		// materialized table is current. A subsequent match may retry totals.
		gg_log("critical","[GG-MONTH] materialization journal full for month=%s; awards journal retained",month);
		return false;
	}
	return true;
}

/**
 * Recover the ORIGINAL immutable monthly award from disk.
 * Never rebuild an already-written match with live counters, which may have
 * advanced since the file was committed. This preserves idempotency.
 */
stock gg_month_tab_fields(const source[], fields[][], count, fieldSize)
{
	new remaining[320], tail[320];
	copy(remaining,charsmax(remaining),source);
	trim(remaining);
	for(new i=0;i<count;i++)
	{
		if(i==count-1) { copy(fields[i],fieldSize-1,remaining); return; }
		if(contain(remaining,"^t")<0) { fields[i][0]=0; remaining[0]=0; continue; }
		strtok(remaining,fields[i],fieldSize-1,tail,charsmax(tail),'^t',0);
		copy(remaining,charsmax(remaining),tail);
	}
}

/** Replay only the frozen match ledger, never mutable live counters. */
stock bool:gg_month_awards_replay_file(const path[])
{
	gg_season_mutation_admit(0, "wip28_03_gg_month_awards_replay_file");
	new file=fopen(path,"rt");
	if(!file) return false;
	new header[320], headerFields[5][64];
	if(!fgets(file,header,charsmax(header))) { fclose(file); return false; }
	gg_month_tab_fields(header,headerFields,5,64);
	if(!equal(headerFields[0],"MONTH_AWARDS_V3") || !equal(headerFields[1],serverip) || !equal(headerFields[3],gg_history_match_id))
	{
		fclose(file);
		gg_log("critical","[GG-MONTH] immutable ledger header mismatch: %s",path);
		return false;
	}
	new authids[32][32], names[32][32], wins[32],points[32],kills[32],deaths[32],hs[32],seconds[32];
	new Float:skills[32],Float:ratings[32]; new assists[32], row[320], fields[11][64];
	new count=0;
	while(!feof(file))
	{
		if(!fgets(file,row,charsmax(row))) break;
		trim(row);
		if(!row[0]) continue;
		if(count>=32) { fclose(file); return false; }
		gg_month_tab_fields(row,fields,11,64);
		if(!fields[0][0] || !fields[8][0] || !fields[9][0] || !fields[10][0])
		{
			fclose(file);
			gg_log("critical","[GG-MONTH] malformed immutable ledger row: %s",path);
			return false;
		}
		copy(authids[count],31,fields[0]); copy(names[count],31,fields[1]);
		wins[count]=str_to_num(fields[2]); points[count]=str_to_num(fields[3]);
		kills[count]=str_to_num(fields[4]); deaths[count]=str_to_num(fields[5]);
		hs[count]=str_to_num(fields[6]); seconds[count]=str_to_num(fields[7]);
		skills[count]=str_to_float(fields[8]); assists[count]=str_to_num(fields[9]); ratings[count]=str_to_float(fields[10]);
		count++;
	}
	fclose(file);
	if(count != str_to_num(headerFields[4]))
	{
		gg_log("critical","[GG-MONTH] immutable ledger row count mismatch: %s",path);
		return false;
	}
	return gg_month_awards_sql(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings);
}

/**
 * Emergency disconnect ledger: independent of the month_awards directory.
 * This is a best-effort second filesystem location, NOT a guarantee against
 * disk-full, permissions errors or a failed underlying filesystem.
 */
stock bool:gg_month_disconnect_emergency(count,authids[][32],names[][32],wins[],points[],kills[],deaths[],hs[],seconds[],Float:skills[],assists[],Float:ratings[])
{
	new datadir[192],path[300],tmp[308],first[320];
	get_datadir(datadir,charsmax(datadir));
	formatex(path,charsmax(path),"%s/gg_month_emergency_%s.tsv",datadir,gg_history_match_id);
	if(file_exists(path)) return true;
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(tmp,"wt");
	if(!fp) return false;
	new month[12];
	format_time(month,charsmax(month),"%Y-%m",gg_history_ended_at);
	fprintf(fp,"MONTH_AWARDS_V3^t%s^t%s^t%s^t%d^n",serverip,month,gg_history_match_id,count);
	for(new i=0;i<count;i++)
	{
		new safeName[32],safeAuth[32];
		copy(safeName,charsmax(safeName),names[i]);
		copy(safeAuth,charsmax(safeAuth),authids[i]);
		replace_all(safeName,charsmax(safeName),"^t"," ");
		replace_all(safeName,charsmax(safeName),"^n"," ");
		replace_all(safeAuth,charsmax(safeAuth),"^t"," ");
		fprintf(fp,"%s^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%.5f^t%d^t%.5f^n",safeAuth,safeName,wins[i],points[i],kills[i],deaths[i],hs[i],seconds[i],skills[i],assists[i],ratings[i]);
	}
	fclose(fp);
	if(!rename_file(tmp,path,1)) { delete_file(tmp); return false; }
	fp=fopen(path,"rt");
	if(!fp) return false;
	new bool:valid=(fgets(fp,first,charsmax(first))>0 && contain(first,gg_history_match_id)!=-1);
	fclose(fp);
	if(valid) gg_log("critical","[GG-MONTH] emergency disconnect ledger retained: %s",path);
	return valid;
}

/**
 * Restore an emergency ledger into the regular immutable month directory.
 * This works with File backend and Dual backend alike. Never replace an
 * existing canonical ledger: an existing file must be validated first.
 */
stock bool:gg_month_emergency_restore_file(const source[],const month[],const matchId[])
{
	new datadir[192],root[256],parent[300],target[360],tmp[368];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame",datadir);
	if(!gg_ensure_directory(root)) return false;
	formatex(root,charsmax(root),"%s/gungame/month_awards",datadir);
	if(!gg_ensure_directory(root)) return false;
	formatex(parent,charsmax(parent),"%s/%08x",root,fingerprint);
	if(!gg_ensure_directory(parent)) return false;
	formatex(root,charsmax(root),"%s/%s",parent,month);
	if(!gg_ensure_directory(root)) return false;
	formatex(target,charsmax(target),"%s/%s.tsv",root,matchId);
	if(file_exists(target))
	{
		new fp=fopen(target,"rt"),line[320],fields[5][64];
		if(!fp) return false;
		new bool:valid=bool:(fgets(fp,line,charsmax(line))>0);
		fclose(fp);
		if(!valid) return false;
		gg_month_tab_fields(line,fields,5,64);
		return equal(fields[0],"MONTH_AWARDS_V3") && equal(fields[1],serverip)
			&& equal(fields[2],month) && equal(fields[3],matchId);
	}
	new input=fopen(source,"rt");
	if(!input) return false;
	formatex(tmp,charsmax(tmp),"%s.tmp",target);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new output=fopen(tmp,"wt");
	if(!output) { fclose(input); return false; }
	new line[320],rows=0;
	while(fgets(input,line,charsmax(line)))
	{
		fputs(output,line);
		rows++;
	}
	fclose(input);
	fclose(output);
	if(rows<2) { delete_file(tmp); return false; }
	if(!rename_file(tmp,target,1)) { delete_file(tmp); return false; }
	new check=fopen(target,"rt"),header[320],fields[5][64];
	if(!check) return false;
	new bool:valid=bool:(fgets(check,header,charsmax(header))>0);
	fclose(check);
	if(!valid) return false;
	gg_month_tab_fields(header,fields,5,64);
	return equal(fields[0],"MONTH_AWARDS_V3") && equal(fields[1],serverip)
		&& equal(fields[2],month) && equal(fields[3],matchId);
}

/** Replay emergency disconnect ledgers after restart and periodically.
 * Files are deliberately retained: SQL journal acceptance is not SQL commit.
 * A future compaction pass may remove them only after confirmed delivery.
 */
/** Emergency replay completion is a verified full-pass result.
 * Canonical ledgers are the immutable source for SQL comparison receipts.
 * An emergency file must not be acknowledged merely because its SQL write
 * was scheduled, or because a previous pass completed some other file.
 */
stock bool:gg_season_emergency_replay_drained()
{
	if(gg_backend==1 && (!sqlInit || tuple==Empty_Handle)) return false;
	if(gg_health_pending!=0 || gg_season_sql_dispatch_total!=gg_season_sql_callback_total
		|| gg_season_sql_accounting_underflow>0) return false;
	if(gg_history_queue_count>0 || gg_history_write_pending || gg_month_verify_pending) return false;
	return true;
}

public gg_month_emergency_replay()
{
	if(gg_season_background_defer(GG_SEASON_DEFER_EMERGENCY)) return;
	new datadir[192],name[192],path[320],oldId[48],oldEnded=gg_history_ended_at;
	new bool:allVerified=true,seen=0,restored=0,unverified=0;
	get_datadir(datadir,charsmax(datadir));
	new handle=open_dir(datadir,name,charsmax(name));
	if(!handle) return;
	copy(oldId,charsmax(oldId),gg_history_match_id);
	do
	{
		if(contain(name,"gg_month_emergency_")!=0 || contain(name,".tsv")<0) continue;
		seen++;
		formatex(path,charsmax(path),"%s/%s",datadir,name);
		new fp=fopen(path,"rt"),line[320],fields[5][64];
		if(!fp) { allVerified=false; unverified++; continue; }
		new bool:valid=bool:(fgets(fp,line,charsmax(line))>0);
		fclose(fp);
		if(!valid) { allVerified=false; unverified++; continue; }
		gg_month_tab_fields(line,fields,5,64);
		if(!equal(fields[0],"MONTH_AWARDS_V3") || !equal(fields[1],serverip)
			|| !fields[2][0] || !fields[3][0])
		{
			// A foreign-server ledger is not this server's pending work.
			if(equal(fields[0],"MONTH_AWARDS_V3") && fields[1][0]
				&& !equal(fields[1],serverip)) { seen--; continue; }
			allVerified=false; unverified++; continue;
		}
		if(!gg_month_emergency_restore_file(path,fields[2],fields[3]))
		{
			gg_log("critical","[GG-MONTH] emergency File recovery deferred: %s",path);
			allVerified=false; unverified++; continue;
		}
		restored++;
		if(!gg_month_file_rebuild(fields[2]))
		{
			gg_log("critical","[GG-MONTH] File leaderboard recovery pending month=%s",fields[2]);
			allVerified=false; unverified++;
		}
		if(gg_backend==1)
		{
			new root[256],parent[300],canonical[384],fingerprint=216613626;
			for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
			formatex(root,charsmax(root),"%s/gungame/month_awards",datadir);
			formatex(parent,charsmax(parent),"%s/%08x/%s",root,fingerprint,fields[2]);
			formatex(canonical,charsmax(canonical),"%s/%s.tsv",parent,fields[3]);
			// A fresh receipt is only written by the independent SQL field verifier.
			if(!gg_dual_audit_receipt(canonical,0,false))
			{
				allVerified=false; unverified++;
				copy(gg_history_match_id,charsmax(gg_history_match_id),fields[3]);
				gg_history_ended_at=get_systime();
				copy(gg_month_replay_season,charsmax(gg_month_replay_season),fields[2]);
				if(!gg_month_awards_replay_file(path))
					gg_log("critical","[GG-MONTH] emergency SQL replay deferred: %s",path);
				gg_month_replay_season[0]=0;
			}
		}
		// Never delete immutable emergency ledgers here.
	} while(next_file(handle,name,charsmax(name)));
	close_dir(handle);
	copy(gg_history_match_id,charsmax(gg_history_match_id),oldId);
	gg_history_ended_at=oldEnded;
	// No files is not proof of completed recovery; a pending intent stays durable.
	// If SQL callbacks were scheduled this pass, wait for the next pass.
	if((gg_season_deferred_mask & GG_SEASON_DEFER_EMERGENCY) && seen>0
		&& restored==seen && allVerified && gg_season_emergency_replay_drained())
	{
		if(!gg_season_deferred_ack(GG_SEASON_DEFER_EMERGENCY))
			gg_log("critical","[GG-MONTH] emergency replay completion journal failed");
	}
	else if(gg_season_deferred_mask & GG_SEASON_DEFER_EMERGENCY)
		gg_log("stats","[GG-MONTH] emergency replay remains pending: seen=%d restored=%d unverified=%d drained=%d",seen,restored,unverified,gg_season_emergency_replay_drained());
}

/**
 * Verify the SQL rows against each immutable File ledger before replay.
 * One threaded SELECT at a time; missing or differing rows are repaired from
 * the original File ledger, never from mutable player counters.
 */
/**
 * Reconcile immutable Match/MOTD snapshots with SQL by match_id.
 * A SQL acknowledgement is not proof of a matching historical snapshot.
 * At most one asynchronous SELECT is outstanding. Missing match rows are
 * rebuilt from the immutable file and queued through the durable SQL journal.
 * MOTD missing rows are logged for repair: rebuilding participant rows from
 * the old SQL MOTD expressions would silently corrupt their frozen values.
 */
/** Persist traversal cursors, not SQL-success claims. Receipts remain
 * the only positive per-record evidence; an interrupted scan resumes from
 * the last dispatched path, and the next wrap revisits earlier entries.
 */
stock gg_dual_audit_checkpoint_path(output[],maxlen)
{
	new datadir[192],root[256],fingerprint=216613626;
	get_datadir(datadir,charsmax(datadir));
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame/dual_audit",datadir);
	if(!dir_exists(root)) mkdir(root);
	formatex(output,maxlen,"%s/%08x-cursor.tsv",root,fingerprint);
}
stock gg_dual_audit_checkpoint_save()
{
	if(!serverip[0]) return;
	new path[320],tmp[340];
	gg_dual_audit_checkpoint_path(path,charsmax(path));
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(tmp,"wt");
	if(!fp) return;
	fprintf(fp,"GG_DUAL_CURSOR_V1^t%s^n",serverip);
	fprintf(fp,"%s^n%s^n%s^n",gg_month_sql_last_path,gg_dual_history_last_path[0],gg_dual_history_last_path[1]);
	fclose(fp);
	if(!rename_file(tmp,path,1)) delete_file(tmp);
}
stock gg_dual_audit_checkpoint_load()
{
	if(!serverip[0]) return;
	new path[320],line[512],fields[2][128];
	gg_dual_audit_checkpoint_path(path,charsmax(path));
	new fp=fopen(path,"rt");
	if(!fp) return;
	if(!fgets(fp,line,charsmax(line))) { fclose(fp); return; }
	gg_month_tab_fields(line,fields,2,128);
	if(!equal(fields[0],"GG_DUAL_CURSOR_V1") || !equal(fields[1],serverip)) { fclose(fp); return; }
	if(fgets(fp,line,charsmax(line))) trim(line),copy(gg_month_sql_last_path,charsmax(gg_month_sql_last_path),line);
	if(fgets(fp,line,charsmax(line))) trim(line),copy(gg_dual_history_last_path[0],383,line);
	if(fgets(fp,line,charsmax(line))) trim(line),copy(gg_dual_history_last_path[1],383,line);
	fclose(fp);
}
stock gg_dual_audit_receipt_invalidate(const path[])
{
	new receipt[420]; formatex(receipt,charsmax(receipt),"%s.verified",path);
	if(file_exists(receipt)) delete_file(receipt);
}
public gg_dual_audit_periodic()
{
	if(gg_backend_dual && sqlInit && serverip[0]) gg_dual_audit_inventory(0);
	gg_dual_audit_checkpoint_save();
}

/** Durable per-snapshot evidence of a successful SQL SELECT comparison.
 * A receipt is point-in-time evidence, NOT proof that SQL cannot later change.
 * Keep the receipt next to its immutable source and invalidate on source changes.
 */
stock bool:gg_dual_audit_receipt(const path[],kind,bool:writeReceipt)
{
	new receipt[420],line[512],fields[5][128];
	formatex(receipt,charsmax(receipt),"%s.verified",path);
	new size=file_size(path,0),modified=GetFileTime(path,FileTime_LastChange);
	if(size<=0 || modified<=0) return false;
	if(!writeReceipt)
	{
		new fp=fopen(receipt,"rt");
		if(!fp) return false;
		new bool:valid=bool:(fgets(fp,line,charsmax(line))>0);
		fclose(fp);
		if(!valid) return false;
		gg_month_tab_fields(line,fields,5,128);
		return GetFileTime(receipt,FileTime_LastChange)>0 && get_systime()-GetFileTime(receipt,FileTime_LastChange)<=3600
			&& equal(fields[0],"GG_SQL_VERIFIED_V1") && equal(fields[1],serverip)
			&& str_to_num(fields[2])==kind && str_to_num(fields[3])==size
			&& str_to_num(fields[4])==modified;
	}
	new tmp[440]; formatex(tmp,charsmax(tmp),"%s.tmp",receipt);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(tmp,"wt");
	if(!fp) return false;
	fprintf(fp,"GG_SQL_VERIFIED_V1^t%s^t%d^t%d^t%d^n",serverip,kind,size,modified);
	fclose(fp);
	if(!rename_file(tmp,receipt,1)) { delete_file(tmp); return false; }
	return true;
}

/** Order-independent archive traversal. Directory enumeration order is
 * unspecified; numerical offsets can skip records when files are added or
 * removed. Select the lexicographically next path, wrapping after the last.
 * The scan covers all YYYY-MM directories, independent of OS enumeration order.
 * The last path is only a scheduling cursor, NEVER evidence of SQL success.
 */
stock bool:gg_archive_next_path(kind,const lastPath[],output[],maxlen)
{
	new datadir[192],root[320],month[64],name[192],dir[352],path[384];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame/%s/%08x",datadir,
		kind==0 ? "month_awards" : (kind==1 ? "match_history" : "motd_history"),fingerprint);
	new months=open_dir(root,month,charsmax(month));
	if(!months) return false;
	new first[384],next[384];
	do
	{
		if(strlen(month)!=7 || month[4]!='-' || month[0]<'0' || month[0]>'9') continue;
		formatex(dir,charsmax(dir),"%s/%s",root,month);
		if(!dir_exists(dir)) continue;
		new entries=open_dir(dir,name,charsmax(name));
		if(!entries) continue;
		do
		{
			new n=strlen(name);
			if(n<5 || !equal(name[n-4],".tsv") || equal(name,"leaderboard.tsv")) continue;
			formatex(path,charsmax(path),"%s/%s",dir,name);
			if(!file_exists(path)) continue;
			if(!first[0] || strcmp(path,first)<0) copy(first,charsmax(first),path);
			if((!lastPath[0] || strcmp(path,lastPath)>0)
				&& (!next[0] || strcmp(path,next)<0)) copy(next,charsmax(next),path);
		} while(next_file(entries,name,charsmax(name)));
		close_dir(entries);
	} while(next_file(months,month,charsmax(month)));
	close_dir(months);
	if(next[0]) copy(output,maxlen,next);
	else if(first[0]) copy(output,maxlen,first);
	else return false;
	return true;
}

/** A complete, immutable File-side inventory for audit evidence.
 * This is deliberately separate from the rolling SQL repair scanners. It counts
 * every regular ledger across every YYYY-MM directory, rejects unreadable or
 * malformed snapshots and emits a durable inventory report. A File inventory
 * alone is NOT SQL verification; the report says so explicitly.
 */
stock bool:gg_dual_audit_inventory(id)
{
	new datadir[192],root[320],month[64],name[192],dir[352],path[384];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	new counts[3],bad[3],confirmed[3],bool:complete=true;
	for(new kind=0;kind<3;kind++)
	{
		formatex(root,charsmax(root),"%s/gungame/%s/%08x",datadir,
			kind==0 ? "month_awards" : (kind==1 ? "match_history" : "motd_history"),fingerprint);
		if(!dir_exists(root)) continue;
		new months=open_dir(root,month,charsmax(month));
		if(!months) { complete=false; bad[kind]++; continue; }
		do
		{
			if(strlen(month)!=7 || month[4]!='-') continue;
			formatex(dir,charsmax(dir),"%s/%s",root,month);
			if(!dir_exists(dir)) continue;
			new entries=open_dir(dir,name,charsmax(name));
			if(!entries) { complete=false; bad[kind]++; continue; }
			do
			{
				new n=strlen(name);
				if(n<5 || !equal(name[n-4],".tsv")) continue;
				if(kind==0 && equal(name,"leaderboard.tsv")) continue;
				formatex(path,charsmax(path),"%s/%s",dir,name);
				counts[kind]++;
				new fp=fopen(path,"rt");
				if(!fp) { complete=false; bad[kind]++; continue; }
				new line[768],bool:valid=bool:(fgets(fp,line,charsmax(line))>0);
				fclose(fp);
				if(valid)
				{
					if(kind==0) valid=bool:(contain(line,"MONTH_AWARDS_V3") == 0);
					else if(kind==1) valid=bool:(contain(line,serverip) == 0);
					else valid=bool:(contain(line,"match_id") >= 0);
				}
				if(!valid) { complete=false; bad[kind]++; }
				else if(gg_dual_audit_receipt(path,kind,false)) confirmed[kind]++;
			} while(next_file(entries,name,charsmax(name)));
			close_dir(entries);
		} while(next_file(months,month,charsmax(month)));
		close_dir(months);
	}
	new reportdir[256],report[320];
	formatex(reportdir,charsmax(reportdir),"%s/gungame/dual_audit",datadir);
	if(!gg_ensure_directory(reportdir)) complete=false;
	formatex(report,charsmax(report),"%s/%08x-inventory.tsv",reportdir,fingerprint);
	new tmp[352];formatex(tmp,charsmax(tmp),"%s.tmp",report);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(tmp,"wt");
	if(!fp) { console_print(id,"[GG-DUAL] inventory report could not be written"); return false; }
	fprintf(fp,"DUAL_AUDIT_INVENTORY_V1\t%s\t%d\n",serverip,get_systime());
	fprintf(fp,"type\tfiles\tinvalid\n");
	fprintf(fp,"month\t%d\t%d\n",counts[0],bad[0]);
	fprintf(fp,"match\t%d\t%d\n",counts[1],bad[1]);
	fprintf(fp,"motd\t%d\t%d\n",counts[2],bad[2]);
	fprintf(fp,"file_inventory_complete\t%d\n",complete);
	fprintf(fp,"sql_confirmed_month\t%d\n",confirmed[0]);
	fprintf(fp,"sql_confirmed_match\t%d\n",confirmed[1]);
	fprintf(fp,"sql_confirmed_motd\t%d\n",confirmed[2]);
	new bool:allVerified=complete && gg_backend_dual && sqlInit && !gg_dual_history_pending
		&& !gg_month_verify_pending && !gg_history_queue_count && !gg_history_write_pending
		&& counts[0]+counts[1]+counts[2]>0 && counts[0]==confirmed[0] && counts[1]==confirmed[1] && counts[2]==confirmed[2];
	fprintf(fp,"sql_end_to_end_verified\t%d\n",allVerified);
	fprintf(fp,"audit_status\t%s\n",allVerified ? "COMPLETE" : "INCOMPLETE");
	fprintf(fp,"note\tReceipts expire after 3600 seconds; SQL must be rechecked periodically\n");
	fprintf(fp,"note\tPoint-in-time SQL evidence only; rerun verification after SQL changes\n");
	fprintf(fp,"note\tFile inventory is not proof of SQL parity; rolling SQL scans remain asynchronous\n");
	fclose(fp);
	if(!rename_file(tmp,report,1)) { console_print(id,"[GG-DUAL] inventory report rename failed"); return false; }
	console_print(id,"[GG-DUAL] inventory month=%d/%d match=%d/%d MOTD=%d/%d (total/invalid)",
		counts[0],bad[0],counts[1],bad[1],counts[2],bad[2]);
	console_print(id,"[GG-DUAL] File inventory %s; SQL receipts month=%d/%d match=%d/%d MOTD=%d/%d; all=%d. Report: %s",
		complete ? "COMPLETE" : "INCOMPLETE",confirmed[0],counts[0],confirmed[1],counts[1],confirmed[2],counts[2],allVerified,report);
	return complete;
}

/** Show observable progress without confusing a successful SELECT with full dual consistency. */
public gg_dual_audit_cmd(id,level,cid)
{
	if(id && !cmd_access(id,level,cid,1)) return PLUGIN_HANDLED;
	new argument[16];
	read_argv(1,argument,charsmax(argument));
	if(equali(argument,"inventory"))
	{
		gg_dual_audit_inventory(id);
		return PLUGIN_HANDLED;
	}
	if(equali(argument,"scan"))
	{
		gg_month_sql_replay_files();
		gg_dual_match_verify_clock+=6; // explicit scan advances retry eligibility
		gg_dual_history_scan();
	}
	console_print(id,"[GG-DUAL] backend=%d dual=%d sqlReady=%d pendingHistory=%d queuedSQL=%d activeSQL=%d",
		gg_backend,gg_backend_dual,sqlInit,gg_dual_history_pending,gg_history_queue_count,gg_history_write_pending);
	console_print(id,"[GG-DUAL] month checked=%d clean=%d mismatch=%d pendingQuery=%d",
		gg_dual_audit_checked[0],gg_dual_audit_clean[0],gg_dual_audit_mismatch[0],gg_month_verify_pending);
	console_print(id,"[GG-DUAL] match checked=%d clean=%d mismatch=%d pendingReverify=%d/%d",
		gg_dual_audit_checked[1],gg_dual_audit_clean[1],gg_dual_audit_mismatch[1],gg_dual_match_verify_count,GG_MATCH_REVERIFY_CAP);
	console_print(id,"[GG-DUAL] MOTD checked=%d clean=%d mismatch=%d errors=%d lastClean=%d",
		gg_dual_audit_checked[2],gg_dual_audit_clean[2],gg_dual_audit_mismatch[2],gg_dual_audit_errors,gg_dual_audit_last_success);
	console_print(id,"[GG-DUAL] Run gg_dual_audit inventory for per-file SQL receipts; a receipt proves only a successful historical comparison.");
	return PLUGIN_HANDLED;
}

/** Queue a distinct immutable match for later SQL re-verification. */
stock bool:gg_dual_match_verify_add(const path[], const matchId[])
{
	for(new i=0;i<gg_dual_match_verify_count;i++)
		if(equal(gg_dual_match_verify_ids[i],matchId) && equal(gg_dual_match_verify_files[i],path))
			return true;
	if(gg_dual_match_verify_count>=GG_MATCH_REVERIFY_CAP)
	{
		gg_log("critical","[GG-DUAL-HISTORY] Match verification queue full; periodic file scan will retry match=%s",matchId);
		return false;
	}
	new index=gg_dual_match_verify_count++;
	copy(gg_dual_match_verify_files[index],383,path);
	copy(gg_dual_match_verify_ids[index],47,matchId);
	gg_dual_match_verify_attempts[index]=0;
	gg_dual_match_verify_next[index]=0;
	return true;
}

stock gg_dual_match_verify_remove(index)
{
	if(index<0 || index>=gg_dual_match_verify_count) return;
	for(new i=index;i<gg_dual_match_verify_count-1;i++)
	{
		copy(gg_dual_match_verify_files[i],383,gg_dual_match_verify_files[i+1]);
		copy(gg_dual_match_verify_ids[i],47,gg_dual_match_verify_ids[i+1]);
		gg_dual_match_verify_attempts[i]=gg_dual_match_verify_attempts[i+1];
		gg_dual_match_verify_next[i]=gg_dual_match_verify_next[i+1];
	}
	gg_dual_match_verify_count--;
}

/** Serial SQLx reads; a bounded queue supports multiple pending corrections. */
public gg_dual_match_reverify_tick()
{
	gg_dual_match_verify_clock++;
	gg_dual_history_scan();
}

public gg_dual_history_scan()
{
	if(gg_backend != 1 || !gg_backend_dual || !sqlInit || tuple == Empty_Handle
		|| gg_dual_history_pending || gg_history_queue_count || gg_history_write_pending) return;
	// Rotate eligible pending verifications; one threaded SQL SELECT at a time.
	for(new i=0;i<gg_dual_match_verify_count;i++)
	{
		if(gg_dual_match_verify_next[i]>gg_dual_match_verify_clock) continue;
		if(!file_exists(gg_dual_match_verify_files[i]))
		{
			gg_log("critical","[GG-DUAL-HISTORY] verification source missing match=%s",gg_dual_match_verify_ids[i]);
			gg_dual_match_verify_next[i]=gg_dual_match_verify_clock+6;
			continue;
		}
		new srv[140],mid[110],statement[512];
		if(gg_match_history_escape(srv,charsmax(srv),serverip)<0
			|| gg_match_history_escape(mid,charsmax(mid),gg_dual_match_verify_ids[i])<0) continue;
		formatex(statement,charsmax(statement),
			"SELECT iteration,played_map,mode,end_reason,winner_authid,loser_authid,winning_team,duration_seconds,ended_at FROM `gg_match_history` WHERE serverip='%s' AND match_id='%s'",srv,mid);
		gg_dual_history_kind=0;
		copy(gg_dual_history_file,charsmax(gg_dual_history_file),gg_dual_match_verify_files[i]);
		copy(gg_dual_history_match,charsmax(gg_dual_history_match),gg_dual_match_verify_ids[i]);
		gg_dual_history_pending=true;
		gg_dual_audit_checkpoint_save();
		gg_health_track();
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		SQL_ThreadQuery(tuple,"gg_dual_history_checked",statement);
		return;
	}
	for(new pass=0;pass<2;pass++)
	{
		new kind=(gg_dual_history_next_kind+pass)%2;
		new path[384],first[768],matchId[48];
		if(!gg_archive_next_path(kind+1,gg_dual_history_last_path[kind],path,charsmax(path))) continue;
		new fp=fopen(path,"rt");
		if(!fp) { gg_log("critical","[GG-DUAL-HISTORY] cannot read %s",path); continue; }
		new bool:readok=bool:(fgets(fp,first,charsmax(first))>0);
		fclose(fp);
		if(!readok) { gg_log("critical","[GG-DUAL-HISTORY] empty source %s",path); continue; }
		if(kind==0)
		{
			new fields[2][80]; gg_month_tab_fields(first,fields,2,80);
			if(!equal(fields[0],serverip) || !fields[1][0])
			{
				gg_log("critical","[GG-DUAL-HISTORY] invalid match source %s",path);
				copy(gg_dual_history_last_path[kind],383,path);
				continue;
			}
			copy(matchId,charsmax(matchId),fields[1]);
		}
		else
		{
			if(contain(first,"match_id")<0)
			{
				gg_log("critical","[GG-DUAL-HISTORY] invalid MOTD source %s",path);
				copy(gg_dual_history_last_path[kind],383,path);
				continue;
			}
			new filename[192];
			new slash=-1;
			for(new j=0;path[j];j++) if(path[j]=='/') slash=j;
			copy(filename,charsmax(filename),path[slash+1]);
			new n=strlen(filename);
			if(n<=4) continue;
			filename[n-4]=0;
			copy(matchId,charsmax(matchId),filename);
		}
		new srv[140],mid[110],statement[512];
		if(gg_match_history_escape(srv,charsmax(srv),serverip)<0
			|| gg_match_history_escape(mid,charsmax(mid),matchId)<0) continue;
		if(kind==0)
			formatex(statement,charsmax(statement),"SELECT iteration,played_map,mode,end_reason,winner_authid,loser_authid,winning_team,duration_seconds,ended_at FROM `gg_match_history` WHERE serverip='%s' AND match_id='%s'",srv,mid);
		else
			formatex(statement,charsmax(statement),"SELECT id,timestamp,authid,name,team,level,weapon,flags,wins,points,new_points,current_streak,record_streak,teamtime_winning,teamtime_losing,stats_position FROM `%s` WHERE serverip='%s' AND match_id='%s' ORDER BY id",sqlPlayersTable,srv,mid);
		gg_dual_history_next_kind=(kind+1)%2;
		gg_dual_history_kind=kind;
		copy(gg_dual_history_file,charsmax(gg_dual_history_file),path);
		copy(gg_dual_history_match,charsmax(gg_dual_history_match),matchId);
		copy(gg_dual_history_last_path[kind],383,path);
		gg_dual_history_pending=true;
		gg_dual_audit_checkpoint_save();
		gg_health_track();
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		SQL_ThreadQuery(tuple,"gg_dual_history_checked",statement);
		return;
	}
}

/** Restore the SQL id=0 metadata record only from an exact
 * immutable metadata snapshot. Legacy snapshots without id=0 are deferred.
 * Return true only if a durable SQL journal entry was accepted.
 */
stock bool:gg_dual_motd_metadata_repair(const path[], const matchId[], sqlTimestamp)
{
	new fp=fopen(path,"rt");
	if(!fp) return false;
	new line[1024], fields[20][96];
	new bool:found=false, bool:queued=false;
	if(fgets(fp,line,charsmax(line))<=0 || contain(line,"metadata_roundsleft")<0)
	{
		fclose(fp);
		gg_log("critical","[GG-DUAL-HISTORY] MOTD metadata unavailable in legacy snapshot match=%s",matchId);
		return false;
	}
	while(!feof(fp))
	{
		if(fgets(fp,line,charsmax(line))<=0) break;
		gg_month_tab_fields(line,fields,20,96);
		if(!equal(fields[0],matchId) || !equal(fields[1],serverip) || str_to_num(fields[5])!=0) continue;
		found=true;
		new ts=sqlTimestamp>0 ? sqlTimestamp : str_to_num(fields[2]);
		if(ts<=0 || !fields[6][0]) break;
		new srv[140],mid[112],played[196],nextmap[196],duration[196];
		if(gg_match_history_escape(srv,charsmax(srv),serverip)<0
			|| gg_match_history_escape(mid,charsmax(mid),matchId)<0
			|| gg_match_history_escape(played,charsmax(played),fields[6])<0
			|| gg_match_history_escape(nextmap,charsmax(nextmap),fields[7])<0
			|| gg_match_history_escape(duration,charsmax(duration),fields[10])<0) break;
		new statement[1792];
		formatex(statement,charsmax(statement),
			"INSERT INTO `%s` (serverip,match_id,timestamp,id,authid,name,team,level,weapon,flags,wins,points,new_points,current_streak,record_streak,teamtime_winning,teamtime_losing,stats_position) VALUES ('%s','%s',%d,0,'%s','%s',%d,%d,'%s',%d,%d,%d,%d,%d,%d,%d,%d,%d) ON DUPLICATE KEY UPDATE match_id=VALUES(match_id),authid=VALUES(authid),name=VALUES(name),team=VALUES(team),level=VALUES(level),weapon=VALUES(weapon),flags=VALUES(flags),wins=VALUES(wins),points=VALUES(points),new_points=VALUES(new_points),current_streak=VALUES(current_streak),record_streak=VALUES(record_streak),teamtime_winning=VALUES(teamtime_winning),teamtime_losing=VALUES(teamtime_losing),stats_position=VALUES(stats_position)",
			sqlPlayersTable,srv,mid,ts,played,nextmap,str_to_num(fields[8]),str_to_num(fields[9]),duration,
			str_to_num(fields[11]),str_to_num(fields[12]),str_to_num(fields[13]),str_to_num(fields[14]),
			str_to_num(fields[15]),str_to_num(fields[16]),str_to_num(fields[17]),str_to_num(fields[18]),str_to_num(fields[19]));
		queued=gg_month_sql_queue(statement);
		break;
	}
	fclose(fp);
	if(!found || !queued)
		gg_log("critical","[GG-DUAL-HISTORY] MOTD metadata repair deferred match=%s",matchId);
	else
		gg_log("sql","[GG-DUAL-HISTORY] MOTD metadata repair journaled match=%s",matchId);
	return found && queued;
}

/** Repair frozen MOTD participant rows from the immutable File snapshot.
 * Uses the existing SQL match timestamp when available so the composite
 * primary key (serverip,timestamp,id) addresses the same historical match.
 * The original file is never rewritten or deleted.
 */
stock bool:gg_dual_motd_repair(const path[], const matchId[], sqlTimestamp)
{
	new fp=fopen(path,"rt");
	if(!fp) return false;
	new line[1024], fields[19][96];
	if(fgets(fp,line,charsmax(line))<=0 || contain(line,"match_id")<0)
	{
		fclose(fp); return false;
	}
	new bool:found=false, bool:queued=true;
	while(!feof(fp))
	{
		if(fgets(fp,line,charsmax(line))<=0) break;
		gg_month_tab_fields(line,fields,19,96);
		if(!equal(fields[0],matchId) || !equal(fields[1],serverip)) continue;
		new player=str_to_num(fields[5]);
		if(player<1 || player>maxPlayers || !fields[6][0]) continue;
		found=true;
		new ts=sqlTimestamp>0 ? sqlTimestamp : str_to_num(fields[2]);
		if(ts<=0) { queued=false; break; }
		new srv[140],mid[112],auth[196],name[196],weapon[196];
		if(gg_match_history_escape(srv,charsmax(srv),serverip)<0
			|| gg_match_history_escape(mid,charsmax(mid),matchId)<0
			|| gg_match_history_escape(auth,charsmax(auth),fields[6])<0
			|| gg_match_history_escape(name,charsmax(name),fields[7])<0
			|| gg_match_history_escape(weapon,charsmax(weapon),fields[10])<0)
		{ queued=false; break; }
		new statement[1536];
		formatex(statement,charsmax(statement),
			"INSERT INTO `%s` (serverip,match_id,timestamp,id,authid,name,team,level,weapon,flags,wins,points,new_points,current_streak,record_streak,teamtime_winning,teamtime_losing,stats_position) VALUES ('%s','%s',%d,%d,'%s','%s',%d,%d,'%s',%d,%d,%d,%d,%d,%d,%d,%d,0) ON DUPLICATE KEY UPDATE match_id=VALUES(match_id),authid=VALUES(authid),name=VALUES(name),team=VALUES(team),level=VALUES(level),weapon=VALUES(weapon),flags=VALUES(flags),wins=VALUES(wins),points=VALUES(points),new_points=VALUES(new_points),current_streak=VALUES(current_streak),record_streak=VALUES(record_streak),teamtime_winning=VALUES(teamtime_winning),teamtime_losing=VALUES(teamtime_losing)",
			sqlPlayersTable,srv,mid,ts,player,auth,name,str_to_num(fields[8]),str_to_num(fields[9]),weapon,
			str_to_num(fields[11]),str_to_num(fields[12]),str_to_num(fields[13]),str_to_num(fields[14]),
			str_to_num(fields[15]),str_to_num(fields[16]),str_to_num(fields[17]),str_to_num(fields[18]));
		if(!gg_month_sql_queue(statement)) { queued=false; break; }
	}
	fclose(fp);
	if(!found || !queued)
		gg_log("critical","[GG-DUAL-HISTORY] MOTD participant repair deferred match=%s",matchId);
	else
		gg_log("sql","[GG-DUAL-HISTORY] MOTD participants queued for repair match=%s",matchId);
	return found && queued;
}

public gg_dual_history_checked(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_dual_history_pending=false;
	new kind=gg_dual_history_kind;
	if(failstate != TQUERY_SUCCESS)
	{
		gg_dual_audit_errors++;
		gg_dual_audit_receipt_invalidate(gg_dual_history_file);
		// Path-based scanner revisits failed SQL checks on rotation.
		if(kind==0)
			for(new i=0;i<gg_dual_match_verify_count;i++)
				if(equal(gg_dual_match_verify_ids[i],gg_dual_history_match)
					&& equal(gg_dual_match_verify_files[i],gg_dual_history_file))
					gg_dual_match_verify_next[i]=gg_dual_match_verify_clock+3;
		gg_log("critical","[GG-DUAL-HISTORY] SQL check failed %d: %s",errnum,error);
		return;
	}
	if(kind==1)
	{
		// Cache SQL rows once; SQLx result sets are forward-only.
		static bool:present[65], bool:visited[65], sqlNumber[65][13];
		static sqlAuth[65][96],sqlName[65][96],sqlWeapon[65][96];
		arrayset(present,0,sizeof(present));
		arrayset(visited,0,sizeof(visited));
		new extra=0,missing=0,changed=0,expected=0,sqlTimestamp=0;
		if(SQL_NumResults(query)>0)
		{
			while(SQL_MoreResults(query))
			{
				new id=SQL_ReadResult(query,0);
				if(id<0 || id>=sizeof(present) || present[id]) { extra++; SQL_NextRow(query); continue; }
				present[id]=true;
				sqlNumber[id][0]=SQL_ReadResult(query,1); // timestamp
				SQL_ReadResult(query,2,sqlAuth[id],charsmax(sqlAuth[]));
				SQL_ReadResult(query,3,sqlName[id],charsmax(sqlName[]));
				sqlNumber[id][1]=SQL_ReadResult(query,4); // team
				sqlNumber[id][2]=SQL_ReadResult(query,5); // level
				SQL_ReadResult(query,6,sqlWeapon[id],charsmax(sqlWeapon[]));
				for(new j=3;j<=11;j++) sqlNumber[id][j]=SQL_ReadResult(query,j+4);
				if(!sqlTimestamp) sqlTimestamp=sqlNumber[id][0];
				SQL_NextRow(query);
			}
		}
		new fp=fopen(gg_dual_history_file,"rt"),line[1024],fields[20][96];
		if(!fp) return;
		if(fgets(fp,line,charsmax(line))<=0 || contain(line,"metadata_roundsleft")<0)
		{
			fclose(fp);
			gg_log("critical","[GG-DUAL-HISTORY] MOTD full compare requires metadata snapshot match=%s",gg_dual_history_match);
			return;
		}
		while(!feof(fp))
		{
			if(fgets(fp,line,charsmax(line))<=0) break;
			gg_month_tab_fields(line,fields,20,96);
			if(!equal(fields[0],gg_dual_history_match) || !equal(fields[1],serverip)) continue;
			new id=str_to_num(fields[5]);
			if(id<0 || id>maxPlayers || id>=sizeof(present) || visited[id]) { changed++; continue; }
			visited[id]=true;
			expected++;
			if(!present[id]) { missing++; continue; }
			if(sqlNumber[id][0]!=str_to_num(fields[2]) ||
			   !equal(sqlAuth[id],fields[6]) || !equal(sqlName[id],fields[7]) ||
			   sqlNumber[id][1]!=str_to_num(fields[8]) ||
			   sqlNumber[id][2]!=str_to_num(fields[9]) ||
			   !equal(sqlWeapon[id],fields[10])) changed++;
			for(new j=3;j<=10;j++)
				if(sqlNumber[id][j]!=str_to_num(fields[j+8])) changed++;
			// File column 19 only exists on metadata; player stats_position=0.
			if(sqlNumber[id][11]!=(id==0 ? str_to_num(fields[19]) : 0)) changed++;
		}
		fclose(fp);
		for(new id=0;id<sizeof(present);id++) if(present[id] && !visited[id]) extra++;
		if(expected==0) { gg_dual_audit_errors++; return; }
		gg_dual_audit_checked[2]++;
		if(missing || changed || extra)
		{
			gg_dual_audit_mismatch[2]++;
			gg_dual_audit_receipt_invalidate(gg_dual_history_file);
			gg_log("critical","[GG-DUAL-HISTORY] MOTD fields differ match=%s missing=%d changed=%d extra=%d",gg_dual_history_match,missing,changed,extra);
			// First restore missing/different rows. Never delete until a later
			// SELECT proves that every expected snapshot row matches SQL.
			if(missing || changed)
			{
				new bool:ok=gg_dual_motd_metadata_repair(gg_dual_history_file,gg_dual_history_match,sqlTimestamp);
				if(!gg_dual_motd_repair(gg_dual_history_file,gg_dual_history_match,sqlTimestamp)) ok=false;
				if(!ok) gg_log("critical","[GG-DUAL-HISTORY] repair deferred for retry");
			}
			else if(extra)
			{
				// Snapshot must have exactly one frozen timestamp and unique
				// player IDs. Restrict cleanup to the same server, match and
				// timestamp. Rows belonging to another timestamp are logged,
				// never deleted automatically.
				new snapshotTimestamp=0, bool:safe=true, bool:seen[65];
				arrayset(seen,0,sizeof(seen));
				new check=fopen(gg_dual_history_file,"rt"),record[1024],parts[20][96],kept[320],keptLen=0;
				if(!check) safe=false;
				else
				{
					if(fgets(check,record,charsmax(record))<=0 || contain(record,"metadata_roundsleft")<0) safe=false;
					while(safe && !feof(check))
					{
						if(fgets(check,record,charsmax(record))<=0) break;
						gg_month_tab_fields(record,parts,20,96);
						if(!equal(parts[0],gg_dual_history_match) || !equal(parts[1],serverip)) { safe=false; break; }
						new id=str_to_num(parts[5]),stamp=str_to_num(parts[2]);
						if(id<0 || id>=sizeof(seen) || seen[id] || stamp<=0) { safe=false; break; }
						if(snapshotTimestamp && snapshotTimestamp!=stamp) { safe=false; break; }
						snapshotTimestamp=stamp;
						seen[id]=true;
						keptLen+=formatex(kept[keptLen],charsmax(kept)-keptLen,"%s%d",keptLen ? "," : "",id);
						if(keptLen>=charsmax(kept)-8) { safe=false; break; }
					}
					fclose(check);
				}
				if(safe && snapshotTimestamp>0 && snapshotTimestamp==sqlTimestamp && seen[0] && keptLen>0)
				{
					new srv[140],mid[112],statement[768];
					if(gg_match_history_escape(srv,charsmax(srv),serverip)<0
						|| gg_match_history_escape(mid,charsmax(mid),gg_dual_history_match)<0) safe=false;
					else
					{
						formatex(statement,charsmax(statement),
							"DELETE FROM `%s` WHERE serverip='%s' AND match_id='%s' AND timestamp=%d AND id NOT IN (%s)",
							sqlPlayersTable,srv,mid,snapshotTimestamp,kept);
						if(gg_month_sql_queue(statement))
							gg_log("sql","[GG-DUAL-HISTORY] MOTD unexpected rows cleanup journaled match=%s; pending re-verification",gg_dual_history_match);
						else safe=false;
					}
				}
				else safe=false;
				if(!safe)
					gg_log("critical","[GG-DUAL-HISTORY] MOTD unexpected rows NOT deleted (unsafe snapshot/timestamp or journal failure) match=%s",gg_dual_history_match);
				// A later periodic scan must confirm cleanup actually reached SQL.
			}
		}
		else
		{
			gg_dual_audit_clean[2]++;
			gg_dual_audit_last_success=get_systime();
			if(!gg_dual_audit_receipt(gg_dual_history_file,2,true))
				gg_log("critical","[GG-DUAL] MOTD SQL receipt write failed match=%s",gg_dual_history_match);
		}
		gg_log("sql","[GG-DUAL-HISTORY] MOTD full field comparison passed match=%s rows=%d",gg_dual_history_match,expected);
		return;
	}
	// Compare every persisted match-history field against the immutable
	// File snapshot. SQL rows are never considered valid based on COUNT alone.
	new fp=fopen(gg_dual_history_file,"rt");
	if(!fp) return;
	new line[768],fields[11][96];
	new bool:ok=bool:(fgets(fp,line,charsmax(line))>0);
	fclose(fp);
	if(!ok) return;
	gg_month_tab_fields(line,fields,11,96);
	if(!equal(fields[0],serverip) || !equal(fields[1],gg_dual_history_match)) return;
	new bool:matches=false;
	if(SQL_NumResults(query)==1 && SQL_MoreResults(query))
	{
		new mapSql[96],reasonSql[96],winnerSql[96],loserSql[96];
		SQL_ReadResult(query,1,mapSql,charsmax(mapSql));
		SQL_ReadResult(query,3,reasonSql,charsmax(reasonSql));
		SQL_ReadResult(query,4,winnerSql,charsmax(winnerSql));
		SQL_ReadResult(query,5,loserSql,charsmax(loserSql));
		matches=(SQL_ReadResult(query,0)==str_to_num(fields[2])
			&& equal(mapSql,fields[3])
			&& SQL_ReadResult(query,2)==str_to_num(fields[4])
			&& equal(reasonSql,fields[5])
			&& equal(winnerSql,fields[6])
			&& equal(loserSql,fields[7])
			&& SQL_ReadResult(query,6)==str_to_num(fields[8])
			&& SQL_ReadResult(query,7)==str_to_num(fields[9])
			&& SQL_ReadResult(query,8)==str_to_num(fields[10]));
	}
	gg_dual_audit_checked[1]++;
	if(matches)
	{
		gg_dual_audit_clean[1]++;
		gg_dual_audit_last_success=get_systime();
		if(!gg_dual_audit_receipt(gg_dual_history_file,1,true))
			gg_log("critical","[GG-DUAL] Match SQL receipt write failed match=%s",gg_dual_history_match);
		new bool:confirmed=false;
		for(new i=0;i<gg_dual_match_verify_count;i++)
			if(equal(gg_dual_history_match,gg_dual_match_verify_ids[i])
				&& equal(gg_dual_history_file,gg_dual_match_verify_files[i]))
			{
				gg_log("sql","[GG-DUAL-HISTORY] Match independently re-verified match=%s attempts=%d",
					gg_dual_history_match,gg_dual_match_verify_attempts[i]);
				gg_dual_match_verify_remove(i);
				confirmed=true;
				break;
			}
		if(!confirmed) gg_log("sql","[GG-DUAL-HISTORY] Match field verification passed match=%s",gg_dual_history_match);
		return;
	}
	gg_dual_audit_mismatch[1]++;
	gg_dual_audit_receipt_invalidate(gg_dual_history_file);
	new escaped[6][196];
	new const indices[6]={0,1,3,5,6,7};
	for(new i=0;i<6;i++)
		if(gg_match_history_escape(escaped[i],195,fields[indices[i]])<0) return;
	new statement[2048];
	formatex(statement,charsmax(statement),
		"INSERT INTO `gg_match_history` (serverip,match_id,iteration,played_map,mode,end_reason,winner_authid,loser_authid,winning_team,duration_seconds,ended_at) VALUES ('%s','%s',%d,'%s',%d,'%s','%s','%s',%d,%d,%d) ON DUPLICATE KEY UPDATE iteration=VALUES(iteration),played_map=VALUES(played_map),mode=VALUES(mode),end_reason=VALUES(end_reason),winner_authid=VALUES(winner_authid),loser_authid=VALUES(loser_authid),winning_team=VALUES(winning_team),duration_seconds=VALUES(duration_seconds),ended_at=VALUES(ended_at)",
		escaped[0],escaped[1],str_to_num(fields[2]),escaped[2],str_to_num(fields[4]),escaped[3],escaped[4],escaped[5],str_to_num(fields[8]),str_to_num(fields[9]),str_to_num(fields[10]));
	if(!gg_month_sql_queue(statement))
	{
		// Failed repair remains discoverable in the next rotation.
		gg_log("critical","[GG-DUAL-HISTORY] Match field repair journal failed match=%s",gg_dual_history_match);
	}
	else
	{
		// Journal acceptance is not SQL verification; keep the exact immutable source.
		if(gg_dual_match_verify_add(gg_dual_history_file,gg_dual_history_match))
		{
			for(new i=0;i<gg_dual_match_verify_count;i++)
				if(equal(gg_dual_match_verify_ids[i],gg_dual_history_match)
					&& equal(gg_dual_match_verify_files[i],gg_dual_history_file))
				{
					gg_dual_match_verify_attempts[i]++;
					// Back off repeated failed corrections; other matches remain eligible.
					gg_dual_match_verify_next[i]=gg_dual_match_verify_clock+2;
					break;
				}
		}
		gg_log("sql","[GG-DUAL-HISTORY] Match correction journaled; independent re-verification pending match=%s",gg_dual_history_match);
	}
}

/** Acknowledge a deferred SQL replay only after EVERY immutable
 * monthly ledger has a fresh successful SQL field-comparison receipt.
 * This is a conservative completion check, not an atomic SQL snapshot.
 * Empty/missing directories and inaccessible sources are NOT success.
 */
stock bool:gg_season_month_replay_verified_all()
{
	if(gg_backend != 1 || !sqlInit || tuple == Empty_Handle || !serverip[0]) return false;
	if(gg_month_verify_pending || gg_history_queue_count > 0 || gg_history_write_pending) return false;
	if(gg_health_pending != 0 || gg_season_sql_dispatch_total != gg_season_sql_callback_total) return false;
	new datadir[192],root[320],month[64],name[192],dir[352],path[384],count;
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame/month_awards/%08x",datadir,fingerprint);
	if(!dir_exists(root)) return false;
	new months=open_dir(root,month,charsmax(month));
	if(!months) return false;
	new bool:valid=true;
	do
	{
		if(strlen(month)!=7 || month[4]!='-') continue;
		formatex(dir,charsmax(dir),"%s/%s",root,month);
		if(!dir_exists(dir)) { valid=false; break; }
		new entries=open_dir(dir,name,charsmax(name));
		if(!entries) { valid=false; break; }
		do
		{
			new n=strlen(name);
			if(n<5 || !equal(name[n-4],".tsv") || equal(name,"leaderboard.tsv")) continue;
			formatex(path,charsmax(path),"%s/%s",dir,name);
			count++;
			if(!file_exists(path) || !gg_dual_audit_receipt(path,0,false))
			{
				valid=false;
				break;
			}
		} while(next_file(entries,name,charsmax(name)));
		close_dir(entries);
		if(!valid) break;
	} while(next_file(months,month,charsmax(month)));
	close_dir(months);
	return valid && count>0;
}

public gg_month_sql_replay_files()
{
	if(gg_season_background_defer(GG_SEASON_DEFER_SQL_REPLAY)) return;
	if(gg_backend != 1 || !sqlInit || tuple == Empty_Handle || !serverip[0] || gg_month_verify_pending) return;
	if(gg_history_queue_count > 0 || gg_history_write_pending) return;
	// Never acknowledge scheduling, a single successful callback, or an empty
	// archive. Verify every ledger receipt after all known SQL work drains.
	if((gg_season_deferred_mask & GG_SEASON_DEFER_SQL_REPLAY)
		&& gg_season_month_replay_verified_all())
		gg_season_deferred_ack(GG_SEASON_DEFER_SQL_REPLAY);
	new path[384],header[320],fields[5][64];
	if(!gg_archive_next_path(0,gg_month_sql_last_path,path,charsmax(path))) return;
	new fp=fopen(path,"rt");
	if(!fp) { gg_log("critical","[GG-MONTH] cannot open audit source: %s",path); return; }
	new bool:hasHeader=bool:(fgets(fp,header,charsmax(header))>0);
	fclose(fp);
	if(!hasHeader) { gg_log("critical","[GG-MONTH] empty audit source: %s",path); return; }
	gg_month_tab_fields(header,fields,5,64);
	if(!equal(fields[0],"MONTH_AWARDS_V3") || !equal(fields[1],serverip)
		|| !fields[2][0] || !fields[3][0]
		|| str_to_num(fields[4])<1 || str_to_num(fields[4])>32)
	{
		gg_log("critical","[GG-MONTH] malformed ledger: %s",path);
		copy(gg_month_sql_last_path,charsmax(gg_month_sql_last_path),path);
		return;
	}
	copy(gg_month_verify_path,charsmax(gg_month_verify_path),path);
	copy(gg_month_verify_id,charsmax(gg_month_verify_id),fields[3]);
	copy(gg_month_verify_season,charsmax(gg_month_verify_season),fields[2]);
	gg_month_verify_ended=GetFileTime(path,FileTime_LastChange);
	new srv[140],mid[110],month[32],statement[512];
	if(gg_match_history_escape(srv,charsmax(srv),serverip)<0
		|| gg_match_history_escape(mid,charsmax(mid),gg_month_verify_id)<0
		|| gg_match_history_escape(month,charsmax(month),gg_month_verify_season)<0) return;
	formatex(statement,charsmax(statement),
		"SELECT authid,wins,points,kills,deaths,headshots,play_time,skill,assists,rating FROM `gg_stats_season_awards` WHERE serverip='%s' AND season='%s' AND match_id='%s'",srv,month,mid);
	gg_month_verify_pending=true;
	gg_health_track();
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	SQL_ThreadQuery(tuple,"gg_month_verify_callback",statement);
	copy(gg_month_sql_last_path,charsmax(gg_month_sql_last_path),path);
}

public gg_month_verify_callback(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_season_mutation_admit(0, "wip28_03_gg_month_verify_callback");
	gg_health_complete(failstate,queuetime);
	gg_month_verify_pending=false;
	if(failstate != TQUERY_SUCCESS)
	{
		// Path-based scanner revisits the ledger on the next full rotation.
		gg_dual_audit_receipt_invalidate(gg_month_verify_path);
		gg_log("critical","[GG-MONTH] SQL verification unavailable (%d): %s",errnum,error);
		return;
	}
	new fp=fopen(gg_month_verify_path,"rt");
	if(!fp) { gg_log("critical","[GG-MONTH] verification File unavailable: %s",gg_month_verify_path); return; }
	new header[320],hfields[5][64];
	if(!fgets(fp,header,charsmax(header))) { fclose(fp); return; }
	gg_month_tab_fields(header,hfields,5,64);
	if(!equal(hfields[0],"MONTH_AWARDS_V3") || !equal(hfields[1],serverip)
		|| !equal(hfields[2],gg_month_verify_season) || !equal(hfields[3],gg_month_verify_id))
	{ fclose(fp); gg_log("critical","[GG-MONTH] verification File changed: %s",gg_month_verify_path); return; }
	new bool:consistent=true,expected=0;
	new line[320],fields[11][64],authids[32][32];
	new wins[32],points[32],kills[32],deaths[32],hs[32],seconds[32],assists[32];
	new Float:skills[32],Float:ratings[32];
	while(!feof(fp))
	{
		if(!fgets(fp,line,charsmax(line))) break;
		trim(line);
		if(!line[0]) continue;
		if(expected>=32) { consistent=false; break; }
		gg_month_tab_fields(line,fields,11,64);
		if(!fields[0][0] || !fields[10][0]) { consistent=false; break; }
		copy(authids[expected],31,fields[0]);
		wins[expected]=str_to_num(fields[2]); points[expected]=str_to_num(fields[3]);
		kills[expected]=str_to_num(fields[4]); deaths[expected]=str_to_num(fields[5]);
		hs[expected]=str_to_num(fields[6]); seconds[expected]=str_to_num(fields[7]);
		skills[expected]=str_to_float(fields[8]); assists[expected]=str_to_num(fields[9]);
		ratings[expected]=str_to_float(fields[10]);
		expected++;
	}
	fclose(fp);
	if(expected!=str_to_num(hfields[4]) || SQL_NumResults(query)!=expected) consistent=false;
	new sqlAuth[32];
	while(consistent && SQL_NumResults(query)>0 && SQL_MoreResults(query))
	{
		SQL_ReadResult(query,0,sqlAuth,charsmax(sqlAuth));
		new bool:matched=false;
		for(new i=0;i<expected;i++)
		{
			if(!equal(sqlAuth,authids[i])) continue;
			matched=true;
			new Float:sqlSkill,Float:sqlRating;
			new numeric[64];
			SQL_ReadResult(query,7,numeric,charsmax(numeric)); sqlSkill=str_to_float(numeric);
			SQL_ReadResult(query,9,numeric,charsmax(numeric)); sqlRating=str_to_float(numeric);
			if(SQL_ReadResult(query,1)!=wins[i] || SQL_ReadResult(query,2)!=points[i]
				|| SQL_ReadResult(query,3)!=kills[i] || SQL_ReadResult(query,4)!=deaths[i]
				|| SQL_ReadResult(query,5)!=hs[i] || SQL_ReadResult(query,6)!=seconds[i]
				|| SQL_ReadResult(query,8)!=assists[i]
				|| floatabs(sqlSkill-skills[i])>0.0001
				|| floatabs(sqlRating-ratings[i])>0.0001)
				consistent=false;
			break;
		}
		if(!matched) consistent=false;
		SQL_NextRow(query);
	}
	if(consistent)
	{
		gg_dual_audit_checked[0]++;
		gg_dual_audit_clean[0]++;
		gg_dual_audit_last_success=get_systime();
		if(!gg_dual_audit_receipt(gg_month_verify_path,0,true))
			gg_log("critical","[GG-DUAL] Month SQL receipt write failed id=%s",gg_month_verify_id);
		gg_log("sql","[GG-MONTH] SQL/File verified after commit: %s",gg_month_verify_id);
		return;
	}
	// Never mark an unconfirmed repair as complete. Revisit this exact ledger
	// after the journaled SQL write has drained, including after server restart.
	// Path-based scanner revisits the ledger on the next full rotation.
	new oldId[48],oldMonth[12],oldEnded=gg_history_ended_at;
	copy(oldId,charsmax(oldId),gg_history_match_id);
	copy(oldMonth,charsmax(oldMonth),gg_month_replay_season);
	copy(gg_history_match_id,charsmax(gg_history_match_id),gg_month_verify_id);
	copy(gg_month_replay_season,charsmax(gg_month_replay_season),gg_month_verify_season);
	gg_history_ended_at=gg_month_verify_ended>0?gg_month_verify_ended:get_systime();
	gg_dual_audit_checked[0]++;
	gg_dual_audit_mismatch[0]++;
	gg_dual_audit_receipt_invalidate(gg_month_verify_path);
	if(!gg_month_awards_replay_file(gg_month_verify_path))
	{
		gg_log("critical","[GG-MONTH] SQL repair deferred: %s",gg_month_verify_path);
	}
	else gg_log("sql","[GG-MONTH] SQL mismatch; repair journaled, awaiting SQL re-verification: %s",gg_month_verify_id);
	copy(gg_history_match_id,charsmax(gg_history_match_id),oldId);
	copy(gg_month_replay_season,charsmax(gg_month_replay_season),oldMonth);
	gg_history_ended_at=oldEnded;
}

/** Rebuild the File leaderboard from immutable MONTH_AWARDS_V3 records.
 * No incremental arithmetic on the materialized file: replay is idempotent.
 * Any malformed source or I/O error leaves the previous leaderboard untouched.
 */
enum _:GG_MONTH_ROW
{
	GMR_AUTH[32], GMR_NAME[32], GMR_WINS, GMR_POINTS, GMR_KILLS,
	GMR_DEATHS, GMR_HEADSHOTS, GMR_SECONDS, GMR_ASSISTS,
	Float:GMR_SKILL, GMR_SKILL_TIME
};

stock bool:gg_month_file_rebuild(const month[])
{

	if(strlen(month)!=7 || month[4]!='-') return false;
	static datadir[192],root[256],dir[300],name[192],path[380],tmp[380],dest[380];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame/month_awards/%08x",datadir,fingerprint);
	formatex(dir,charsmax(dir),"%s/%s",root,month);
	if(!dir_exists(dir)) return false;
	new Array:rows=ArrayCreate(GG_MONTH_ROW);
	if(rows==Invalid_Array) return false;
	new handle=open_dir(dir,name,charsmax(name));
	if(!handle) { ArrayDestroy(rows); return false; }
	new bool:ok=true,events=0;
	do
	{
		new nameLen=strlen(name);
		if(nameLen<5 || equal(name,"leaderboard.tsv") || !equal(name[nameLen-4],".tsv")) continue;
		formatex(path,charsmax(path),"%s/%s",dir,name);
		new fp=fopen(path,"rt");
		if(!fp) { ok=false; break; }
		static header[320],fields[11][64],h[5][64],line[320],record[GG_MONTH_ROW];
		if(!fgets(fp,header,charsmax(header))) { fclose(fp); ok=false; break; }
		gg_month_tab_fields(header,h,5,64);
		if(!equal(h[0],"MONTH_AWARDS_V3") || !equal(h[1],serverip) || !equal(h[2],month) || !h[3][0])
		{ fclose(fp); ok=false; break; }
		new expected=str_to_num(h[4]),readCount=0;
		if(expected<1 || expected>32) { fclose(fp); ok=false; break; }
		new stamp=GetFileTime(path,FileTime_LastChange);
		while(!feof(fp))
		{
			if(!fgets(fp,line,charsmax(line))) break;
			trim(line);
			if(!line[0]) continue;
			gg_month_tab_fields(line,fields,11,64);
			if(!fields[0][0] || !fields[8][0] || !fields[9][0] || !fields[10][0]) { ok=false; break; }
			readCount++;
			new index=-1;
			for(new k=0;k<ArraySize(rows);k++)
			{
				ArrayGetArray(rows,k,record);
				if(equal(record[GMR_AUTH],fields[0])) { index=k; break; }
			}
			if(index<0)
			{
				arrayset(record,0,sizeof(record));
				copy(record[GMR_AUTH],31,fields[0]);
				index=ArraySize(rows);
			}
			copy(record[GMR_NAME],31,fields[1]);
			record[GMR_WINS]+=str_to_num(fields[2]);
			record[GMR_POINTS]+=str_to_num(fields[3]);
			record[GMR_KILLS]+=str_to_num(fields[4]);
			record[GMR_DEATHS]+=str_to_num(fields[5]);
			record[GMR_HEADSHOTS]+=str_to_num(fields[6]);
			record[GMR_SECONDS]+=str_to_num(fields[7]);
			record[GMR_ASSISTS]+=str_to_num(fields[9]);
			if(stamp>=record[GMR_SKILL_TIME])
			{
				record[GMR_SKILL]=str_to_float(fields[8]);
				record[GMR_SKILL_TIME]=stamp;
			}
			if(index==ArraySize(rows)) ArrayPushArray(rows,record);
			else ArraySetArray(rows,index,record);
		}
		fclose(fp);
		if(!ok || readCount!=expected) { ok=false; break; }
		events++;
	} while(next_file(handle,name,charsmax(name)));
	close_dir(handle);
	if(!ok || !events)
	{
		gg_log("critical","[GG-MONTH] File leaderboard rebuild deferred month=%s events=%d",month,events);
		ArrayDestroy(rows);
		return false;
	}
	formatex(dest,charsmax(dest),"%s/leaderboard.tsv",dir);
	formatex(tmp,charsmax(tmp),"%s.tmp",dest);
	if(file_exists(tmp)) delete_file(tmp);
	new fp=fopen(tmp,"wt");
	if(!fp) { ArrayDestroy(rows); return false; }
	fprintf(fp,"MONTH_LEADERBOARD_V1^t%s^t%s^t%d^t%d^n",serverip,month,ArraySize(rows),events);
	for(new k=0;k<ArraySize(rows);k++)
	{
		new record[GG_MONTH_ROW];
		ArrayGetArray(rows,k,record);
		new Float:rating=(float(record[GMR_KILLS])+float(record[GMR_ASSISTS])*0.5)/float(max(1,record[GMR_DEATHS]));
		fprintf(fp,"%s^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%d^t%.5f^t%.5f^n",
			record[GMR_AUTH],record[GMR_NAME],record[GMR_WINS],record[GMR_POINTS],
			record[GMR_KILLS],record[GMR_DEATHS],record[GMR_HEADSHOTS],
			record[GMR_SECONDS],record[GMR_ASSISTS],record[GMR_SKILL],rating);
	}
	fclose(fp);
	// Replace only after a fully parsed source set and complete output.
	if(!rename_file(tmp,dest,1))
	{
		delete_file(tmp);
		gg_log("critical","[GG-MONTH] File leaderboard commit failed month=%s",month);
		ArrayDestroy(rows);
		return false;
	}
	ArrayDestroy(rows);
	return true;
}

/**
 * Non-destructive SQL account inventory before any reset.
 * This is a coverage preflight, NOT a snapshot or archive confirmation.
 * Main stats and combat counts are queried separately to detect missing
 * combat rows and SQL outages; all results remain informational.
 */

stock gg_season_inventory_start()
{
	if(gg_season_archive_protected()) return;
	if(gg_season_inventory_busy || !gg_backend || !sqlInit || tuple == Empty_Handle) return;
	gg_season_inventory_busy=true;
	gg_season_inventory_ok=false;
	new escaped[130],query[512];
	if(gg_sql_quote(escaped,charsmax(escaped),serverip)<0) { gg_season_inventory_busy=false; return; }
	formatex(query,charsmax(query),"SELECT COUNT(*) FROM `%s` WHERE serverip='%s'",sqlTable,escaped);
	new data[1]; data[0]=0;
	gg_health_track(true); SQL_ThreadQuery(tuple,"gg_season_inventory_result",query,data,sizeof data);
}

public gg_season_inventory_result(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	if(failstate != TQUERY_SUCCESS)
	{
		gg_season_inventory_busy=false;
		gg_sql_handle_connection_error(failstate,errnum);
		gg_season_sql_pause("Archive SQL callback failed");
		return;
	}
	if(!gg_season_archive_barrier || gg_season_archive_barrier_epoch!=gg_season_write_epoch)
	{
		gg_season_inventory_busy=false;
		gg_season_inventory_ok=false;
		return;
	}
	if(!gg_season_inventory_busy) return;
	if(failstate != TQUERY_SUCCESS || !SQL_NumResults(query))
	{
		gg_season_inventory_busy=false;
		gg_season_inventory_ok=false;
		gg_log("critical","[GG-SEASON] SQL account inventory failed stage=%d err=%d %s",data[0],errnum,error);
		gg_season_sql_pause("SQL inventory returned no rows");
		return;
	}
	new stage=data[0];
	if(stage<0 || stage>1) { gg_season_inventory_busy=false; return; }
	gg_season_inventory_count[stage]=SQL_ReadResult(query,0);
	if(stage==0)
	{
		new escaped[130],statement[512];
		if(gg_sql_quote(escaped,charsmax(escaped),serverip)<0) { gg_season_inventory_busy=false; return; }
		formatex(statement,charsmax(statement),"SELECT COUNT(*) FROM `%s` WHERE serverip='%s'",sqlCombatTable,escaped);
		new next[1];next[0]=1;
		gg_health_track(true); SQL_ThreadQuery(tuple,"gg_season_inventory_result",statement,next,sizeof next);
		return;
	}
	gg_season_inventory_busy=false;
	gg_season_inventory_ok=true;
	gg_season_inventory_time=get_systime();
	gg_log("stats","[GG-SEASON] Preflight SQL inventory stats=%d combat=%d (not an archive confirmation)",gg_season_inventory_count[0],gg_season_inventory_count[1]);
}

/**
 * SQL full-account archive (including offline accounts).
 * Export SQL columns without projecting away any statistics. Each table is
 * exported in bounded pages to a staging file, then atomically published.
 * This is a raw recovery snapshot, not yet a transactionally consistent
 * month-end cut: reset remains BLOCKED until that gate is implemented.
 */

stock gg_season_snapshot_table_name(stage,name[],len)
{
	switch(stage)
	{
		case 0: copy(name,len,sqlTable);
		case 1: copy(name,len,sqlCombatTable);
		case 2: copy(name,len,sqlStreakTable);
		case 3: copy(name,len,gg_extended_table[0]); // skill
		case 4: copy(name,len,gg_extended_table[1]); // skill history
		case 5: copy(name,len,gg_extended_table[2]); // weapon player statistics
		case 6: copy(name,len,gg_extended_table[5]); // level progress
		case 7: copy(name,len,gg_extended_table[6]); // player time and sessions
		case 8: copy(name,len,gg_extended_table[4]); // learned matchup (preserve)
		default: name[0]=0;
	}
}
stock gg_season_snapshot_path(stage,path[],len,bool:staging)
{
	new base[320],name[65],datadir[192],fingerprint=216613626;
	get_datadir(datadir,charsmax(datadir));
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(base,charsmax(base),"%s/gungame/season_close",datadir);
	if(!dir_exists(base)) mkdir(base);
	gg_season_snapshot_table_name(stage,name,charsmax(name));
	formatex(path,len,"%s/%08x_%s_%s.tsv%s",base,fingerprint,gg_season_snapshot_month,name,staging?".part":"");
}
stock gg_season_snapshot_fail(const reason[])
{
	gg_season_snapshot_busy=false;
	gg_season_snapshot_ready=false;
	copy(gg_season_snapshot_last_error,charsmax(gg_season_snapshot_last_error),reason);
	gg_log("critical","[GG-SEASON] Raw SQL snapshot aborted: %s; reset remains BLOCKED",reason);
}
// Dedicated synchronous connection: SQL_ThreadQuery does not preserve a session.
stock bool:gg_season_tx_exec(Handle:connection,const statement[])
{
	new Handle:q=SQL_PrepareQuery(connection,"%s",statement);
	if(q==Empty_Handle) return false;
	new bool:ok=(SQL_Execute(q)!=0);
	SQL_FreeHandle(q);
	return ok;
}
stock bool:gg_season_tx_engine(Handle:connection,const table[])
{
	new Handle:q=SQL_PrepareQuery(connection,"SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s'",table);
	if(q==Empty_Handle) return false;
	new engine[32],bool:ok=false;
	if(SQL_Execute(q) && SQL_NumResults(q)==1)
	{
		SQL_ReadResult(q,0,engine,charsmax(engine));
		ok=(equali(engine,"InnoDB")!=0);
	}
	SQL_FreeHandle(q);
	return ok;
}
stock gg_season_snapshot_hex(const source[],out[],len)
{
	static const digits[]="0123456789ABCDEF";
	new k=0;
	for(new i=0;source[i] && k+2<len;i++)
	{
		new v=source[i] & 255;
		out[k++]=digits[(v>>4)&15];out[k++]=digits[v&15];
	}
	out[k]=0;
}
stock bool:gg_season_tx_page(Handle:connection,bool:verify=false)
{
	new table[65],escaped[130],query[512];
	gg_season_snapshot_table_name(gg_season_snapshot_table,table,charsmax(table));
	if(!table[0] || 2*strlen(serverip)>charsmax(escaped)) return false;
	for(new i=0;table[i];i++)
		if(!((table[i]>='a' && table[i]<='z') || (table[i]>='A' && table[i]<='Z') || (table[i]>='0' && table[i]<='9')) && table[i]!='_') return false;
	new quoted=SQL_QuoteString(connection,escaped,charsmax(escaped),serverip);
	if(quoted<0 || quoted>charsmax(escaped)) return false;
	// Stable ordering for pagination. No LIMIT without ORDER BY.
	if(gg_season_snapshot_table==2)
		formatex(query,charsmax(query),"SELECT * FROM `%s` WHERE serverip='%s' ORDER BY authid,type,timestamp LIMIT %d OFFSET %d",table,escaped,GG_SEASON_SNAPSHOT_PAGE,gg_season_snapshot_offset);
	else if(gg_season_snapshot_table==4)
		formatex(query,charsmax(query),"SELECT * FROM `%s` WHERE serverip='%s' ORDER BY authid,history_date LIMIT %d OFFSET %d",table,escaped,GG_SEASON_SNAPSHOT_PAGE,gg_season_snapshot_offset);
	else if(gg_season_snapshot_table==8)
		formatex(query,charsmax(query),"SELECT * FROM `%s` WHERE serverip='%s' ORDER BY weapon_id,opponent_weapon_id LIMIT %d OFFSET %d",table,escaped,GG_SEASON_SNAPSHOT_PAGE,gg_season_snapshot_offset);
	else if(gg_season_snapshot_table==5)
		formatex(query,charsmax(query),"SELECT * FROM `%s` WHERE serverip='%s' ORDER BY authid,weapon_id LIMIT %d OFFSET %d",table,escaped,GG_SEASON_SNAPSHOT_PAGE,gg_season_snapshot_offset);
	else if(gg_season_snapshot_table==6)
		formatex(query,charsmax(query),"SELECT * FROM `%s` WHERE serverip='%s' ORDER BY authid,weapon_id,level LIMIT %d OFFSET %d",table,escaped,GG_SEASON_SNAPSHOT_PAGE,gg_season_snapshot_offset);
	else
		formatex(query,charsmax(query),"SELECT * FROM `%s` WHERE serverip='%s' ORDER BY authid LIMIT %d OFFSET %d",table,escaped,GG_SEASON_SNAPSHOT_PAGE,gg_season_snapshot_offset);
	new Handle:q=SQL_PrepareQuery(connection,"%s",query);
	if(q==Empty_Handle) return false;
	if(!SQL_Execute(q)) { SQL_FreeHandle(q); return false; }
	// SELECT has acquired the table metadata lock before checking its engine.
	if(gg_season_snapshot_offset==0 && !gg_season_tx_engine(connection,table))
	{ SQL_FreeHandle(q); return false; }
	new path[400]; gg_season_snapshot_path(gg_season_snapshot_table,path,charsmax(path),true);
	if(verify) add(path,charsmax(path),".verify");
	new fp=fopen(path,gg_season_snapshot_offset==0?"wt":"at");
	if(!fp) { SQL_FreeHandle(q); return false; }
	new cols=SQL_NumColumns(q),name[65],value[1024],encoded[2050],bool:ok=true,rows=0;
	if(gg_season_snapshot_offset==0)
	{
		if(fprintf(fp,"GG_SEASON_RAW_SQL_V1^t%s^t%s^n",serverip,gg_season_snapshot_month)<=0) ok=false;
		if(fprintf(fp,"COLUMNS")<=0) ok=false;
		for(new col=0;col<cols;col++)
		{
			SQL_FieldNumToName(q,col,name,charsmax(name));
			if(fprintf(fp,"^t%s",name)<=0) ok=false;
		}
		if(fprintf(fp,"^n")<=0) ok=false;
	}
	while(ok && SQL_MoreResults(q))
	{
		if(fprintf(fp,"ROW")<=0) ok=false;
		for(new col=0;col<cols && ok;col++)
		{
			if(SQL_IsNull(q,col)) { if(fprintf(fp,"^tNULL")<=0) ok=false; }
			else
			{
				SQL_ReadResult(q,col,value,charsmax(value));
				// Reject potentially truncated values rather than archive them.
				if(strlen(value)>=charsmax(value)) { ok=false; break; }
				gg_season_snapshot_hex(value,encoded,charsmax(encoded));
				if(fprintf(fp,"^tH%s",encoded)<=0) ok=false;
			}
		}
		if(fprintf(fp,"^n")<=0) ok=false;
		rows++; SQL_NextRow(q);
	}
	fclose(fp); SQL_FreeHandle(q);
	if(!ok) return false;
	gg_season_snapshot_rows[gg_season_snapshot_table]+=rows;
	if(rows==GG_SEASON_SNAPSHOT_PAGE) gg_season_snapshot_offset+=rows;
	else { gg_season_snapshot_table++; gg_season_snapshot_offset=0; }
	return true;
}
stock gg_season_snapshot_start()
{
	if(gg_season_archive_protected()) return;
	if(gg_season_snapshot_busy || !gg_season_pending[0] || !gg_backend || !sqlInit || tuple==Empty_Handle) return;
	if(gg_season_snapshot_ready && equal(gg_season_snapshot_month,gg_season_pending)) return;
	if(!gg_season_archive_barrier || !gg_season_quiescent() || gg_season_write_snapshot_epoch!=gg_season_write_epoch) return;
	copy(gg_season_snapshot_month,charsmax(gg_season_snapshot_month),gg_season_pending);
	gg_season_snapshot_table=0; gg_season_snapshot_offset=0;
	gg_season_snapshot_ready=false; gg_season_verify_sql_ok=false; gg_season_verify_sql_busy=false;
	gg_season_snapshot_last_error[0]=0;
	for(new i=0;i<GG_SEASON_SNAPSHOT_TABLES;i++) gg_season_snapshot_rows[i]=0;
	gg_season_snapshot_busy=true;
	gg_season_file_inside_sql_cut=false;
	gg_season_file_ready=false;
	gg_season_verify_file_ok=false;
	gg_season_file_busy=false;
	new errnum,error[160];
	new Handle:connection=SQL_Connect(tuple,errnum,error,charsmax(error));
	if(connection==Empty_Handle) { gg_season_snapshot_fail("Dedicated SQL connection failed"); gg_sql_schedule_reconnect(); gg_season_sql_pause("Dedicated SQL connection failed"); return; }
	new bool:ok=SQL_SetCharset(connection,"utf8mb4") &&
		gg_season_tx_exec(connection,"SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ") &&
		gg_season_tx_exec(connection,"START TRANSACTION WITH CONSISTENT SNAPSHOT, READ ONLY");
	while(ok && gg_season_snapshot_table<GG_SEASON_SNAPSHOT_TABLES)
	{
		if(!gg_season_archive_barrier || !gg_season_quiescent() || gg_season_write_snapshot_epoch!=gg_season_write_epoch) { ok=false; break; }
		ok=gg_season_tx_page(connection);
	}
	// Independently serialize the same read view and compare bytes.
	new originalRows[GG_SEASON_SNAPSHOT_TABLES];
	if(ok)
	{
		for(new i=0;i<GG_SEASON_SNAPSHOT_TABLES;i++)
		{ originalRows[i]=gg_season_snapshot_rows[i]; gg_season_snapshot_rows[i]=0; }
		gg_season_snapshot_table=0; gg_season_snapshot_offset=0;
		while(ok && gg_season_snapshot_table<GG_SEASON_SNAPSHOT_TABLES)
			ok=gg_season_cut_stable() && gg_season_tx_page(connection,true);
		for(new i=0;i<GG_SEASON_SNAPSHOT_TABLES;i++)
		{
			new path[400],checkPath[400];
			gg_season_snapshot_path(i,path,charsmax(path),true);
			formatex(checkPath,charsmax(checkPath),"%s.verify",path);
			if(ok && (originalRows[i]!=gg_season_snapshot_rows[i] || !gg_season_file_equal_bytes(path,checkPath))) ok=false;
			if(!ok && file_exists(checkPath)) delete_file(checkPath);
			gg_season_snapshot_rows[i]=originalRows[i];
		}
	}
	// Copy and compare File sources before closing this SQL read view.
	if(ok) ok=gg_season_cut_stable() && gg_season_capture_file_cut();
	if(ok) ok=gg_season_cut_stable() && gg_season_tx_exec(connection,"COMMIT");
	if(!ok) gg_season_tx_exec(connection,"ROLLBACK");
	SQL_FreeHandle(connection);
	if(!ok) { gg_season_file_abort("Joint transaction/copy failed"); gg_season_verify_file_ok=false; gg_season_snapshot_fail("SQL transaction or joint staging export failed"); gg_season_sql_pause("SQL transaction or joint staging export failed"); return; }
	// Publish only after all tables were read and COMMIT succeeded.
	for(new i=0;i<GG_SEASON_SNAPSHOT_TABLES;i++)
	{
		new path[400],published[400];
		gg_season_snapshot_path(i,path,charsmax(path),true);
		gg_season_snapshot_path(i,published,charsmax(published),false);
		new checkPath[400]; formatex(checkPath,charsmax(checkPath),"%s.verify",path);
		if(!rename_file(path,published,1) || !gg_season_file_equal_bytes(published,checkPath))
		{ gg_season_snapshot_fail("Published SQL export content mismatch"); gg_season_sql_pause("Published SQL export content mismatch"); return; }
		delete_file(checkPath);
	}
	gg_season_file_inside_sql_cut=true;
	gg_season_snapshot_busy=false; gg_season_snapshot_ready=true;
	gg_season_sql_cut_epoch=gg_season_archive_barrier_epoch;
	gg_log("stats","[GG-SEASON] InnoDB consistent SQL export completed for %s (NOT reset authorization)",gg_season_snapshot_month);
}


/**
 * Post-export SQL inventory verification.
 * This catches missing/added rows while exporting. It DOES NOT prove an
 * atomic cross-table snapshot or that row contents were unchanged.
 */

stock gg_season_verify_sql_start()
{
	if(gg_season_archive_protected()) return;
	if(gg_season_verify_sql_busy || gg_season_verify_sql_ok ||
	   !gg_season_snapshot_ready || gg_season_snapshot_busy ||
	   !sqlInit || tuple==Empty_Handle || !equal(gg_season_snapshot_month,gg_season_pending)) return;
	gg_season_verify_sql_stage=0;
	gg_season_verify_sql_checked=0;
	gg_season_verify_sql_busy=true;
	gg_season_verify_sql_error[0]=0;
	gg_season_verify_sql_next();
}
stock gg_season_verify_sql_next()
{
	if(!gg_season_verify_sql_busy) return;
	if(gg_season_verify_sql_stage>=GG_SEASON_SNAPSHOT_TABLES)
	{
		gg_season_verify_sql_busy=false;
		gg_season_verify_sql_ok=true;
		gg_log("stats","[GG-SEASON] SQL post-export row counts match for %d tables; atomic consistency NOT proven",gg_season_verify_sql_checked);
		return;
	}
	new table[65],escaped[130],query[512];
	gg_season_snapshot_table_name(gg_season_verify_sql_stage,table,charsmax(table));
	if(!table[0] || gg_sql_quote(escaped,charsmax(escaped),serverip)<0)
	{
		gg_season_verify_sql_busy=false;
		copy(gg_season_verify_sql_error,charsmax(gg_season_verify_sql_error),"Invalid SQL table or server identifier");
		return;
	}
	formatex(query,charsmax(query),"SELECT COUNT(*) FROM `%s` WHERE serverip='%s'",table,escaped);
	new data[1];data[0]=gg_season_verify_sql_stage;
	gg_health_track(true); SQL_ThreadQuery(tuple,"gg_season_verify_sql_result",query,data,sizeof data);
}
public gg_season_verify_sql_result(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	if(failstate != TQUERY_SUCCESS)
	{
		gg_season_verify_sql_busy=false;
		gg_sql_handle_connection_error(failstate,errnum);
		gg_season_sql_pause("Archive SQL callback failed");
		return;
	}
	if(!gg_season_archive_barrier || gg_season_archive_barrier_epoch!=gg_season_write_epoch)
	{
		gg_season_verify_sql_busy=false;
		gg_season_verify_sql_ok=false;
		return;
	}
	if(!gg_season_verify_sql_busy || data[0]!=gg_season_verify_sql_stage) return;
	if(!SQL_NumResults(query))
	{
		gg_season_sql_pause("SQL postflight returned no rows");
		formatex(gg_season_verify_sql_error,charsmax(gg_season_verify_sql_error),"SQL postflight table=%d err=%d %s",data[0],errnum,error);
		gg_season_verify_sql_busy=false;
		gg_season_verify_sql_ok=false;
		return;
	}
	new count=SQL_ReadResult(query,0);
	if(count!=gg_season_snapshot_rows[gg_season_verify_sql_stage])
	{
		formatex(gg_season_verify_sql_error,charsmax(gg_season_verify_sql_error),"SQL row count changed table=%d exported=%d current=%d",gg_season_verify_sql_stage,gg_season_snapshot_rows[gg_season_verify_sql_stage],count);
		gg_season_verify_sql_busy=false;
		gg_season_verify_sql_ok=false;
		gg_season_sql_pause("SQL postflight row count changed"); // restart both exports
		gg_log("critical","[GG-SEASON] %s; snapshot must be restarted",gg_season_verify_sql_error);
		return;
	}
	gg_season_verify_sql_checked++;
	gg_season_verify_sql_stage++;
	gg_season_verify_sql_next();
}

/**
 * Lossless File-backend archive, including offline players.
 * Sources: main/streak flat files plus per-account binary files for combat,
 * skill, skill history, weapon observations, progression and player sessions.
 * File contents are copied byte-for-byte, never parsed or mutated. An
 * inventory manifest is published only after the complete walk succeeded.
 * This is a best-effort copy of live files, NOT a consistent reset snapshot.
 */

stock gg_season_file_root(path[],len)
{
	new datadir[192]; get_datadir(datadir,charsmax(datadir));
	formatex(path,len,"%s/gungame",datadir);
}
stock gg_season_file_target(path[],len)
{
	new datadir[192],root[320],fingerprint=216613626;
	get_datadir(datadir,charsmax(datadir));
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame/season_close",datadir);
	if(!dir_exists(root)) mkdir(root);
	new monthRoot[320];
	formatex(monthRoot,charsmax(monthRoot),"%s/file_%08x_%s",root,fingerprint,gg_season_file_month);
	copy(root,charsmax(root),monthRoot);
	if(!dir_exists(root)) mkdir(root);
	copy(path,len,root);
}
stock gg_season_file_abort(const reason[])
{
	gg_season_file_busy=false;
	gg_season_file_ready=false;
	copy(gg_season_file_error,charsmax(gg_season_file_error),reason);
	gg_log("critical","[GG-SEASON] File snapshot failed: %s; reset remains BLOCKED",reason);
}
stock bool:gg_season_file_copy(const source[],const dest[],&bytes)
{
	new input=fopen(source,"rb"); if(!input) return false;
	new output=fopen(dest,"wb"); if(!output) { fclose(input);return false; }
	new expected=file_size(source,0),stamp=GetFileTime(source,FileTime_LastChange);
	new written=0,byteValue;
	if(expected<0) { fclose(input);fclose(output);delete_file(dest);return false; }
	// Binary-safe: do not use fgets/strlen for the binary account files.
	while(written<expected && !feof(input))
	{
		if(!fread(input,byteValue,BLOCK_CHAR)) break;
		if(!fwrite(output,byteValue,BLOCK_CHAR)) break;
		written++;
	}
	fclose(input);fclose(output);
	if(written!=expected || file_size(source,0)!=expected ||
	   GetFileTime(source,FileTime_LastChange)!=stamp || file_size(dest,0)!=expected)
	{
		delete_file(dest);
		return false;
	}
	bytes=written;
	return true;
}
stock gg_season_file_start()
{
	if(gg_season_archive_protected()) return;
	if(gg_season_file_busy || !gg_season_pending[0]) return;
	if(gg_season_file_ready && equal(gg_season_file_month,gg_season_pending)) return;
	copy(gg_season_file_month,charsmax(gg_season_file_month),gg_season_pending);
	gg_season_file_group=0;
	gg_season_file_count=0;
	gg_season_file_bytes=0;
	gg_season_file_cursor[0]=0;
	gg_season_file_error[0]=0;
	gg_season_file_ready=false;
	gg_season_verify_file_ok=false;
	new target[320];gg_season_file_target(target,charsmax(target));
	formatex(gg_season_file_manifest,charsmax(gg_season_file_manifest),"%s/inventory.tsv.part",target);
	new fp=fopen(gg_season_file_manifest,"wt");
	if(!fp) { gg_season_file_abort("Cannot create File snapshot manifest");return; }
	new result=fprintf(fp,"GG_SEASON_RAW_FILE_V1^t%s^t%s^n",serverip,gg_season_file_month);
	fclose(fp);
	if(result<=0) { gg_season_file_abort("Cannot write File manifest header"); return; }
	gg_season_file_busy=true;
}
stock gg_season_file_step()
{
	if(gg_season_archive_protected()) return;
	if(!gg_season_file_busy) return;
	if(!gg_season_quiescent() || gg_season_write_snapshot_epoch!=gg_season_write_epoch) { gg_season_file_abort("Writer activity during File copy"); return; }
	new root[256],target[320],groupDir[320],name[192],candidate[192];
	new source[380],destination[380],outDir[380];
	gg_season_file_root(root,charsmax(root));
	gg_season_file_target(target,charsmax(target));
	while(gg_season_file_group<GG_SEASON_FILE_GROUPS)
	{
		new bool:flat=bool:(gg_season_file_group<2);
		if(flat)
		{
			if(gg_season_file_cursor[0]) { gg_season_file_group++;gg_season_file_cursor[0]=0;continue; }
			if(gg_season_file_group==0) copy(source,charsmax(source),sfFile);
			else copy(source,charsmax(source),gg_streak_path);
			if(!source[0] || !file_exists(source))
			{
				gg_season_file_abort("Required flat File statistics source is missing");return;
			}
			formatex(name,charsmax(name),"%s.bin",gg_season_file_group_names[gg_season_file_group]);
		}
		else
		{
			formatex(groupDir,charsmax(groupDir),"%s/%s",root,gg_season_file_group_names[gg_season_file_group]);
			if(!dir_exists(groupDir)) { gg_season_file_group++;gg_season_file_cursor[0]=0;continue; }
			new dirName[192];new handle=open_dir(groupDir,dirName,charsmax(dirName));
			if(!handle) { gg_season_file_abort("Cannot enumerate File account directory");return; }
			candidate[0]=0;
			do
			{
				if(equal(dirName,".") || equal(dirName,"..") || contain(dirName,".tmp")>=0 || contain(dirName,".part")>=0) continue;
				if(gg_season_file_cursor[0] && strcmp(dirName,gg_season_file_cursor)<=0) continue;
				if(candidate[0] && strcmp(dirName,candidate)>=0) continue;
				formatex(source,charsmax(source),"%s/%s",groupDir,dirName);
				if(dir_exists(source)) continue;
				copy(candidate,charsmax(candidate),dirName);
			} while(next_file(handle,dirName,charsmax(dirName)));
			close_dir(handle);
			if(!candidate[0]) { gg_season_file_group++;gg_season_file_cursor[0]=0;continue; }
			copy(name,charsmax(name),candidate);
			formatex(source,charsmax(source),"%s/%s",groupDir,name);
		}
		formatex(outDir,charsmax(outDir),"%s/%s",target,gg_season_file_group_names[gg_season_file_group]);
		if(!dir_exists(outDir)) mkdir(outDir);
		if(!dir_exists(outDir)) { gg_season_file_abort("Cannot create File snapshot group directory");return; }
		formatex(destination,charsmax(destination),"%s/%s",outDir,name);
		new bytes;
		if(!gg_season_file_copy(source,destination,bytes))
		{ gg_season_file_abort("File changed during copy or copy failed");return; }
		new fp=fopen(gg_season_file_manifest,"at");
		if(!fp) { gg_season_file_abort("Cannot append File snapshot manifest");return; }
		new result=fprintf(fp,"FILE^t%s^t%s^t%d^t%d^n",gg_season_file_group_names[gg_season_file_group],name,bytes,GetFileTime(source,FileTime_LastChange));
		fclose(fp);
		if(result<=0) { gg_season_file_abort("Cannot write File manifest row"); return; }
		gg_season_file_count++;
		gg_season_file_bytes+=bytes;
		copy(gg_season_file_cursor,charsmax(gg_season_file_cursor),name);
		return; // bounded: copy one account file per periodic tick
	}
	new published[380];formatex(published,charsmax(published),"%s/inventory.tsv",target);
	if(!rename_file(gg_season_file_manifest,published,1))
	{ gg_season_file_abort("Cannot publish File snapshot inventory");return; }
	gg_season_file_busy=false;
	gg_season_file_ready=true;
	gg_season_file_cut_epoch=gg_season_archive_barrier_epoch;
	gg_log("stats","[GG-SEASON] File archive copied month=%s files=%d bytes=%d; consistency/reset NOT confirmed",gg_season_file_month,gg_season_file_count,gg_season_file_bytes);
}

/**
 * A fail-closed monthly rollover state machine.
 * This stage deliberately does NOT delete any player statistics: a durable
 * reset transaction needs a verified File + SQL snapshot of every player,
 * including offline accounts. A monthly award ledger alone is insufficient.
 */
/**
 * Independently enumerate all File sources after export.
 * A source must still exist with the same size and timestamp as its copy.
 * A second directory walk detects newly added or removed account files.
 * No claim of atomicity: equal size/mtime does not prove equal contents.
 */
/**
 * Byte-for-byte File postflight, not merely size/mtime equality.
 * This catches in-place changes which preserve length and modification time.
 * It is NOT a cross-backend transaction or a write barrier.
 */
stock bool:gg_season_file_equal_bytes(const source[],const archived[])
{
	new expected=file_size(source,0);
	if(expected<0 || expected!=file_size(archived,0)) return false;
	new left=fopen(source,"rb");
	if(!left) return false;
	new right=fopen(archived,"rb");
	if(!right) { fclose(left);return false; }
	new a,b;
	new bool:equalContent=true;
	for(new i=0;i<expected;i++)
	{
		if(!fread(left,a,BLOCK_CHAR) || !fread(right,b,BLOCK_CHAR) || a!=b)
		{
			equalContent=false;
			break;
		}
	}
	fclose(left);
	fclose(right);
	return equalContent;
}

stock bool:gg_season_verify_file_run()
{
	gg_season_verify_file_ok=false;
	gg_season_verify_file_checked=0;
	gg_season_verify_file_error[0]=0;
	if(!gg_season_file_ready || gg_season_file_busy || !equal(gg_season_file_month,gg_season_pending)) return false;
	new root[256],target[320],source[380],dest[380],folder[320],name[192];
	gg_season_file_root(root,charsmax(root));
	gg_season_file_target(target,charsmax(target));
	for(new group=0;group<GG_SEASON_FILE_GROUPS;group++)
	{
		if(group<2)
		{
			if(group==0) copy(source,charsmax(source),sfFile);
			else copy(source,charsmax(source),gg_streak_path);
			formatex(dest,charsmax(dest),"%s/%s/%s.bin",target,gg_season_file_group_names[group],gg_season_file_group_names[group]);
			if(!file_exists(source) || !file_exists(dest) || file_size(source,0)!=file_size(dest,0) || GetFileTime(source,FileTime_LastChange)>GetFileTime(dest,FileTime_LastChange) || !gg_season_file_equal_bytes(source,dest))
			{
				formatex(gg_season_verify_file_error,charsmax(gg_season_verify_file_error),"File flat source changed group=%d",group);
				return false;
			}
			gg_season_verify_file_checked++;
			continue;
		}
		formatex(folder,charsmax(folder),"%s/%s",root,gg_season_file_group_names[group]);
		if(!dir_exists(folder)) continue;
		new handle=open_dir(folder,name,charsmax(name));
		if(!handle)
		{
			copy(gg_season_verify_file_error,charsmax(gg_season_verify_file_error),"Cannot enumerate source directory");return false;
		}
		do
		{
			if(equal(name,".") || equal(name,"..") || contain(name,".tmp")>=0 || contain(name,".part")>=0) continue;
			formatex(source,charsmax(source),"%s/%s",folder,name);
			if(dir_exists(source)) continue;
			formatex(dest,charsmax(dest),"%s/%s/%s",target,gg_season_file_group_names[group],name);
			if(!file_exists(dest) || file_size(source,0)!=file_size(dest,0) || GetFileTime(source,FileTime_LastChange)>GetFileTime(dest,FileTime_LastChange) || !gg_season_file_equal_bytes(source,dest))
			{
				formatex(gg_season_verify_file_error,charsmax(gg_season_verify_file_error),"File source changed group=%d file=%s",group,name);
				close_dir(handle);return false;
			}
			gg_season_verify_file_checked++;
		} while(next_file(handle,name,charsmax(name)));
		close_dir(handle);
	}
	if(gg_season_verify_file_checked!=gg_season_file_count)
	{
		formatex(gg_season_verify_file_error,charsmax(gg_season_verify_file_error),"File inventory count changed export=%d current=%d",gg_season_file_count,gg_season_verify_file_checked);
		return false;
	}
	// Reverse walk: reject stale or unexpected files in archive groups.
	new archivedCount=0;
	for(new group=0;group<GG_SEASON_FILE_GROUPS;group++)
	{
		formatex(folder,charsmax(folder),"%s/%s",target,gg_season_file_group_names[group]);
		if(!dir_exists(folder)) continue;
		new handle=open_dir(folder,name,charsmax(name));
		if(!handle) return false;
		do
		{
			if(equal(name,".") || equal(name,"..")) continue;
			if(group<2)
			{
				new expectedName[192];
				formatex(expectedName,charsmax(expectedName),"%s.bin",gg_season_file_group_names[group]);
				if(!equal(name,expectedName)) { close_dir(handle); return false; }
			}
			else
			{
				formatex(source,charsmax(source),"%s/%s/%s",root,gg_season_file_group_names[group],name);
				if(!file_exists(source) || dir_exists(source) || contain(name,".tmp")>=0 || contain(name,".part")>=0)
				{ close_dir(handle); return false; }
			}
			archivedCount++;
		} while(next_file(handle,name,charsmax(name)));
		close_dir(handle);
	}
	if(archivedCount!=gg_season_verify_file_checked)
	{
		copy(gg_season_verify_file_error,charsmax(gg_season_verify_file_error),"Archive reverse inventory mismatch");
		return false;
	}
	gg_season_verify_file_ok=true;
	return true;
}

stock gg_season_state_path(path[],len)
{
	new datadir[192],root[256],fingerprint=216613626;
	get_datadir(datadir,charsmax(datadir));
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame",datadir);
	if(!dir_exists(root)) mkdir(root);
	formatex(root,charsmax(root),"%s/gungame/season_close",datadir);
	if(!dir_exists(root)) mkdir(root);
	formatex(path,len,"%s/%08x.state",root,fingerprint);
}
stock bool:gg_season_month_valid(const month[])
{
	if(strlen(month)!=7 || month[4]!='-') return false;
	for(new i=0;i<7;i++) if(i!=4 && (month[i]<'0' || month[i]>'9')) return false;
	if(str_to_num(month)==0) return false;
	return (month[5]=='0' && month[6]>='1') || (month[5]=='1' && month[6]<='2');
}
// Signed calendar distance; never use seconds/30 days for month arithmetic.
stock gg_season_month_gap(const active[], const current[])
{
	if(!gg_season_month_valid(active) || !gg_season_month_valid(current)) return -2147483647;
	return (str_to_num(current)-str_to_num(active))*12 + str_to_num(current[5])-str_to_num(active[5]);
}
stock bool:gg_season_save()
{
	if(gg_season_state_fault) return false;
	new path[320],tmp[328],line[256],actual[256]; gg_season_state_path(path,charsmax(path));
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	new pending_token[12]; copy(pending_token,charsmax(pending_token),gg_season_pending);
	if(!pending_token[0]) copy(pending_token,charsmax(pending_token),"-");
	formatex(line,charsmax(line),"GG_SEASON_CLOSE_V2^t%s^t%s^t%s^t%d^t%d^t%d^t%d^n",serverip,gg_season_active,pending_token,gg_season_close_blocked,gg_season_phase,gg_season_sql_retry_at,gg_season_sql_retry_count);
	new fp=fopen(tmp,"wt");
	if(!fp) return false;
	new result=fprintf(fp,"%s",line); fclose(fp);
	if(result<=0) return false;
	fp=fopen(tmp,"rt"); if(!fp) return false;
	new bool:ok=(fgets(fp,actual,charsmax(actual))>0 && equal(line,actual)); fclose(fp);
	if(!ok || !rename_file(tmp,path,1)) return false;
	fp=fopen(path,"rt"); if(!fp) return false;
	ok=(fgets(fp,actual,charsmax(actual))>0 && equal(line,actual)); fclose(fp);
	return ok;
}
stock gg_season_load()
{
	if(gg_season_state_fault) return;
	new path[320],tmp[328],line[256],tag[32],ip[64],active[12],pending[12],blocked[8],phase[8],retry[16],count[16];
	gg_season_state_path(path,charsmax(path));
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	new fp=fopen(path,"rt");
	if(fp)
	{
		new n;
		if(fgets(fp,line,charsmax(line))>0)
		{
			trim(line);
			n=parse(line,tag,charsmax(tag),ip,charsmax(ip),active,charsmax(active),pending,charsmax(pending),blocked,charsmax(blocked),phase,charsmax(phase),retry,charsmax(retry),count,charsmax(count));
		}
		fclose(fp);
		new bool:v2=equal(tag,"GG_SEASON_CLOSE_V2")!=0;
		// V1 idle records had an empty pending token, collapsed by parse.
		if(!v2 && n==4 && equal(pending,"0")) { pending[0]=0; copy(blocked,charsmax(blocked),"0"); n=5; }
		if(equal(pending,"-")) pending[0]=0;
		if(equal(ip,serverip) && gg_season_month_valid(active) && (!pending[0] || (gg_season_month_valid(pending) && equal(active,pending))) && (equal(blocked,"0") || equal(blocked,"1")) && ((v2 && n==8) || (!v2 && n==5 && equal(tag,"GG_SEASON_CLOSE_V1"))))
		{
			new ph=v2?str_to_num(phase):(pending[0]?1:0);
			if((v2 && (strlen(phase)!=1 || phase[0]<'0' || phase[0]>'4')) || (pending[0] && (ph==0 || !equal(blocked,"1"))) || (!pending[0] && ph!=0)) { gg_season_state_fault=true; return; }
			copy(gg_season_active,charsmax(gg_season_active),active);
			copy(gg_season_pending,charsmax(gg_season_pending),pending);
			gg_season_close_blocked=bool:str_to_num(blocked);
			gg_season_phase=ph;
			gg_season_sql_retry_at=str_to_num(retry);
			gg_season_sql_retry_count=clamp(str_to_num(count),0,1000000);
			gg_season_sql_paused=(ph==2);
			if(ph==3) gg_season_phase=1; // never resume old SQL offsets
			if(gg_season_archive_protected()) gg_season_state_fault=true; // evidence needs reconciliation
			return;
		}
		gg_season_state_fault=true;
		gg_log("critical","[GG-SEASON] Invalid state; recovery blocked");
		return;
	}
	if(file_exists(path) || file_exists(tmp)) { gg_season_state_fault=true; return; }
	format_time(gg_season_active,charsmax(gg_season_active),"%Y-%m",get_systime());
	if(!gg_season_save()) gg_season_state_fault=true;
}
// Only permit archive reads while the game is idle and the tracked SQL queue
// has drained. Other periodic writers are not yet intercepted; WIP-07 does
// NOT claim an atomic snapshot and cannot release the reset gate.
// Never drop gameplay statistics to make an archive look consistent.
// Writers announce activity and the snapshot coordinator aborts/retries.
// Durable *background task intent* queue. This is NOT a queue of
// gameplay/statistic mutations; the reset gate remains permanently closed.
// Retain durable intents across dispatch; do not mistake scheduling for completion.
// Bounded retry scheduling for durable intents that have not been ACKed.
// No bit is cleared on dispatch; retries are idempotent only where the
// corresponding worker implements its own reconciliation/verification.

stock gg_season_deferred_path(path[],len)
{
	new datadir[192],fingerprint=216613626;
	get_datadir(datadir,charsmax(datadir));
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(path,len,"%s/gungame/season_deferred_%08x.state",datadir,fingerprint);
}
stock bool:gg_season_deferred_save()
{
	new path[320],tmp[328];gg_season_deferred_path(path,charsmax(path));
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	new fp=fopen(tmp,"wt");if(!fp) return false;
	new bool:written=(fprintf(fp,"GG_SEASON_DEFER_V1 %d^n",gg_season_deferred_mask)>0);
	fclose(fp);
	if(!written) { delete_file(tmp); return false; }
	if(!rename_file(tmp,path,1)) { delete_file(tmp);return false; }
	return true;
}
// A corrupt journal must never be treated as an empty queue.
// Fail closed: the month cut remains blocked until the operator repairs it.
stock gg_season_deferred_load()
{
	if(gg_season_deferred_loaded || !serverip[0]) return;
	gg_season_deferred_loaded=true;
	new path[320],line[96],version[40],maskText[24];
	gg_season_deferred_path(path,charsmax(path));
	if(!file_exists(path)) return;
	new fp=fopen(path,"rt");
	if(!fp)
	{
		gg_season_deferred_journal_error=true;
		gg_log("critical","[GG-SEASON] Deferred journal unreadable; snapshot blocked: %s",path);
		return;
	}
	new bool:valid=false;
	if(fgets(fp,line,charsmax(line)))
	{
		parse(line,version,charsmax(version),maskText,charsmax(maskText));
		if(equal(version,"GG_SEASON_DEFER_V1") && maskText[0]
		   && strlen(maskText)==1 && maskText[0]>='0' && maskText[0]<='7')
		{
			gg_season_deferred_mask=str_to_num(maskText);
			valid=true;
		}
	}
	fclose(fp);
	if(!valid)
	{
		gg_season_deferred_journal_error=true;
		gg_log("critical","[GG-SEASON] Invalid deferred journal; snapshot blocked: %s",path);
	}
}
stock bool:gg_season_background_defer(job)
{
	if(!gg_lt_season_coordinator_enabled) return false;
	gg_season_deferred_load();
	if(gg_season_deferred_journal_error)
	{
		gg_season_write_touch("deferred_journal_error");
		return false;
	}
	if(!gg_season_archive_barrier) return false;
	gg_season_archive_deferred_jobs++;
	gg_season_deferred_mask |= job;
	// A newly deferred intent must be eligible for dispatch after lease release.
	gg_season_deferred_dispatched_mask &= ~job;
	if(!gg_season_deferred_save())
		gg_log("critical","[GG-SEASON] Deferred task journal write failed; archive lease revoked");
	// Fail closed on a journal failure: never pretend a pending job was saved.
	// Revoking the lease permits the original task to execute immediately.
	else return true;
	gg_season_deferred_journal_error=true;
	gg_season_write_touch("deferred_journal_write_failed");
	return false;
}
// An intent is acknowledged only after its work reports success.
// A failed journal write leaves the durable bit intact and can be retried.
stock bool:gg_season_deferred_ack(job)
{
	if(!gg_lt_season_coordinator_enabled) return true;
	gg_season_deferred_load();
	if(gg_season_deferred_journal_error) return false;
	if(!(gg_season_deferred_mask & job)) return true;
	new previous=gg_season_deferred_mask;
	gg_season_deferred_mask &= ~job;
	if(!gg_season_deferred_save())
	{
		gg_season_deferred_mask=previous;
		gg_season_deferred_ack_failures++;
		gg_season_deferred_dispatched_mask &= ~job;
		gg_log("critical","[GG-SEASON] deferred completion journal failed job=%d; intent retained",job);
		return false;
	}
	gg_season_deferred_dispatched_mask &= ~job;
	if(job==GG_SEASON_DEFER_EMERGENCY) gg_season_deferred_next_retry[0]=0;
	else if(job==GG_SEASON_DEFER_SQL_REPLAY) gg_season_deferred_next_retry[1]=0;
	else if(job==GG_SEASON_DEFER_FILE_REBUILD) gg_season_deferred_next_retry[2]=0;
	gg_season_deferred_ack_count++;
	gg_log("stats","[GG-SEASON] deferred job completed and acknowledged job=%d",job);
	return true;
}
stock gg_season_deferred_resume()
{
	if(!gg_lt_season_coordinator_enabled) return;
	gg_season_deferred_load();
	if(gg_season_deferred_journal_error || gg_season_archive_barrier || !gg_season_deferred_mask) return;
	// Durable at-least-once intent: NEVER clear a journal bit merely because
	// set_task accepted the job. A crash before/during its work must not lose it.
	// Retry an unacknowledged intent after a cooldown, including without a
	// plugin restart. The journal bit remains authoritative throughout.
	// A worker must verify its output before ACK; repeated scheduling must
	// not be interpreted as successful or exactly-once processing.
	new now=get_systime(), eligible=0;
	if((gg_season_deferred_mask & GG_SEASON_DEFER_EMERGENCY) && now>=gg_season_deferred_next_retry[0])
		eligible |= GG_SEASON_DEFER_EMERGENCY;
	if((gg_season_deferred_mask & GG_SEASON_DEFER_SQL_REPLAY) && now>=gg_season_deferred_next_retry[1])
		eligible |= GG_SEASON_DEFER_SQL_REPLAY;
	if((gg_season_deferred_mask & GG_SEASON_DEFER_FILE_REBUILD) && now>=gg_season_deferred_next_retry[2])
		eligible |= GG_SEASON_DEFER_FILE_REBUILD;
	if(eligible & GG_SEASON_DEFER_EMERGENCY)
	{
		set_task(0.2,"gg_month_emergency_replay");
		gg_season_deferred_dispatched_mask |= GG_SEASON_DEFER_EMERGENCY;
		gg_season_deferred_next_retry[0]=now+GG_SEASON_DEFER_RETRY_SECONDS;
		gg_season_deferred_retry_count[0]++;
		gg_season_deferred_replayed++;
	}
	if(eligible & GG_SEASON_DEFER_SQL_REPLAY)
	{
		set_task(0.3,"gg_month_sql_replay_files");
		gg_season_deferred_dispatched_mask |= GG_SEASON_DEFER_SQL_REPLAY;
		gg_season_deferred_next_retry[1]=now+GG_SEASON_DEFER_RETRY_SECONDS;
		gg_season_deferred_retry_count[1]++;
		gg_season_deferred_replayed++;
	}
	if(eligible & GG_SEASON_DEFER_FILE_REBUILD)
	{
		set_task(0.4,"gg_month_file_rebuild_all");
		gg_season_deferred_dispatched_mask |= GG_SEASON_DEFER_FILE_REBUILD;
		gg_season_deferred_next_retry[2]=now+GG_SEASON_DEFER_RETRY_SECONDS;
		gg_season_deferred_retry_count[2]++;
		gg_season_deferred_replayed++;
	}
}
stock bool:gg_season_cut_stable()
{
	return gg_season_archive_barrier && gg_season_archive_barrier_epoch==gg_season_write_epoch &&
		gg_season_cut_backend==gg_backend && gg_season_cut_dual==gg_backend_dual &&
		equal(gg_season_snapshot_month,gg_season_pending) && gg_season_quiescent();
}
stock bool:gg_season_capture_file_cut()
{
	gg_season_file_start();
	while(gg_season_file_busy)
	{
		if(!gg_season_cut_stable()) { gg_season_file_abort("Joint cut invalidated"); return false; }
		gg_season_file_step();
	}
	return gg_season_file_ready && gg_season_verify_file_run() && gg_season_cut_stable();
}
stock bool:gg_season_joint_candidate()
{
	return gg_season_archive_barrier && gg_season_archive_barrier_epoch==gg_season_write_epoch &&
		gg_season_cut_backend==gg_backend && gg_season_cut_dual==gg_backend_dual &&
		gg_season_file_inside_sql_cut && gg_season_file_ready && gg_season_snapshot_ready && gg_season_verify_file_ok && gg_season_verify_sql_ok &&
		!gg_season_file_busy && !gg_season_snapshot_busy && !gg_season_verify_sql_busy && !gg_season_inventory_busy &&
		gg_season_file_cut_epoch==gg_season_archive_barrier_epoch && gg_season_sql_cut_epoch==gg_season_archive_barrier_epoch &&
		equal(gg_season_file_month,gg_season_pending) && equal(gg_season_snapshot_month,gg_season_pending);
}
// Persistent evidence only; never authorizes reset.
stock gg_season_receipt_path(path[],len)
{
	new statePath[320]; gg_season_state_path(statePath,charsmax(statePath));
	formatex(path,len,"%s.%s.verified",statePath,gg_season_pending);
}
// Any published evidence or interrupted receipt publication
// protects the raw archive. Presence is NOT proof of content validity.
stock bool:gg_season_archive_protected()
{
	if(gg_season_state_fault || gg_season_phase==4) return true;
	if(!gg_season_pending[0]) return false;
	new path[380],part[390];
	gg_season_receipt_path(path,charsmax(path));
	formatex(part,charsmax(part),"%s.part",path);
	return file_exists(path) || dir_exists(path) || file_exists(part) || dir_exists(part);
}
stock bool:gg_season_write_receipt()
{
	if(gg_season_archive_protected()) return false;
	if(!gg_season_joint_candidate() || !gg_season_quiescent()) return false;
	new path[380],tmp[390],line[256],actual[256];
	gg_season_receipt_path(path,charsmax(path));
	// Never overwrite historical evidence; recovery must reconcile it first.
	if(file_exists(path)) return false;
	formatex(tmp,charsmax(tmp),"%s.part",path);
	formatex(line,charsmax(line),"GG_ARCHIVE_VERIFIED_V1^t%s^t%s^t%d^t%d^t%d^t%d^t%d^n",serverip,gg_season_pending,gg_season_cut_backend,gg_season_cut_dual,gg_season_archive_barrier_epoch,gg_season_verify_file_checked,gg_season_verify_sql_checked);
	new fp=fopen(tmp,"wt");
	if(!fp) return false;
	new result=fprintf(fp,"%s",line);
	fclose(fp);
	if(result<=0) return false;
	fp=fopen(tmp,"rt");
	if(!fp) return false;
	new bool:ok=(fgets(fp,actual,charsmax(actual))>0 && equal(line,actual));
	fclose(fp);
	if(!ok || !gg_season_joint_candidate() || !gg_season_quiescent()) return false;
	if(!rename_file(tmp,path,1)) return false;
	fp=fopen(path,"rt");
	if(!fp) return false;
	ok=(fgets(fp,actual,charsmax(actual))>0 && equal(line,actual));
	fclose(fp);
	return ok;
}
stock gg_season_archive_barrier_release()
{
	// A cooperative lease can be released only after all known export and
	// postflight stages have completed without an intervening write epoch.
	// This does not claim coverage of every persistence entry point.
	if(gg_season_snapshot_busy || gg_season_file_busy || gg_season_verify_sql_busy) return;
	if(!gg_season_snapshot_ready || !gg_season_file_ready ||
	   !gg_season_verify_file_ok || !gg_season_verify_sql_ok) return;
	if(!gg_season_joint_candidate()) return;
	// Never publish a quiet lease while a durable replay intent
	// is still unacknowledged. Replay completion must precede the cut.
	if(gg_season_deferred_journal_error || gg_season_deferred_mask) return;
	// Fail closed: all threaded callbacks and known persistence queues must drain.
	if(gg_health_pending != 0 || gg_season_sql_accounting_underflow != 0) return;
	if(gg_season_sql_dispatch_total != gg_season_sql_callback_total) return;
	if(gg_sql_save_pending || gg_rating_sql_pending || gg_win_sql_pending ||
	   gg_history_write_pending || gg_history_queue_count > 0) return;
	if(get_playersnum() > 0) return;
	if(!gg_season_write_receipt())
	{ if(gg_season_archive_protected()) gg_season_state_fault=true; gg_log("critical","[GG-SEASON] Archive evidence not published or already exists; reset blocked"); return; }
	gg_season_phase=4;
	if(!gg_season_save()) { gg_season_state_fault=true; return; }
	gg_season_archive_barrier=false;
	gg_season_sql_retry_count=0;
	gg_season_sql_retry_at=0;
	gg_season_sql_paused=false;
	gg_season_sql_pause_reason[0]=0;
	gg_season_deferred_resume();
}
// Record selected in-memory gameplay mutation entry points before
// their subsequent persistence. Diagnostic only: this is not a write-ahead
// journal and MUST NOT be used to authorize a destructive season reset.
stock gg_season_gameplay_mutation(family, const reason[])
{
	if(family < 0 || family >= GG_SEASON_GAMEPLAY_FAMILIES) return;
	if(!gg_season_pending[0]) return;
	gg_season_gameplay_counts[family]++;
	gg_season_gameplay_total++;
	gg_season_write_touch(reason);
}
// Central classification for known player-stat persistence entry points.
// This is instrumentation, NOT a durable mutation queue or write suppression.
// Durable *diagnostic intent* for admission points. This is NOT a
// replayable mutation queue: the hook does not know the changed field or value.
// A nonempty intent file after a crash prevents an unverified season cut.
stock gg_season_admission_intent_path(path[],len)
{
	new datadir[192],fingerprint=216613626;
	get_datadir(datadir,charsmax(datadir));
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(path,len,"%s/gungame/season_admission_%08x.log",datadir,fingerprint);
}
stock gg_season_admission_intent_load()
{
	if(gg_season_admission_intent_loaded || !serverip[0]) return;
	gg_season_admission_intent_loaded=true;
	new path[320];gg_season_admission_intent_path(path,charsmax(path));
	if(file_exists(path))
	{
		// Cannot prove an earlier admission was durably applied or replayed.
		gg_season_admission_intent_error=true;
		gg_log("critical","[GG-SEASON] Unreconciled mutation admission intent: %s; rollover blocked",path);
	}
}
stock bool:gg_season_admission_intent_record(family,const reason[])
{
	if(!gg_season_pending[0]) return true;
	gg_season_admission_intent_load();
	gg_mutq_load();
	if(gg_season_admission_intent_error) return false;
	new path[320];gg_season_admission_intent_path(path,charsmax(path));
	new fp=fopen(path,"at");
	if(!fp)
	{
		gg_season_admission_intent_error=true;
		gg_log("critical","[GG-SEASON] Mutation admission journal open failed; rollover blocked");
		return false;
	}
	fprintf(fp,"GG_ADMISSION_V1 %d %d %d %s^n",get_systime(),++gg_season_admission_intent_count,family,reason);
	fclose(fp);
	// This is a conservative safety latch, not a replay acknowledgment.
	gg_season_admission_intent_error=true;
	return true;
}
stock gg_season_mutation_admit(family, const reason[])
{
	if(!gg_lt_season_coordinator_enabled) return;
	if(family < 0 || family >= GG_SEASON_MUTATION_FAMILIES) return;
	if(!gg_season_pending[0]) return;
	gg_season_admission_intent_record(family,reason);
	gg_season_mutation_counts[family]++;
	gg_season_mutation_total++;
	gg_season_mutation_last_family=family;
	gg_season_write_touch(reason);
}
stock gg_season_write_touch(const reason[])
{
	if(gg_season_archive_barrier)
	{
		// Never lose a statistics write. Revoke the archive lease instead.
		gg_season_archive_barrier=false;
		gg_season_archive_barrier_revoked++;
	}
	gg_season_write_epoch++;
	gg_season_write_events++;
	gg_season_write_last=get_systime();
	copy(gg_season_write_reasons,charsmax(gg_season_write_reasons),reason);
	if(gg_season_pending[0])
	{
		gg_season_inventory_ok=false;
		gg_season_quiet_since=0;
		gg_season_quiet_ready=false;
		gg_season_snapshot_ready=false;
		gg_season_file_ready=false;
		gg_season_verify_file_ok=false;
		gg_season_verify_sql_ok=false;
	}
}
stock bool:gg_season_quiescent()
{
	gg_mutq_load();
	new reason[160];
	if(get_playersnum() > 0) copy(reason,charsmax(reason),"players connected; game writes may be active");
	else if(gg_mutq_fault || gg_mutq_count > 0)
		copy(reason,charsmax(reason),"durable mutation queue not reconciled; snapshot blocked");
	else if(gg_season_admission_intent_error)
		copy(reason,charsmax(reason),"unreconciled mutation admission journal; reset/snapshot blocked");
	else if(gg_season_deferred_journal_error)
		copy(reason,charsmax(reason),"deferred journal invalid or unreadable; manual repair required");
	else if(gg_season_deferred_mask)
		formatex(reason,charsmax(reason),"durable replay intents still unacknowledged mask=%d",gg_season_deferred_mask);
	else if(gg_season_write_last && get_systime()-gg_season_write_last < 5) copy(reason,charsmax(reason),"recent statistics writer activity");
	else if(gg_season_sql_accounting_underflow > 0) copy(reason,charsmax(reason),"SQL callback accounting underflow; manual investigation required");
	else if(gg_season_sql_dispatch_total != gg_season_sql_callback_total)
		copy(reason,charsmax(reason),"SQL lifecycle dispatch/callback mismatch; snapshot denied");
	else if(gg_health_pending > 0 || gg_sql_save_pending || gg_rating_sql_pending || gg_win_sql_pending || gg_history_write_pending || gg_history_queue_count > 0)
		formatex(reason,charsmax(reason),"pending writes: sql=%d save=%d rating=%d motd=%d history=%d queue=%d",gg_health_pending,gg_sql_save_pending,gg_rating_sql_pending,gg_win_sql_pending,gg_history_write_pending,gg_history_queue_count);
	else if(!sqlInit && gg_backend == 1) copy(reason,charsmax(reason),"SQL unavailable");
	if(reason[0])
	{
		if(!equal(gg_season_quiet_reason,reason)) copy(gg_season_quiet_reason,charsmax(gg_season_quiet_reason),reason);
		gg_season_quiet_since=0;
		gg_season_quiet_ready=false;
		return false;
	}
	if(!gg_season_quiet_since) gg_season_quiet_since=get_systime();
	if(get_systime()-gg_season_quiet_since < 5)
	{
		copy(gg_season_quiet_reason,charsmax(gg_season_quiet_reason),"waiting for 5-second idle stability window");
		gg_season_quiet_ready=false;
		return false;
	}
	gg_season_quiet_ready=true;
	gg_season_write_snapshot_epoch=gg_season_write_epoch;
	gg_season_quiet_reason[0]=0;
	return true;
}
stock gg_season_quiet_abort(const reason[])
{
	// Abort is not a successful release: invalidate the lease and epoch first.
	gg_season_write_touch(reason);
	if(gg_season_snapshot_busy) gg_season_snapshot_fail(reason);
	if(gg_season_file_busy) gg_season_file_abort(reason);
	gg_season_snapshot_ready=false;
	gg_season_file_ready=false;
	gg_season_verify_file_ok=false;
	gg_season_verify_sql_ok=false;
	gg_season_quiet_failures++;
}
// Discard the entire unconfirmed cut, never resume an old SQL offset.
stock gg_season_sql_pause(const reason[])
{
	gg_season_quiet_abort(reason);
	gg_season_inventory_ok=false;
	gg_season_file_inside_sql_cut=false;
	// Do not clear busy flags for outstanding threaded callbacks here.
	// Their completion must drain the accounting before another cut starts.
	gg_season_sql_paused=true;
	if(gg_season_sql_retry_count<1000000) gg_season_sql_retry_count++;
	new delay=60;
	for(new i=1;i<gg_season_sql_retry_count && delay<600;i++) delay*=2;
	if(delay>600) delay=600;
	gg_season_sql_retry_at=get_systime()+delay;
	copy(gg_season_sql_pause_reason,charsmax(gg_season_sql_pause_reason),reason);
	gg_season_phase=2;
	if(!gg_season_save()) gg_season_state_fault=true;
	gg_log("critical","[GG-SEASON] SQL archive paused month=%s retry=%d reason=%s",gg_season_pending,delay,reason);
}
public gg_season_tick()
{
	if(!gg_lt_season_coordinator_enabled) return;
	if(!serverip[0]) return;
	gg_season_deferred_load();
	gg_season_admission_intent_load();
	if(!gg_season_archive_barrier) gg_season_deferred_resume();
	if(!gg_season_active[0]) gg_season_load();
	if(gg_season_state_fault) return;
	new current[12]; format_time(current,charsmax(current),"%Y-%m",get_systime());
	new gap=gg_season_month_gap(gg_season_active,current);
	// The active cursor is persistent. Never skip a month or label a live
	// cumulative snapshot as several historical months. No dated raw replay
	// or completed-month commit exists yet, so multi-month recovery is held.
	if(gap<=0 || gap>1)
	{
		if(gg_season_archive_barrier) gg_season_quiet_abort("Calendar gap or clock rollback");
		if(gap>1 && !gg_season_pending[0])
		{
			copy(gg_season_pending,charsmax(gg_season_pending),gg_season_active);
			gg_season_close_blocked=true;
			gg_season_phase=1;
			if(!gg_season_save()) gg_season_state_fault=true;
		}
		return;
	}
	if(!gg_season_pending[0])
	{
		copy(gg_season_pending,charsmax(gg_season_pending),gg_season_active);
		gg_season_close_blocked=true;
		gg_season_phase=1;
		if(gg_season_archive_protected()) { gg_season_state_fault=true; return; }
		if(!gg_season_save()) { gg_log("critical","[GG-SEASON] Cannot persist pending month=%s",gg_season_pending); return; }
		gg_log("critical","[GG-SEASON] Month close pending=%s new=%s reset=%d; no player data will be deleted before durable archive confirmation",gg_season_pending,current,get_pcvar_num(gg_stats_season_reset));
	}
	// Check before rewriting state or acquiring a new export lease.
	if(gg_season_archive_protected()) return;
	if(!gg_season_save()) return; // pending month must survive retry
	if(gg_backend && (!sqlInit || tuple==Empty_Handle || gg_sql_init_pending || gg_sql_probe_pending))
	{
		if(!gg_season_sql_paused || get_systime()>=gg_season_sql_retry_at)
			gg_season_sql_pause("SQL backend unavailable or reconnecting");
		return;
	}
	if(gg_season_sql_paused && get_systime()<gg_season_sql_retry_at) return;
	if(gg_season_sql_paused && (gg_health_pending || gg_season_inventory_busy || gg_season_verify_sql_busy)) return;
	// A persisted background intent is a dependency, not a hint.
	// Finish/ack it before taking a new snapshot; do not silently archive
	// around unapplied emergency or monthly replay work.
	if(gg_season_deferred_journal_error || gg_season_deferred_mask)
	{
		if(gg_season_archive_barrier || gg_season_snapshot_busy || gg_season_file_busy || gg_season_verify_sql_busy)
			gg_season_quiet_abort("Unacknowledged durable replay intent");
		gg_season_deferred_resume();
		return;
	}
	if(gg_season_archive_barrier && get_playersnum()==0 && (gg_season_inventory_busy || gg_season_snapshot_busy || gg_season_verify_sql_busy) && gg_health_pending > 0) return;
	if(!gg_season_quiescent())
	{
		if(gg_season_archive_barrier || gg_season_snapshot_busy || gg_season_file_busy || gg_season_verify_sql_busy)
			gg_season_quiet_abort("Quiescence lost while exporting; discard archive verification");
		return;
	}
	// Background reconciliation must not inject writes into the snapshot.
	// Foreground/health writers still proceed and invalidate the snapshot.
	if(!gg_season_archive_barrier)
	{
		if(gg_season_sql_paused)
		{
			gg_season_sql_paused=false;
			gg_log("stats","[GG-SEASON] Retrying full archive for pending month=%s",gg_season_pending);
		}
		gg_season_phase=3;
		if(!gg_season_save()) { gg_season_state_fault=true; return; }
		gg_season_archive_barrier=true;
		gg_season_archive_barrier_epoch=gg_season_write_epoch;
		gg_season_cut_backend=gg_backend;
		gg_season_cut_dual=gg_backend_dual;
		gg_season_snapshot_ready=false;
		gg_season_file_ready=false;
		gg_season_verify_file_ok=false;
		gg_season_verify_sql_ok=false;
		gg_season_inventory_ok=false;
	}
	if(gg_season_cut_backend!=gg_backend || gg_season_cut_dual!=gg_backend_dual)
	{ gg_season_quiet_abort("Backend changed during archive cut"); return; }
	// Rebuild immutable File leaderboard and schedule SQL reconciliation.
	// Do not advance active month while the all-account archive and SQL
	// confirmation have not been implemented/verified.
	if(gg_backend && !gg_season_inventory_ok)
	{
		gg_season_inventory_start();
		return;
	}
	gg_season_snapshot_start();
	if(gg_season_snapshot_busy || (gg_backend && !gg_season_snapshot_ready)) return;
	if(gg_backend && (!gg_season_file_inside_sql_cut || !gg_season_file_ready || !gg_season_verify_file_ok))
	{ gg_season_snapshot_ready=false; return; }
	if(!gg_backend) { gg_season_file_start(); gg_season_file_step(); }
	if(gg_season_file_ready && !gg_season_verify_file_ok)
	{
		if(!gg_season_verify_file_run())
		{
			gg_season_file_ready=false; // force fresh copy, never trust stale inventory
			gg_log("critical","[GG-SEASON] File postflight failed: %s",gg_season_verify_file_error);
		}
	}
	if(!gg_season_file_ready || !gg_season_verify_file_ok) return;
	gg_season_verify_sql_start();
	// The coordinator owns only the current export pass; allow background
	// workers to resume once all file and SQL snapshot stages have ended.
	// Do not release the cooperative lease before both postflight
	// verifications succeeded against the same writer epoch.
	gg_season_archive_barrier_release();
	if(!gg_season_archive_barrier && gg_month_file_rebuild(gg_season_pending))
	{
		// Existing scheduled SQL replay task handles this without overlapping queries.
	}
}
// Centralized, fail-closed season reset authorization.
// A successful export/postflight is NOT a durable archive commit.
stock bool:gg_season_reset_allowed(reason[], len)
{
	if(!gg_lt_season_coordinator_enabled) { copy(reason,len,"LT_SEASON_COORDINATOR_DISABLED"); return false; }
	gg_mutq_load();
	if(get_pcvar_num(gg_stats_season_reset)!=1)
		copy(reason,len,"RESET_DISABLED_BY_CVAR");
	else if(strlen(gg_season_pending)!=7 || !equal(gg_season_pending,gg_season_active) || !gg_season_close_blocked)
		copy(reason,len,"NO_VALID_PENDING_CLOSE");
	else if(!sqlInit)
		copy(reason,len,"SQL_UNAVAILABLE");
	else if(gg_mutq_fault || gg_mutq_count || gg_season_admission_intent_error || gg_season_deferred_journal_error || gg_season_deferred_mask)
		copy(reason,len,"UNRECONCILED_MUTATIONS_OR_JOURNALS");
	else if(get_playersnum() || gg_health_pending || gg_sql_save_pending || gg_rating_sql_pending || gg_win_sql_pending || gg_history_write_pending || gg_history_queue_count || gg_season_sql_accounting_underflow || gg_season_sql_dispatch_total!=gg_season_sql_callback_total)
		copy(reason,len,"WRITERS_NOT_DRAINED");
	else if(!gg_season_archive_barrier || gg_season_archive_barrier_epoch!=gg_season_write_epoch)
		copy(reason,len,"NO_STABLE_ARCHIVE_LEASE");
	else if(gg_season_file_busy || gg_season_snapshot_busy || !gg_season_file_ready || !gg_season_snapshot_ready || !gg_season_verify_file_ok || !gg_season_verify_sql_ok || !equal(gg_season_file_month,gg_season_pending) || !equal(gg_season_snapshot_month,gg_season_pending))
		copy(reason,len,"ARCHIVE_POSTFLIGHT_INCOMPLETE");
	else if(!gg_season_joint_candidate())
		copy(reason,len,"NO_COMMON_ARCHIVE_CANDIDATE");
	else
		// Deliberately non-authorizing until tasks 13-20 and 29-30 provide
		// a durable, month-bound commit and an idempotent reset protocol.
		copy(reason,len,"DURABLE_ARCHIVE_COMMIT_AND_RESET_PROTOCOL_NOT_IMPLEMENTED");
	return false;
}
public gg_season_status_cmd(id,level,cid)
{
	if(id && !cmd_access(id,level,cid,1)) return PLUGIN_HANDLED;
	console_print(id,"[GG-SEASON] LT coordinator enabled=%d; historical match jobs remain scheduled",gg_lt_season_coordinator_enabled);
	gg_mutq_replay_diagnose(id);
	new receipt[380]; gg_season_receipt_path(receipt,charsmax(receipt));
	console_print(id,"[GG-SEASON] verification_receipt_present=%d (evidence only; not reset authorization)",file_exists(receipt));
	console_print(id,"[GG-SEASON] phase=%d state_fault=%d raw_archive_protected=%d",gg_season_phase,gg_season_state_fault,gg_season_archive_protected());
	console_print(id,"[GG-SEASON] sql_paused=%d retry_at=%d retries=%d reason=%s",gg_season_sql_paused,gg_season_sql_retry_at,gg_season_sql_retry_count,gg_season_sql_pause_reason);
	console_print(id,"[GG-SEASON] file_inside_sql_cut=%d",gg_season_file_inside_sql_cut);
	console_print(id,"[GG-SEASON] joint_candidate=%d file_epoch=%d sql_epoch=%d atomic_cut=0",gg_season_joint_candidate(),gg_season_file_cut_epoch,gg_season_sql_cut_epoch);
	new now[12];format_time(now,charsmax(now),"%Y-%m",get_systime());
	new gap=gg_season_month_gap(gg_season_active,now);
	console_print(id,"[GG-SEASON] calendar_gap=%d catchup_blocked=%d clock_or_state_invalid=%d oldest=%s",gap,gap>1,gap<0 || (gap==0 && gg_season_pending[0]),gg_season_active);
	console_print(id,"[GG-SEASON] active=%s current=%s pending=%s reset=%d backend=%d dual=%d SQL=%d",gg_season_active,now,gg_season_pending,get_pcvar_num(gg_stats_season_reset),gg_backend,gg_backend_dual,sqlInit);
	console_print(id,"[GG-SEASON] SQL preflight: ready=%d busy=%d stats_rows=%d combat_rows=%d sampled_at=%d",gg_season_inventory_ok,gg_season_inventory_busy,gg_season_inventory_count[0],gg_season_inventory_count[1],gg_season_inventory_time);
	console_print(id,"[GG-SEASON] raw_sql_snapshot: isolation=REPEATABLE_READ dedicated_session=1 ready=%d busy=%d table=%d offset=%d error=%s",gg_season_snapshot_ready,gg_season_snapshot_busy,gg_season_snapshot_table,gg_season_snapshot_offset,gg_season_snapshot_last_error);
	console_print(id,"[GG-SEASON] raw_file_snapshot: ready=%d busy=%d group=%d files=%d bytes=%d error=%s",gg_season_file_ready,gg_season_file_busy,gg_season_file_group,gg_season_file_count,gg_season_file_bytes,gg_season_file_error);
	console_print(id,"[GG-SEASON] writer_epoch=%d writer_events=%d last_write=%d last_writer=%s",gg_season_write_epoch,gg_season_write_events,gg_season_write_last,gg_season_write_reasons);
	console_print(id,"[GG-SEASON] postflight: file_ok=%d checked=%d file_error=%s SQL_counts_ok=%d SQL_checked=%d sql_error=%s",gg_season_verify_file_ok,gg_season_verify_file_checked,gg_season_verify_file_error,gg_season_verify_sql_ok,gg_season_verify_sql_checked,gg_season_verify_sql_error);
	console_print(id,"[GG-SEASON] FILE_BYTE_COMPARE=%d SQL_ROW_COUNTS=%d; these are postflight checks, NOT a single point-in-time cut",gg_season_verify_file_ok,gg_season_verify_sql_ok);
	console_print(id,"[GG-SEASON] quiescence_ready=%d quiet_since=%d aborts=%d reason=%s",gg_season_quiet_ready,gg_season_quiet_since,gg_season_quiet_failures,gg_season_quiet_reason);
	console_print(id,"[GG-SEASON] cooperative_barrier=%d lease_epoch=%d revoked=%d deferred_background_jobs=%d",gg_season_archive_barrier,gg_season_archive_barrier_epoch,gg_season_archive_barrier_revoked,gg_season_archive_deferred_jobs);
	console_print(id,"[GG-SEASON] sql_lifecycle: dispatched=%d callbacks=%d in_flight=%d peak=%d failed=%d underflow=%d",gg_season_sql_dispatch_total,gg_season_sql_callback_total,gg_health_pending,gg_season_sql_inflight_peak,gg_season_sql_callback_errors,gg_season_sql_accounting_underflow);
	console_print(id,"[GG-SEASON] barrier_verified=%d epoch_stable=%d file_verified=%d sql_verified=%d",gg_season_archive_barrier,gg_season_archive_barrier_epoch==gg_season_write_epoch,gg_season_verify_file_ok,gg_season_verify_sql_ok);
	console_print(id,"[GG-SEASON] WIP-18: deferred_mask=%d dispatched_mask=%d dispatch_count=%d unacked_intents=%d",gg_season_deferred_mask,gg_season_deferred_dispatched_mask,gg_season_deferred_replayed,gg_season_deferred_mask);
	console_print(id,"[GG-SEASON] WIP-20: journal_error=%d acknowledged=%d ack_failures=%d",gg_season_deferred_journal_error,gg_season_deferred_ack_count,gg_season_deferred_ack_failures);
	console_print(id,"[GG-SEASON] WIP-21: durable_retry next=[%d,%d,%d] attempts=[%d,%d,%d] cooldown=%ds (unacked jobs only)",gg_season_deferred_next_retry[0],gg_season_deferred_next_retry[1],gg_season_deferred_next_retry[2],gg_season_deferred_retry_count[0],gg_season_deferred_retry_count[1],gg_season_deferred_retry_count[2],GG_SEASON_DEFER_RETRY_SECONDS);
	console_print(id,"[GG-SEASON] WIP-20: replay_dependency_clear=%d snapshot_admission=%s",!gg_season_deferred_journal_error && gg_season_deferred_mask==0,(gg_season_deferred_journal_error ? "BLOCKED_INVALID_JOURNAL" : (gg_season_deferred_mask ? "BLOCKED_UNACKED_REPLAY" : "ELIGIBLE_FOR_OTHER_GATES")));
	console_print(id,"[GG-SEASON] WIP-23 mutation_admission: observed=%d last_family=%d; families: main=%d combat=%d rating=%d activity=%d weapon=%d skill=%d weapon_rating=%d history=%d monthly=%d history_queue=%d",gg_season_mutation_total,gg_season_mutation_last_family,gg_season_mutation_counts[0],gg_season_mutation_counts[1],gg_season_mutation_counts[2],gg_season_mutation_counts[3],gg_season_mutation_counts[4],gg_season_mutation_counts[5],gg_season_mutation_counts[6],gg_season_mutation_counts[7],gg_season_mutation_counts[8],gg_season_mutation_counts[9]);
	console_print(id,"[GG-SEASON] WIP-23: selected persistence entry points centralized; direct in-memory mutations and unclassified SQL/file writes remain unguarded");
	console_print(id,"[GG-SEASON] WIP-22: monthly gameplay events invalidate snapshot before journal commit; full mutation queue NOT implemented");
	console_print(id,"[GG-SEASON] complete_write_interception=0 durable_gameplay_mutation_queue=0 atomic_dual_snapshot=0 reset_allowed=0");
	console_print(id,"[GG-SEASON] CONSISTENT_SNAPSHOT=0 (not all direct/indirect writers are deferred and SQL is not transactionally frozen); RESET_BLOCKED=1");
	new reset_reason[96];
	new bool:reset_allowed=gg_season_reset_allowed(reset_reason,charsmax(reset_reason));
	console_print(id,"[GG-SEASON] reset_gate=%s reason=%s",(reset_allowed ? "ALLOWED" : "BLOCKED"),reset_reason);
	return PLUGIN_HANDLED;
}

// RF06: one deferred rebuild for a burst of committed ledgers.
public gg_month_file_rebuild_deferred()
{
	if(gg_lt_shutdown || gg_mapchange_dispatched) return;
	if(gg_season_background_defer(GG_SEASON_DEFER_FILE_REBUILD)) return;
	if(gg_month_rebuild_pending[0] && !gg_month_file_rebuild(gg_month_rebuild_pending))
		gg_log("critical","[GG-MONTH] Deferred rebuild failed month=%s; periodic recovery retained",gg_month_rebuild_pending);
	gg_month_rebuild_pending[0]=0;
}

/** Periodic restart recovery: regenerate every month from immutable events. */
public gg_month_file_rebuild_all()
{
	if(gg_season_background_defer(GG_SEASON_DEFER_FILE_REBUILD)) return;
	if(!serverip[0]) return;
	new datadir[192],root[300],name[64];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(root,charsmax(root),"%s/gungame",datadir);
	if(!gg_ensure_directory(root)) { gg_log("critical","[GG-MONTH] cannot create directory: %s",root); return; }
	formatex(root,charsmax(root),"%s/gungame/month_awards",datadir);
	if(!gg_ensure_directory(root)) { gg_log("critical","[GG-MONTH] cannot create directory: %s",root); return; }
	formatex(root,charsmax(root),"%s/gungame/month_awards/%08x",datadir,fingerprint);
	if(!gg_ensure_directory(root)) { gg_log("critical","[GG-MONTH] cannot create directory: %s",root); return; }
	new handle=open_dir(root,name,charsmax(name));
	// Missing archive root is not proof of successful recovery.
	if(!handle)
	{
		gg_log("critical","[GG-SEASON] File rebuild root unavailable: %s; deferred intent retained",root);
		return;
	}
	new bool:allOk=true,processed=0;
	do
	{
		if(strlen(name)!=7 || name[4]!='-') continue;
		new monthDir[320];
		formatex(monthDir,charsmax(monthDir),"%s/%s",root,name);
		if(dir_exists(monthDir))
		{
			processed++;
			if(!gg_month_file_rebuild(name))
			{
				allOk=false;
				gg_log("critical","[GG-SEASON] File rebuild failed month=%s; deferred intent retained",name);
			}
		}
	} while(next_file(handle,name,charsmax(name)));
	close_dir(handle);
	// Do not infer completion from an empty directory.
	if(allOk && processed>0) gg_season_deferred_ack(GG_SEASON_DEFER_FILE_REBUILD);
	else if(processed==0)
	{
		if(gg_season_deferred_mask & GG_SEASON_DEFER_FILE_REBUILD) gg_log("critical","[GG-SEASON] File rebuild found no monthly archives; no completion acknowledgement");
		else if(gg_debug_active(gg_debug_dev,2)) gg_log("development","[GG-MONTH] No monthly archives yet: %s",root);
	}
}

stock gg_month_restore_bases(count,players[],previousCombat[][4],previousTime[],previousAuth[][32],previousAssist[])
{
	gg_season_mutation_admit(0, "wip28_03_gg_month_restore_bases");
	for(new x=0;x<count;x++)
	{
		new player=players[x];
		if(player<1 || player>32) continue;
		for(new c=0;c<4;c++) gg_month_combat_base[player][c]=previousCombat[x][c];
		gg_month_time_base[player]=previousTime[x]; gg_month_assist_base[player]=previousAssist[x];
		copy(gg_month_auth[player],31,previousAuth[x]);
	}
}

/**
 * Commit remaining per-connection monthly deltas at disconnect.
 * Uses the same immutable ledger and SQL journal as match-end awards.
 * The synthetic event ID is independent from the current match ID and
 * includes the engine userid, which changes when a slot is reused.
 * This must run BEFORE gg_activity_save / gg_combat_save and clear_values.
 * No wins/points are awarded by a disconnect event.
 */
stock bool:gg_month_disconnect_capture(id)
{
	gg_season_mutation_admit(0, "wip28_03_gg_month_disconnect_capture");
	if(id<1 || id>32 || !is_user_connected(id)) return true;
	if(!gg_combat_auth[id][0] && !gg_activity_auth[id][0]) return true;
	new auth[32];
	get_gg_authid(id,auth,charsmax(auth));
	if(!auth[0] || equal(auth,"STEAM_ID_PENDING") || equal(auth,"VALVE_ID_PENDING"))
	{
		gg_log("critical","[GG-MONTH] disconnect missing stable authid slot=%d",id);
		return false;
	}
	// Avoid a zero-value disconnect record. Account playtime before checking.
	if(gg_activity_auth[id][0]) gg_activity_account(id);
	new bool:combatPending=(gg_combat[id][GCP_KILLS]>gg_month_combat_base[id][0]
		|| gg_combat[id][GCP_DEATHS]>gg_month_combat_base[id][1]
		|| gg_combat[id][GCP_HEADSHOTS]>gg_month_combat_base[id][2]
		|| gg_month_assists[id]>gg_month_assist_base[id]);
	new bool:timePending=(gg_activity_auth[id][0]
		&& gg_activity_values[id][4]>gg_month_time_base[id]);
	if(!combatPending && !timePending) return true;

	new oldMatchId[48], oldEndedAt=gg_history_ended_at;
	copy(oldMatchId,charsmax(oldMatchId),gg_history_match_id);
	// Unique ledger per disconnect, also on servers without a finished match.
	formatex(gg_history_match_id,charsmax(gg_history_match_id),"disconnect-%d-%d-%d",get_systime(),get_user_userid(id),random_num(1000,9999));
	gg_history_ended_at=get_systime();
	new players[1],authids[1][32],names[1][32],wins[1],points[1];
	players[0]=id;
	copy(authids[0],31,auth);
	get_user_name(id,names[0],31);
	wins[0]=0; points[0]=0;
	new bool:ok=gg_month_awards_capture(1,players,authids,names,wins,points,true);
	copy(gg_history_match_id,charsmax(gg_history_match_id),oldMatchId);
	gg_history_ended_at=oldEndedAt;
	if(!ok) gg_log("critical","[GG-MONTH] disconnect snapshot failed slot=%d auth=%s",id,auth);
	return ok;
}

stock bool:gg_month_awards_capture(count,players[],authids[][32],names[][32],wins[],points[],bool:emergency=false)
{
	if(!gg_history_match_id[0] || count <= 0) return false;
	// A newly captured monthly mutation is authoritative gameplay
	// data, never a disposable background task. Revoke any in-progress
	// snapshot BEFORE writing its immutable on-disk event / SQL journal.
	// Existing capture failure handling preserves baselines for retries.
	gg_season_mutation_admit(8, "monthly_gameplay_event_capture");
	new kills[32],deaths[32],hs[32],seconds[32],assists[32]; new Float:skills[32],Float:ratings[32];
	// Preserve all per-session baselines until the immutable ledger and the
	// SQL journal have both accepted the snapshot. Otherwise a failed write
	// silently consumes combat/time deltas and loses them at the next match.
	new previousCombat[32][4],previousTime[32],previousAuth[32][32],previousAssist[32];
	for(new x=0;x<count;x++)
	{
		new player=players[x];
		if(player>=1 && player<=32)
		{
			for(new c=0;c<4;c++) previousCombat[x][c]=gg_month_combat_base[player][c];
			previousTime[x]=gg_month_time_base[player]; previousAssist[x]=gg_month_assist_base[player];
			copy(previousAuth[x],31,gg_month_auth[player]);
		}
		gg_month_player_snapshot(player,authids[x],kills[x],deaths[x],hs[x],seconds[x],skills[x],assists[x],ratings[x]);
	}
	new datadir[192], dir[256], month[12], path[340], tmp[348];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(dir,charsmax(dir),"%s/gungame",datadir);
	if(!gg_ensure_directory(dir)) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	formatex(dir,charsmax(dir),"%s/gungame/month_awards",datadir);
	if(!gg_ensure_directory(dir)) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	new parent[256];
	formatex(parent,charsmax(parent),"%s/%08x",dir,fingerprint);
	if(!gg_ensure_directory(parent)) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	format_time(month,charsmax(month),"%Y-%m",gg_history_ended_at);
	formatex(dir,charsmax(dir),"%s/%s",parent,month);
	if(!gg_ensure_directory(dir)) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	formatex(path,charsmax(path),"%s/%s.tsv",dir,gg_history_match_id);
	if(file_exists(path))
	{
		new old=fopen(path,"rt");
		if(!old) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
		new line[256];
		new bool:valid=(fgets(old,line,charsmax(line))>0 && contain(line,"MONTH_AWARDS_V3") == 0 && contain(line,gg_history_match_id)!=-1);
		if(valid && count>0)
			valid=(fgets(old,line,charsmax(line))>0);
		fclose(old);
		if(!valid) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
		// A retry must use the committed snapshot, not mutable player state.
		new bool:accepted=gg_month_awards_replay_file(path);
		gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist);
		return accepted;
	}
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	if(file_exists(tmp)) delete_file(tmp);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(tmp,"wt");
	if(!fp) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	fprintf(fp,"MONTH_AWARDS_V3^t%s^t%s^t%s^t%d^n",serverip,month,gg_history_match_id,count);
	for(new i=0;i<count;i++)
	{
		if(!authids[i][0]) continue;
		new safeName[32],safeAuth[32];
		copy(safeName,charsmax(safeName),names[i]);
		copy(safeAuth,charsmax(safeAuth),authids[i]);
		replace_all(safeName,charsmax(safeName),"^t"," ");
		replace_all(safeName,charsmax(safeName),"^n"," ");
		replace_all(safeAuth,charsmax(safeAuth),"^t"," ");
		fprintf(fp,"%s^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%.5f^t%d^t%.5f^n",safeAuth,safeName,wins[i],points[i],kills[i],deaths[i],hs[i],seconds[i],skills[i],assists[i],ratings[i]);
	}
	fclose(fp);
	if(!rename_file(tmp,path,1)) { delete_file(tmp); if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	new check=fopen(path,"rt");
	if(!check) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	new first[256];
	new bool:ok=(fgets(check,first,charsmax(first))>0 && contain(first,gg_history_match_id)!=-1);
	fclose(check);
	if(!ok) { if(emergency && gg_month_disconnect_emergency(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings)) return true; gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist); return false; }
	// RF06: immutable ledger is committed. Materialization is background work,
	// never part of the winner/disconnect call stack. Coalesce bursts.
	if(!gg_lt_shutdown && !gg_mapchange_dispatched)
	{
		// A month boundary during a coalesced burst needs full recovery.
		if(gg_month_rebuild_pending[0] && !equal(gg_month_rebuild_pending,month))
		{
			remove_task(24794);
			set_task(2.0,"gg_month_file_rebuild_all",24794);
			gg_month_rebuild_pending[0]=0;
		}
		else if(!task_exists(24794))
		{
			copy(gg_month_rebuild_pending,charsmax(gg_month_rebuild_pending),month);
			set_task(2.0,"gg_month_file_rebuild_deferred",24794);
		}
	}
	if(!gg_month_awards_sql(count,authids,names,wins,points,kills,deaths,hs,seconds,skills,assists,ratings))
	{
		gg_log("critical","[GG-MONTH] SQL award journal failed match=%s",gg_history_match_id);
		gg_month_restore_bases(count,players,previousCombat,previousTime,previousAuth,previousAssist);
		return false;
	}
	return true;
}

stock gg_history_enqueue()
{
	if(gg_history_queued) return;
	new bool:file_saved = true;
	if(gg_backend == 0 || gg_backend_dual)
	{
		file_saved = gg_history_write_file();
		if(!file_saved)
			gg_log("critical","[GG-HISTORY] file snapshot failed match=%s",gg_history_match_id);
	}
	if(gg_backend == 0)
	{
		// File-only: acknowledge only after a verified disk commit.
		gg_history_queued=file_saved;
		return;
	}
	// SQL-only and Dual both continue into the durable SQL queue.
	// Dual must never silently skip SQL because gg_backend is normalized to 1.
	if(gg_backend_dual && !file_saved)
		gg_log("critical","[GG-HISTORY] DUAL PARTIAL COMMIT: File missing, SQL enqueue continues match=%s",gg_history_match_id);
	if(!gg_history_match_id[0] || !gg_history_winner[0])
	{
		gg_log("critical","[GG-HISTORY] missing match or winner identity: history write skipped");
		return;
	}
	new id[100], srv[130], map[130], reason[50], winner[70], loser[70];
	if(gg_match_history_escape(id,charsmax(id),gg_history_match_id)<0
	|| gg_match_history_escape(srv,charsmax(srv),serverip)<0
	|| gg_match_history_escape(map,charsmax(map),gg_history_map)<0
	|| gg_match_history_escape(reason,charsmax(reason),gg_history_reason)<0
	|| gg_match_history_escape(winner,charsmax(winner),gg_history_winner)<0
	|| gg_match_history_escape(loser,charsmax(loser),gg_history_loser)<0)
	{
		gg_log("critical","[GG-HISTORY] SQL escaping unavailable: match=%s",gg_history_match_id);
		return;
	}
	static statement[GG_HISTORY_SQL_LENGTH];
	formatex(statement,charsmax(statement),
		"INSERT INTO `gg_match_history` (serverip,match_id,iteration,played_map,mode,end_reason,winner_authid,loser_authid,winning_team,duration_seconds,ended_at) VALUES ('%s','%s',%d,'%s',%d,'%s','%s','%s',%d,%d,%d) ON DUPLICATE KEY UPDATE match_id=VALUES(match_id)",
		srv,id,gg_history_iteration,map,gg_history_mode,reason,winner,loser,
		gg_history_team,gg_history_duration,gg_history_ended_at);
	if(!gg_month_sql_queue(statement))
	{
		gg_log("critical","[GG-HISTORY] disk journal write failed; match=%s not queued",gg_history_match_id);
		return;
	}
	gg_history_queued = true;
}
/**
 * SQL completion: remove journal only after confirmed success.
 * On exhausted retries the journal is retained for a future map.
 */
public gg_history_written(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	if(size != 2 || data[0] != gg_history_generation || !gg_history_write_pending
	|| data[1] != gg_history_queue_head) return;
	gg_history_write_pending = false;
	if(failstate)
	{
		gg_history_attempt[gg_history_queue_head]++;
		if(errnum!=1064 && errnum!=1054 && gg_history_attempt[gg_history_queue_head] < 4)
		{
			gg_health_retry_total++;
			gg_log("critical","[GG-HISTORY] write failed attempt=%d state=%d error=%d: %s",
				gg_history_attempt[gg_history_queue_head],failstate,errnum,error);
			if(!task_exists(TASK_HISTORY_RETRY))
				set_task_ex(3.0,"gg_history_retry",TASK_HISTORY_RETRY);
			return;
		}
		if(errnum==1064 || errnum==1054) gg_history_rejected[gg_history_disk_slot[gg_history_queue_head]]=true;
		gg_log("critical","[GG-HISTORY] write rejected or retries exhausted; memory queue entry released; disk retained (slot=%d, error=%d)",
			gg_history_disk_slot[gg_history_queue_head],errnum);
	}
	else
		gg_log("sql","[GG-HISTORY] journal write acknowledged kind=%d disk=%d",gg_history_kind(gg_history_sql[gg_history_queue_head]),gg_history_disk_slot[gg_history_queue_head]);
	if(!failstate)
	{
		new journal[256];
		gg_match_journal_path(gg_history_disk_slot[gg_history_queue_head],journal,charsmax(journal));
		if(!delete_file(journal))
			gg_log("critical","[GG-HISTORY] acknowledged SQL but journal removal failed slot=%d",gg_history_disk_slot[gg_history_queue_head]);
	}
	// On exhausted failures, retain journal for replay on the next map.
	gg_history_sql[gg_history_queue_head][0] = 0;
	gg_history_queue_head = (gg_history_queue_head+1)%GG_HISTORY_QUEUE_SIZE;
	gg_history_queue_count--;
	gg_history_submit();
}

stock gg_finish_match(winner,loser,restart,Float:chattime)
{
	if(gg_match_finish_invoked)
	{
		gg_log("gungame","[GG-LIFECYCLE] duplicate gg_finish_match ignored iteration=%d restart=%d",mapIteration,restart);
		return;
	}
	if(!won)
	{
		gg_log("critical","[GG-LIFECYCLE] gg_finish_match without an active win ignored");
		return;
	}
	gg_match_finish_invoked = true;
	gg_history_enqueue();

	new gg_finish_reason[24];
	gg_end_reason_name(gg_end_reason_final,gg_finish_reason,charsmax(gg_finish_reason));
	if(get_pcvar_num(gg_log_matches)) gg_log("gungame", "Match ended: iteration=%d reason=%s", mapIteration,gg_finish_reason);
	for(new id=1;id<=32;id++) gg_combat_save(id);
	if(!restart) set_task_ex(floatmax(chattime,2.5),"goto_nextmap");

	// finally show it off
	new winner_motd[64];
	get_pcvar_string(gg_winner_motd,winner_motd,63);
	if(winner > 0 && is_user_connected(winner) && get_user_userid(winner) == gg_sql_finish_winner_userid && winner_motd[0] && winner_motd[0] != '0')
	{
		new params[66];
		params[0] = winner;
		params[1] = (loser > 0 && is_user_connected(loser) && get_user_userid(loser) == gg_sql_finish_loser_userid) ? loser : 0;
		copy(params[2],63,winner_motd);
		set_task_ex(1.0,"show_win_screen",_,params,65);
	}

	// we can restart now (do it after calculations because points might get reset)
	if(restart)
	{
		// delay it, because it will reset stuff
		set_task_ex(1.1,"restart_round",floatround(chattime-1.1));

		set_task_ex(floatmax(chattime-0.1,1.2),"restart_gungame",czero ? get_cvar_num("bot_stop") : 0);
		set_task_ex(floatmax(chattime+5.0,0.1),"stop_win_sound",currentWinSound);

		if(czero) server_cmd("bot_stop 1"); // freeze CZ bots
	}
}

// restart gungame, for the next map iteration
/**
 * Restart gungame.
 */
public restart_gungame(old_bot_stop_value)
{
	gg_season_mutation_admit(0, "wip28_03_restart_gungame");
	// Duplicate scheduled restarts can otherwise increment mapIteration twice.
	if(gg_restart_in_progress)
	{
		gg_log("gungame","[GG-LIFECYCLE] duplicate restart_gungame ignored iteration=%d",mapIteration);
		return;
	}
	gg_restart_in_progress = true;

	// A non-final iteration needs its own fresh time window. mp_timelimit
	// is measured from the map start, not from the GunGame restart.
	if(gg_prelimit_intermediate && gg_api_mp_timelimit && gg_prelimit_period_minutes > 0.0)
	{
		new Float:elapsed_minutes = get_gametime() / 60.0;
		new Float:next_limit = elapsed_minutes + gg_prelimit_period_minutes;
		set_pcvar_float(gg_api_mp_timelimit, next_limit);
		gg_log("gungame", "[GG-MATCH-END] intermediate iteration restarted: next mp_timelimit=%.2f", next_limit);
	}
	gg_prelimit_finish_started = false;
	gg_prelimit_intermediate = false;
	gg_match_started_at = -1.0;
	gg_match_finish_invoked = false;
	won = 0;
	mapIteration++;
	for(new h=1;h<=maxPlayers;h++)
	{
		if(gg_handicap_pending[h] && gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap discarded slot=%i reason=match_restart",h);
		gg_handicap_pending[h] = 0;
	}

	/*new i;
	for(i=0;i<sizeof teamLevel;i++)
		clear_team_values(i);*/

	// game already commenced, but we are restarting, allow us to warmup again
	if(gameCommenced) shouldWarmup = 1;

	stats_clear_all(); // clear out everything about our stats

	toggle_gungame(TASK_TOGGLE_GUNGAME + TOGGLE_ENABLE); // reset stuff

	// toggle_gungame calls map_start_cvars which calls do_rOrder, so we theoretically don't need to do it again here
	//do_rOrder(0); // also does random teamplay

	setup_weapon_order();
	currentWinSound = do_rWinSound(); // pick the next win sound

	// unfreeze and ungodmode everyone
	for(new player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player)) continue;

		set_pev(player,pev_flags,pev(player,pev_flags) & ~FL_FROZEN);
		fm_set_user_godmode(player,0);
		welcomed[player] = 1; // also don't show welcome again
	}
	if(czero) server_cmd("bot_stop %i",old_bot_stop_value); // unfreeze CZ bots

	// only have warmup once?
	if(!get_pcvar_num(gg_warmup_multi)) warmup = -13; // -13 is the magical stop number
	else warmup = -1; // -1 isn't magical at all... :(

	warmupWeapon[0] = 0;
}

// Resolve local statistics paths once per map. Never truncate existing files.

// ============================================================================
// FILE STATISTICS INITIALIZATION
// ============================================================================

/**
 * Initialize file.
 */
stock gg_file_init()
{
	new dataDir[192], directory[224], statsName[64], streakName[64];
	get_datadir(dataDir, charsmax(dataDir));
	formatex(directory, charsmax(directory), "%s/gungame", dataDir);
	get_pcvar_string(gg_stats_file, statsName, charsmax(statsName));
	get_pcvar_string(gg_stats_streak_file, streakName, charsmax(streakName));

	if (!gg_valid_stats_filename(statsName) || !gg_valid_stats_filename(streakName)
		|| equali(statsName, streakName))
	{
		gg_log("critical","ERROR: Invalid or duplicate local statistics filenames; statistics disabled");
		return 0;
	}
	new tempName[65];
	formatex(tempName, charsmax(tempName), "%s2", statsName);
	if (equali(tempName, streakName)) return gg_file_name_collision();
	formatex(tempName, charsmax(tempName), "%s2", streakName);
	if (equali(tempName, statsName)) return gg_file_name_collision();

	if (!dir_exists(directory))
	{
		mkdir(directory);
		if (!dir_exists(directory))
		{
			gg_log("critical","ERROR: Cannot create statistics directory: %s", directory);
			return 0;
		}
		gg_log("gungame","Created statistics directory: %s", directory);
	}
	if (strlen(directory) + 1 + strlen(statsName) >= charsmax(sfFile)
		|| strlen(directory) + 1 + strlen(streakName) >= charsmax(gg_streak_path))
	{
		gg_log("critical","ERROR: Local statistics path too long");
		return 0;
	}
	formatex(sfFile, charsmax(sfFile), "%s/%s", directory, statsName);
	formatex(gg_streak_path, charsmax(gg_streak_path), "%s/%s", directory, streakName);
	if (!gg_prepare_stats_file(sfFile, statsName) || !gg_prepare_stats_file(gg_streak_path, streakName)) return 0;
	gg_log("gungame","Local statistics backend initialized successfully");
	return 1;
}

/**
 * Handle file name collision processing.
 */
stock gg_file_name_collision()
{
	gg_log("critical","ERROR: Local statistics filename conflicts with temporary filename");
	return 0;
}

/**
 * Handle valid stats filename processing.
 */
stock bool:gg_valid_stats_filename(const name[])
{
	return name[0] != 0 && !equal(name, ".") && !equal(name, "..")
		&& contain(name, "/") == -1 && contain(name, "\") == -1 && contain(name, ":") == -1;
}

/**
 * Prepare stats file.
 */
stock gg_prepare_stats_file(const path[], const legacy[])
{
	new bool:exists = bool:file_exists(path);
	if (file_exists(legacy))
	{
		gg_log("stats","Legacy statistics file found: %s; not migrated automatically", legacy);
		if (!exists)
		{
			gg_log("critical","ERROR: Move legacy statistics file to %s before enabling local statistics", path);
			return 0;
		}
	}
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new file = fopen(path, "ab");
	if (!file)
	{
		gg_log("critical","ERROR: Cannot open statistics file for writing: %s", path);
		return 0;
	}
	fclose(file);
	if (!exists) gg_log("stats","Created statistics file: %s", path);
	return 1;
}

// stop the winner sound (for multiple map iterations)
/**
 * Stop win sound.
 */
public stop_win_sound(winSound)
{
	// stop winning sound
	if(containi(winSounds[winSound],".mp3") != -1) client_cmd(0,"mp3 stop");
	else client_cmd(0,"speak null");
}

// calculate the winner screen... severely cut down from before
// Only match-end participants may consume slot-indexed SQL results.

// ============================================================================
// ASYNCHRONOUS WINNER MOTD SNAPSHOTS
// ============================================================================

/**
 * Complete SQL identity matches.
 */
stock gg_sql_finish_identity_matches(id)
{
	if(id < 1 || id > maxPlayers || !is_user_connected(id)) return 0;
	if(!gg_sql_finish_userids[id] || get_user_userid(id) != gg_sql_finish_userids[id]) return 0;
	new authid[32];
	get_gg_authid(id,authid,31);
	return equal(authid,gg_sql_finish_authids[id]);
}

// Capture the completed match before submitting any threaded MOTD writes.
/**
 * Build a match snapshot and submit the first asynchronous MOTD write stage.
 */
stock gg_win_sql_start(winner,loser,const url[],const nextmap[],stats_mode,stats_split,teamplay,timeratio,iterations,roundsleft,loserDC,winningTeam,losingTeam)
{
	if(gg_win_sql_pending || tuple == Empty_Handle || db == Empty_Handle)
	{
		if(gg_debug_active(gg_debug_motd,2)) gg_log("motd","[GG-SQL-DEBUG] winmotd skipped pending=%i",gg_win_sql_pending);
		return 0;
	}
	new systime = get_systime(), si = get_gg_si(), flags, team;
	// Keep match timestamps distinct within this plugin instance.
	if(systime <= gg_win_sql_timestamp) systime = gg_win_sql_timestamp + 1;
	gg_win_sql_timestamp = systime;
	copy(gg_win_sql_match_id,charsmax(gg_win_sql_match_id),gg_history_match_id);
	new authid[32], name[32], escapedAuth[64], escapedName[64], escapedMap[64], escapedWeapon[48];
	new escapedMatch[112];
	if(gg_sql_quote(escapedMatch,charsmax(escapedMatch),gg_win_sql_match_id)<0)
	{
		gg_log("error","[GG-MOTD-HISTORY] match ID escaping failed");
		return 0;
	}
	new winsColumn[8], pointsColumn[10], rankExpr[1024], row[1536];
	if(si) { winsColumn = "wins_tp"; pointsColumn = "points_tp"; }
	else { winsColumn = "wins"; pointsColumn = "points"; }
	// Store the played map in the unused authid field of metadata row zero.
	new playedMap[32], escapedPlayedMap[64];
	get_mapname(playedMap,charsmax(playedMap));
	if(gg_sql_quote(escapedPlayedMap,charsmax(escapedPlayedMap),playedMap) < 0 || gg_sql_quote(escapedMap,charsmax(escapedMap),nextmap) < 0)
	{
		gg_log("error","WinMOTD map escaping failed; write skipped");
		return 0;
	}
	// Metadata weapon is unused; store duration seconds, or empty if start was not observed.
	new duration[24];
	if(gg_match_duration >= 0) num_to_str(gg_match_duration,duration,charsmax(duration));
	new len = formatex(gg_win_sql_insert,charsmax(gg_win_sql_insert),"INSERT INTO `%s` (`id`,`authid`,`name`,`team`,`level`,`weapon`,`flags`,`wins`,`points`,`new_points`,`record_streak`,`current_streak`,`stats_position`,`teamtime_winning`,`teamtime_losing`,`timestamp`,`serverip`,`match_id`) VALUES ('0','%s','%s','%i','%i','%s','%i','%i','%i','%i','%i','%i','%i','%i','%i','%i','%s','%s')",sqlPlayersTable,escapedPlayedMap,escapedMap,stats_mode,stats_split,duration,teamplay,timeratio,winner,loser,loserDC,winningTeam,losingTeam,iterations,roundsleft,systime,serverip,escapedMatch);
	for(new player=1;player<=maxPlayers;player++)
	{
		gg_win_sql_userids[player] = 0;
		if(!gg_sql_finish_identity_matches(player)) continue;
		get_gg_authid(player,authid,31);
		get_user_name(player,name,31);
		if(gg_sql_quote(escapedAuth,charsmax(escapedAuth),authid) < 0 || gg_sql_quote(escapedName,charsmax(escapedName),name) < 0 || gg_sql_quote(escapedWeapon,charsmax(escapedWeapon),lvlWeapon[player]) < 0)
		{
			gg_log("error","WinMOTD player escaping failed; write skipped");
			return 0;
		}
		team = _:cs_get_user_team(player);
		flags = 0;
		if(team == winningTeam) { flags |= WON; if(player == winner) flags |= LASTKILL; }
		else if(team > 0 && team < 3) { flags |= LOST; if(player == loser) flags |= LASTKILL; }
		if(player == pointsExtraction[0][1]) flags |= NEWRECORD;
		// Match competition ranking; zero represents an unranked player in the unsigned MOTD column.
		if(stats_mode == 2)
			formatex(rankExpr,charsmax(rankExpr),"COALESCE((SELECT IF(p.%s>0 OR p.%s>0,(SELECT COUNT(*)+1 FROM `%s` r WHERE r.serverip=p.serverip AND r.%s>p.%s AND (r.%s>0 OR r.%s>0)),0) FROM `%s` p WHERE p.authid='%s' AND p.serverip='%s' LIMIT 1),0)",pointsColumn,winsColumn,sqlTable,pointsColumn,pointsColumn,winsColumn,pointsColumn,sqlTable,escapedAuth,serverip);
		else
			formatex(rankExpr,charsmax(rankExpr),"COALESCE((SELECT IF(p.%s>0,(SELECT COUNT(*)+1 FROM `%s` r WHERE r.serverip=p.serverip AND r.%s>p.%s),0) FROM `%s` p WHERE p.authid='%s' AND p.serverip='%s' LIMIT 1),0)",winsColumn,sqlTable,winsColumn,winsColumn,sqlTable,escapedAuth,serverip);
		formatex(row,charsmax(row),",('%i','%s','%s','%i','%i','%s','%i','%i','%i','%i','%i','%i',%s,'%i','%i','%i','%s','%s')",player,escapedAuth,escapedName,team,level[player],escapedWeapon,flags,pointsExtraction[player][0],pointsExtraction[player][2],pointsExtraction[player][1],pointsExtraction[player][4],pointsExtraction[player][3],rankExpr,floatround(teamTimes[player][winningTeam-1]),floatround(teamTimes[player][losingTeam-1]),systime,serverip,escapedMatch);
		if(len + strlen(row) >= charsmax(gg_win_sql_insert))
		{
			gg_log("error","[GG-SQL-DEBUG] winmotd insert buffer exceeded");
			return 0;
		}
		len += copy(gg_win_sql_insert[len],charsmax(gg_win_sql_insert)-len,row);
		gg_win_sql_userids[player] = get_user_userid(player);
		copy(gg_win_sql_authids[player],31,authid);
	}
	copy(gg_win_sql_url,63,url);
	get_user_name(winner,gg_win_sql_name,31);
	gg_win_sql_pending = 1;
	new payload[2];
	payload[0] = ++gg_win_sql_generation;
	payload[1] = 1;
	// Historical MOTD must remain immutable regardless of the legacy CVAR.
	if(!get_pcvar_num(gg_winner_motd_history) && gg_debug_active(gg_debug_motd,2))
		gg_log("motd","[GG-SQL-DEBUG] legacy history=0 ignored; immutable snapshots retained");
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb22",gg_win_sql_insert,payload,sizeof payload);
	return 1;
}

/**
 * Process the pending MOTD write stage and reject obsolete generation callbacks.
 */
public gg_win_sql_callback(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	if(size != 2 || !gg_win_sql_pending || data[0] != gg_win_sql_generation) return;
	if(gg_debug_active(gg_debug_motd,3)) gg_log("motd","[GG-SQL-DEBUG] winmotd callback generation=%i stage=%i state=%i queue=%.3f",data[0],data[1],failstate,queuetime);
	if(failstate != 0)
	{
		gg_sql_handle_connection_error(failstate,errnum);
		gg_win_sql_pending = 0;
		gg_log("error","Threaded winner MOTD failed (state %i, error #%i): %s",failstate,errnum,error);
		return;
	}
	if(data[1] == 0)
	{
		data[1] = 1;
		if(gg_debug_active(gg_debug_motd,3)) gg_log("motd","[GG-SQL-DEBUG] winmotd request generation=%i stage=1",data[0]);
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		gg_health_track(); SQL_ThreadQuery(tuple,"gghcb22",gg_win_sql_insert,data,size);
		return;
	}
	gg_win_sql_pending = 0;
	// Match ID is included atomically in the original INSERT rows.
	if(gg_win_sql_url[0] == '2') return;
	new authid[32], url[192], lang[3], header[32];
	for(new player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player) || !gg_win_sql_userids[player] || get_user_userid(player) != gg_win_sql_userids[player]) continue;
		get_gg_authid(player,authid,31);
		if(!equal(authid,gg_win_sql_authids[player])) continue;
		gg_get_effective_language(player,lang);
		formatex(header,31,"%L",player,"WIN_MOTD_LINE1",gg_win_sql_name);
		formatex(url,charsmax(url),"%s?s=%s&i=%i&l=%s&t=%i",gg_win_sql_url,serverip,player,lang,gg_win_sql_timestamp);
		show_motd(player,url,header);
	}
	if(gg_debug_active(gg_debug_motd,2)) gg_log("motd","[GG-SQL-DEBUG] winmotd web ready generation=%i",data[0]);
}

/**
 * Immutable MOTD player snapshot in File/Dual mode.
 * Uses the SAME frozen match ID and completion month as gg_match_history.
 * This stores actual participant values, not the SQL INSERT expression.
 * The historical file is never deleted by gg_winner_motd_history=0.
 * SQL gg_winmotd gains match_id through the companion migration.
 * SQL match_id is written directly in the INSERT; no follow-up UPDATE.
 */
stock bool:gg_motd_history_write_file(winner,loser,winningTeam,losingTeam,const nextmap[],stats_mode,stats_split,teamplay,timeratio,iterations,roundsleft,loserDC)
{
	if(!gg_history_match_id[0] || gg_history_ended_at <= 0) return false;
	new datadir[192], dir[280], path[360], temp[376], date[16];
	get_datadir(datadir,charsmax(datadir));
	new fingerprint=216613626;
	for(new j=0;serverip[j];j++) fingerprint=(fingerprint ^ serverip[j]) * 16777619;
	formatex(dir,charsmax(dir),"%s/gungame",datadir);
	if(!gg_ensure_directory(dir)) return false;
	formatex(dir,charsmax(dir),"%s/gungame/motd_history",datadir);
	if(!gg_ensure_directory(dir)) return false;
	formatex(dir,charsmax(dir),"%s/gungame/motd_history/%08x",datadir,fingerprint);
	if(!gg_ensure_directory(dir)) return false;
	format_time(date,charsmax(date),"%Y-%m",gg_history_ended_at);
	new monthdir[320];
	formatex(monthdir,charsmax(monthdir),"%s/%s",dir,date);
	if(!gg_ensure_directory(monthdir)) return false;
	formatex(path,charsmax(path),"%s/%s.tsv",monthdir,gg_history_match_id);
	// Verify the existing immutable MOTD snapshot has at least its header
	// and one matching participant row before acknowledging a replay.
	if(file_exists(path))
	{
		new existing = fopen(path,"rt");
		if(existing)
		{
			new line[512];
			new bool:header = (fgets(existing,line,charsmax(line)) > 0 && contain(line,"match_id") != -1);
			new bool:record = (fgets(existing,line,charsmax(line)) > 0 && contain(line,gg_history_match_id) != -1);
			fclose(existing);
			if(header && record) return true;
		}
		gg_log("critical","[GG-MOTD-HISTORY] invalid existing snapshot: %s",path);
		return false;
	}
	formatex(temp,charsmax(temp),"%s.tmp",path);
	if(file_exists(temp)) delete_file(temp);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new fp=fopen(temp,"wt");
	if(!fp) return false;
	fprintf(fp,"match_id^tserverip^tended_at^tmap^tmode^tplayer^tauthid^tname^tteam^tlevel^tweapon^tflags^twins^tpoints^tmatch_points^tstreak^trecord^twinning_team_time^tlosing_team_time^tmetadata_roundsleft^n");
	// Metadata row id=0 is frozen alongside participants. It mirrors the
	// original gg_win_sql_start INSERT; older 19-column snapshots cannot
	// reconstruct all metadata faithfully and must not be guessed.
	new playedMap[32], safeNext[32], duration[24];
	get_mapname(playedMap,charsmax(playedMap));
	copy(safeNext,charsmax(safeNext),nextmap);
	replace_all(safeNext,charsmax(safeNext),"^t"," ");
	replace_all(safeNext,charsmax(safeNext),"^n"," ");
	if(gg_match_duration>=0) num_to_str(gg_match_duration,duration,charsmax(duration));
	else duration[0]=0;
	fprintf(fp,"%s^t%s^t%d^t%s^t%d^t0^t%s^t%s^t%d^t%d^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%d^t%d^t%d^n",
		gg_history_match_id,serverip,gg_history_ended_at,gg_history_map,gg_history_mode,
		playedMap,safeNext,stats_mode,stats_split,duration,teamplay,timeratio,
		winner,loser,loserDC,winningTeam,losingTeam,iterations,roundsleft);
	new auth[32], name[32], weapon[32], team, flags;
	for(new player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player)) continue;
		if(gg_backend == 1 && !gg_sql_finish_identity_matches(player)) continue;
		get_gg_authid(player,auth,charsmax(auth));
		get_user_name(player,name,charsmax(name));
		copy(weapon,charsmax(weapon),lvlWeapon[player]);
		replace_all(name,charsmax(name),"^t"," ");
		replace_all(name,charsmax(name),"^n"," ");
		replace_all(weapon,charsmax(weapon),"^t"," ");
		team = _:cs_get_user_team(player);
		flags=0;
		if(team == winningTeam) { flags |= WON; if(player == winner) flags |= LASTKILL; }
		else if(team > 0 && team < 3) { flags |= LOST; if(player == loser) flags |= LASTKILL; }
		if(player == pointsExtraction[0][1]) flags |= NEWRECORD;
		fprintf(fp,"%s^t%s^t%d^t%s^t%d^t%d^t%s^t%s^t%d^t%d^t%s^t%d^t%d^t%d^t%d^t%d^t%d^t%d^t%d^n",
			gg_history_match_id,serverip,gg_history_ended_at,gg_history_map,gg_history_mode,
			player,auth,name,team,level[player],weapon,flags,
			pointsExtraction[player][0],pointsExtraction[player][2],pointsExtraction[player][1],
			pointsExtraction[player][3],pointsExtraction[player][4],
			floatround(teamTimes[player][winningTeam-1]),floatround(teamTimes[player][losingTeam-1]));
	}
	fclose(fp);
	if(!rename_file(temp,path,1))
	{
		delete_file(temp);
		gg_log("critical","[GG-MOTD-HISTORY] rename failed match=%s",gg_history_match_id);
		return false;
	}
	new verify=fopen(path,"rt");
	if(!verify) return false;
	new row[512];
	new bool:header_ok=(fgets(verify,row,charsmax(row))>0 && contain(row,"match_id")!=-1);
	new bool:participant_ok=(fgets(verify,row,charsmax(row))>0 && contain(row,gg_history_match_id)!=-1);
	fclose(verify);
	if(!header_ok || !participant_ok)
		gg_log("critical","[GG-MOTD-HISTORY] snapshot lacks participant match=%s",gg_history_match_id);
	return header_ok && participant_ok;
}

public show_win_screen(params[66]) // [winner,loser,gg_win_motd[64]]
{
	new winner = params[0], loser = params[1];
	if(gg_debug_active(gg_debug_motd,3)) gg_log("motd","[GG-SQL-DEBUG] winner screen requested slot=%i save_pending=%i",winner,gg_sql_save_pending);
	if(!is_user_connected(winner)) return 0;
	if(gg_backend == 1)
	{
		if(!gg_sql_finish_identity_matches(winner)) return 0;
		if(!gg_sql_finish_identity_matches(loser)) loser = 0;
	}

	new winner_motd[64];
	copy(winner_motd,63,params[2]);

	new motd[1536], len, header[32];

	new teamplay = get_pcvar_num(gg_teamplay), stats_mode = get_pcvar_num(gg_stats_mode), stats_split = get_pcvar_num(gg_stats_split),
	timeratio = get_pcvar_num(gg_teamplay_timeratio), iterations = get_pcvar_num(gg_map_iterations), roundsleft = iterations - mapIteration, nextmap[32],
	loserDC = !is_user_connected(loser);

	get_cvar_string("amx_nextmap",nextmap,31);

	new winnerTeam[10], winnerName[32], winnerColor[8], winnerWinSuffix[3], winnerStreakSuffix[3], streakChampColor[8], myStreakSuffix[3],
	winningTeam = _:cs_get_user_team(winner), losingTeam = _:(!(winningTeam-1)) + 1;

	// Historical MOTD snapshots are independent of the current MOTD display.
	// In dual mode gg_backend is normalized to 1, so check gg_backend_dual.
	if(gg_backend == 0 || gg_backend_dual)
	{
		if(!gg_motd_history_write_file(winner,loser,winningTeam,losingTeam,nextmap,stats_mode,stats_split,teamplay,timeratio,iterations,roundsleft,loserDC))
			gg_log("critical","[GG-MOTD-HISTORY] File snapshot failed match=%s",gg_history_match_id);
	}

	if (gg_backend == 1)
	{
		// abort if showing web page but could not initialize SQL
		if(!isdigit(winner_motd[0]) && !sqlInit)
		{
			return 0;
		}

		// if web page or set to 2, update database
		if((!isdigit(winner_motd[0]) || winner_motd[0] == '2') && sqlInit)
		{
			gg_win_sql_start(winner,loser,winner_motd,nextmap,stats_mode,stats_split,teamplay,timeratio,iterations,roundsleft,loserDC,winningTeam,losingTeam);
			// Mode 2 still displays the internal MOTD; only web display waits for SQL.
			if(winner_motd[0] != '2') return 1;
		}
	}

	if(sqlInit && stats_mode && is_user_connected(pointsExtraction[0][1]) && (gg_backend != 1 || gg_sql_finish_identity_matches(pointsExtraction[0][1])))
		get_team_color(CsTeams:get_user_team(pointsExtraction[0][1]),streakChampColor,7);

	get_user_team(winner,winnerTeam,9);
	get_user_name(winner,winnerName,31);
	get_team_color(CsTeams:winningTeam,winnerColor,7);
	get_number_suffix(pointsExtraction[winner][0],winnerWinSuffix,2);
	get_number_suffix(pointsExtraction[winner][3],winnerStreakSuffix,2);

	// pointsExtraction[player][0] = total wins
	// pointsExtraction[player][1] = points from this round
	// pointsExtraction[player][2] = total points
	// pointsExtraction[player][3] = current streak
	// pointsExtraction[player][4] = previous record streak

	// pointsExtraction[0][0] = old record (0 = no old record)
	// pointsExtraction[0][1] = record holder (-1 = old guy)
	// pointsExtraction[0][2] = new record (0 = no new record)

	new loserName[32], loserColor[8];
	if(!loserDC)
	{
		get_user_name(loser,loserName,31);
		get_team_color(cs_get_user_team(loser),loserColor,7);
	}
	else loserColor = "gray";

	// figure out which lines to use based on stats split stuff		
	new key_LINE5A[20], key_LINE5B[20], key_LINE5C[20], key_LINE7A[20], key_LINE7B[20], key_LINE7C[20],
	key_STREAK1[21], key_STREAK2[21], key_STREAK3[21], key_STREAK4[21];

	if(stats_split)
	{
		if(teamplay)
		{
			key_LINE5A  = "WIN_MOTD_LINE5A_TP";
			key_LINE5B  = "WIN_MOTD_LINE5B_TP";
			key_LINE5C  = "WIN_MOTD_LINE5C_TP";
			key_LINE7A  = "WIN_MOTD_LINE7A_TP";
			key_LINE7B  = "WIN_MOTD_LINE7B_TP";
			key_LINE7C  = "WIN_MOTD_LINE7C_TP";
			key_STREAK1 = "WIN_MOTD_STREAK1_TP";
			key_STREAK2 = "WIN_MOTD_STREAK2_TP";
			key_STREAK3 = "WIN_MOTD_STREAK3_TP";
			key_STREAK4 = "WIN_MOTD_STREAK4_TP";
		}
		else
		{
			key_LINE5A  = "WIN_MOTD_LINE5A_REG";
			key_LINE5B  = "WIN_MOTD_LINE5B_REG";
			key_LINE5C  = "WIN_MOTD_LINE5C_REG";
			key_LINE7A  = "WIN_MOTD_LINE7A_REG";
			key_LINE7B  = "WIN_MOTD_LINE7B_REG";
			key_LINE7C  = "WIN_MOTD_LINE7C_REG";
			key_STREAK1 = "WIN_MOTD_STREAK1_REG";
			key_STREAK2 = "WIN_MOTD_STREAK2_REG";
			key_STREAK3 = "WIN_MOTD_STREAK3_REG";
			key_STREAK4 = "WIN_MOTD_STREAK4_REG";
		}
	}
	else
	{
		key_LINE5A  = "WIN_MOTD_LINE5A";
		key_LINE5B  = "WIN_MOTD_LINE5B";
		key_LINE5C  = "WIN_MOTD_LINE5C";
		key_LINE7A  = "WIN_MOTD_LINE7A";
		key_LINE7B  = "WIN_MOTD_LINE7B";
		key_LINE7C  = "WIN_MOTD_LINE7C";
		key_STREAK1 = "WIN_MOTD_STREAK1";
		key_STREAK2 = "WIN_MOTD_STREAK2";
		key_STREAK3 = "WIN_MOTD_STREAK3";
		key_STREAK4 = "WIN_MOTD_STREAK4";
	}

	// format for each language
	new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player)) continue;
		if(gg_backend == 1 && !gg_sql_finish_identity_matches(player)) continue;

		if(loserDC) formatex(loserName,31,"%L",player,"NO_ONE");
		formatex(header,31,"%L",player,"WIN_MOTD_LINE1",winnerName);

		len = formatex(motd,1535,"<meta http-equiv=^"Content-Type^" content=^"text/html;charset=UTF-8^">");
		len += formatex(motd[len],1535-len,"<body bgcolor=black style=line-height:1;color:white><center><font color=00CC00 size=7 face=Georgia>[GUNGAME] AMXX<p>");

		len += formatex(motd[len],1535-len,"<font color=%s size=6 style=letter-spacing:2px>",winnerColor);
		len += formatex(motd[len],1535-len,"<div style=height:1px;width:80%%;background-color:%s;overflow:hidden></div>",winnerColor);
		if(teamplay) len += formatex(motd[len],1535-len,"%L",player,"WIN_MOTD_LINE2",winnerTeam); else len += formatex(motd[len],1535-len,"%s",winnerName);
		len += formatex(motd[len],1535-len,"<div style=height:1px;width:80%%;background-color:%s;overflow:hidden></div>",winnerColor);
		len += formatex(motd[len],1535-len,"<font size=4 color=white style=letter-spacing:1px>%L<p>",player,"WIN_MOTD_LINE3");

		if(!teamplay) len += formatex(motd[len],1535-len,"<font size=3>%L</font>.<p>",player,"WIN_MOTD_LINE4A",lvlWeapon[winner],loserColor,loserName);
		else len += formatex(motd[len],1535-len,"<font size=3>%L</font>.<p>",player,"WIN_MOTD_LINE4B",lvlWeapon[winner],loserColor,loserName,winnerColor,winnerName);

		if(sqlInit && stats_mode == 1)
		{
			if(teamplay && timeratio)
			{
				// not enough for a win
				if(teamTimes[winner][winningTeam-1]/(teamTimes[winner][winningTeam-1]+teamTimes[winner][losingTeam-1]) < 0.5)
					len += formatex(motd[len],1535-len,"<p>");
				else
					len += formatex(motd[len],1535-len,"%L<p>",player,key_LINE5A,winnerColor,winnerName,pointsExtraction[winner][0],winnerWinSuffix,pointsExtraction[winner][3],winnerStreakSuffix,pointsExtraction[winner][4]);

				// no play time
				if(teamTimes[player][winningTeam-1] < 1.0 && teamTimes[player][losingTeam-1] < 1.0)
					len += formatex(motd[len],1535-len,"%L<br>",player,"WIN_MOTD_LINE6",0);
				else
					len += formatex(motd[len],1535-len,"%L<br>",player,"WIN_MOTD_LINE6",floatround(teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1])*100.0));
			}
			else len += formatex(motd[len],1535-len,"%L<p>",player,key_LINE5A,winnerColor,winnerName,pointsExtraction[winner][0],winnerWinSuffix,pointsExtraction[winner][3],winnerStreakSuffix,pointsExtraction[winner][4]);

			// we won somehow
			if( (!teamplay && winner == player) || (teamplay && !timeratio && winningTeam == _:cs_get_user_team(player)) ||
			(teamplay && timeratio && teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]) >= 0.5) )
			{
				get_number_suffix(pointsExtraction[player][3],myStreakSuffix,2);
				len += formatex(motd[len],1535-len,"%L<br>",player,key_LINE7A,pointsExtraction[player][0],pointsExtraction[player][3],myStreakSuffix,pointsExtraction[player][4]);
			}

			// we didn't get a win
			else len += formatex(motd[len],1535-len,"%L<p>",player,key_LINE7B,pointsExtraction[player][0]);

		}
		else if(sqlInit && stats_mode == 2)
		{
			if(teamplay && timeratio)
			{
				// winner didn't play enough to get a win
				if(teamTimes[winner][winningTeam-1]/(teamTimes[winner][winningTeam-1]+teamTimes[winner][losingTeam-1]) < 0.5)
					len += formatex(motd[len],1535-len,"%L<p>",player,key_LINE5B,winnerColor,winnerName,pointsExtraction[winner][2]);
				else
					len += formatex(motd[len],1535-len,"%L<p>",player,key_LINE5C,winnerColor,winnerName,pointsExtraction[winner][0],winnerWinSuffix,pointsExtraction[winner][2],pointsExtraction[winner][3],winnerStreakSuffix,pointsExtraction[winner][4]);

				// no play time
				if(teamTimes[player][winningTeam-1] < 1.0 && teamTimes[player][losingTeam-1] < 1.0)
					len += formatex(motd[len],1535-len,"%L<br>",player,"WIN_MOTD_LINE6",0);
				else
					len += formatex(motd[len],1535-len,"%L<br>",player,"WIN_MOTD_LINE6",floatround(teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1])*100.0));
			}
			else len += formatex(motd[len],1535-len,"%L<p>",player,key_LINE5C,winnerColor,winnerName,pointsExtraction[winner][0],winnerWinSuffix,pointsExtraction[winner][2],pointsExtraction[winner][3],winnerStreakSuffix,pointsExtraction[winner][4]);

			len += formatex(motd[len],1535-len,"%L<%s>",player,key_LINE7C,pointsExtraction[player][1],pointsExtraction[player][2],pointsExtraction[player][0],(pointsExtraction[player][3]) ? "p" : "p");

			if(pointsExtraction[player][3])
			{
				get_number_suffix(pointsExtraction[player][3],myStreakSuffix,2);
				len += formatex(motd[len],1535-len,"%L<br>",player,key_STREAK1,pointsExtraction[player][3],myStreakSuffix,pointsExtraction[player][4]);
			}
		}
		else len += formatex(motd[len],1535-len,"<p>");

		if(sqlInit && stats_mode)
		{
			if(!pointsExtraction[player][3] && pointsExtraction[player][4]) // I'm not on a streak, but I do have a record
			{
				len += formatex(motd[len],1535-len,"%L<br>",player,key_STREAK2,pointsExtraction[player][4]);
			}

			if(pointsExtraction[0][1] == -1) // champion is the previous record holder
			{
				// there actually was a previous record
				if(pointsExtraction[0][0]) len += formatex(motd[len],1535-len,"%L<p>",player,key_STREAK3,pointsExtraction[0][0],spareName);
			}
			else len += formatex(motd[len],1535-len,"%L<p>",player,key_STREAK4,streakChampColor,spareName,pointsExtraction[0][2]);
		}

		if(iterations > 0)
		{
			if(roundsleft <= 0) len += formatex(motd[len],1535-len,"%L",player,"WIN_MOTD_LINE8A",nextmap);
			else if(roundsleft == 1) len += formatex(motd[len],1535-len,"%L",player,"WIN_MOTD_LINE8B");
			else len += formatex(motd[len],1535-len,"%L",player,"WIN_MOTD_LINE8C",roundsleft);
		}

		show_motd(player,motd,header);
	}

	return 1;
}

//**********************************************************************
// TEAMPLAY FUNCTIONS
//**********************************************************************

// change the score of a team

// ============================================================================
// TEAMPLAY PROGRESSION AND LEADER HANDLING
// ============================================================================

/**
 * Update teamplay score.
 */
stock teamplay_update_score(team,newScore,exclude=0,direct=0)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(0, "wip28_teamplay_update_score");
	if(team != 1 && team != 2) return;

	gg_mutq_capture_team_field(team,"team_score",teamScore[team],newScore);
	teamScore[team] = newScore;

	new player, sdisplay = get_pcvar_num(gg_status_display);
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && player != exclude && _:cs_get_user_team(player) == team)
		{
			if(direct)
			{
				gg_progress_add(gg_progress_open(player),GP_PROGRESS,max(0,newScore-score[player]));
				gg_mutq_capture_player_field(player,"score",score[player],newScore);
				score[player] = newScore;
				if(sdisplay == STATUS_KILLSLEFT || sdisplay == STATUS_KILLSDONE)
					status_display(player);
			}
			else change_score(player,newScore-score[player],0); // don't refill
		}
	}
}

// change the level of a team
/**
 * Update teamplay level.
 */
stock teamplay_update_level(team,newLevel,exclude=0,direct=1)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(0, "wip28_teamplay_update_level");
	if(team != 1 && team != 2) return;

	gg_mutq_capture_team_field(team,"team_level",teamLevel[team],newLevel);
	teamLevel[team] = newLevel;
	get_level_weapon(teamLevel[team],teamLvlWeapon[team],23);

	new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && player != exclude && _:cs_get_user_team(player) == team)
		{
			//if(direct) level[player] = newLevel;
			if(direct) set_level_noifandsorbuts(player,newLevel);
			else change_level(player,newLevel-level[player],_,_,1); // always score
		}
	}
}

// play the taken/tied/lost lead sounds
/**
 * Play teamplay lead sounds.
 */
public teamplay_play_lead_sounds(id,oldLevel,Float:playDelay)
{
	// both teams not initialized yet
	if(!teamLevel[1] || !teamLevel[2]) return;

	// id: the player whose level changed
	// oldLevel: his level before it changed
	// playDelay: how long to wait until we play id's sounds

	// warmup or game over, no one cares
	if(warmup > 0 || won) return;

	// no level change
	if(level[id] == oldLevel) return;

	new team = _:cs_get_user_team(id), otherTeam = (team == 1) ? 2 : 1, thisTeam, player, params[2];
	if(team != 1 && team != 2) return;

	new leaderLevel, numLeaders, leader = teamplay_get_lead_team(leaderLevel,numLeaders);

	// this team is leading
	if(leader == team)
	{
		// the other team here?
		if(numLeaders > 1)
		{
			params[1] = gg_sound_tiedlead;

			// play to both teams
			for(player=1;player<=maxPlayers;player++)
			{
				if(!is_user_connected(player)) continue;

				thisTeam = _:cs_get_user_team(player);
				if(thisTeam == team || thisTeam == otherTeam)
				{
					params[0] = player;
					remove_task(TASK_PLAY_LEAD_SOUNDS+player);
					set_task_ex((thisTeam == team) ? playDelay : 0.1,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+player,params,2);
				}
			}
		}

		// just us, we are the winners!
		else
		{
			// did we just pass the other team?
			if(level[id] > oldLevel && teamLevel[otherTeam] == oldLevel)
			{
				// play to both teams (conditional)
				for(player=1;player<=maxPlayers;player++)
				{
					if(!is_user_connected(player)) continue;

					thisTeam = _:cs_get_user_team(player);

					if(thisTeam == team) params[1] = gg_sound_takenlead;
					else if(thisTeam == otherTeam) params[1] = gg_sound_lostlead;
					else continue;

					params[0] = player;
					remove_task(TASK_PLAY_LEAD_SOUNDS+player);
					set_task_ex((thisTeam == team) ? playDelay : 0.1,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+player,params,2);
				}
			}
		}
	}

	// WAS this team on the leader level?
	else if(oldLevel == leaderLevel)
	{
		// play to entire team
		for(player=1;player<=maxPlayers;player++)
		{
			if(!is_user_connected(player)) continue;

			thisTeam = _:cs_get_user_team(player);

			if(thisTeam == team) params[1] = gg_sound_lostlead;
			else if(thisTeam == otherTeam) params[1] = gg_sound_takenlead;
			else continue;

			params[0] = player;
			remove_task(TASK_PLAY_LEAD_SOUNDS+player);
			set_task_ex((thisTeam == team) ? playDelay : 0.1,"play_sound_by_cvar_task",TASK_PLAY_LEAD_SOUNDS+player,params,2);
		}
	}
}

// find the highest level team and such
/**
 * Retrieve teamplay lead team.
 */
stock teamplay_get_lead_team(&retLevel=0,&retNumLeaders=0,&retRunnerUp=0)
{
	new leader, numLeaders, runnerUp;

	if(teamLevel[1] >= teamLevel[2]) leader = 1;
	else leader = 2;

	if(teamLevel[1] == teamLevel[2]) numLeaders = 2;
	else
	{
		numLeaders = 1;
		runnerUp = (leader == 1) ? 2 : 1;
	}

	retLevel = teamLevel[leader];
	retNumLeaders = numLeaders;
	retRunnerUp = runnerUp;

	return leader;
}

// gets the team's level goal without a player passed
/**
 * Retrieve teamplay team goal.
 */
teamplay_get_team_goal(team)
{
	if(team != 1 && team != 2) return 0;

	new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && _:cs_get_user_team(player) == team)
			return get_level_goal(teamLevel[team],player);
	}

	return 0;
}

//**********************************************************************
// AUTOVOTE FUNCTIONS
//**********************************************************************

// start the autovote

// ============================================================================
// AUTOMATIC VOTING AND TEAMPLAY SELECTION
// ============================================================================

/**
 * Start autovote.
 */
public autovote_start()
{
	// vote in progress
	if(autovotes[0] || autovotes[1] || autovotes[2] || task_exists(TASK_AUTOVOTE_RESULT)) return 0;

	// if autovote_mode < 0, we haven't actually checked it yet
	if(autovote_mode < 0)
	{
		new info[6];
		get_localinfo("gg_av_iter",info,5);
		new iter = str_to_num(info);

		new rotation[32];
		get_pcvar_string(gg_autovote_mode,rotation,31);
		new amount = str_count(rotation,',')+1;

		if(iter <= 0 || iter > amount)
		{
			iter = 1;
			set_localinfo("gg_av_iter","1");
		}

		// no rotation, just use the given value
		if(amount <= 1)
		{
			if(iter != 1) set_localinfo("gg_av_iter","1");
			autovote_mode = str_to_num(rotation);
		}
		else
		{
			for(new i=1;i<=amount;i++)
			{
				if(contain(rotation,",") != -1)
				{
					strtok2(rotation,info,5,rotation,31,',');
					if(i == iter) // this is the one we're looking for
					{
						autovote_mode = str_to_num(info);
						break;
					}
				}
				else // we've stripped away everything else and are left with the last one, so use it
				{
					autovote_mode = str_to_num(rotation);
					break;
				}
			}

			iter++;
			if(iter > amount) iter = 1;
			num_to_str(iter,info,5);
			set_localinfo("gg_av_iter",info);
		}
	}

	// turns out it's disabled
	if(autovote_mode <= 0) return 0;

	new Float:autovote_time = get_pcvar_float(gg_autovote_time);

	new i;
	for(i=1;i<=maxPlayers;i++)
	{
		if(!is_user_connected(i)) continue;

		switch(autovote_mode)
		{
			case 1:
			{
				formatex(menuText,511,"\y%L^n^n\w1. %L^n2. %L^n^n0. %L",i,"PLAY_GUNGAME",i,"YES",i,"NO",i,"CANCEL");
				show_menu(i,MENU_KEY_1|MENU_KEY_2|MENU_KEY_0,menuText,floatround(autovote_time),"autovote_menu");
			}
			case 2:
			{
				formatex(menuText,511,"\y%L^n^n\w1. %L^n2. %L^n^n0. %L",i,"PLAY_GUNGAME",i,"YES_TEAMPLAY",i,"YES_REGULAR",i,"CANCEL");
				show_menu(i,MENU_KEY_1|MENU_KEY_2|MENU_KEY_0,menuText,floatround(autovote_time),"autovote_menu");
			}
			default:
			{
				formatex(menuText,511,"\y%L^n^n\w1. %L^n2. %L^n3. %L^n^n0. %L",i,"PLAY_GUNGAME",i,"YES_TEAMPLAY",i,"YES_REGULAR",i,"NO",i,"CANCEL");
				show_menu(i,MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_0,menuText,floatround(autovote_time),"autovote_menu");
			}
		}
	}

	gungame_print(0,0,1,"%L",LANG_PLAYER_C,"VOTING_STARTED");
	set_task_ex(autovote_time,"autovote_result",TASK_AUTOVOTE_RESULT);

	return 1;
}

// take in votes
/**
 * Handle input for the autovote menu menu.
 */
public autovote_menu_handler(id,key)
{
	switch(key)
	{
		case 0: // 1.
		{
			/* 	MODE 1-	YES
				MODE 2-	YES_TEAMPLAY
				MODE 3-	YES_TEAMPLAY	*/

			autovotes[0]++;
		}
		case 1: // 2.
		{
			/*	MODE 1-	NO
				MODE 2-	YES_REGULAR
				MODE 3-	YES_REGULAR	*/

			if(autovote_mode == 1) autovotes[2]++;
			else autovotes[1]++;
		}
		case 2: // 3.
		{
			/*	MODE 1-
				MODE 2-
				MODE 3-	NO			*/

			autovotes[2]++;
		}
		//case 9: 0. /* ALL MODES- CANCEL */ let menu close
	}

	return PLUGIN_HANDLED;
}

// calculate end of vote, some of this was thanks to VEN
/**
 * Handle autovote result processing.
 */
public autovote_result()
{
	new vYes = autovotes[0] + autovotes[1], vNo = autovotes[2], vTotal = vYes + vNo, vSuccess, teamplay = get_pcvar_num(gg_teamplay), key[16];

	switch(autovote_mode)
	{
		case 1: // this mode asks if they want to play GunGame, yes/no
		{
			if(vTotal)
			{
				if(float(vYes) / float(vTotal) >= get_pcvar_float(gg_autovote_ratio))
					vSuccess = 1;

				// the choice that changes the current game mode is the one that needs to meet the ratio. so if you are
				// playing GunGame, at least however many people as defined by the ratio need to vote for it off to switch it,
				// and vice-versa.
				if( ( ggActive && (float(vNo) / float(vTotal))  <  get_pcvar_float(gg_autovote_ratio))
				||  (!ggActive && (float(vYes) / float(vTotal)) >= get_pcvar_float(gg_autovote_ratio)) )
					vSuccess = 1; // means that we will be playing GunGame
			}
			else if(ggActive) vSuccess = 1;

			if(vSuccess && !ggActive)
			{
				restart_round(5);
				set_task_ex(4.8,"toggle_gungame",TASK_TOGGLE_GUNGAME+TOGGLE_ENABLE);
			}
			else if(!vSuccess && ggActive)
			{
				restart_round(5);
				set_task_ex(4.8,"toggle_gungame",TASK_TOGGLE_GUNGAME+TOGGLE_DISABLE);

				set_pcvar_num(gg_enabled,0);
				ggActive = 0;
			}

			if(vSuccess && teamplay) key = "AUTOVOTE_RES1";
			else if(vSuccess && !teamplay) key = "AUTOVOTE_RES2";
			else key = "AUTOVOTE_RES3";

			gungame_print(0,0,1,"%L %i %L - %i %L - %L :: %L",LANG_PLAYER_C,"PLAY_GUNGAME",vYes,LANG_PLAYER_C,"YES",vNo,LANG_PLAYER_C,"NO",LANG_PLAYER_C,"THE_RESULT",LANG_PLAYER_C,key);
		}
		case 2: // this mode asks if they want to play teamplay, yes/no
		{
			if(!ggActive)
			{
				restart_round(5);
				set_task_ex(4.8,"toggle_gungame",TASK_TOGGLE_GUNGAME+TOGGLE_ENABLE);
			}

			if(vTotal)
			{
				// see above comment
				if( ( teamplay && (float(autovotes[1]) / float(vTotal)) <  get_pcvar_float(gg_autovote_ratio))
				||  (!teamplay && (float(autovotes[0]) / float(vTotal)) >= get_pcvar_float(gg_autovote_ratio)) )
					vSuccess = 1; // means that we will be playing teamplay mode
			}
			else if(teamplay) vSuccess = 1;

			if(vSuccess)
			{
				if(!teamplay)
				{
					set_pcvar_num(gg_teamplay,1);
					if(ggActive && warmup <= 0) restart_round(3);

					exec_gg_config_file(0,0);
					exec_gg_config_file(1,0); 
				}

				set_task_ex(4.9,"force_teamplay",1);
			}
			else if(!vSuccess)
			{
				if(teamplay)
				{
					set_pcvar_num(gg_teamplay,0);
					if(ggActive && warmup <= 0) restart_round(3);

					exec_gg_config_file(0,0);
				}

				set_task_ex(4.9,"force_teamplay",0);
			}

			if(vSuccess) key = "AUTOVOTE_RES1";
			else key = "AUTOVOTE_RES2";

			gungame_print(0,0,1,"%L %i %L - %i %L - %L :: %L",LANG_PLAYER_C,"PLAY_GUNGAME",autovotes[0],LANG_PLAYER_C,"YES_TEAMPLAY",autovotes[1],LANG_PLAYER_C,"YES_REGULAR",LANG_PLAYER_C,"THE_RESULT",LANG_PLAYER_C,key);
		}
		default: // this mode asks if they want to play, teamplay/regular/no
		{
			if(vTotal)
			{			
				// see above comment
				if( ( ggActive && (float(vNo) / float(vTotal))  <  get_pcvar_float(gg_autovote_ratio))
				||  (!ggActive && (float(vYes) / float(vTotal)) >= get_pcvar_float(gg_autovote_ratio)) )
					vSuccess = 1; // means that we will be playing GunGame
			}
			else if(ggActive) vSuccess = 1;

			if(vSuccess)
			{
				if(!ggActive)
				{
					restart_round(5);
					set_task_ex(4.8,"toggle_gungame",TASK_TOGGLE_GUNGAME+TOGGLE_ENABLE);
				}

				// pick a random value for teamplay if we need it, then see if we should be using it.
				// use it in the case that we have a tie, and we are using random teamplay mode.
				new rand_val = random_num(0,1);
				new use_rand = (autovotes[0] == autovotes[1] && (teamplay == 2 || initTeamplayInt == 2));

				if(autovotes[0] > autovotes[1] || (use_rand && rand_val == 1)) // more votes for teamplay
				{
					if(!teamplay)
					{
						set_pcvar_num(gg_teamplay,1);
						if(ggActive && warmup <= 0) restart_round(3);

						exec_gg_config_file(0,0);
						exec_gg_config_file(1,0); 
					}

					key = "AUTOVOTE_RES1";
					set_task_ex(4.9,"force_teamplay",1);
				}
				else if(autovotes[0] < autovotes[1] || (use_rand && rand_val == 0)) // more votes for regular
				{
					if(teamplay)
					{
						set_pcvar_num(gg_teamplay,0);
						if(ggActive && warmup <= 0) restart_round(3);

						exec_gg_config_file(0,0);
					}

					key = "AUTOVOTE_RES2";
					set_task_ex(4.9,"force_teamplay",0);
				}
				else // if equal, leave it be
				{
					if(teamplay)
					{
						key = "AUTOVOTE_RES1";
						set_task_ex(4.9,"force_teamplay",1);
					}
					else
					{
						key = "AUTOVOTE_RES2";
						set_task_ex(4.9,"force_teamplay",0);
					}
				}
			}
			else if(!vSuccess && ggActive)
			{
				restart_round(5);
				set_task_ex(4.8,"toggle_gungame",TASK_TOGGLE_GUNGAME+TOGGLE_DISABLE);

				set_pcvar_num(gg_enabled,0);
				ggActive = 0;
			}

			if(!vSuccess) key = "AUTOVOTE_RES3";
			gungame_print(0,0,1,"%L %i %L - %i %L - %i %L - %L :: %L",LANG_PLAYER_C,"PLAY_GUNGAME",autovotes[0],LANG_PLAYER_C,"YES_TEAMPLAY",autovotes[1],LANG_PLAYER_C,"YES_REGULAR",vNo,LANG_PLAYER_C,"NO",LANG_PLAYER_C,"THE_RESULT",LANG_PLAYER_C,key);
		}
	}

	autovotes[0] = 0;
	autovotes[1] = 0;
	autovotes[2] = 0;
}

// force teamplay mode to what we want after a vote has been completed.
// otherwise, when switching from GunGame off to on, it will be overwritten by gungame.cfg.
/**
 * Force teamplay.
 */
public force_teamplay(teamplay)
{
	set_pcvar_num(gg_teamplay,teamplay);

	exec_gg_config_file(0,0);
	if(teamplay) exec_gg_config_file(1,0); 
}

//**********************************************************************
// STAT FUNCTIONS
//**********************************************************************

// clear out everything about our stats

// ============================================================================
// STATISTICS RESET AND TIMESTAMP MAINTENANCE
// ============================================================================

/**
 * Clear stats all.
 */
stats_clear_all()
{
	if (gg_backend == 0)
	{
		// destroy large array
		if(statsArray) ArrayDestroy(statsArray);

		// destroy the two "pointer" arrays
		if(statsPointers[0])
		{
			ArrayDestroy(statsPointers[0]);
			statsSize[0] = 0;
		}
		if(statsPointers[1])
		{
			ArrayDestroy(statsPointers[1]);
			statsSize[1] = 0;
		}
	}

	// clear out saved stats data for the players
	for(new i=1;i<=maxPlayers;i++)
	{
		statsPosition[i][0] = 0;
		statsPosition[i][1] = 0;
		gg_sql_invalidate_player(i);
		stats_clear_struct(playerStats[i]);
	}

	// clear out saved stats data from the temp saves
	for(new i=0;i<TEMP_SAVES;i++)
	{
		tempSave[i][svStatsPosition][0] = 0;
		tempSave[i][svStatsPosition][1] = 0;
	}
}

// converts a stats string (as in gungame.stats) into a stats struct (by reference)
/**
 * Handle stats str to struct processing.
 */
stats_str_to_struct(str[],struct[statsData])
{
	// The format for str (as saved in gungame.stats):
	//
	// AUTHID	WINS	LAST_USED_NAME	TIMESTAMP	POINTS	STREAK	TPWINS	TPPOINTS	TPSTREAK

	static piece[32], whole[112];
	piece[0] = 0;
	whole[0] = 0;

	stats_clear_struct(struct);

	strtok2(str,piece,31,whole,111,'^t');
	copy(struct[sdAuthid],31,piece);

	strtok2(whole,piece,5,whole,111,'^t');
	struct[sdWins][0] = str_to_num(piece);

	strtok2(whole,piece,31,whole,111,'^t');
	copy(struct[sdName],31,piece);

	strtok2(whole,piece,11,whole,111,'^t');
	struct[sdTimestamp] = str_to_num(piece);

	strtok2(whole,piece,7,whole,111,'^t');
	struct[sdPoints][0] = str_to_num(piece);

	strtok2(whole,piece,3,whole,111,'^t');
	struct[sdStreak][0] = str_to_num(piece);

	strtok2(whole,piece,5,whole,111,'^t');
	struct[sdWins][1] = str_to_num(piece);

	strtok2(whole,piece,7,whole,3,'^t');
	struct[sdPoints][1] = str_to_num(piece);

	//strtok(whole,piece,3,whole,1,'^t');
	struct[sdStreak][1] = str_to_num(whole);
}

/**
 * Refresh stats timestamp.
 */
stock stats_refresh_timestamp(authid[])
{
	if (!sqlInit) return 0;
	if (gg_backend == 1) return stats_refresh_timestamp_sql(authid);
	if (gg_backend == 0) return stats_refresh_timestamp_file(authid);
	return 0;
}

// Queue timestamp updates without blocking the game thread.
/**
 * Refresh stats timestamp SQL.
 */
stock stats_refresh_timestamp_sql(authid[])
{
	if(!sqlInit || tuple == Empty_Handle || db == Empty_Handle) return 0;

	new escapedAuthid[64], timestampQuery[512];
	if(gg_sql_quote(escapedAuthid,charsmax(escapedAuthid),authid) < 0)
	{
		gg_log("error","Could not escape statistics identity for timestamp update");
		return 0;
	}

	// A delayed update must not overwrite a newer match timestamp.
	formatex(timestampQuery,charsmax(timestampQuery),"UPDATE `%s` SET timestamp=GREATEST(COALESCE(timestamp,0),%i) WHERE authid='%s' AND serverip='%s' LIMIT 1;",sqlTable,get_systime(),escapedAuthid,serverip);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb19",timestampQuery);
	return 1; // Queued, not confirmed by the database.
}

/**
 * Process the asynchronous sql timestamp response.
 */
public gg_sql_timestamp_callback(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_sql_handle_connection_error(failstate,errnum);
	if(failstate != 0)
		gg_log("error","Threaded statistics timestamp update failed (state %i, error #%i): %s",failstate,errnum,error);
}

// IT'S BEEN REVIVED!
//
// This took me way too long to develop, but it actually is able to overwrite the
// old timestamp without having to copy over to a new file or anything. It should
// work until sometime in the year 2287 when Unix timestamps will be 11 digits.
//
// On my old 2.80 gHz Pentium IV, it takes less than a tenth of a second to read to
// the bottom of a 10,000 line stats file and then refresh the final player's timestamp.
/**
 * Refresh stats timestamp file.
 */
stock stats_refresh_timestamp_file(authid[])
{
	// Statistics path resolved during backend initialization.
	if(!file_exists(sfFile)) return 0;

	// Open in binary mode, because text mode can present issues regarding
	// carriage returns and line feeds.
	// (See http://support.microsoft.com/default.aspx?scid=kb;en-us;68337)
	if(gg_season_pending[0]) gg_season_write_touch("file_open_update"); // WIP-09
	new file = fopen(sfFile,"rb+");
	if(!file) return 0;

	new readLen, authidLen = strlen(authid), q;
	formatex(sfTimestamp,10,"%10i",get_systime());

	while(!feof(file))
	{
		new start_of_line = ftell(file); // remember start of line position

		readLen = fgets(file,sfLineData,111);

		// check to see if this line starts with our authid
		for(q=0;q<authidLen;q++)
		{
			if(sfLineData[q] != authid[q]) { q = 255; break; }
		}

		// if q == 255, we definitely did not have a match.
		// else, if sfLineData[q] != '^t', our authid is probably
		//    a proper prefix for the authid on this line.
		if(q == 255 || sfLineData[q] != '^t')
		{
			q = 255;
			continue;
		}

		q++; // q was pointing to first tab, so skip over it
		new tabsFound = 1;
		while(sfLineData[q] != 0)
		{
			// keep going until we find the 3rd tab overall
			if(sfLineData[q] == '^t' && ++tabsFound == 3) break;
			q++;
		}

		// somehow we did not encounter the 3rd tab, abort
		if(tabsFound != 3 || sfLineData[q] != '^t')
		{
			gg_log("error","Error in stats_refresh_timestamp -- stats file formatted incorrectly");
			q = 255;
			break;
		}

		q++; // q was the position of the tab before the timestamp, so skip over it

		// Make sure we have room for the timestamp (though we might assume it).
		// Minimum 12 characters: 10 for the timestamp, 1 for carriage return, 1 for newline.
		if(readLen-q >= 12)
		{
			fseek(file,start_of_line+q,SEEK_SET);
			fwrite_blocks(file,sfTimestamp,10,BLOCK_CHAR); // overwrite timestamp with current one
		}

		break;
	}

	fclose(file);

	return (q != 255);
}

// we now have a super-duper function so that we only have to go through
// the stats file once, instead of rereading and rewriting it for every
// single player in a points match.
//
// also, timestamps are refreshed here, instead of every time you join.

// ============================================================================
// STATISTICS AWARDS AND ASYNCHRONOUS SQL PERSISTENCE
// ============================================================================

/**
 * Award stats points.
 */
public stats_award_points(winner)
{
	if (!sqlInit) return;
	if (gg_backend == 1) stats_award_points_sql(winner);
	else if (gg_backend == 0) stats_award_points_file(winner);
}

/**
 * Award stats points SQL.
 */
stats_award_points_sql(winner)
{	
	gg_season_mutation_admit(0, "wip28_03_stats_award_points_sql");
	new stats_mode = get_pcvar_num(gg_stats_mode);
	if(!sqlInit || !stats_mode) return;
	if(gg_sql_save_pending) { gg_log("error","Match save already pending; refusing overlapping save"); return; }

	new teamplay = get_pcvar_num(gg_teamplay), winningTeam =_:cs_get_user_team(winner),
	losingTeam = _:(!(winningTeam-1)) + 1, stats_ip = get_pcvar_num(gg_stats_ip),
	timeratio = get_pcvar_num(gg_teamplay_timeratio), ignore_bots = get_pcvar_num(gg_ignore_bots);

	new si = get_gg_si();

	new player, playerWins[32], playerPoints[32], playerAuthid[32][32], playerName[32][32],
	players[32], playerNum, i, team, Float:time = get_gametime(), systime = get_systime();


	//new botid;

	get_players_ex(players,playerNum);
	for(i=0;i<playerNum;i++)
	{
		player = players[i];

		// keep track of time
		team = _:cs_get_user_team(player);
		if(team == 1 || team == 2) teamTimes[player][team-1] += time - lastSwitch[player];
		lastSwitch[player] = time;

		get_gg_authid(player,playerAuthid[i],31,stats_ip);
		get_user_name(player,playerName[i],31);

		/*if(equal(playerAuthid[i],"BOT"))
		{
			botid++;
			formatex(playerAuthid[i],31,"BOT_%i",botid);
		}*/


		// solo wins only
		if(player == winner && stats_mode == 1 && !teamplay)
			playerWins[i] = 1;
	}

	//
	// COLLECT LIST OF PLAYERS AND THEIR INFORMATION
	//

	// points system
	if(stats_mode == 2)
	{
		new wins, Float:flPoints, Float:winbonus = get_pcvar_float(gg_stats_winbonus), Float:percent;

		for(i=0;i<playerNum;i++)
		{
			player = players[i];
			if(!is_user_connected(player) || (ignore_bots && is_user_bot(player)))
				continue;

			wins = 0; // WHY DID I FORGET THIS BEFORE

			// point ratio based on time played in teamplay
			if(teamplay && timeratio)
			{
				// no play time
				if(teamTimes[player][winningTeam-1] < 1.0 && teamTimes[player][losingTeam-1] < 1.0)
					continue;

				// give us points from losing team
				flPoints = (float(teamLevel[losingTeam]) - 1.0) * teamTimes[player][losingTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]);

				// give us points from winning team
				percent = teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]);
				flPoints += (float(teamLevel[winningTeam]) - 1.0) * percent;

				// we played over half on winning team, give us a bonus and win
				if(percent >= 0.5)
				{
					flPoints *= winbonus;
					wins = 1;
				}
			}
			else
			{
				flPoints = float(level[player]) - 1.0; // calculate points and add

				// winner gets bonus points plus a win
				if(player == winner || (teamplay && _:cs_get_user_team(player) == winningTeam))
				{
					flPoints *= winbonus;
					wins = 1;
				}
			}

			// unnecessary
			if(flPoints < 0.5 && !wins) continue;

			playerWins[i] = wins;
			playerPoints[i] = floatround(flPoints);
			if(playerPoints[i] < 0) playerPoints[i] = 0;
		}
	}

	// regular wins teamplay (solo regular wins is above)
	else if(teamplay)
	{
		for(i=0;i<playerNum;i++)
		{
			player = players[i];
			if(_:cs_get_user_team(player) == winningTeam && (!ignore_bots || !is_user_bot(player)))
			{
				// no play time
				if(teamTimes[player][winningTeam-1] < 1.0 && teamTimes[player][losingTeam-1] < 1.0)
					continue;

				// have to play at least half to get a win
				if(!timeratio || teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]) >= 0.5)
					playerWins[i] = 1;
			}
		}
	}

	if(!gg_month_awards_capture(playerNum,players,playerAuthid,playerName,playerWins,playerPoints))
		gg_log("critical","[GG-MONTH] SQL award snapshot failed match=%s",gg_history_match_id);

	// Capture the completed match before any statistics database operations.
	gg_sql_save_count = playerNum;
	gg_sql_save_time = systime;
	gg_sql_save_mode = stats_mode;
	gg_sql_save_index = si;
	gg_sql_save_winner = winner;
	gg_sql_save_teamplay = teamplay;
	for(i=0;i<playerNum;i++)
	{
		player = players[i];
		gg_sql_save_players[i][ggSaveSlot] = player;
		gg_sql_save_players[i][ggSaveUserid] = get_user_userid(player);
		copy(gg_sql_save_players[i][ggSaveAuthid],31,playerAuthid[i]);
		copy(gg_sql_save_players[i][ggSaveName],31,playerName[i]);
		get_user_team(player,gg_sql_save_players[i][ggSaveTeam],9);
		gg_sql_save_players[i][ggSavePoints] = playerPoints[i];
		gg_sql_save_players[i][ggSaveWins] = playerWins[i];
	}

	new statement[512], payload[1];
	formatex(statement,charsmax(statement),"SELECT streak,name FROM `%s` WHERE type='%iR' AND serverip='%s' LIMIT 1;",sqlStreakTable,si,serverip);
	gg_sql_save_pending = 1;
	payload[0] = ++gg_sql_save_generation;
	gg_debug_save_start = get_gametime();
	gg_debug_save_reads = 0;
	gg_debug_save_writes = 0;
	if(gg_debug_active(gg_debug_stats,2)) gg_log("stats","[GG-SQL-DEBUG] save start generation=%i players=%i",gg_sql_save_generation,gg_sql_save_count);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb15",statement,payload,sizeof payload);
}

/**
 * Process the asynchronous sql save record response.
 */
public gg_sql_save_record_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] gg_sql_save_record_callback state=%i queue=%.3f generation=%i",failstate,queuetime,gg_sql_save_generation);
	if(size != 1 || !gg_sql_save_pending || data[0] != gg_sql_save_generation) return;
	gg_debug_save_reads++;
	new streakToBeat, champRowExists;
	if(failstate != 0)
	{
		gg_sql_handle_connection_error(failstate,errnum);
		gg_log("error","Match streak record load failed (state %i, error #%i): %s",failstate,errnum,error);
		// No writes have been issued. Do not calculate a new record from missing data.
		gg_sql_save_pending = 0;
		// A failed SQL read must use the same one-shot finish lifecycle.
		// Never bypass it by scheduling a separate mapchange here.
		gg_finish_match(gg_sql_save_winner,gg_sql_finish_loser,gg_sql_finish_restart,gg_sql_finish_chattime);
		return;
	}
	if(SQL_NumResults(result))
	{
		champRowExists = 1;
		streakToBeat = SQL_ReadResult(result,0);
		SQL_ReadResult(result,1,spareName,31);
	}
	gg_sql_save_record = streakToBeat;
	gg_sql_save_record_exists = champRowExists;
	arrayset(gg_sql_save_streaks,0,sizeof gg_sql_save_streaks);
	new statement[4096], authid[64], name[64], len, origLen;
	// Validate all snapshot strings before the first destructive write.
	for(new i=0;i<gg_sql_save_count;i++)
	{
		if(gg_sql_quote(authid,charsmax(authid),gg_sql_save_players[i][ggSaveAuthid]) < 0 || gg_sql_quote(name,charsmax(name),gg_sql_save_players[i][ggSaveName]) < 0)
		{ gg_sql_save_abort(-1,0,"Match snapshot escaping failed"); return; }
	}
	origLen = len = formatex(statement,charsmax(statement),"DELETE FROM `%s` WHERE type='%iC' AND serverip='%s' AND authid NOT IN (",sqlStreakTable,gg_sql_save_index,serverip);
	for(new i=0;i<gg_sql_save_count;i++)
	{
		if(!gg_sql_save_players[i][ggSaveWins]) continue;
		if(gg_sql_quote(authid,charsmax(authid),gg_sql_save_players[i][ggSaveAuthid]) < 0)
		{ gg_sql_save_abort(-1,0,"Streak identity escaping failed"); return; }
		len += formatex(statement[len],charsmax(statement)-len,"%s'%s'",(len!=origLen) ? "," : "",authid);
	}
	if(len == origLen) len += formatex(statement[len],charsmax(statement)-len,"''");
	formatex(statement[len],charsmax(statement)-len,");");
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb14",statement,data,size);
}

/**
 * Abort SQL save.
 */
stock gg_sql_save_abort(failstate,errnum,const error[])
{
	gg_sql_handle_connection_error(failstate,errnum);
	gg_log("stats","[GG-SQL-DEBUG] save abort generation=%i reads=%i writes=%i elapsed=%.3f",gg_sql_save_generation,gg_debug_save_reads,gg_debug_save_writes,get_gametime()-gg_debug_save_start);
	gg_log("critical","Match SQL processing failed (state %i, error #%i): %s; save aborted, partial writes possible",failstate,errnum,error);
	// Partial writes may have changed totals or rankings.
	stats_clear_all();
	gg_sql_save_pending = 0;
	// All SQL abort paths converge on the same guarded match completion.
	// SQL partial writes remain UNVERIFIED; this does not imply a rollback.
	gg_finish_match(gg_sql_save_winner,gg_sql_finish_loser,gg_sql_finish_restart,gg_sql_finish_chattime);
}

/**
 * Process the asynchronous sql save delete response.
 */
public gg_sql_save_delete_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] gg_sql_save_delete_callback state=%i queue=%.3f generation=%i",failstate,queuetime,gg_sql_save_generation);
	if(size != 1 || !gg_sql_save_pending || data[0] != gg_sql_save_generation) return;
	gg_debug_save_writes++;
	if(failstate != 0) { gg_sql_save_abort(failstate,errnum,error); return; }
	new statement[512];
	formatex(statement,charsmax(statement),"SELECT authid,streak FROM `%s` WHERE type='%iC' AND serverip='%s';",sqlStreakTable,gg_sql_save_index,serverip);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb13",statement,data,size);
}

/**
 * Process the asynchronous sql save current response.
 */
public gg_sql_save_current_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] gg_sql_save_current_callback state=%i queue=%.3f generation=%i",failstate,queuetime,gg_sql_save_generation);
	if(size != 1 || !gg_sql_save_pending || data[0] != gg_sql_save_generation) return;
	gg_debug_save_reads++;
	if(failstate != 0) { gg_sql_save_abort(failstate,errnum,error); return; }
	new authid[64];
	while(SQL_NumResults(result)>0 && SQL_MoreResults(result))
	{
		SQL_ReadResult(result,0,authid,charsmax(authid));
		for(new i=0;i<gg_sql_save_count;i++)
		{
			if(!equal(authid,gg_sql_save_players[i][ggSaveAuthid])) continue;
			gg_sql_save_streaks[i] = SQL_ReadResult(result,1);
			break;
		}
		SQL_NextRow(result);
	}
	gg_sql_streak_count = 0;
	gg_sql_streak_cursor = 0;
	gg_sql_save_continue(gg_sql_save_record,gg_sql_save_record_exists);
}

/**
 * Continue SQL save.
 */
stock gg_sql_save_continue(streakToBeat,champRowExists)
{
	gg_season_mutation_admit(0, "gg_sql_save_continue");
	new playerNum = gg_sql_save_count, systime = gg_sql_save_time, si = gg_sql_save_index, winner = gg_sql_save_winner;
	new players[32], playerWins[32], playerStreak[32],
		playerAuthid[32][32], playerName[32][32], playerSafeAuthid[32][64], playerSafeName[32][64], i, streakChamp = -1;
	for(i=0;i<playerNum;i++)
	{
		players[i] = gg_sql_save_players[i][ggSaveSlot];
		playerWins[i] = gg_sql_save_players[i][ggSaveWins];
		copy(playerAuthid[i],31,gg_sql_save_players[i][ggSaveAuthid]);
		copy(playerName[i],31,gg_sql_save_players[i][ggSaveName]);
		if(gg_sql_quote(playerSafeAuthid[i],63,playerAuthid[i]) < 0 || gg_sql_quote(playerSafeName[i],63,playerName[i]) < 0)
		{ gg_sql_save_abort(-1,0,"Streak player escaping failed"); return; }
	}
	// Build ordered streak writes before dispatching any of them.
	pointsExtraction[0][0] = streakToBeat; // record old record
	pointsExtraction[0][1] = -1; // record champion

	new len, origLen;
	static saveQuery[4096];

	// Current streaks were loaded by the preceding threaded query.
	for(i=0;i<playerNum;i++) playerStreak[i] = gg_sql_save_streaks[i];

	len = origLen = formatex(saveQuery,4095,"INSERT INTO `%s` (type,authid,streak,name,timestamp,serverip) VALUES ",sqlStreakTable);

	// now go through players, and make sure to start a streak for those who don't have one
	for(i=0;i<playerNum;i++)
	{
		if(playerWins[i])
		{
			playerStreak[i]++; // if they won, they get one added to their streak

			 // am I the champion?? also, in the case of a tie, allow the winner of this round to be considered the champ
			if(playerStreak[i] > streakToBeat || (streakChamp != -1 && playerStreak[i] == streakToBeat && players[i] == winner))
			{
				streakToBeat = playerStreak[i];
				streakChamp = i;
			}

			// didn't find one with previous loop
			if(playerStreak[i] == 1) // because of increment above, will be 1 at minimum
			{			
				// insert a new row. note that the streak is inserted as 0 because it gets incremented below.
				len += formatex(saveQuery[len],4095-len,"('%iC','%s','0','%s','%i','%s'),",si,playerSafeAuthid[i],playerSafeName[i],systime,serverip);

				// cash in if we get too close
				if(len >= 1200)
				{
					saveQuery[len-1] = ';';
					saveQuery[len] = 0;

					if(!gg_sql_streak_enqueue(saveQuery)) return;

					len = origLen = formatex(saveQuery,4095,"INSERT INTO `%s` (type,authid,streak,name,timestamp,serverip) VALUES ",sqlStreakTable);
				}
			}
		}
	}

	// if we have some leftover query
	if(len > origLen)
	{
		saveQuery[len-1] = ';';
		saveQuery[len] = 0;

		if(!gg_sql_streak_enqueue(saveQuery)) return;
	}

	// update everyone's current streaks by +1
	formatex(saveQuery,charsmax(saveQuery),"UPDATE `%s` SET streak=streak+1 WHERE type='%iC' AND serverip='%s';",sqlStreakTable,si,serverip);
	if(!gg_sql_streak_enqueue(saveQuery)) return;

	// somebody beat the champion!
	if(streakToBeat && streakChamp != -1)
	{
		if(champRowExists) formatex(saveQuery,charsmax(saveQuery),"UPDATE `%s` SET authid='%s', streak='%i', name='%s', timestamp='%i' WHERE type='%iR' AND serverip='%s' LIMIT 1;",sqlStreakTable,playerSafeAuthid[streakChamp],streakToBeat,playerSafeName[streakChamp],systime,si,serverip);
		else formatex(saveQuery,charsmax(saveQuery),"INSERT INTO `%s` (type,authid,streak,name,timestamp,serverip) VALUES ('%iR','%s','%i','%s',%i,'%s');",sqlStreakTable,si,playerSafeAuthid[streakChamp],streakToBeat,playerSafeName[streakChamp],systime,serverip);

		if(!gg_sql_streak_enqueue(saveQuery)) return;
	}

	// we have a new champion, record their stuff
	if(streakChamp != -1)
	{
		pointsExtraction[0][1] = players[streakChamp]; // record champion
		pointsExtraction[0][2] = playerStreak[streakChamp]; // record new record
		copy(spareName,31,playerName[streakChamp]);
	}

	for(i=0;i<playerNum;i++) gg_sql_save_streaks[i] = playerStreak[i];
	gg_sql_streak_next();
}

/**
 * Queue SQL streak.
 */
stock gg_sql_streak_enqueue(const statement[])
{
	if(gg_sql_streak_count >= sizeof gg_sql_streak_queries || strlen(statement) >= sizeof gg_sql_streak_queries[])
	{
		gg_sql_save_abort(-1,0,"Streak statement buffer exhausted");
		return 0;
	}
	copy(gg_sql_streak_queries[gg_sql_streak_count++],sizeof gg_sql_streak_queries[]-1,statement);
	return 1;
}

/**
 * Advance SQL streak.
 */
stock gg_sql_streak_next()
{
	if(gg_sql_streak_cursor == gg_sql_streak_count)
	{
		gg_sql_save_statistics();
		return;
	}
	new payload[1];
	payload[0] = gg_sql_save_generation;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb18",gg_sql_streak_queries[gg_sql_streak_cursor],payload,sizeof payload);
}

/**
 * Process the asynchronous sql streak write response.
 */
public gg_sql_streak_write_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] gg_sql_streak_write_callback state=%i queue=%.3f generation=%i",failstate,queuetime,gg_sql_save_generation);
	if(size != 1 || !gg_sql_save_pending || data[0] != gg_sql_save_generation) return;
	gg_debug_save_writes++;
	if(failstate != 0) { gg_sql_save_abort(failstate,errnum,error); return; }
	gg_sql_streak_cursor++;
	gg_sql_streak_next();
}

/**
 * Handle sql save statistics processing.
 */
stock gg_sql_save_statistics()
{
	gg_season_mutation_admit(0, "gg_sql_save_statistics");
	new statement[4096], authid[64], len, payload[1];
	len = formatex(statement,charsmax(statement),"SELECT authid,wins,points,streak,wins_tp,points_tp,streak_tp FROM `%s` WHERE serverip='%s' AND authid IN(",sqlTable,serverip);
	for(new i=0;i<gg_sql_save_count;i++)
	{
		if(gg_sql_quote(authid,charsmax(authid),gg_sql_save_players[i][ggSaveAuthid]) < 0)
		{ gg_sql_save_abort(-1,0,"Statistics identity escaping failed"); return; }
		len += formatex(statement[len],charsmax(statement)-len,"%s'%s'",i ? "," : "",authid);
	}
	if(!gg_sql_save_count) len += formatex(statement[len],charsmax(statement)-len,"''");
	formatex(statement[len],charsmax(statement)-len,");");
	payload[0] = gg_sql_save_generation;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb16",statement,payload,sizeof payload);
}

/**
 * Process the asynchronous sql stats read response.
 */
public gg_sql_stats_read_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] gg_sql_stats_read_callback state=%i queue=%.3f generation=%i",failstate,queuetime,gg_sql_save_generation);
	if(size != 1 || !gg_sql_save_pending || data[0] != gg_sql_save_generation) return;
	gg_debug_save_reads++;
	if(failstate != 0) { gg_sql_save_abort(failstate,errnum,error); return; }
	arrayset(gg_sql_stats_found,0,sizeof gg_sql_stats_found);
	new authid[64], si = gg_sql_save_index, slot, i;
	for(i=0;i<gg_sql_save_count;i++)
	{
		slot = gg_sql_save_players[i][ggSaveSlot];
		pointsExtraction[slot][0] = gg_sql_save_players[i][ggSaveWins];
		pointsExtraction[slot][1] = gg_sql_save_players[i][ggSavePoints];
		pointsExtraction[slot][2] = gg_sql_save_players[i][ggSavePoints];
		pointsExtraction[slot][3] = gg_sql_save_streaks[i];
		pointsExtraction[slot][4] = 0;
	}
	while(SQL_NumResults(result)>0 && SQL_MoreResults(result))
	{
		SQL_ReadResult(result,0,authid,charsmax(authid));
		for(i=0;i<gg_sql_save_count;i++)
		{
			if(gg_sql_stats_found[i] || !equal(authid,gg_sql_save_players[i][ggSaveAuthid])) continue;
			gg_sql_stats_found[i] = 1;
			slot = gg_sql_save_players[i][ggSaveSlot];
			pointsExtraction[slot][0] += SQL_ReadResult(result,1+si*3);
			pointsExtraction[slot][2] += SQL_ReadResult(result,2+si*3);
			pointsExtraction[slot][4] = SQL_ReadResult(result,3+si*3);
			break;
		}
		SQL_NextRow(result);
	}
	gg_sql_stats_cursor = 0;
	gg_sql_stats_next();
}

/**
 * Advance SQL stats.
 */
stock gg_sql_stats_next()
{
	if(gg_sql_stats_cursor >= gg_sql_save_count)
	{
		gg_sql_stats_complete();
		return;
	}
	new i = gg_sql_stats_cursor, slot = gg_sql_save_players[i][ggSaveSlot], si = gg_sql_save_index;
	new wins = gg_sql_save_players[i][ggSaveWins], points = gg_sql_save_players[i][ggSavePoints];
	new record = max(pointsExtraction[slot][4],gg_sql_save_streaks[i]);
	new authid[64], name[64], statement[1024], payload[2];
	if(gg_sql_quote(authid,charsmax(authid),gg_sql_save_players[i][ggSaveAuthid]) < 0 || gg_sql_quote(name,charsmax(name),gg_sql_save_players[i][ggSaveName]) < 0)
	{ gg_sql_save_abort(-1,0,"Statistics escaping failed"); return; }
	if(!wins && !points)
	{
		// Refresh the snapshot name even when the player earned no points or wins.
		formatex(statement,charsmax(statement),"UPDATE `%s` SET name=IF(COALESCE(timestamp,0)<=%i,'%s',name),timestamp=GREATEST(COALESCE(timestamp,0),%i) WHERE authid='%s' AND serverip='%s' LIMIT 1;",sqlTable,gg_sql_save_time,name,gg_sql_save_time,authid,serverip);
		if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] statistics name refresh slot=%i generation=%i",slot,gg_sql_save_generation);
	}
	else if(gg_sql_stats_found[i])
	{
		if(!si) formatex(statement,charsmax(statement),"UPDATE `%s` SET wins=wins+%i,name='%s',timestamp=GREATEST(COALESCE(timestamp,0),%i),points=points+%i,streak=%i WHERE authid='%s' AND serverip='%s' LIMIT 1;",sqlTable,wins,name,gg_sql_save_time,points,record,authid,serverip);
		else formatex(statement,charsmax(statement),"UPDATE `%s` SET wins_tp=wins_tp+%i,name='%s',timestamp=GREATEST(COALESCE(timestamp,0),%i),points_tp=points_tp+%i,streak_tp=%i WHERE authid='%s' AND serverip='%s' LIMIT 1;",sqlTable,wins,name,gg_sql_save_time,points,record,authid,serverip);
	}
	else
	{
		if(!si) formatex(statement,charsmax(statement),"INSERT INTO `%s` (authid,name,timestamp,wins,points,streak,serverip) VALUES ('%s','%s',%i,%i,%i,%i,'%s');",sqlTable,authid,name,gg_sql_save_time,wins,points,record,serverip);
		else formatex(statement,charsmax(statement),"INSERT INTO `%s` (authid,name,timestamp,wins_tp,points_tp,streak_tp,serverip) VALUES ('%s','%s',%i,%i,%i,%i,'%s');",sqlTable,authid,name,gg_sql_save_time,wins,points,record,serverip);
	}
	payload[0] = gg_sql_save_generation;
	payload[1] = i;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb17",statement,payload,sizeof payload);
}

/**
 * Process the asynchronous sql stats write response.
 */
public gg_sql_stats_write_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(gg_debug_active(gg_debug_stats,3)) gg_log("stats","[GG-SQL-DEBUG] gg_sql_stats_write_callback state=%i queue=%.3f generation=%i",failstate,queuetime,gg_sql_save_generation);
	if(size != 2 || !gg_sql_save_pending || data[0] != gg_sql_save_generation || data[1] != gg_sql_stats_cursor) return;
	gg_debug_save_writes++;
	if(failstate != 0) { gg_sql_save_abort(failstate,errnum,error); return; }
	gg_sql_stats_cursor++;
	gg_sql_stats_next();
}

/**
 * Complete SQL stats.
 */
stock gg_sql_stats_complete()
{
	gg_season_mutation_admit(0, "wip28_03_gg_sql_stats_complete");
	gg_log("gungame", "Match SQL statistics saved.");
	if(gg_debug_active(gg_debug_stats,2)) gg_log("stats","[GG-SQL-DEBUG] save complete generation=%i reads=%i writes=%i elapsed=%.3f",gg_sql_save_generation,gg_debug_save_reads,gg_debug_save_writes,get_gametime()-gg_debug_save_start);
	new playerNum = gg_sql_save_count, stats_mode = gg_sql_save_mode, teamplay = gg_sql_save_teamplay;
	new players[32], playerWins[32], playerPoints[32], i;
	for(i=0;i<playerNum;i++)
	{
		players[i] = gg_sql_save_players[i][ggSaveSlot];
		playerWins[i] = gg_sql_save_players[i][ggSaveWins];
		playerPoints[i] = gg_sql_save_players[i][ggSavePoints];
	}
	new teamName[10], key_GAINED_POINTS[18];

	// decide what to use based on split and such
	if(get_pcvar_num(gg_stats_split))
	{
		if(teamplay) key_GAINED_POINTS = "GAINED_POINTS_TP";
		else key_GAINED_POINTS = "GAINED_POINTS_REG";
	}
	else key_GAINED_POINTS = "GAINED_POINTS";

	for(i=0;i<playerNum;i++)
	{
		// Preserve the match-end identity even if the slot has since changed.
		copy(teamName,charsmax(teamName),gg_sql_save_players[i][ggSaveTeam]);

		if(playerWins[i]) log_message("^"%s<%i><%s><%s>^" triggered ^"Won_GunGame^"",gg_sql_save_players[i][ggSaveName],gg_sql_save_players[i][ggSaveUserid],gg_sql_save_players[i][ggSaveAuthid],teamName);

		if(stats_mode == 2 && playerPoints[i])
		{
			log_message("^"%s<%i><%s><%s>^" triggered ^"GunGame_Points^" amount ^"%i^"",gg_sql_save_players[i][ggSaveName],gg_sql_save_players[i][ggSaveUserid],gg_sql_save_players[i][ggSaveAuthid],teamName,playerPoints[i]);
			if(is_user_connected(players[i]) && get_user_userid(players[i]) == gg_sql_save_players[i][ggSaveUserid])
				gungame_print(players[i],0,1,"%L",players[i],key_GAINED_POINTS,playerPoints[i],pointsExtraction[players[i]][2],pointsExtraction[players[i]][0]);
		}
	}
	// Invalidate cached totals and rankings only after all writes are acknowledged.
	// Outstanding prefetch callbacks are rejected by their load generation.
	stats_clear_all();
	gg_sql_save_pending = 0;
	gg_finish_match(gg_sql_save_winner,gg_sql_finish_loser,gg_sql_finish_restart,gg_sql_finish_chattime);
}


// ============================================================================
// FILE BACKEND STATISTICS AWARDS
// ============================================================================

/**
 * Award stats points file.
 */
stats_award_points_file(winner)
{	
	gg_season_mutation_admit(0, "wip28_03_stats_award_points_file");
	new stats_mode = get_pcvar_num(gg_stats_mode);
	if(!sqlInit || !stats_mode) return;

	new teamplay = get_pcvar_num(gg_teamplay), winningTeam =_:cs_get_user_team(winner),
	losingTeam = _:(!(winningTeam-1)) + 1, stats_ip = get_pcvar_num(gg_stats_ip),
	timeratio = get_pcvar_num(gg_teamplay_timeratio), ignore_bots = get_pcvar_num(gg_ignore_bots);

	new si = get_gg_si();

	new player, playerWins[32], playerPoints[32], playerStreak[32], playerAuthid[32][32], playerName[32][32],
	playerTotalPoints[32], players[32], intStreak, playerNum, i, team, Float:time = get_gametime(), systime = get_systime();


	//new botid;

	get_players_ex(players,playerNum);
	for(i=0;i<playerNum;i++)
	{
		player = players[i];

		// keep track of time
		team = _:cs_get_user_team(player);
		if(team == 1 || team == 2) teamTimes[player][team-1] += time - lastSwitch[player];
		lastSwitch[player] = time;

		get_gg_authid(player,playerAuthid[i],31,stats_ip);
		get_user_name(player,playerName[i],31);

		/*if(equal(playerAuthid[i],"BOT"))
		{
			botid++;
			formatex(playerAuthid[i],31,"BOT_%i",botid);
		}*/


		// solo wins only
		if(player == winner && stats_mode == 1 && !teamplay)
			playerWins[i] = 1;
	}

	//
	// COLLECT LIST OF PLAYERS AND THEIR INFORMATION
	//

	// points system
	if(stats_mode == 2)
	{
		new wins, Float:flPoints, Float:winbonus = get_pcvar_float(gg_stats_winbonus), Float:percent;

		for(i=0;i<playerNum;i++)
		{
			player = players[i];
			if(!is_user_connected(player) || (ignore_bots && is_user_bot(player)))
				continue;

			wins = 0; // WHY DID I FORGET THIS BEFORE

			// point ratio based on time played in teamplay
			if(teamplay && timeratio)
			{
				// no play time
				if(teamTimes[player][winningTeam-1] < 1.0 && teamTimes[player][losingTeam-1] < 1.0)
					continue;

				// give us points from losing team
				flPoints = (float(teamLevel[losingTeam]) - 1.0) * teamTimes[player][losingTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]);

				// give us points from winning team
				percent = teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]);
				flPoints += (float(teamLevel[winningTeam]) - 1.0) * percent;

				// we played over half on winning team, give us a bonus and win
				if(percent >= 0.5)
				{
					flPoints *= winbonus;
					wins = 1;
				}
			}
			else
			{
				flPoints = float(level[player]) - 1.0; // calculate points and add

				// winner gets bonus points plus a win
				if(player == winner || (teamplay && _:cs_get_user_team(player) == winningTeam))
				{
					flPoints *= winbonus;
					wins = 1;
				}
			}

			// unnecessary
			if(flPoints < 0.5 && !wins) continue;

			playerWins[i] = wins;
			playerPoints[i] = floatround(flPoints);
			if(playerPoints[i] < 0) playerPoints[i] = 0;
		}
	}

	// regular wins teamplay (solo regular wins is above)
	else if(teamplay)
	{
		for(i=0;i<playerNum;i++)
		{
			player = players[i];
			if(_:cs_get_user_team(player) == winningTeam && (!ignore_bots || !is_user_bot(player)))
			{
				// no play time
				if(teamTimes[player][winningTeam-1] < 1.0 && teamTimes[player][losingTeam-1] < 1.0)
					continue;

				// have to play at least half to get a win
				if(!timeratio || teamTimes[player][winningTeam-1]/(teamTimes[player][winningTeam-1]+teamTimes[player][losingTeam-1]) >= 0.5)
					playerWins[i] = 1;
			}
		}
	}

	//
	// Persist the same per-match award ledger for File backend.
	if(!gg_month_awards_capture(playerNum,players,playerAuthid,playerName,playerWins,playerPoints))
		gg_log("critical","[GG-MONTH] File award snapshot failed match=%s",gg_history_match_id);

	// START MANAGING STREAKS
	//

	new streakToBeat = 0, streakChamp = -1;

	// go through and copy down the list of players who got a win last round
	new sfStreak[2][4], tempFileName[257], streakRecord[53], streakFile, stats_streak_file[256];
	copy(stats_streak_file,charsmax(stats_streak_file),gg_streak_path);

	if(file_exists(stats_streak_file))
	{
		formatex(tempFileName,charsmax(tempFileName),"%s2",stats_streak_file); // our temp file, append 2
		rename_file(stats_streak_file,tempFileName,1); // copy it over to the temp name (relative flag)

		// there are two basic types of lines:
		// a record line, ie: 0R	AUTHID	STREAK	NAME	TIMESTAMP
		// a "cache" line (a player with a running streak), ie: 0C	AUTHID	STREAK
		// the first digit is the stats index (0 for regular, 1 for teamplay)

		new streakTempFile = fopen(tempFileName,"rt");
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		streakFile = fopen(stats_streak_file,"wt");

		// go through the old file, copy over unimportant lines, figure out the record, and distribute streaks
		while(!feof(streakTempFile))
		{
			fgets(streakTempFile,sfLineData,82);
			if(!sfLineData[0]) continue;

			// not for our stats mode
			if(str_to_num(sfLineData[0]) != si)
			{
				fprintf(streakFile,sfLineData); // just copy it over
				continue;
			}

			// this is the record
			if(sfLineData[1] == 'R')
			{
				copy(streakRecord,82,sfLineData); // just save it for now
				continue;
			}

			// this is a cache (a player who got a win last game)
			if(sfLineData[1] == 'C')
			{
				// use sfLineData[3] to skip characters "0C " (should be a tab)
				strtok2(sfLineData[3],sfAuthid,31,sfStreak[0],3,'^t'); // split them up

				for(i=0;i<playerNum;i++)
				{
					// if we won, and we haven't read our streak yet, and this is our authid
					if(playerWins[i] && !playerStreak[i] && equal(playerAuthid[i],sfAuthid))
					{
						playerStreak[i] = str_to_num(sfStreak[0]); // set our streak to our previous one
						break; // in the case of duplicate authids, don't continually add to the streak
					}
				}

				continue;
			}

			// don't copy over the rest, so it sort of auto-prunes
			//fprintf(streakFile,sfLineData); // OLD COMMENT IGNORE ME: anything else, we might as well copy it
		}

		// get rid of the old copy
		fclose(streakTempFile);
		delete_file(tempFileName);
	}
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	else if(stats_streak_file[0]) streakFile = fopen(stats_streak_file,"wt"); // did not exist, create it

	//new streakToBeat = 0, streakChamp = -1;
	if(streakRecord[0]) // if there was a record, figure it out
	{
		strtok2(streakRecord[3],dummy,1,sfLineData,82,'^t'); // cut off prefix and authid from the left
		strtok2(sfLineData,sfStreak[0],3,spareName,31,'^t'); // get our streak, and the name as well

		new pos = contain_char(spareName,'^t');
		if(pos != -1) spareName[pos] = 0; // cut off the timestamp from the name

		streakToBeat = str_to_num(sfStreak[0]);
	}

	pointsExtraction[0][0] = streakToBeat; // record old record
	pointsExtraction[0][1] = -1; // record champion

	// now go through current players, and rewrite them with their new streaks into the file
	for(i=0;i<playerNum;i++)
	{
		if(playerWins[i])
		{
			playerStreak[i]++; // if they won, they get one added to their streak

			 // am I the champion?? also, in the case of a tie, allow the winner of this round to be considered the champ
			if(playerStreak[i] > streakToBeat || (streakChamp != -1 && playerStreak[i] == streakToBeat && players[i] == winner))
			{
				streakToBeat = playerStreak[i];
				streakChamp = i;
			}

			if(streakFile)
			{
				fprintf(streakFile,"%iC^t%s^t%i",si,playerAuthid[i],playerStreak[i]);
				fputc(streakFile,'^n');
			}
		}
	}

	if(streakFile)
	{
		if(streakToBeat)
		{
			if(streakChamp == -1) fprintf(streakFile,"%s",streakRecord); // no one here beat the champ, reprint old champ
			else // otherwise, give the new guy credit
			{
				fprintf(streakFile,"%iR^t%s^t%i^t%s^t%i",si,playerAuthid[streakChamp],playerStreak[streakChamp],playerName[streakChamp],systime);
				fputc(streakFile,'^n');
			}
		}

		fclose(streakFile);
	}

	// we have a new champion, record their stuff
	if(streakChamp != -1)
	{
		pointsExtraction[0][1] = players[streakChamp]; // record champion
		pointsExtraction[0][2] = playerStreak[streakChamp]; // record new record
		copy(spareName,31,playerName[streakChamp]);
	}

	//
	// NOW GO THROUGH THE FILE
	//

	new file;
	// Statistics path resolved during backend initialization.
	formatex(tempFileName,charsmax(tempFileName),"%s2",sfFile); // our temp file, append 2

	// create file if it does not exist (thanks Min2liz)
	if(!file_exists(sfFile))
	{
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		file = fopen(sfFile,"wt");
		if (!file)
		{
			gg_log("critical","ERROR: Cannot create statistics file: %s", sfFile);
			return;
		}
		fclose(file);
	}

	rename_file(sfFile,tempFileName,1); // copy over current stat file (relative flag)
	if(!file_exists(tempFileName)) return; // rename failed?

	new sfWins[2][6], sfPoints[2][8], set[32], setNum;

	new tempFile = fopen(tempFileName,"rt"), lastSetNum;
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	file = fopen(sfFile,"wt");

	// go through our old copy and rewrite entries
	while(tempFile && file && !feof(tempFile))
	{
		fgets(tempFile,sfLineData,111);
		if(!sfLineData[0]) continue;

		// still have scores to add to
		lastSetNum = setNum;
		if(setNum < playerNum)
		{
			strtok2(sfLineData,sfAuthid,31,sfLineData,111,'^t'); // isolate authid

			// see if we need to change this one
			for(i=0;i<playerNum;i++)
			{
				if(!set[i] && equal(playerAuthid[i],sfAuthid))
				{
					set[i] = 1;
					setNum++;

					strtok2(sfLineData,sfWins[0],5,sfLineData,111,'^t'); // get wins
					strtok2(sfLineData,dummy,1,sfLineData,111,'^t'); // get name
					strtok2(sfLineData,dummy,1,sfLineData,111,'^t'); // get timestamp
					strtok2(sfLineData,sfPoints[0],7,sfLineData,111,'^t'); // get points
					strtok2(sfLineData,sfStreak[0],3,sfLineData,111,'^t'); // get streak

					strtok2(sfLineData,sfWins[1],5,sfLineData,111,'^t'); // get teamplay wins
					strtok2(sfLineData,sfPoints[1],7,sfStreak[1],3,'^t'); // get teamplay points and teamplay streak

					// if we set a new personal streak record, save it
					intStreak = str_to_num(sfStreak[si]);
					pointsExtraction[players[i]][4] = intStreak; // show old record
					if(playerStreak[i] > intStreak) intStreak = playerStreak[i];

					playerTotalPoints[i] = playerPoints[i] + str_to_num(sfPoints[si]); // AUTHID	WINS	NAME	TIMESTAMP	POINTS	STREAK	TPWINS	TPPOINTS	TPSTREAK

					if(si == 0) fprintf(file,"%s^t%i^t%s^t%i^t%i^t%i^t%i^t%i^t%i",sfAuthid,str_to_num(sfWins[0])+playerWins[i],playerName[i],systime,playerTotalPoints[i],intStreak,str_to_num(sfWins[1]),str_to_num(sfPoints[1]),str_to_num(sfStreak[1]));
					else fprintf(file,"%s^t%i^t%s^t%i^t%i^t%i^t%i^t%i^t%i",sfAuthid,str_to_num(sfWins[0]),playerName[i],systime,str_to_num(sfPoints[0]),str_to_num(sfStreak[0]),str_to_num(sfWins[1])+playerWins[i],playerTotalPoints[i],intStreak);

					fputc(file,'^n');

					// so we can reference this for the MOTD
					pointsExtraction[players[i]][0] = str_to_num(sfWins[si])+playerWins[i];
					pointsExtraction[players[i]][1] = playerPoints[i];
					pointsExtraction[players[i]][2] = playerTotalPoints[i];
					pointsExtraction[players[i]][3] = playerStreak[i];
					//pointsExtraction[players[i]][4] = intStreak; // uncomment to show new record

					break;
				}
			}

			// nothing to replace, just copy it over (newline is already included)
			if(lastSetNum == setNum) fprintf(file,"%s^t%s",sfAuthid,sfLineData); // we cut authid earlier
		}
		else fprintf(file,"%s",sfLineData); // nothing to replace, just copy it over (newline is already included)
	}

	for(i=0;i<playerNum;i++)
	{
		// never found an existing entry, make a new one
		if(!set[i] && (playerWins[i] || playerPoints[i]))
		{
			playerTotalPoints[i] = playerPoints[i]; // AUTHID	WINS	NAME	TIMESTAMP	POINTS	STREAK	TPWINS	TPPOINTS	TPSTREAK

			if(si == 0) fprintf(file,"%s^t%i^t%s^t%i^t%i^t%i^t0^t0^t0",playerAuthid[i],playerWins[i],playerName[i],systime,playerTotalPoints[i],playerStreak[i]);
			else fprintf(file,"%s^t0^t%s^t%i^t0^t0^t%i^t%i^t%i",playerAuthid[i],playerName[i],systime,playerWins[i],playerTotalPoints[i],playerStreak[i]);

			fputc(file,'^n');

			// so we can reference this for the MOTD
			pointsExtraction[players[i]][0] = playerWins[i];
			pointsExtraction[players[i]][1] = playerPoints[i];
			pointsExtraction[players[i]][2] = playerTotalPoints[i];
			pointsExtraction[players[i]][3] = playerStreak[i];
			pointsExtraction[players[i]][4] = 0; // show old record
		}
	}

	if(tempFile) fclose(tempFile);
	if(file) fclose(file);

	// remove our copy
	delete_file(tempFileName);

	new teamName[10], key_GAINED_POINTS[18];

	// decide what to use based on split and such
	if(get_pcvar_num(gg_stats_split))
	{
		if(teamplay) key_GAINED_POINTS = "GAINED_POINTS_TP";
		else key_GAINED_POINTS = "GAINED_POINTS_REG";
	}
	else key_GAINED_POINTS = "GAINED_POINTS";

	for(i=0;i<playerNum;i++)
	{
		get_user_team(players[i],teamName,9);

		//if(players[i] == winner || (teamplay && _:cs_get_user_team(players[i]) == winningTeam))
		if(playerWins[i]) log_message("^"%s<%i><%s><%s>^" triggered ^"Won_GunGame^"",playerName[i],get_user_userid(players[i]),playerAuthid[i],teamName);

		if(stats_mode == 2 && playerPoints[i])
		{
			log_message("^"%s<%i><%s><%s>^" triggered ^"GunGame_Points^" amount ^"%i^"",playerName[i],get_user_userid(players[i]),playerAuthid[i],teamName,playerPoints[i]);
			gungame_print(players[i],0,1,"%L",players[i],key_GAINED_POINTS,playerPoints[i],playerTotalPoints[i],pointsExtraction[players[i]][0]);
		}
	}
}


// ============================================================================
// PLAYER STATISTICS ACCESS AND SQL CACHE
// ============================================================================

/**
 * Clear stats struct.
 */
stock stats_clear_struct(struct[statsData],clearAuthid=1)
{
	if(clearAuthid) struct[sdAuthid][0] = 0;
	struct[sdWins][0] = 0;
	struct[sdName][0] = 0;
	struct[sdTimestamp] = 0;
	struct[sdPoints][0] = 0;
	struct[sdStreak][0] = 0;
	struct[sdWins][1] = 0;
	struct[sdPoints][1] = 0;
	struct[sdStreak][1] = 0;
}

// Local statistics only; SQL reads use the asynchronous player prefetch.
/**
 * Retrieve stats data.
 */
stock stats_get_data(authid[],struct[statsData],id=0)
{
	if (id > 0 && gg_yapb_pending[id] && equal(authid,"BOT")) { stats_clear_struct(struct); return 0; }
	if (!sqlInit) { stats_clear_struct(struct); return 0; }
	if (gg_backend == 0) return stats_get_data_file(authid,struct,id);
	return 0;
}

// Invalidate outstanding reads before a cache reset or a synchronous refresh.
/**
 * Advance the player cache generation and clear its loaded identity and state.
 */
stock gg_sql_invalidate_player(id)
{
	if(gg_debug_active(gg_debug_cache,3)) gg_log("cache","[GG-SQL-DEBUG] cache invalidate slot=%i generation=%i",id,gg_sql_load_generation[id]);
	gg_sql_load_generation[id]++;
	gg_sql_load_state[id] = GG_STATS_UNLOADED;
	gg_sql_load_auth[id][0] = 0;
}

// Menu reads must never fall back to synchronous SQL.
/**
 * Use matching cached statistics or request a prefetch without synchronous SQL.
 */
stock gg_sql_menu_cache(id,authid[])
{
	if(gg_sql_load_state[id] == GG_STATS_READY && equal(gg_sql_load_auth[id],authid) && equal(playerStats[id][sdAuthid],authid) && statsPosition[id][0] && statsPosition[id][1]) return 1;
	if(gg_debug_active(gg_debug_cache,3)) gg_log("cache","[GG-SQL-DEBUG] menu cache miss slot=%i state=%i",id,_:gg_sql_load_state[id]);
	gg_sql_prefetch_player(id,authid);
	return 0;
}

/**
 * Queue player statistics and rank retrieval with slot, user ID, identity and generation context.
 */
stock gg_sql_prefetch_player(id,authid[])
{
	if(!sqlInit || gg_backend != 1 || !get_pcvar_num(gg_stats_mode) || tuple == Empty_Handle || db == Empty_Handle) return 0;
	if(!authid[0] || (gg_yapb_pending[id] && equal(authid,"BOT"))) return 0;
	if(!is_user_connected(id))
	{
		if(gg_debug_active(gg_debug_cache,3)) gg_log("cache","[GG-SQL-DEBUG] prefetch deferred slot=%i userid=%i",id,get_user_userid(id));
		return 0;
	}
	if(gg_sql_load_state[id] == GG_STATS_LOADING && equal(gg_sql_load_auth[id],authid)) return 1;
	if(gg_sql_load_state[id] == GG_STATS_READY && equal(gg_sql_load_auth[id],authid) && equal(playerStats[id][sdAuthid],authid) && statsPosition[id][0] && statsPosition[id][1]) return 1;

	gg_sql_invalidate_player(id);
	new escaped[64], statement[2048], payload[36];
	if(gg_sql_quote(escaped,charsmax(escaped),authid) < 0)
	{
		gg_sql_load_state[id] = GG_STATS_FAILED;
		gg_log("error","Could not escape statistics identity for player prefetch");
		return 0;
	}
	payload[0] = id;
	payload[1] = get_user_userid(id);
	payload[2] = gg_sql_load_generation[id];
	copy(payload[3],31,authid);
	copy(gg_sql_load_auth[id],31,authid);
	gg_sql_load_state[id] = GG_STATS_LOADING;
	payload[35] = get_pcvar_num(gg_stats_mode);
	// Preserve the original competition ranking (strictly greater score plus one).
	if(payload[35] == 2)
		formatex(statement,charsmax(statement),"SELECT p.wins,p.name,p.points,p.streak,p.wins_tp,p.points_tp,p.streak_tp,IF(p.points>0 OR p.wins>0,(SELECT COUNT(*)+1 FROM `%s` r WHERE r.serverip=p.serverip AND r.points>p.points AND (r.wins>0 OR r.points>0)),-1),IF(p.points_tp>0 OR p.wins_tp>0,(SELECT COUNT(*)+1 FROM `%s` r WHERE r.serverip=p.serverip AND r.points_tp>p.points_tp AND (r.wins_tp>0 OR r.points_tp>0)),-1) FROM `%s` p WHERE p.authid='%s' AND p.serverip='%s' LIMIT 1;",sqlTable,sqlTable,sqlTable,escaped,serverip);
	else
		formatex(statement,charsmax(statement),"SELECT p.wins,p.name,p.points,p.streak,p.wins_tp,p.points_tp,p.streak_tp,IF(p.wins>0,(SELECT COUNT(*)+1 FROM `%s` r WHERE r.serverip=p.serverip AND r.wins>p.wins),-1),IF(p.wins_tp>0,(SELECT COUNT(*)+1 FROM `%s` r WHERE r.serverip=p.serverip AND r.wins_tp>p.wins_tp),-1) FROM `%s` p WHERE p.authid='%s' AND p.serverip='%s' LIMIT 1;",sqlTable,sqlTable,sqlTable,escaped,serverip);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb11",statement,payload,sizeof payload);
	return 1;
}

/**
 * Process the asynchronous player statistics response using its request context.
 */
public gg_sql_player_callback(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_season_mutation_admit(0, "wip28_03_gg_sql_player_callback");
	if(size != 36)
	{
		return;
	}
	new id = data[0];
	if(gg_debug_active(gg_debug_cache,3)) gg_log("cache","[GG-SQL-DEBUG] prefetch callback slot=%i userid=%i generation=%i state=%i queue=%.3f",id,data[1],data[2],failstate,queuetime);
	if(id < 1 || id > 32) return;
	if(!is_user_connected(id) || get_user_userid(id) != data[1])
	{
		if(gg_debug_active(gg_debug_cache,3)) gg_log("cache","[GG-SQL-DEBUG] prefetch rejected slot=%i reason=connection",id);
		if(gg_sql_load_generation[id] == data[2] && gg_sql_load_state[id] == GG_STATS_LOADING && !is_user_connected(id))
			gg_sql_invalidate_player(id);
		return;
	}
	if(gg_sql_load_generation[id] != data[2] || gg_sql_load_state[id] != GG_STATS_LOADING)
	{
		if(gg_debug_active(gg_debug_cache,3)) gg_log("cache","[GG-SQL-DEBUG] prefetch rejected slot=%i reason=generation_or_state",id);
		return;
	}
	new authid[32];
	get_gg_authid(id,authid,31);
	if(!equal(authid,data[3]) || !equal(authid,gg_sql_load_auth[id]) || !sqlInit || gg_backend != 1 || !get_pcvar_num(gg_stats_mode))
	{
		gg_sql_invalidate_player(id);
		return;
	}
	gg_sql_handle_connection_error(failstate,errnum);
	// Inject only after normal connection, identity and generation validation.
	new fault = get_pcvar_num(gg_debug_handicap_fault);
	if(!failstate && !is_user_bot(id) && gg_handicap_pending[id] && gg_handicap_generation[id] == data[2] && (fault == 1 || fault == 2) && gg_handicap_retry[id] < fault)
	{
		failstate = -99;
		if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap fault injected slot=%i userid=%i generation=%i attempt=%i mode=%i",id,data[1],data[2],gg_handicap_retry[id]+1,fault);
	}
	if(failstate != 0)
	{
		gg_sql_load_state[id] = GG_STATS_FAILED;
		if(gg_handicap_pending[id] && gg_handicap_generation[id] == data[2] && gg_handicap_retry[id] < 1)
		{
			gg_handicap_retry[id]++;
			if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] handicap ranking retry slot=%i attempt=%i",id,gg_handicap_retry[id]);
			gg_sql_prefetch_player(id,authid);
			gg_handicap_generation[id] = gg_sql_load_generation[id];
			if(gg_sql_load_state[id] == GG_STATS_LOADING) return;
		}
		gg_handicap_dispatch(id,1);
		if(failstate == -99) { if(gg_debug_active(gg_debug_handicap,2)) gg_log("handicap","[GG-SQL-DEBUG] simulated ranking failure exhausted slot=%i",id); }
		else gg_log("error","Threaded player statistics load failed (state %i, error #%i): %s",failstate,errnum,error);
		return;
	}
	if(data[35] != get_pcvar_num(gg_stats_mode))
	{
		gg_sql_invalidate_player(id);
		gg_sql_prefetch_player(id,authid);
		return;
	}
	new soloRank = -1, teamRank = -1;
	stats_clear_struct(playerStats[id]);
	copy(playerStats[id][sdAuthid],31,authid);
	if(SQL_NumResults(query))
	{
		playerStats[id][sdWins][0] = SQL_ReadResult(query,0);
		SQL_ReadResult(query,1,playerStats[id][sdName],31);
		playerStats[id][sdPoints][0] = SQL_ReadResult(query,2);
		playerStats[id][sdStreak][0] = SQL_ReadResult(query,3);
		playerStats[id][sdWins][1] = SQL_ReadResult(query,4);
		playerStats[id][sdPoints][1] = SQL_ReadResult(query,5);
		playerStats[id][sdStreak][1] = SQL_ReadResult(query,6);
		soloRank = SQL_ReadResult(query,7);
		teamRank = SQL_ReadResult(query,8);
	}
	gg_sql_load_state[id] = GG_STATS_READY;
	if(gg_debug_active(gg_debug_cache,2)) gg_log("cache","[GG-SQL-DEBUG] cache ready slot=%i generation=%i",id,gg_sql_load_generation[id]);
	if(!statsPosition[id][0]) statsPosition[id][0] = soloRank;
	if(!statsPosition[id][1]) statsPosition[id][1] = teamRank;
	if(gg_debug_active(gg_debug_ranking,2)) gg_log("ranking","[GG-SQL-DEBUG] ranking ready slot=%i solo=%i team=%i mode=%i rows=%i",id,statsPosition[id][0],statsPosition[id][1],data[35],SQL_NumResults(query));
	gg_handicap_dispatch(id,0);
	// Refresh only menus that are still open. Never reopen a dismissed menu.
	new menu, keys;
	for(new viewer=1;viewer<=maxPlayers;viewer++)
	{
		if(!is_user_connected(viewer) || is_user_bot(viewer)) continue;
		get_user_menu(viewer,menu,keys);
		if(viewer == id && menu == level_menu) show_level_menu(viewer);
		else if(menu == scores_menu) show_scores_menu(viewer);
	}
}

// get a player's last used name and wins from save file
/**
 * Retrieve stats data file.
 */
stock stats_get_data_file(authid[],struct[statsData],id=0)
{	
	gg_season_mutation_admit(0, "wip28_03_stats_get_data_file");
	if(!get_pcvar_num(gg_stats_mode))
	{
		stats_clear_struct(struct);
		return 0;
	}	

	// Statistics path resolved during backend initialization.
	if(!file_exists(sfFile))
	{
		stats_clear_struct(struct);
		return 0;
	}	

	if(id > 0)
	{
		if(playerStats[id][sdAuthid][0] && equal(playerStats[id][sdAuthid],authid)) // matching cached identity
		{
			struct = playerStats[id];
			return 1;
		}
		if(statsPosition[id][0] > 0) // check top regular players
		{
			ArrayGetArray(statsArray,ArrayGetCell(statsPointers[0],statsPosition[id][0]-1),playerStats[id]);
			if(equal(playerStats[id][sdAuthid],authid))
			{
				struct = playerStats[id];
				return 1;
			}
		}
		if(statsPosition[id][1] > 0) // check top teamplay players
		{
			ArrayGetArray(statsArray,ArrayGetCell(statsPointers[1],statsPosition[id][1]-1),playerStats[id]);
			if(equal(playerStats[id][sdAuthid],authid))
			{
				struct = playerStats[id];
				return 1;
			}
		}
	}

	stats_clear_struct(struct);

	// now we have to go through the file

	// open 'er up, boys!
	new found, file = fopen(sfFile,"rt");
	if(!file) return 0;

	// go through it
	while(!feof(file))
	{
		fgets(file,sfLineData,111);
		strtok2(sfLineData,sfAuthid,31,dummy,1,'^t'); // isolate authid

		// this is it, stop now because our data is already stored in sfLineData
		if(equal(authid,sfAuthid))
		{
			found = 1;
			break;
		}
	}

	// close 'er up, boys! (hmm....)
	fclose(file);

	copy(struct[sdAuthid],31,authid); // setting authid will cache it if this is playerStats

	// couldn't find
	if(found)
	{
		stats_str_to_struct(sfLineData,struct); // convert line from file to a struct
	}

	if(id > 0) playerStats[id] = struct; // if this is a connected player, save it

	return found;
}


// ============================================================================
// RANKING RETRIEVAL AND SORTING
// ============================================================================

/**
 * Retrieve stats top players.
 */
public stats_get_top_players()
{
	if (!sqlInit) return 0;
	if (gg_backend == 1) return stats_get_top_players_sql();
	if (gg_backend == 0) return stats_get_top_players_file();
	return 0;
}

/**
 * Retrieve stats top players SQL.
 */
stock stats_get_top_players_sql()
{
	if(!ggActive || !sqlInit) return 0;

	lastStatsMode = get_pcvar_num(gg_stats_mode);
	if(!lastStatsMode) return 0;

	// assign stat position to players already in the game
	new i, authid[32], stats_ip = get_pcvar_num(gg_stats_ip);
	for(i=1;i<=maxPlayers;i++)
	{
		if(is_user_connected(i))
		{
			// Wait for deferred YaPB authorization before starting statistics reads.
			if(gg_yapb_pending[i])
			{
				continue;
			}
			get_gg_authid(i,authid,31,stats_ip);
			if(!statsPosition[i][0] || !statsPosition[i][1])
				gg_sql_prefetch_player(i,authid);
		}
	}

	return 1;
}

/**
 * Retrieve stats top players file.
 */
stock stats_get_top_players_file()
{
	if(!ggActive || !sqlInit) return 0;

	lastStatsMode = get_pcvar_num(gg_stats_mode);
	if(!lastStatsMode) return 0;

	// we never made the array
	if(!statsArray)
	{
		// Statistics path resolved during backend initialization.
		if(!file_exists(sfFile)) return 0;

		statsArray = ArrayCreate(statsData,100);
		statsPointers[0] = ArrayCreate(1,100);
		statsPointers[1] = ArrayCreate(1,100);

		new file = fopen(sfFile,"rt");
		if(file)
		{
			new entryNum;

			while(!feof(file))
			{
				fgets(file,sfLineData,111);
				if(!sfLineData[0]) continue;
				stats_str_to_struct(sfLineData,sfStatsStruct);

				// put all of our stats entries, with all of the info and stuff, into our big stats array
				ArrayPushArray(statsArray,sfStatsStruct);

				// and then put just their indexes into our "pointer" cell arrays
				if(sfStatsStruct[sdWins][0] || sfStatsStruct[sdPoints][0])
				{
					ArrayPushCell(statsPointers[0],entryNum);
					statsSize[0]++;
				}
				if(sfStatsStruct[sdWins][1] || sfStatsStruct[sdPoints][1])
				{
					ArrayPushCell(statsPointers[1],entryNum);
					statsSize[1]++;
				}

				entryNum++;
			}
			fclose(file);

			ArraySort(statsPointers[0],"stats_pointer_sort_reg");
			ArraySort(statsPointers[1],"stats_pointer_sort_tp");

			if(statsSize[0] > MAX_STATS_RANK) statsSize[0] = MAX_STATS_RANK;
			if(statsSize[1] > MAX_STATS_RANK) statsSize[1] = MAX_STATS_RANK;
		}
	}

	// if we were able to get anything put together
	if(statsSize[0] || statsSize[1])
	{
		// assign stat position to players already in the game
		new i, authid[32], stats_ip = get_pcvar_num(gg_stats_ip);
		for(i=1;i<=maxPlayers;i++)
		{
			if(is_user_connected(i))
			{
				get_gg_authid(i,authid,31,stats_ip);
				if(!statsPosition[i][0]) stats_get_position(i,authid,0); // these only work if statsSize[si] > 0
				if(!statsPosition[i][1]) stats_get_position(i,authid,1);
			}
		}
	}

	return 1;
}

// seems to be slightly faster without passing in extra data, and this is how we used to do it, so we'll continue to use two functions to sort
/**
 * Sort stats pointer reg.
 */
public stats_pointer_sort_reg(Array:array,item1,item2)
{
	gg_season_mutation_admit(0, "wip28_03_stats_pointer_sort_reg");
	static score[2];

	if(lastStatsMode == 1) // sort by wins
	{
		ArrayGetArray(statsArray,ArrayGetCell(array,item1),sfStatsStruct);
		score[0] = sfStatsStruct[sdWins][0];

		ArrayGetArray(statsArray,ArrayGetCell(array,item2),sfStatsStruct);
		score[1] = sfStatsStruct[sdWins][0];
	}
	else // sort by points
	{
		ArrayGetArray(statsArray,ArrayGetCell(array,item1),sfStatsStruct);
		score[0] = sfStatsStruct[sdPoints][0];

		ArrayGetArray(statsArray,ArrayGetCell(array,item2),sfStatsStruct);
		score[1] = sfStatsStruct[sdPoints][0];
	}

	return score[1] - score[0];
}

// seems to be slightly faster without passing in extra data, and this is how we used to do it, so we'll continue to use two functions to sort
/**
 * Sort stats pointer tp.
 */
public stats_pointer_sort_tp(Array:array,item1,item2)
{
	gg_season_mutation_admit(0, "wip28_03_stats_pointer_sort_tp");
	static score[2];

	if(lastStatsMode == 1) // sort by wins
	{
		ArrayGetArray(statsArray,ArrayGetCell(array,item1),sfStatsStruct);
		score[0] = sfStatsStruct[sdWins][1];

		ArrayGetArray(statsArray,ArrayGetCell(array,item2),sfStatsStruct);
		score[1] = sfStatsStruct[sdWins][1];
	}
	else // sort by points
	{
		ArrayGetArray(statsArray,ArrayGetCell(array,item1),sfStatsStruct);
		score[0] = sfStatsStruct[sdPoints][1];

		ArrayGetArray(statsArray,ArrayGetCell(array,item2),sfStatsStruct);
		score[1] = sfStatsStruct[sdPoints][1];
	}

	return score[1] - score[0];
}

// gather up our players
/*public stats_get_top_players()
{
	if(!ggActive) return 0;

	glStatsMode = get_pcvar_num(gg_stats_mode);
	if(!glStatsMode) return 0;

	// Statistics path resolved during backend initialization.
	if(!file_exists(sfFile)) return 0;

	new buildMe[2], stats_split = get_pcvar_num(gg_stats_split);

	// figure out if we need to build any of the arrays still
	if(!statsArray[0])
	{
		statsArray[0] = ArrayCreate(statsData,100);
		statsSize[0] = 0;
		buildMe[0] = 1;
	}
	if(!statsArray[1] && stats_split)
	{
		statsArray[1] = ArrayCreate(statsData,100);
		statsSize[1] = 0;
		buildMe[1] = 1;
	}

	// if we do have an array or two to build	
	if(buildMe[0] || buildMe[1])
	{
		// storage format:
		// AUTHID	WINS	LAST_USED_NAME	TIMESTAMP	POINTS	STREAK	TPWINS	TPPOINTS	TPSTREAK

		new file = fopen(sfFile,"rt");
		if(file)
		{
			while(!feof(file))
			{
				fgets(file,sfLineData,111);
				if(!sfLineData[0]) continue;
				stats_str_to_struct(sfLineData,sfStatsStruct);

				// if we are working on this array, and we have some wins or points for it
				if(buildMe[0] && (sfStatsStruct[sdWins][0] || sfStatsStruct[sdPoints][0]))
				{
					ArrayPushArray(statsArray[0],sfStatsStruct);
					statsSize[0]++;
				}
				if(buildMe[1] && (sfStatsStruct[sdWins][1] || sfStatsStruct[sdPoints][1]))
				{
					ArrayPushArray(statsArray[1],sfStatsStruct);
					statsSize[1]++;
				}
			}
			fclose(file);

			if(buildMe[0] && statsSize[0] > 1) // if we were working on this array and we have something to sort
			{
				ArraySort(statsArray[0],"stats_custom_compare_regular");
				if(statsSize[0] > 1000) statsSize[0] = 1000; // arbitrarily limit because we have to look through this every time someone connects
			}
			if(buildMe[1] && statsSize[1] > 1)
			{
				ArraySort(statsArray[1],"stats_custom_compare_teamplay");
				if(statsSize[1] > 1000) statsSize[1] = 1000;
			}
		}

		// clear any saved stats positions out of the tempsaves, so no one rejoins with the wrong position
		for(new i=0;i<TEMP_SAVES;i++)
		{
			tempSave[i][34] = 0;
			tempSave[i][35] = 0;
		}
	}

	// if we were able to get anything put together
	if(statsSize[0] || statsSize[1])
	{
		// assign stat position to players already in the game
		new i, authid[32], stats_ip = get_pcvar_num(gg_stats_ip);
		for(i=1;i<=maxPlayers;i++)
		{
			if(is_user_connected(i))
			{
				get_gg_authid(i,authid,31,stats_ip);
				if(!statsPosition[i][0]) stats_get_position(i,authid,0); // these will only do anything if we created the respective array above
				if(!statsPosition[i][1]) stats_get_position(i,authid,1);
			}
		}
	}

	lastStatsMode = glStatsMode;
	statsLastSplit = stats_split;

	return 1;
}*/

// our custom sorting functions
/*public stats_custom_compare_regular(Array:array,item1,item2)
{
	static score[2];

	ArrayGetArray(array,item1,sfStatsStruct);
	if(glStatsMode == 1) score[0] = sfStatsStruct[sdWins][0]; // sort by wins
	else score[0] = sfStatsStruct[sdPoints][0]; // sort by wins

	ArrayGetArray(array,item2,sfStatsStruct);
	if(glStatsMode == 1) score[1] = sfStatsStruct[sdWins][0]; // sort by wins
	else score[1] = sfStatsStruct[sdPoints][0]; // sort by wins

	return score[1] - score[0];
}*/

/*public stats_custom_compare_teamplay(Array:array,item1,item2)
{
	static score[2];

	ArrayGetArray(array,item1,sfStatsStruct);
	if(glStatsMode == 1) score[0] = sfStatsStruct[sdWins][1]; // sort by wins
	else score[0] = sfStatsStruct[sdPoints][1]; // sort by wins

	ArrayGetArray(array,item2,sfStatsStruct);
	if(glStatsMode == 1) score[1] = sfStatsStruct[sdWins][1]; // sort by wins
	else score[1] = sfStatsStruct[sdPoints][1]; // sort by wins

	return score[1] - score[0];
}*/

// Local statistics only; SQL reads use the asynchronous player prefetch.
/**
 * Retrieve stats position.
 */
stats_get_position(id,authid[],si)
{
	if (!sqlInit) return 0;
	if (gg_backend == 0) return stats_get_position_file(id,authid,si);
	return 0;
}

// get a player's overall position
/**
 * Retrieve stats position file.
 */
stock stats_get_position_file(id,authid[],si)
{
	if(statsArray && statsPointers[si] && statsSize[si])
	{
		statsPosition[id][si] = -1; // mark that we've at least attempted to find it

		for(new i=0;i<statsSize[si];i++)
		{
			ArrayGetArray(statsArray,ArrayGetCell(statsPointers[si],i),sfStatsStruct);
			if(equal(authid,sfStatsStruct[sdAuthid]))
			{
				statsPosition[id][si] = i+1;
				return i+1;
			}
		}

		return -1;
	}

	return 0;
}


// ============================================================================
// STATISTICS PRUNING
// ============================================================================

/**
 * Prune stats.
 */
stock stats_prune(max_time=-1)
{
	if (!sqlInit) return 0;
	if (gg_backend == 1) return stats_prune_sql(max_time);
	if (gg_backend == 0) return stats_prune_file(max_time);
	return 0;
}

// prune old entries
/**
 * Prune stats SQL.
 */
stock stats_prune_sql(max_time=-1)
{
	if(!sqlInit) return 0;

	if(max_time == -1) max_time = get_pcvar_num(gg_stats_prune); // -1 = use value from cvar
	if(max_time == 0) return 0; // 0 = no pruning

	// prune old entries
	formatex(mkQuery,255,"DELETE FROM `%s` WHERE timestamp < %i AND serverip='%s';",sqlTable,get_systime() - max_time,serverip);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb24",mkQuery);

	// fix up all of our tables
	formatex(mkQuery,255,"REPAIR TABLE `%s`;",sqlTable);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb23",mkQuery);

	formatex(mkQuery,255,"OPTIMIZE TABLE `%s`;",sqlTable);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb23",mkQuery);

	formatex(mkQuery,255,"REPAIR TABLE `%s`;",sqlStreakTable);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb23",mkQuery);

	formatex(mkQuery,255,"OPTIMIZE TABLE `%s`;",sqlStreakTable);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb23",mkQuery);

	return -1;
}

// prune old entries
/**
 * Prune stats file.
 */
stock stats_prune_file(max_time=-1)
{
	// Statistics path resolved during backend initialization.
	if(!file_exists(sfFile)) return 0;

	if(max_time == -1) max_time = get_pcvar_num(gg_stats_prune); // -1 = use value from cvar
	if(max_time == 0) return 0; // 0 = no pruning

	new tempFileName[257];
	formatex(tempFileName,charsmax(tempFileName),"%s2",sfFile); // our temp file, append 2

	// copy over current stat file
	rename_file(sfFile,tempFileName,1); // relative

	// rename failed?
	if(!file_exists(tempFileName)) return 0;

	new tempFile = fopen(tempFileName,"rt");
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new file = fopen(sfFile,"wt");

	// go through our old copy and rewrite valid entries into the new copy
	new systime = get_systime(), original[112], removed;
	while(tempFile && file && !feof(tempFile))
	{
		fgets(tempFile,sfLineData,111);
		if(!sfLineData[0]) continue;

		// save original
		original = sfLineData;

		// break off authid
		strtok2(sfLineData,dummy,1,sfLineData,111,'^t');

		// break off wins
		strtok2(sfLineData,dummy,1,sfLineData,111,'^t');

		// break off name, and thus get timestamp
		strtok2(sfLineData,dummy,1,sfTimestamp,11,'^t');
		copyc(sfTimestamp,11,sfTimestamp,'^t'); // cut off points

		// not too old, write it to our new file
		if(systime - str_to_num(sfTimestamp) <= max_time)
			fprintf(file,"%s",original); // newline is already included
		else
			removed++;
	}

	if(tempFile) fclose(tempFile);
	if(file) fclose(file);

	// remove our copy
	delete_file(tempFileName);
	return removed;
}

//**********************************************************************
// SQL FUNCTIONS
//**********************************************************************


// Initialize the central AMXX SQL configuration only when needed.

// ============================================================================
// SQL CONFIGURATION, INITIALIZATION AND RECOVERY
// ============================================================================

/**
 * Prepare amxx SQL.
 */
stock gg_prepare_amxx_sql()
{
	if (get_cvar_pointer("amx_sql_host") && get_cvar_pointer("amx_sql_user")
		&& get_cvar_pointer("amx_sql_pass") && get_cvar_pointer("amx_sql_db"))
		return 1;

	new configsDir[128], sqlConfig[160];
	get_configsdir(configsDir, charsmax(configsDir));
	formatex(sqlConfig, charsmax(sqlConfig), "%s/sql.cfg", configsDir);
	if (!file_exists(sqlConfig))
	{
		gg_log("critical","AMXX SQL configuration file missing; statistics initialization failed");
		return 0;
	}

	// Empty required defaults prevent accidental connections with fallback credentials.
	if (!get_cvar_pointer("amx_sql_host")) create_cvar("amx_sql_host", "", FCVAR_PROTECTED);
	if (!get_cvar_pointer("amx_sql_user")) create_cvar("amx_sql_user", "", FCVAR_PROTECTED);
	if (!get_cvar_pointer("amx_sql_pass")) create_cvar("amx_sql_pass", "", FCVAR_PROTECTED);
	if (!get_cvar_pointer("amx_sql_db")) create_cvar("amx_sql_db", "", FCVAR_PROTECTED);
	if (!get_cvar_pointer("amx_sql_type")) create_cvar("amx_sql_type", "mysql", FCVAR_PROTECTED);
	if (!get_cvar_pointer("amx_sql_timeout")) create_cvar("amx_sql_timeout", "60", FCVAR_PROTECTED);
	// sql.cfg may contain this setting; GunGame does not use it.
	if (!get_cvar_pointer("amx_sql_table")) create_cvar("amx_sql_table", "admins", FCVAR_PROTECTED);

	server_cmd("exec ^"%s^"", sqlConfig);
	server_exec();
	gg_log("sql","Central AMXX SQL configuration loaded by GunGame (sql.cfg)");
	return 1;
}

// Resolve the same language preference for web URLs and language-specific text.
/**
 * Retrieve effective language.
 */
stock gg_get_effective_language(id, lang[3])
{
	lang[0] = 0;
	if(get_cvar_num("amx_client_languages") && id >= 1 && id <= maxPlayers && is_user_connected(id))
	{
		get_user_info(id,"lang",lang,2);
		if(strlen(lang) == 2 && lang_exists(lang)) return;
	}
	get_cvar_string("amx_language",lang,2);
	if(strlen(lang) != 2 || !lang_exists(lang)) copy(lang,2,"en");
}

// Read-only session diagnostics; never change stored player identities here.
/**
 * Log SQL charset.
 */
stock gg_sql_log_charset(Handle:result,const source[])
{
	if(!SQL_NumResults(result)) return;
	new client[32], connection[32], results[32];
	SQL_ReadResult(result,0,client,charsmax(client));
	SQL_ReadResult(result,1,connection,charsmax(connection));
	SQL_ReadResult(result,2,results,charsmax(results));
	if(gg_debug_active(gg_debug_sql,2)) gg_log("sql","[GG-SQL-DEBUG] charset source=%s client=%s connection=%s results=%s",source,client,connection,results);
}

// opens the database
/**
 * Initialize SQL.
 */
stock sql_init()
{
	if (gg_backend != 1 || gg_sql_missing) return 0;
	sqlInit = 0;
	remove_task(TASK_SQL_RECONNECT);
	gg_sql_probe_pending = false;
	gg_sql_init_pending = false;
	gg_sql_init_generation++;
	new host[128], user[128], pass[128], dbname[128];
	get_pcvar_string(gg_sql_host,host,127);
	get_pcvar_string(gg_sql_user,user,127);
	get_pcvar_string(gg_sql_pass,pass,127);
	get_pcvar_string(gg_sql_db,dbname,127);


	// free old stuff if reconnecting
	if(db != Empty_Handle) SQL_FreeHandleAndClear(db);
	if(tuple != Empty_Handle) SQL_FreeHandleAndClear(tuple);

	// Use the central AMXX SQL settings only when all custom fields are empty.
	new bool:useAmxxSql = !host[0] && !user[0] && !pass[0] && !dbname[0];
	if (useAmxxSql)
	{
		if (!gg_prepare_amxx_sql()) return 0;
		new hostCvar = get_cvar_pointer("amx_sql_host");
		new userCvar = get_cvar_pointer("amx_sql_user");
		new passCvar = get_cvar_pointer("amx_sql_pass");
		new dbCvar = get_cvar_pointer("amx_sql_db");
		if (!hostCvar || !userCvar || !passCvar || !dbCvar)
		{
			gg_log("critical","AMXX SQL configuration unavailable; statistics initialization failed");
			return 0;
		}
		get_pcvar_string(hostCvar,host,charsmax(host));
		get_pcvar_string(userCvar,user,charsmax(user));
		get_pcvar_string(passCvar,pass,charsmax(pass));
		get_pcvar_string(dbCvar,dbname,charsmax(dbname));
		gg_log("sql","SQL configuration: AMX Mod X (sql.cfg)");
	}
	else
	{
		gg_log("sql","SQL configuration: Custom GunGame configuration");
	}

	// Do not mix connection settings or fall back to another backend.
	if (!host[0] || !user[0] || !dbname[0])
	{
		gg_log("critical","Incomplete SQL configuration: host, user and database are required");
		return 0;
	}

	// GunGame uses MySQL-specific queries, regardless of amx_sql_type.
	if (!SQL_SetAffinity("mysql"))
	{
		gg_log("critical","MySQL driver unavailable; statistics initialization failed");
		return 0;
	}

	new timeout = 0;
	if (useAmxxSql)
	{
		new timeoutCvar = get_cvar_pointer("amx_sql_timeout");
		if (timeoutCvar) timeout = get_pcvar_num(timeoutCvar);
		if (timeout <= 0) timeout = 60;
	}
	tuple = SQL_MakeDbTuple(host,user,pass,dbname,timeout);

	if(tuple == Empty_Handle)
	{
		gg_log("critical","Could not create database tuple");
		return 0;
	}

	// Configure the tuple before opening either synchronous or threaded connections.
	if(!SQL_SetCharset(tuple,"utf8mb4"))
	{
		gg_log("critical","[GG-SQL-DEBUG] charset tuple setup failed; SQL initialization aborted");
		SQL_FreeHandleAndClear(tuple);
		return 0;
	}
	if(gg_debug_active(gg_debug_sql,2)) gg_log("sql","[GG-SQL-DEBUG] charset tuple configured=utf8mb4");

	get_pcvar_string(gg_sql_table,sqlTable,127);
	get_pcvar_string(gg_sql_combat_table,sqlCombatTable,127);
	get_pcvar_string(gg_sql_rating_events_table,sqlRatingEventsTable,64);
	get_pcvar_string(gg_sql_streak_table,sqlStreakTable,127);
	get_pcvar_string(gg_sql_winmotd_table,sqlPlayersTable,127);
	if(!gg_rating_table_valid()) { gg_log("critical","Invalid rating events table name"); SQL_FreeHandleAndClear(tuple); return 0; }
	for(new i=0;i<7;i++)
	{
		get_pcvar_string(gg_extended_table_cvar[i],gg_extended_table[i],64);
		if(!gg_extended_table_valid(i))
		{
			gg_log("critical","Invalid or conflicting extended SQL table name: %s",gg_extended_table[i]);
			SQL_FreeHandleAndClear(tuple);
			return 0;
		}
	}
	if(!gg_combat_table_valid())
	{
		gg_log("critical", "Invalid or conflicting gg_sql_combat_table; SQL initialization aborted");
		SQL_FreeHandleAndClear(tuple);
		return 0;
	}
	gg_sql_reconnect_task();
	return 1;
}

// Schedule recovery only for transport failures, never for ordinary SQL errors.
/**
 * Handle sql handle connection error processing.
 */
stock gg_sql_handle_connection_error(failstate,errnum)
{
	if(failstate == TQUERY_CONNECT_FAILED || (failstate != 0 && (errnum == 2006 || errnum == 2013 || errnum == 2055)))
		gg_sql_schedule_reconnect();
}

/**
 * Schedule SQL reconnect.
 */
stock gg_sql_schedule_reconnect()
{
	if(gg_backend != 1 || gg_sql_missing || tuple == Empty_Handle) return;
	if(!gg_sql_probe_pending && !gg_sql_init_pending && !task_exists(TASK_SQL_RECONNECT))
		set_task_ex(15.0,"gg_sql_reconnect_task",TASK_SQL_RECONNECT);
}

/**
 * Handle sql reconnect task processing.
 */
public gg_sql_reconnect_task()
{
	// Clear the one-shot task before any branch schedules another attempt.
	remove_task(TASK_SQL_RECONNECT);
	if(gg_backend != 1 || tuple == Empty_Handle || gg_sql_probe_pending || gg_sql_init_pending) return;
	if(gg_sql_save_pending) { gg_sql_schedule_reconnect(); return; }
	new payload[1];
	payload[0] = gg_sql_init_generation;
	gg_sql_probe_pending = true;
	gg_health_probe_total++;
	if(!gg_health_recovery_start) gg_health_recovery_start=get_systime();
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb12","SELECT 1",payload,sizeof payload);
}

/**
 * Process the asynchronous sql probe response.
 */
public gg_sql_probe_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(size != 1 || data[0] != gg_sql_init_generation || gg_backend != 1 || tuple == Empty_Handle) return;
	gg_sql_probe_pending = false;
	if(failstate)
	{
		gg_log("error","[GG-SQL-DEBUG] reconnect probe failed state=%i error=%i: %s",failstate,errnum,error);
		gg_sql_schedule_reconnect();
		return;
	}
	gg_health_probe_ok_total++;
	if(gg_health_recovery_start)
	{
		gg_health_recovery_ms=(get_systime()-gg_health_recovery_start)*1000;
		gg_health_recovery_start=0;
	}
	if(gg_sql_save_pending) { gg_sql_schedule_reconnect(); return; }
	if(sqlInit)
	{
		// Threaded queries use independent connections; retain the quote handle.
		new authid[32];
		for(new id=1;id<=maxPlayers;id++)
		{
			if(!is_user_connected(id) || gg_yapb_pending[id] || gg_handicap_pending[id] || gg_sql_load_state[id] != GG_STATS_FAILED) continue;
			get_gg_authid(id,authid,charsmax(authid));
			gg_sql_prefetch_player(id,authid);
		}
		gg_log("sql","[GG-SQL-DEBUG] reconnect probe successful; failed caches refreshed");
		return;
	}
	// Retain the charset-aware quote handle; the worker probe reduces but does not eliminate blocking risk.
	if(gg_debug_active(gg_debug_sql,2)) gg_log("sql","[GG-SQL-DEBUG] reconnect probe successful; initializing SQL backend");
	new sqlErrorCode, sqlError[1024];
	if(db == Empty_Handle) db = SQL_Connect(tuple,sqlErrorCode,sqlError,charsmax(sqlError));
	if(db == Empty_Handle)
	{
		gg_log("critical","Could not connect to database. Error #%i",sqlErrorCode);
		gg_sql_schedule_reconnect();
		return;
	}
	if(!SQL_SetCharset(db,"utf8mb4"))
	{
		SQL_FreeHandleAndClear(db);
		gg_sql_schedule_reconnect();
		return;
	}
	gg_sql_init_pending = true;
	gg_sql_init_submit(0);
}

// Serialize initialization queries; readiness is published only after the final DDL.
/**
 * Initialize SQL submit.
 */
stock bool:gg_extended_table_valid(index)
{
	new name[65]; copy(name,charsmax(name),gg_extended_table[index]);
	if(!name[0] || equali(name,sqlTable) || equali(name,sqlCombatTable) || equali(name,sqlRatingEventsTable) || equali(name,sqlStreakTable) || equali(name,sqlPlayersTable)) return false;
	for(new i=0;i<index;i++) if(equali(name,gg_extended_table[i])) return false;
	for(new i=0;name[i];i++)
	{
		new ch=name[i];
		if(!((ch>='a' && ch<='z') || (ch>='A' && ch<='Z') || (ch>='0' && ch<='9') || ch=='_')) return false;
	}
	return true;
}

stock gg_sql_init_submit(stage)
{
	new payload[2], len;
	static super_long_query[8192];
	payload[0] = gg_sql_init_generation;
	payload[1] = stage;
	switch(stage)
	{
		case 0: copy(super_long_query,charsmax(super_long_query),"SELECT @@character_set_client,@@character_set_connection,@@character_set_results");
		case 1:
		{
			len = formatex(super_long_query,1023,"CREATE TABLE IF NOT EXISTS `%s`(`authid` VARCHAR(31) NOT NULL,`wins` SMALLINT(6) default '0',`name` VARCHAR(31) NOT NULL,`timestamp` INT(10) UNSIGNED default '0',`points` MEDIUMINT(9) default '0',`streak` SMALLINT(6) default '0',`wins_tp` SMALLINT(6) default '0',`points_tp` MEDIUMINT(9) default '0',",sqlTable);
			formatex(super_long_query[len],1023-len,"`streak_tp` SMALLINT(6) default '0',`serverip` VARCHAR(63) NOT NULL,PRIMARY KEY(`authid`,`serverip`),INDEX(`wins`),INDEX(`points`),INDEX(`wins_tp`), INDEX(`points_tp`));");
		}
		case 2: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s`(`type` ENUM('0C','0R','1C','1R') default NULL,`authid` VARCHAR(31) NOT NULL,`streak` SMALLINT(6) default '0',`name` VARCHAR(31) NOT NULL,`timestamp` INT(10) UNSIGNED default '0',`serverip` VARCHAR(63) NOT NULL,INDEX(`authid`,`serverip`),INDEX(`type`));",sqlStreakTable);
		case 3:
		{
			len = formatex(super_long_query,1023,"CREATE TABLE IF NOT EXISTS `%s`(`id` tinyint(4) NOT NULL default '0',`authid` varchar(31) NOT NULL,`name` varchar(31) NOT NULL,`team` tinyint(4) default '0',`level` tinyint(4) default '0',`weapon` varchar(23) NOT NULL,`flags` tinyint(4) default '0',`wins` smallint(6) default '0',`points` mediumint(9) default '0',`new_points` mediumint(9) default '0',`record_streak` smallint(6) default '0',",sqlPlayersTable);
			formatex(super_long_query[len],1023-len,"`current_streak` smallint(6) default '0',`stats_position` smallint(6) unsigned default '0',`teamtime_winning` smallint(6) unsigned default '0',`teamtime_losing` smallint(6) unsigned default '0',`timestamp` int(10) unsigned default '0',`serverip` varchar(63) NOT NULL,`match_id` varchar(47) NOT NULL DEFAULT '', PRIMARY KEY(`serverip`,`timestamp`,`id`),KEY `idx_match` (`serverip`,`match_id`));");
		}
		case 4:
		{
			len = formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (authid VARCHAR(31) NOT NULL,serverip VARCHAR(63) NOT NULL,",sqlCombatTable);
			for(new i=0;i<sizeof gg_combat_fields;i++) len += formatex(super_long_query[len],charsmax(super_long_query)-len,"%s BIGINT UNSIGNED NOT NULL DEFAULT 0,",gg_combat_columns[i]);
			formatex(super_long_query[len],charsmax(super_long_query)-len,"kd_ratio DECIMAL(20,6) NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip)) ENGINE=InnoDB");
		}
		case 5: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (serverip VARCHAR(63) NOT NULL,session_id VARCHAR(47) NOT NULL,seq INT UNSIGNED NOT NULL,event_time INT UNSIGNED NOT NULL,killer VARCHAR(31) NOT NULL,victim VARCHAR(31) NOT NULL,kill_weapon VARCHAR(23) NOT NULL,victim_weapon INT NOT NULL,killer_level INT NOT NULL,victim_level INT NOT NULL,killer_goal INT NOT NULL,victim_goal INT NOT NULL,killer_progress INT NOT NULL,victim_progress INT NOT NULL,killer_bot TINYINT NOT NULL,victim_bot TINYINT NOT NULL,teamkill TINYINT NOT NULL,allowed TINYINT NOT NULL,teamplay TINYINT NOT NULL,deathmatch TINYINT NOT NULL,map_name VARCHAR(63) NOT NULL,killer_health INT NOT NULL,victim_health INT NOT NULL,killer_armor INT NOT NULL,victim_armor INT NOT NULL,PRIMARY KEY(serverip,session_id,seq)) ENGINE=InnoDB",sqlRatingEventsTable);
		case 6: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (authid VARCHAR(31) NOT NULL,serverip VARCHAR(63) NOT NULL,skill DOUBLE DEFAULT NULL,skill_highest DOUBLE DEFAULT NULL,skill_lowest DOUBLE DEFAULT NULL,skill_gained DOUBLE DEFAULT NULL,skill_lost DOUBLE DEFAULT NULL,skill_uncertainty DOUBLE DEFAULT NULL,skill_volatility DOUBLE DEFAULT NULL,rated_kills BIGINT UNSIGNED NOT NULL DEFAULT 0,rated_deaths BIGINT UNSIGNED NOT NULL DEFAULT 0,skill_updated BIGINT UNSIGNED NOT NULL DEFAULT 0,model_version VARCHAR(32) DEFAULT NULL,skill_revision BIGINT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[0]);
		case 7: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (authid VARCHAR(31) NOT NULL,serverip VARCHAR(63) NOT NULL,history_date DATE NOT NULL,skill_start DOUBLE DEFAULT NULL,skill_end DOUBLE DEFAULT NULL,skill_highest DOUBLE DEFAULT NULL,skill_lowest DOUBLE DEFAULT NULL,rated_kills BIGINT UNSIGNED NOT NULL DEFAULT 0,rated_deaths BIGINT UNSIGNED NOT NULL DEFAULT 0,play_time BIGINT UNSIGNED NOT NULL DEFAULT 0,skill_revision BIGINT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip,history_date)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[1]);
		case 8: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (authid VARCHAR(31) NOT NULL,serverip VARCHAR(63) NOT NULL,weapon_id SMALLINT UNSIGNED NOT NULL,kills BIGINT UNSIGNED NOT NULL DEFAULT 0,deaths BIGINT UNSIGNED NOT NULL DEFAULT 0,killed_by BIGINT UNSIGNED NOT NULL DEFAULT 0,headshots BIGINT UNSIGNED NOT NULL DEFAULT 0,shots BIGINT UNSIGNED NOT NULL DEFAULT 0,hits BIGINT UNSIGNED NOT NULL DEFAULT 0,damage_dealt BIGINT UNSIGNED NOT NULL DEFAULT 0,damage_taken BIGINT UNSIGNED NOT NULL DEFAULT 0,time_used BIGINT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip,weapon_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[2]);
		case 9: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (serverip VARCHAR(63) NOT NULL,weapon_id SMALLINT UNSIGNED NOT NULL,rating_initial DOUBLE DEFAULT NULL,rating_current DOUBLE DEFAULT NULL,rating_highest DOUBLE DEFAULT NULL,rating_lowest DOUBLE DEFAULT NULL,uncertainty DOUBLE DEFAULT NULL,rated_events BIGINT UNSIGNED NOT NULL DEFAULT 0,last_update BIGINT UNSIGNED NOT NULL DEFAULT 0,model_version VARCHAR(32) DEFAULT NULL,PRIMARY KEY(serverip,weapon_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[3]);
		case 10: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (serverip VARCHAR(63) NOT NULL,weapon_id SMALLINT UNSIGNED NOT NULL,opponent_weapon_id SMALLINT UNSIGNED NOT NULL,wins BIGINT UNSIGNED NOT NULL DEFAULT 0,losses BIGINT UNSIGNED NOT NULL DEFAULT 0,rated_events BIGINT UNSIGNED NOT NULL DEFAULT 0,expected_wins DOUBLE NOT NULL DEFAULT 0,PRIMARY KEY(serverip,weapon_id,opponent_weapon_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[4]);
		case 11: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (authid VARCHAR(31) NOT NULL,serverip VARCHAR(63) NOT NULL,weapon_id SMALLINT UNSIGNED NOT NULL,level SMALLINT UNSIGNED NOT NULL,required_progress INT UNSIGNED NOT NULL,weapon_order_id VARCHAR(64) NOT NULL,ruleset_id VARCHAR(64) NOT NULL,achieved_progress BIGINT UNSIGNED NOT NULL DEFAULT 0,level_attempts BIGINT UNSIGNED NOT NULL DEFAULT 0,level_completions BIGINT UNSIGNED NOT NULL DEFAULT 0,level_kills BIGINT UNSIGNED NOT NULL DEFAULT 0,level_deaths BIGINT UNSIGNED NOT NULL DEFAULT 0,level_time BIGINT UNSIGNED NOT NULL DEFAULT 0,levels_stolen BIGINT UNSIGNED NOT NULL DEFAULT 0,levels_lost BIGINT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip,weapon_id,level,required_progress,weapon_order_id,ruleset_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[5]);
		case 12: formatex(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `%s` (authid VARCHAR(31) NOT NULL,serverip VARCHAR(63) NOT NULL,first_seen BIGINT UNSIGNED NOT NULL DEFAULT 0,last_seen BIGINT UNSIGNED NOT NULL DEFAULT 0,connections BIGINT UNSIGNED NOT NULL DEFAULT 0,online_time BIGINT UNSIGNED NOT NULL DEFAULT 0,play_time BIGINT UNSIGNED NOT NULL DEFAULT 0,spectator_time BIGINT UNSIGNED NOT NULL DEFAULT 0,matches_played BIGINT UNSIGNED NOT NULL DEFAULT 0,matches_completed BIGINT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4",gg_extended_table[6]);
		case 13: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `headshots` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 14: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `shots_fired` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 15: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `hits` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 16: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `damage_dealt` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 17: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `damage_taken` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 18: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `teamkills_allowed` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 19: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `teamkills_penalized` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 20: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `human_kills` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 21: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `human_deaths` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 22: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `bot_kills` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 23: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `bot_deaths` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 24: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `killer_skill_before` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 25: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `victim_skill_before` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 26: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `killer_weapon_rating` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 27: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `victim_weapon_rating` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 28: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `skill_delta` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 29: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `expected_result` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 30: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `k_factor` DOUBLE DEFAULT NULL",sqlRatingEventsTable);
		case 31: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `model_version` VARCHAR(32) DEFAULT NULL",sqlRatingEventsTable);
		case 32: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `ruleset_id` VARCHAR(64) DEFAULT NULL",sqlRatingEventsTable);
		case 33: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD INDEX gg_event_time (event_time)",sqlRatingEventsTable);
		case 34: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `shots_hit` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 35: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `shots_measured` BIGINT UNSIGNED NOT NULL DEFAULT 0",sqlCombatTable);
		case 36: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `shots_hit` BIGINT UNSIGNED NOT NULL DEFAULT 0",gg_extended_table[2]);
		case 37: formatex(super_long_query,charsmax(super_long_query),"ALTER TABLE `%s` ADD COLUMN `shots_measured` BIGINT UNSIGNED NOT NULL DEFAULT 0",gg_extended_table[2]);
		case 38: copy(super_long_query,charsmax(super_long_query),
			"CREATE TABLE IF NOT EXISTS `gg_match_history` (id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,serverip VARCHAR(63) NOT NULL,match_id VARCHAR(47) NOT NULL,iteration SMALLINT UNSIGNED NOT NULL,played_map VARCHAR(63) NOT NULL,mode TINYINT UNSIGNED NOT NULL,end_reason VARCHAR(24) NOT NULL,winner_authid VARCHAR(31) NOT NULL,loser_authid VARCHAR(31) NOT NULL DEFAULT '',winning_team TINYINT UNSIGNED NOT NULL DEFAULT 0,duration_seconds INT NOT NULL DEFAULT -1,ended_at INT UNSIGNED NOT NULL,PRIMARY KEY(id),UNIQUE KEY uq_match(serverip,match_id),KEY idx_server_end(serverip,ended_at)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 39: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_health_live` ( `serverip` varchar(64) NOT NULL, `updated_at` int unsigned NOT NULL, `pending` int unsigned NOT NULL DEFAULT 0, `total_success` bigint unsigned NOT NULL DEFAULT 0, `total_failed` bigint unsigned NOT NULL DEFAULT 0, `max_callback_ms` double NOT NULL DEFAULT 0, PRIMARY KEY (`serverip`) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 40: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_health_history` ( `id` bigint unsigned NOT NULL AUTO_INCREMENT, `serverip` varchar(64) NOT NULL, `recorded_at` int unsigned NOT NULL, `successes` int unsigned NOT NULL DEFAULT 0, `failures` int unsigned NOT NULL DEFAULT 0, `avg_callback_ms` double NOT NULL DEFAULT 0, `max_callback_ms` double NOT NULL DEFAULT 0, `pending` int unsigned NOT NULL DEFAULT 0, PRIMARY KEY (`id`), UNIQUE KEY `health_snapshot_unique` (`serverip`,`recorded_at`), KEY `server_time` (`serverip`,`recorded_at`), `pending_peak` int unsigned NOT NULL DEFAULT 0, `p95_callback_ms` int unsigned NOT NULL DEFAULT 0, `p99_callback_ms` int unsigned NOT NULL DEFAULT 0, `players` int unsigned NOT NULL DEFAULT 0, `humans` int unsigned NOT NULL DEFAULT 0, `bots` int unsigned NOT NULL DEFAULT 0, `map_name` varchar(64) NOT NULL DEFAULT '', `uptime_sec` int unsigned NOT NULL DEFAULT 0, `retries` int unsigned NOT NULL DEFAULT 0, `recovery_probes` int unsigned NOT NULL DEFAULT 0, `recovery_ok` int unsigned NOT NULL DEFAULT 0, `recovery_last_ms` int unsigned NOT NULL DEFAULT 0, `journal_pending` int unsigned NOT NULL DEFAULT 0, `journal_peak` int unsigned NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 41: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_health_routines` ( `id` bigint unsigned NOT NULL AUTO_INCREMENT, `serverip` varchar(64) NOT NULL, `recorded_at` int unsigned NOT NULL, `routine` varchar(32) NOT NULL, `calls` int unsigned NOT NULL DEFAULT 0, `failures` int unsigned NOT NULL DEFAULT 0, `avg_callback_ms` double NOT NULL DEFAULT 0, `max_callback_ms` double NOT NULL DEFAULT 0, PRIMARY KEY (`id`), UNIQUE KEY `health_routine_unique` (`serverip`,`routine`,`recorded_at`), KEY `server_routine_time` (`serverip`,`routine`,`recorded_at`), KEY `server_time` (`serverip`,`recorded_at`) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 42: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_health_events` ( `id` bigint unsigned NOT NULL AUTO_INCREMENT, `serverip` varchar(64) NOT NULL, `recorded_at` int unsigned NOT NULL, `category` varchar(32) NOT NULL, `detail` varchar(128) NOT NULL, PRIMARY KEY (`id`), UNIQUE KEY `health_event_unique` (`serverip`,`recorded_at`,`category`,`detail`), KEY `server_time` (`serverip`,`recorded_at`) ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 43: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_stats_seasons` (serverip VARCHAR(63) NOT NULL,season CHAR(7) NOT NULL,started_at INT UNSIGNED NOT NULL DEFAULT 0,closed_at INT UNSIGNED NOT NULL DEFAULT 0,reset_requested TINYINT UNSIGNED NOT NULL DEFAULT 0,file_confirmed TINYINT UNSIGNED NOT NULL DEFAULT 0,sql_confirmed TINYINT UNSIGNED NOT NULL DEFAULT 0,status VARCHAR(16) NOT NULL DEFAULT 'open',PRIMARY KEY(serverip,season)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 44: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_stats_season_players` (serverip VARCHAR(63) NOT NULL,season CHAR(7) NOT NULL,authid VARCHAR(31) NOT NULL,player_name VARCHAR(31) NOT NULL DEFAULT '',wins BIGINT NOT NULL DEFAULT 0,points BIGINT NOT NULL DEFAULT 0,wins_tp BIGINT NOT NULL DEFAULT 0,points_tp BIGINT NOT NULL DEFAULT 0,kills BIGINT NOT NULL DEFAULT 0,deaths BIGINT NOT NULL DEFAULT 0,assists BIGINT NOT NULL DEFAULT 0,headshots BIGINT NOT NULL DEFAULT 0,play_time BIGINT NOT NULL DEFAULT 0,skill DOUBLE DEFAULT NULL,rating DOUBLE DEFAULT NULL,PRIMARY KEY(serverip,season,authid),KEY idx_month_wins(serverip,season,wins)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 45: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_stats_season_awards` (serverip VARCHAR(63) NOT NULL,season CHAR(7) NOT NULL,match_id VARCHAR(47) NOT NULL,authid VARCHAR(31) NOT NULL,player_name VARCHAR(31) NOT NULL DEFAULT '',wins INT NOT NULL DEFAULT 0,points INT NOT NULL DEFAULT 0,kills INT NOT NULL DEFAULT 0,deaths INT NOT NULL DEFAULT 0,headshots INT NOT NULL DEFAULT 0,play_time INT NOT NULL DEFAULT 0,skill DOUBLE DEFAULT NULL,rating DOUBLE DEFAULT NULL,assists INT NOT NULL DEFAULT 0,recorded_at INT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(serverip,match_id,authid),KEY idx_month_player(serverip,season,authid)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 46: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_players` (authid VARCHAR(64) NOT NULL,serverip VARCHAR(63) NOT NULL,game VARCHAR(16) NOT NULL,name VARCHAR(128) NOT NULL,is_bot TINYINT UNSIGNED DEFAULT NULL,country_code CHAR(2) DEFAULT NULL,first_seen BIGINT UNSIGNED NOT NULL,last_seen BIGINT UNSIGNED NOT NULL,last_name_change BIGINT UNSIGNED NOT NULL DEFAULT 0,name_seen BIGINT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(authid,serverip,game)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 47: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_player_names` (authid VARCHAR(64) NOT NULL,serverip VARCHAR(63) NOT NULL,game VARCHAR(16) NOT NULL,name VARCHAR(128) COLLATE utf8mb4_bin NOT NULL,first_seen BIGINT UNSIGNED NOT NULL,last_seen BIGINT UNSIGNED NOT NULL,PRIMARY KEY(authid,serverip,game,name)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 48: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_player_countries` (authid VARCHAR(64) NOT NULL,serverip VARCHAR(63) NOT NULL,game VARCHAR(16) NOT NULL,country_code CHAR(2) NOT NULL,first_seen BIGINT UNSIGNED NOT NULL,last_seen BIGINT UNSIGNED NOT NULL,PRIMARY KEY(authid,serverip,game,country_code)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 49: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_player_sessions` (serverip VARCHAR(63) NOT NULL,game VARCHAR(16) NOT NULL,session_id VARCHAR(64) NOT NULL,authid VARCHAR(64) NOT NULL,name VARCHAR(128) NOT NULL,is_bot TINYINT UNSIGNED NOT NULL,country_code CHAR(2) DEFAULT NULL,connected_at BIGINT UNSIGNED NOT NULL,disconnected_at BIGINT UNSIGNED DEFAULT NULL,session_revision INT UNSIGNED NOT NULL DEFAULT 0,PRIMARY KEY(serverip,game,session_id),KEY idx_identity(authid,serverip,game)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 50: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS `gg_health_engine` (serverip VARCHAR(64) NOT NULL,recorded_at INT UNSIGNED NOT NULL,interval_sec INT UNSIGNED NOT NULL,map_uptime_sec INT UNSIGNED NOT NULL,frames INT UNSIGNED NOT NULL,fps_avg DOUBLE DEFAULT NULL,fps_min DOUBLE DEFAULT NULL,fps_max_measured DOUBLE DEFAULT NULL,frame_avg_ms DOUBLE DEFAULT NULL,frame_min_ms DOUBLE DEFAULT NULL,frame_max_ms DOUBLE DEFAULT NULL,frame_p50_ms DOUBLE DEFAULT NULL,frame_p95_ms DOUBLE DEFAULT NULL,frame_p99_ms DOUBLE DEFAULT NULL,frame_spikes INT UNSIGNED NOT NULL,sys_ticrate DOUBLE DEFAULT NULL,fps_max_cvar DOUBLE DEFAULT NULL,players INT UNSIGNED NOT NULL,bots INT UNSIGNED NOT NULL,spectators INT UNSIGNED NOT NULL,slots_max INT UNSIGNED NOT NULL,slots_used INT UNSIGNED NOT NULL,slots_free INT UNSIGNED NOT NULL,moving_samples INT UNSIGNED NOT NULL,movement_samples INT UNSIGNED NOT NULL,shots INT UNSIGNED DEFAULT NULL,hits INT UNSIGNED DEFAULT NULL,damage INT UNSIGNED DEFAULT NULL,kills INT UNSIGNED DEFAULT NULL,deaths INT UNSIGNED DEFAULT NULL,headshots INT UNSIGNED DEFAULT NULL,knife_kills INT UNSIGNED DEFAULT NULL,spawns INT UNSIGNED NOT NULL,level_ups INT UNSIGNED NOT NULL,level_downs INT UNSIGNED NOT NULL,cpu_pct DOUBLE DEFAULT NULL,network_in_kibps DOUBLE DEFAULT NULL,network_out_kibps DOUBLE DEFAULT NULL,ping_avg_ms DOUBLE DEFAULT NULL,ping_min_ms INT UNSIGNED DEFAULT NULL,ping_max_ms INT UNSIGNED DEFAULT NULL,loss_avg_pct DOUBLE DEFAULT NULL,loss_max_pct INT UNSIGNED DEFAULT NULL,ping_samples INT UNSIGNED DEFAULT NULL,entities_current INT UNSIGNED DEFAULT NULL,entities_avg DOUBLE DEFAULT NULL,entities_min INT UNSIGNED DEFAULT NULL,entities_peak INT UNSIGNED DEFAULT NULL,entities_limit INT UNSIGNED DEFAULT NULL,entities_usage_pct DOUBLE DEFAULT NULL,ping_p50_ms INT UNSIGNED DEFAULT NULL,ping_p95_ms INT UNSIGNED DEFAULT NULL,ping_p99_ms INT UNSIGNED DEFAULT NULL,ping_samples_players INT UNSIGNED DEFAULT NULL,loss_players INT UNSIGNED DEFAULT NULL,entities_grenades INT UNSIGNED DEFAULT NULL,entities_weapons INT UNSIGNED DEFAULT NULL,cpu_avg_pct DOUBLE DEFAULT NULL,cpu_min_pct DOUBLE DEFAULT NULL,cpu_max_pct DOUBLE DEFAULT NULL,cpu_samples INT UNSIGNED DEFAULT NULL,network_in_avg_kibps DOUBLE DEFAULT NULL,network_in_max_kibps DOUBLE DEFAULT NULL,network_out_avg_kibps DOUBLE DEFAULT NULL,network_out_max_kibps DOUBLE DEFAULT NULL,network_in_est_kib DOUBLE DEFAULT NULL,network_out_est_kib DOUBLE DEFAULT NULL,network_samples INT UNSIGNED DEFAULT NULL,network_covered_sec INT UNSIGNED DEFAULT NULL,engine_uptime_min INT UNSIGNED DEFAULT NULL,engine_fps DOUBLE DEFAULT NULL,PRIMARY KEY(serverip,recorded_at)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
		case 51: copy(super_long_query,charsmax(super_long_query),"CREATE TABLE IF NOT EXISTS gg_stats_receipts ( checkpoint_id CHAR(40) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, payload_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, recorded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (checkpoint_id) ) ENGINE=InnoDB;");
		case 52, 54: copy(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_NAME='gg_combat_checkpoint_v1' AND ROUTINE_TYPE='PROCEDURE'");
		case 53:
		{
			super_long_query[0]=0;
			add(super_long_query,charsmax(super_long_query),"CREATE PROCEDURE gg_combat_checkpoint_v1( IN p_id CHAR(40), IN p_table VARCHAR(64), IN p_auth VARBINARY(31), IN p_server VARBINARY(63), IN p_kills BIGINT UNSIGNED, IN p_deaths BIGINT UNSIGNED, IN p_suicides BIGINT UNSIGNED, IN p_teamkills BIGINT UNSIGNED, IN p_knife_kills BIGINT UNSIGNED, IN p_grenade_kills BIGINT UNSIGNED, IN p_levels_stolen BIGINT UNSIGNED, IN p_levels_lost BIGINT UNSIGNED, IN p");
			add(super_long_query,charsmax(super_long_query),"_best_kill_streak BIGINT UNSIGNED, IN p_worst_death_streak BIGINT UNSIGNED, IN p_teamkills_allowed BIGINT UNSIGNED, IN p_teamkills_penalized BIGINT UNSIGNED, IN p_human_kills BIGINT UNSIGNED, IN p_human_deaths BIGINT UNSIGNED, IN p_bot_kills BIGINT UNSIGNED, IN p_bot_deaths BIGINT UNSIGNED, IN p_headshots BIGINT UNSIGNED, IN p_hits BIGINT UNSIGNED, IN p_damage_dealt BIGINT UNSIGNED, IN p_damage_ta");
			add(super_long_query,charsmax(super_long_query),"ken BIGINT UNSIGNED, IN p_shots_fired BIGINT UNSIGNED, IN p_shots_hit BIGINT UNSIGNED, IN p_shots_measured BIGINT UNSIGNED ) SQL SECURITY INVOKER BEGIN DECLARE v_duplicate BOOLEAN DEFAULT FALSE; DECLARE v_hash CHAR(64); DECLARE v_existing CHAR(64); DECLARE v_prepared BOOLEAN DEFAULT FALSE; DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; IF v_prepared THEN DEALLOCATE PREPARE gg_combat_stmt; E");
			add(super_long_query,charsmax(super_long_query),"ND IF; RESIGNAL; END; IF p_table NOT REGEXP '^^[A-Za-z0-9_]+$' OR p_table = 'gg_stats_receipts' OR p_id NOT REGEXP '^^[0-9a-f]{40}$' OR LENGTH(p_auth)=0 OR LENGTH(p_server)=0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid combat checkpoint'; END IF; IF NOT EXISTS (SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=p_table AND ENGINE='InnoDB') OR NOT EXISTS (");
			add(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='gg_stats_receipts' AND ENGINE='InnoDB') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Combat target must be InnoDB'; END IF; SET v_hash=SHA2(CONCAT_WS(':',p_table,HEX(p_auth),HEX(p_server),p_kills,p_deaths,p_suicides,p_teamkills,p_knife_kills,p_grenade_kills,p_levels_stolen,p_levels_lost,p_best_kill_streak,p_wor");
			add(super_long_query,charsmax(super_long_query),"st_death_streak,p_teamkills_allowed,p_teamkills_penalized,p_human_kills,p_human_deaths,p_bot_kills,p_bot_deaths,p_headshots,p_hits,p_damage_dealt,p_damage_taken,p_shots_fired,p_shots_hit,p_shots_measured),256); START TRANSACTION; BEGIN DECLARE CONTINUE HANDLER FOR 1062 SET v_duplicate=TRUE; INSERT INTO gg_stats_receipts(checkpoint_id,payload_hash) VALUES(p_id,v_hash); END; IF v_duplicate THEN SELE");
			add(super_long_query,charsmax(super_long_query),"CT payload_hash INTO v_existing FROM gg_stats_receipts WHERE checkpoint_id=p_id FOR UPDATE; IF v_existing <> v_hash THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Combat checkpoint ID collision'; END IF; ELSE SET @gg_combat_sql=CONCAT('INSERT INTO `',p_table,'` (authid,serverip,kills,deaths,suicides,teamkills,knife_kills,grenade_kills,levels_stolen,levels_lost,best_kill_streak,worst_death_streak,t");
			add(super_long_query,charsmax(super_long_query),"eamkills_allowed,teamkills_penalized,human_kills,human_deaths,bot_kills,bot_deaths,headshots,hits,damage_dealt,damage_taken,shots_fired,shots_hit,shots_measured,kd_ratio) VALUES (0x',HEX(p_auth),',0x',HEX(p_server),',', p_kills, ',', p_deaths, ',', p_suicides, ',', p_teamkills, ',', p_knife_kills, ',', p_grenade_kills, ',', p_levels_stolen, ',', p_levels_lost, ',', p_best_kill_streak, ',', p_worst");
			add(super_long_query,charsmax(super_long_query),"_death_streak, ',', p_teamkills_allowed, ',', p_teamkills_penalized, ',', p_human_kills, ',', p_human_deaths, ',', p_bot_kills, ',', p_bot_deaths, ',', p_headshots, ',', p_hits, ',', p_damage_dealt, ',', p_damage_taken, ',', p_shots_fired, ',', p_shots_hit, ',', p_shots_measured, ',', CAST(p_kills AS DECIMAL(30,10))/GREATEST(p_deaths,1), ') ON DUPLICATE KEY UPDATE kills=kills+VALUES(kills),deaths=");
			add(super_long_query,charsmax(super_long_query),"deaths+VALUES(deaths),suicides=suicides+VALUES(suicides),teamkills=teamkills+VALUES(teamkills),knife_kills=knife_kills+VALUES(knife_kills),grenade_kills=grenade_kills+VALUES(grenade_kills),levels_stolen=levels_stolen+VALUES(levels_stolen),levels_lost=levels_lost+VALUES(levels_lost),best_kill_streak=GREATEST(best_kill_streak,VALUES(best_kill_streak)),worst_death_streak=GREATEST(worst_death_streak,V");
			add(super_long_query,charsmax(super_long_query),"ALUES(worst_death_streak)),teamkills_allowed=teamkills_allowed+VALUES(teamkills_allowed),teamkills_penalized=teamkills_penalized+VALUES(teamkills_penalized),human_kills=human_kills+VALUES(human_kills),human_deaths=human_deaths+VALUES(human_deaths),bot_kills=bot_kills+VALUES(bot_kills),bot_deaths=bot_deaths+VALUES(bot_deaths),headshots=headshots+VALUES(headshots),hits=hits+VALUES(hits),damage_dealt");
			add(super_long_query,charsmax(super_long_query),"=damage_dealt+VALUES(damage_dealt),damage_taken=damage_taken+VALUES(damage_taken),shots_fired=shots_fired+VALUES(shots_fired),shots_hit=shots_hit+VALUES(shots_hit),shots_measured=shots_measured+VALUES(shots_measured),kd_ratio=CAST(kills AS DECIMAL(30,10))/GREATEST(deaths,1)'); PREPARE gg_combat_stmt FROM @gg_combat_sql; SET v_prepared=TRUE; EXECUTE gg_combat_stmt; DEALLOCATE PREPARE gg_combat_stmt");
			add(super_long_query,charsmax(super_long_query),"; SET v_prepared=FALSE; END IF; COMMIT; END");
		}
		default: return;
	}
	if(stage >= 13 && stage <= 37 && !gg_schema_apply)
	{
		switch(stage)
		{
			case 13: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='headshots'",sqlCombatTable);
			case 14: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='shots_fired'",sqlCombatTable);
			case 15: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='hits'",sqlCombatTable);
			case 16: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='damage_dealt'",sqlCombatTable);
			case 17: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='damage_taken'",sqlCombatTable);
			case 18: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='teamkills_allowed'",sqlCombatTable);
			case 19: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='teamkills_penalized'",sqlCombatTable);
			case 20: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='human_kills'",sqlCombatTable);
			case 21: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='human_deaths'",sqlCombatTable);
			case 22: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='bot_kills'",sqlCombatTable);
			case 23: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='bot_deaths'",sqlCombatTable);
			case 24: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='killer_skill_before'",sqlRatingEventsTable);
			case 25: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='victim_skill_before'",sqlRatingEventsTable);
			case 26: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='killer_weapon_rating'",sqlRatingEventsTable);
			case 27: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='victim_weapon_rating'",sqlRatingEventsTable);
			case 28: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='skill_delta'",sqlRatingEventsTable);
			case 29: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='expected_result'",sqlRatingEventsTable);
			case 30: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='k_factor'",sqlRatingEventsTable);
			case 31: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='model_version'",sqlRatingEventsTable);
			case 32: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='ruleset_id'",sqlRatingEventsTable);
			case 33: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.STATISTICS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND INDEX_NAME='gg_event_time'",sqlRatingEventsTable);
			case 34: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='shots_hit'",sqlCombatTable);
			case 35: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='shots_measured'",sqlCombatTable);
			case 36: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='shots_hit'",gg_extended_table[2]);
			case 37: formatex(super_long_query,charsmax(super_long_query),"SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='%s' AND COLUMN_NAME='shots_measured'",gg_extended_table[2]);
		}
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		gg_health_track(); SQL_ThreadQuery(tuple,"gghcb8",super_long_query,payload,sizeof payload);
		return;
	}
	gg_schema_apply=false;
	if(gg_debug_active(gg_debug_sql,2)) gg_log("sql","[GG-SQL-DEBUG] init queued stage=%i generation=%i",stage,payload[0]);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb10",super_long_query,payload,sizeof payload);
}

/**
 * Process the asynchronous sql init response.
 */
public gg_schema_probe_done(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(size != 2 || data[0] != gg_sql_init_generation || !gg_sql_init_pending || gg_backend != 1 || tuple == Empty_Handle || db == Empty_Handle || sqlInit || data[1] < 13 || data[1] > 37) return;
	if(failstate || SQL_NumResults(result)>0)
	{
		gg_sql_init_callback(failstate,result,error,errnum,data,size,queuetime);
		return;
	}
	gg_schema_apply=true;
	gg_sql_init_submit(data[1]);
}

public gg_sql_init_callback(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(size != 2 || data[0] != gg_sql_init_generation || gg_backend != 1 || tuple == Empty_Handle || db == Empty_Handle || sqlInit || !gg_sql_init_pending || data[1] < 0 || data[1] > 54) return;
	if(failstate && !(failstate == TQUERY_QUERY_FAILED && ((data[1] == 53 && errnum == 1304) || (data[1] >= 13 && data[1] <= 37 && data[1] != 33 && errnum == 1060) || (data[1] == 33 && errnum == 1061))))
	{
		gg_log("critical","[GG-SQL-DEBUG] init failed stage=%i state=%i error=%i: %s",data[1],failstate,errnum,error);
		// The charset probe is diagnostic; preserve the original nonfatal behavior.
		if(data[1] != 0 || failstate == TQUERY_CONNECT_FAILED || errnum == 2006 || errnum == 2013 || errnum == 2055) { gg_sql_init_pending = false; gg_sql_schedule_reconnect(); return; }
	}
	else if(data[1] == 0) gg_sql_log_charset(result,"threaded");
	if(data[1] == 52 && SQL_NumResults(result)>0) { gg_sql_init_submit(54); return; }
	if(data[1] < 54) { gg_sql_init_submit(data[1]+1); return; }
	if(SQL_NumResults(result)<1)
	{
		gg_log("critical","[GG-COMBAT] checkpoint procedure not visible after initialization; check routine privileges");
		gg_sql_init_pending=false; gg_sql_schedule_reconnect(); return;
	}
	gg_sql_init_pending = false;
	sqlInit = 1;
	gg_log("sql","SQL statistics backend initialized successfully");
	gg_history_replay();
	// Rebuild the monthly leaderboard from immutable award rows after FIFO replay.
	// Both statements use the same persistent SQL journal.
	if(gg_month_reconcile_sql()) gg_month_sql_reconcile_at=get_systime()+600;
	gg_history_submit();
	// Recover joins that occurred while the schema was being initialized.
	new authid[32];
	for(new id=1;id<=maxPlayers;id++)
	{
		if(!is_user_connected(id) || gg_yapb_pending[id]) continue;
		get_gg_authid(id,authid,charsmax(authid));
		if(!authid[0] || equal(authid,"STEAM_ID_PENDING") || equal(authid,"VALVE_ID_PENDING")) continue;
		gg_combat_load(id,authid);
		gg_sql_prefetch_player(id,authid);
		if(gg_refresh_on_join()) stats_refresh_timestamp(authid);
	}
}

// closes the database
/**
 * Handle sql uninit processing.
 */
public sql_uninit()
{
	remove_task(TASK_HISTORY_RETRY);
	gg_history_generation++;
	gg_history_write_pending = false;
	remove_task(TASK_SQL_RECONNECT);
	gg_sql_probe_pending = false;
	gg_sql_init_pending = false;
	gg_sql_init_generation++;
	if(db != Empty_Handle) SQL_FreeHandleAndClear(db);
	if(tuple != Empty_Handle) SQL_FreeHandleAndClear(tuple);
	sqlInit = 0;
}

// Preserve charset-aware SQLx escaping and reject unavailable handles or short buffers.
/**
 * Escape SQL.
 */
stock gg_sql_quote(output[], maxlen, const input[])
{
	output[0] = 0;
	if(db == Empty_Handle || maxlen < 2 * strlen(input)) return -1;
	new written = SQL_QuoteString(db,output,maxlen,input);
	if(written < 0 || written > maxlen)
	{
		output[0] = 0;
		return -1;
	}
	return written;
}

// frees a handle and resets its variable to empty
/**
 * Handle SQL FreeHandleAndClear processing.
 */
SQL_FreeHandleAndClear(&Handle:arg)
{
	if(arg == Empty_Handle) return;
	SQL_FreeHandle(arg);
	arg = Empty_Handle;
}

/**
 * Prune SQL qhandler.
 */
public sql_qhandler_prune(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_sql_handle_connection_error(failstate,errnum);
	if(failstate != 0)
	{
		if(query != Empty_Handle) SQL_GetQueryString(query,mkQuery,255);
		else mkQuery[0] = 0;
		gg_log("error","Could not execute query [%s] -- err #%i [%s]",mkQuery,errnum,error);
	}
	else gg_log("sql","%L",LANG_SERVER,"PRUNING",sqlTable,SQL_NumRows(query));
}

/**
 * Handle sql qhandler dummy processing.
 */
public sql_qhandler_dummy(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_sql_handle_connection_error(failstate,errnum);
	if(failstate != 0)
	{
		if(query != Empty_Handle) SQL_GetQueryString(query,mkQuery,255);
		else mkQuery[0] = 0;
		gg_log("error","Could not execute query [%s] -- err #%i [%s]",mkQuery,errnum,error);
	}
}


//**********************************************************************
// WHATEV
//**********************************************************************

// monitor stats mode and resort if it changed

// ============================================================================
// GAMEPLAY AND CONFIGURATION HELPERS
// ============================================================================

/**
 * Handle recheck stats sorting processing.
 */
public recheck_stats_sorting()
{
	new stats_mode = get_pcvar_num(gg_stats_mode);

	if(stats_mode && stats_mode != lastStatsMode && lastStatsMode != -909) // set to -909 on init
	{
		lastStatsMode = stats_mode;

		// we are judging by a different criteria, so we need to resort
		if(statsPointers[0] && statsSize[0]) ArraySort(statsPointers[0],"stats_pointer_sort_reg");
		if(statsPointers[1] && statsSize[1]) ArraySort(statsPointers[1],"stats_pointer_sort_tp");

		// clear any saved stats positions out of the tempsaves, so no one rejoins with the wrong position
		for(new i=0;i<TEMP_SAVES;i++)
		{
			tempSave[i][svStatsPosition][0] = 0;
			tempSave[i][svStatsPosition][1] = 0;
		}

		// also make sure that everyone will get assigned new positions
		for(new i=1;i<=maxPlayers;i++)
		{
			statsPosition[i][0] = 0;
			statsPosition[i][1] = 0;
		}

		stats_get_top_players();
	}

	lastStatsMode = stats_mode;
}

// task is set on a potential team change, and removed on an
// approved team change, so if we reach it, deduct level
/**
 * Handle delayed suicide processing.
 */
public delayed_suicide(taskid)
{
	new id = taskid-TASK_DELAYED_SUICIDE;
	if(is_user_connected(id))
	{
		gg_combat_death(id, id, "world");
		player_suicided(id);
	}
}

// remove those annoying pesky pistols, if they haven't been already
/**
 * Strip starting pistols.
 */
strip_starting_pistols(id)
{
	if(!is_user_alive(id)) return;

	switch(cs_get_user_team(id))
	{
		case CS_TEAM_T:
		{
			if(!equal(lvlWeapon[id],"glock18") && user_has_weapon(id,CSW_GLOCK18))
				ham_strip_weapon(id,WEAPON_GLOCK18);
		}
		case CS_TEAM_CT:
		{
			if(!equal(lvlWeapon[id],"usp") && user_has_weapon(id,CSW_USP))
				ham_strip_weapon(id,"weapon_usp");
		}
	}
}

// weapon display
/**
 * Handle status display processing.
 */
stock status_display(id,status=1)
{
	new sdisplay = get_pcvar_num(gg_status_display);

	// display disabled
	if(!sdisplay) return;

	// dead
	if(id && !is_user_alive(id)) return;

	new dest;
	static sprite[32];

	if(!id) dest = MSG_BROADCAST;
	else dest = MSG_ONE_UNRELIABLE;

	// disable display if status is 0, or we are doing a warmup
	if(!status || warmup > 0)
	{
		// don't send to bots
		if(dest == MSG_BROADCAST || !is_user_bot(id))
		{
			message_begin(dest,gmsgScenario,_,id);
			write_byte(0);
			message_end();
		}

		return;
	}

	// weapon display
	if(sdisplay == STATUS_LEADERWPN || sdisplay == STATUS_YOURWPN)
	{
		if(sdisplay == STATUS_LEADERWPN)
		{
			new ldrLevel;
			get_leader(ldrLevel);

			// get leader's weapon
			if(ldrLevel <= 0) return;
			copy(sprite,31,weaponName[ldrLevel-1]);
		}
		else
		{
			// get your weapon
			if(level[id] <= 0) return;
			copy(sprite,31,lvlWeapon[id]);
		}

		strtolower(sprite);

		// sprite is d_grenade, not d_hegrenade
		if(sprite[0] == 'h') sprite = "grenade";

		// get true sprite name
		format(sprite,31,"d_%s",sprite);
	}

	// kill display
	else if(sdisplay == STATUS_KILLSLEFT)
	{
		new goal = get_level_goal(level[id],id);
		formatex(sprite,31,"number_%i",goal-score[id]);
	}
	else if(sdisplay == STATUS_KILLSDONE)
	{
		formatex(sprite,31,"number_%i",score[id]);
	}

	// don't send to bots
	if(!id || !is_user_bot(id))
	{
		message_begin(dest,gmsgScenario,_,id);
		write_byte(1);
		write_string(sprite);
		write_byte(150);
		message_end();
	}
}

// hide someone's money display
/**
 * Hide money.
 */
public hide_money(id)
{
	// hide money
	emessage_begin(MSG_ONE,gmsgHideWeapon,_,id);
	ewrite_byte(1<<5);
	emessage_end();

	// hide crosshair that appears from hiding money
	emessage_begin(MSG_ONE,gmsgCrosshair,_,id);
	ewrite_byte(0);
	emessage_end();
}

//**********************************************************************
// SUPPORT FUNCTIONS
//**********************************************************************

// gets a players info, intended for other plugins to callfunc
/**
 * Retrieve player info.
 */
public get_player_info(id,&rf_level,&rf_score,rf_lvlWeapon[],len,&rf_spawnProtected,rf_statsPosition[2])
{
	rf_level = level[id];
	rf_score = score[id];
	copy(rf_lvlWeapon,len,lvlWeapon[id]);
	rf_spawnProtected = spawnProtected[id];
	rf_statsPosition = statsPosition[id];
	return 1;
}

// analyzes the weapon order and saves it into our variables
/**
 * Configure weapon order.
 */
public setup_weapon_order()
{
	new weaponOrder[(MAX_WEAPONS*16)+1], temp[27];
	get_pcvar_string(gg_weapon_order,weaponOrder,MAX_WEAPONS*16);

	new Float:killsperlvl = get_pcvar_float(gg_kills_per_lvl), i, done, colon, goal[6];

	// cut them apart
	for(i=0;i<MAX_WEAPONS;i++)
	{
		// out of stuff
		if(strlen(weaponOrder) <= 1)
		{
			i--; // for our count
			break;
		}

		// we still have a comma, go up to it
		if(contain_char(weaponOrder,',') != -1)
		{
			strtok2(weaponOrder,temp,26,weaponOrder,MAX_WEAPONS*16,',');
			trim(temp);
			strtolower(temp);
		}

		// otherwise, finish up
		else
		{
			copy(temp,26,weaponOrder);
			trim(temp);
			strtolower(temp);
			done = 1; // flag for end of loop
		}

		colon = contain_char(temp,':');

		// no custom requirement, easy
		if(colon == -1)
		{
			copy(weaponName[i],23,temp);
			if(equal(temp,KNIFE) || equal(temp,HEGRENADE)) weaponGoal[i] = (killsperlvl > 1.0) ? 1.0 : killsperlvl;
			else weaponGoal[i] = killsperlvl;
		}
		else
		{
			copyc(weaponName[i],23,temp,':');
			copy(goal,5,temp[colon+1]);
			weaponGoal[i] = floatstr(goal);
		}

		if(done) break;
	}

	// we break to end our loop, so "i" will be where we left it. but it's 0-based.
	weaponNum = i+1;
}

// gets the goal for a level, taking into account default and custom values
/**
 * Retrieve level goal.
 */
stock get_level_goal(level,id=0)
{
	if(level < 1) return 1;

	// no teamplay, return preset goal
	if(!is_user_connected(id) || !get_pcvar_num(gg_teamplay))
	{
		if(is_user_bot(id)) return floatround(weaponGoal[level-1]*get_pcvar_float(gg_kills_botmod),floatround_ceil);
		return floatround(weaponGoal[level-1],floatround_ceil);
	}

	// one of this for every player on team
	new Float:result = weaponGoal[level-1] * float(team_player_count(cs_get_user_team(id)));

	// modifiers for nade and knife levels
	if(equal(weaponName[level-1],HEGRENADE)) result *= get_pcvar_float(gg_teamplay_nade_mod);
	else if(equal(weaponName[level-1],KNIFE)) result *= get_pcvar_float(gg_teamplay_knife_mod);

	if(result <= 0.0) result = 1.0;
	return floatround(result,floatround_ceil);
}

// gets the level a player should use for his level
/**
 * Retrieve level weapon.
 */
stock get_level_weapon(theLevel,var[],varLen)
{
	if(warmup > 0 && warmupWeapon[0]) copy(var,varLen,warmupWeapon);
	else if(theLevel > 0) copy(var,varLen,weaponName[theLevel-1]);
	else var[0] = 0;
}

// easy function to precache sound via cvar
/**
 * Handle precache sound by cvar processing.
 */
stock precache_sound_by_cvar(pcvar)
{
	new value[64];
	get_pcvar_string(pcvar,value,63);
	precache_sound_special(value);
}

// precache sounds with a little bit of magic
/**
 * Handle precache sound special processing.
 */
stock precache_sound_special(sound[])
{
	if(!sound[0]) return;

	if(containi(sound,".mp3") != -1) precache_generic(sound);
	else
	{
		// stop at ( character to allow precaching sounds that use speak's special functions, eg sound/ambience/xtal_down1(e70)
		new value[64], len = copyc(value,63,sound,'(');

		// make sure we have a suffix for precaching
		if(containi(value,".wav") == -1) formatex(value[len],63-len,".wav");

		// precache_sound doesn't take the "sound/" prefix
		if(equali(value,"sound/",6)) precache_sound(value[6]);
		else precache_sound(value);
	}
}

// gets a player's "authid", or whatever token we want to identify them with.
// if you already know the value of gg_stats_ip, you can pass it in and save a cvar check.
// The post-forward sees the original YaPB ID; AMXX get_user_authid still says BOT.
// Only store observed Steam-format IDs, and guard against reused player slots.

// ============================================================================
// YAPB IDENTITY AND CONFIGURATION HELPERS
// ============================================================================

/**
 * Handle yapb auth post processing.
 */
public gg_yapb_auth_post(id)
{
	if(id < 1 || id > GG_YAPB_MAX_CLIENTS || !is_user_connected(id) || !is_user_bot(id))
		return FMRES_IGNORED;

	if(!gg_yapb_fake_cvar || !get_pcvar_num(gg_yapb_fake_cvar))
		return FMRES_IGNORED;

	new userid = get_user_userid(id);
	if(userid <= 0) return FMRES_IGNORED;

	new auth[32];
	get_orig_retval(auth,charsmax(auth));
	if(strncmp(auth,"STEAM_",6) != 0) return FMRES_IGNORED;

	new changed = (gg_yapb_userid[id] != userid || !equal(gg_yapb_authid[id],auth));

	// Preserve the original YaPB Steam ID without a prefix.
	formatex(gg_yapb_authid[id],charsmax(gg_yapb_authid[]),"%s",auth);
	gg_yapb_userid[id] = userid;
	if(changed && gg_yapb_pending[id] == userid)
	{
		remove_task(TASK_YAPB_AUTH+id);
		set_task_ex(0.1,"gg_yapb_finish_auth",TASK_YAPB_AUTH+id);
	}
	return FMRES_IGNORED;
}

/**
 * Clear YaPB.
 */
stock gg_yapb_clear(id)
{
	if(id < 1 || id > GG_YAPB_MAX_CLIENTS) return;
	remove_task(TASK_YAPB_AUTH+id);
	gg_yapb_pending[id] = 0;
	gg_yapb_userid[id] = 0;
	gg_yapb_authid[id][0] = 0;
}

/**
 * Retrieve gg authid.
 */
stock get_gg_authid(id,ret[],len,stats_ip=-777)
{
	new mode = stats_ip;
	if(mode == -777) mode = get_pcvar_num(gg_stats_ip);

	switch(mode)
	{
		case 0:
		{
			if(id >= 1 && id <= GG_YAPB_MAX_CLIENTS && is_user_bot(id)
				&& gg_yapb_fake_cvar && get_pcvar_num(gg_yapb_fake_cvar)
				&& gg_yapb_userid[id] > 0
				&& gg_yapb_userid[id] == get_user_userid(id)
				&& gg_yapb_authid[id][0])
			{
				copy(ret,len,gg_yapb_authid[id]);
				return strlen(ret);
			}
			new result = get_user_authid(id,ret,len);
			if(is_user_bot(id) && gg_yapb_fake_cvar && get_pcvar_num(gg_yapb_fake_cvar)
				&& gg_yapb_userid[id] == get_user_userid(id) && gg_yapb_authid[id][0])
			{
				copy(ret,len,gg_yapb_authid[id]);
				return strlen(ret);
			}
			return result; // original behavior if no YaPB ID observed
		}
		case -1, 2: return get_user_name(id,ret,len); // 2 = by name
	}

	return get_user_ip(id,ret,len); // 1 = by ip
}

// figure out which gungame.cfg (or gungame_teamplay.cfg) file to use
/**
 * Retrieve gg config file.
 */
stock get_gg_config_file(teamplay=0,filename[],len)
{
	formatex(filename,len,"%s/gungame%s.cfg",cfgDir,(teamplay) ? "_teamplay" : "");

	if(!file_exists(filename))
	{
		formatex(filename,len,"gungame%s.cfg",(teamplay) ? "_teamplay" : "");
		if(!file_exists(filename)) filename[0] = 0;
	}
}

// executes what's inside of the config file
/**
 * Execute gg config file.
 */
stock exec_gg_config_file(teamplay=0,allowToggling=0)
{
	new oldActive = ggActive, oldTeamplay = get_pcvar_num(gg_teamplay);

	new cfgFile[64];
	get_gg_config_file(teamplay,cfgFile,63);
	if(cfgFile[0] && file_exists(cfgFile))
	{
		server_cmd("exec ^"%s^"",cfgFile);
		server_exec();
	}
	else if (!teamplay && gg_backend == -1) gg_log("gungame","gungame.cfg not found; using current CVAR values");

	// remember old values of gg_enabled and gg_teamplay if toggling is not allowed.
	// this is like we just turned teamplay on via command and we want to make sure
	// the configs get run appropriately, but obviously teamplay should still be on afterwards.
	if(!allowToggling)
	{
		set_pcvar_num(gg_enabled,oldActive);
		set_pcvar_num(gg_teamplay,oldTeamplay);
	}

	// reselect random weapon order
	new lastOIstr[6], lastOI;

	get_localinfo("gg_last_oi",lastOIstr,5);
	lastOI = str_to_num(lastOIstr);

	// decrement it 1 b/c we probably already did do_rOrder
	// and don't want to end up skipping orders
	if(lastOI > 0)
	{
		num_to_str(lastOI-1,lastOIstr,5);
		set_localinfo("gg_last_oi",lastOIstr);
	}

	do_rOrder(1); // thanks for pointing this out Tomek Kalkowski

	// in case cvars changed. thanks BbIX!
	setup_weapon_order();
}

// figure out which gungame_mapcycle file to use
/**
 * Retrieve gg mapcycle file.
 */
stock get_gg_mapcycle_file(filename[],len)
{
	static testFile[64];

	// cstrike/addons/amxmodx/configs/gungame_mapcycle.cfg
	formatex(testFile,63,"%s/gungame_mapcycle.cfg",cfgDir);
	if(file_exists(testFile))
	{
		copy(filename,len,testFile);
		return 1;
	}

	// cstrike/addons/amxmodx/configs/gungame_mapcycle.txt
	formatex(testFile,63,"%s/gungame_mapcycle.txt",cfgDir);
	if(file_exists(testFile))
	{
		copy(filename,len,testFile);
		return 1;
	}

	// cstrike/gungame_mapcycle.cfg
	testFile = "gungame_mapcycle.cfg";
	if(file_exists(testFile))
	{
		copy(filename,len,testFile);
		return 1;
	}

	// cstrike/gungame_mapcycle.txt
	testFile = "gungame_mapcycle.txt";
	if(file_exists(testFile))
	{
		copy(filename,len,testFile);
		return 1;
	}

	return 0;
}

// another easy function to play sound via cvar

// ============================================================================
// SOUND, LEADER AND MESSAGE HELPERS
// ============================================================================

/**
 * Play sound by cvar.
 */
stock play_sound_by_cvar(id,pcvar)
{
	static value[64];
	get_pcvar_string(pcvar,value,63);

	if(!value[0]) return;

	if(containi(value,".mp3") != -1) client_cmd(id,"mp3 play ^"%s^"",value);
	else client_cmd(id,"spk ^"%s^"",value);
}

// a taskable play_sound_by_cvar
/**
 * Play sound by cvar task.
 */
public play_sound_by_cvar_task(params[2])
{
	play_sound_by_cvar(params[0],params[1]);
}

// this functions take a filepath, but manages speak/mp3 play
/**
 * Play sound.
 */
stock play_sound(id,value[])
{
	if(!value[0]) return;

	if(containi(value,".mp3") != -1) client_cmd(id,"mp3 play ^"%s^"",value);
	else
	{
		if(equali(value,"sound/",6)) client_cmd(id,"spk ^"%s^"",value[6]);
		else client_cmd(id,"spk ^"%s^"",value);
	}
}

// find the highest level player and his level
/**
 * Retrieve leader.
 */
stock get_leader(&retLevel=0,&retNumLeaders=0,&retRunnerUp=0)
{
	new player, leader, numLeaders, runnerUp;

	// locate highest player
	for(player=1;player<=maxPlayers;player++)
	{
		if(!is_user_connected(player)) continue;

		if(leader == 0 || level[player] > level[leader])
		{
			// about to dethrown leader, monitor runnerup
			if(leader && (runnerUp == 0 || level[leader] > level[runnerUp]))
				runnerUp = leader;

			leader = player;
			numLeaders = 1; // reset tied count
		}
		else if(level[player] == level[leader])
			numLeaders++;
		else
		{
			// monitor runnerup
			if(runnerUp == 0 || level[player] > level[runnerUp])
				runnerUp = player;
		}
	}

	retLevel = level[leader];
	retNumLeaders = numLeaders;
	retRunnerUp = runnerUp;

	return leader;
}

// gets the number of players on a particular level
/**
 * Handle num players on level processing.
 */
stock num_players_on_level(checkLvl)
{
	new player, result;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && level[player] == checkLvl)
			result++;
	}
	return result;
}

// a butchered version of teame06's CS Color Chat Function.
// actually it's now almost completely different, but that's
// where I started from.
/**
 * Handle gungame print processing.
 */
gungame_print(id,custom,tag,msg[],any:...)
{
	new messages = get_pcvar_num(gg_messages);
	if(!messages || (messages & MSGS_HIDETEXT)) return 0;

	new changeCount, num, i, j, argnum = numargs(), player, colored_messages = !(messages & MSGS_NOCOLOR);
	static newMsg[191], message[191], changed[8], players[32];

	if(id)
	{
		players[0] = id;
		num = 1;
	}
	else get_players_ex(players,num);

	for(i=0;i<num;i++)
	{
		player = players[i];
		changeCount = 0;

		if(!is_user_connected(player)) continue;

		// we have to change LANG_PLAYER into
		// a player-specific argument, because
		// ML doesn't work well with SayText
		for(j=4;j<argnum;j++)
		{
			if(getarg(j) == LANG_PLAYER_C)
			{
				setarg(j,0,player);
				changed[changeCount++] = j;
			}
		}

		// do user formatting
		vformat(newMsg,190,msg,5);

		// and now we have to change what we changed
		// back into LANG_PLAYER, so that the next
		// player will be able to have it in his language
		for(j=0;j<changeCount;j++)
		{
			setarg(changed[j],0,LANG_PLAYER_C);
		}

		// optimized color swapping
		if(colored_messages)
		{
			replace_all(newMsg,190,"%n","^x03"); // %n = team color
			replace_all(newMsg,190,"%g","^x04"); // %g = green
			replace_all(newMsg,190,"%e","^x01"); // %e = regular
		}
		else
		{
			replace_all(newMsg,190,"%n","");
			replace_all(newMsg,190,"%g","");
			replace_all(newMsg,190,"%e","");
		}

		// now do our formatting (I used two variables because sharing one caused glitches)

		if(tag)
		{
			if(colored_messages) formatex(message,190,"^x04[%L]^x01 %s",player,"GUNGAME",newMsg);
			else formatex(message,190,"^x01[%L] %s",player,"GUNGAME",newMsg);
		}
		else formatex(message,190,"^x01%s",newMsg);

		message_begin(MSG_ONE,gmsgSayText,_,player);
		write_byte((custom > 0) ? custom : player);
		write_string(message);
		message_end();
	}

	return 1;
}

// show a HUD message to a user
/**
 * Handle gungame hudmessage processing.
 */
gungame_hudmessage(id,Float:holdTime,msg[],any:...)
{
	new messages = get_pcvar_num(gg_messages);
	if(!messages || (messages & MSGS_HIDEHUD)) return 0;

	// user formatting
	static newMsg[191];
	vformat(newMsg,190,msg,4);

	// show it
	set_hudmessage(255,255,255,-1.0,0.8,0,6.0,holdTime,0.1,0.5);
	return ShowSyncHudMsg(id,hudSyncReqKills,newMsg);
}

// start a map vote

// ============================================================================
// MAP VOTING AND MAP TRANSITIONS
// ============================================================================

/**
 * Start mapvote.
 */
stock start_mapvote()
{
	new dmmName[24], plugin;

	// Galileo - galileo.amxx
	if(galileoID != -1)
	{
		gg_log("gungame","Starting a map vote from Galileo");

		server_cmd("gal_startvote -nochange");
	}

	// AMXX Nextmap Chooser - mapchooser.amxx
	else if((plugin = is_plugin_loaded("Nextmap Chooser")) != -1)
	{
		gg_log("gungame","Starting a map vote from Nextmap Chooser");

		new oldWinLimit = get_pcvar_num(gg_api_mp_winlimit), oldMaxRounds = get_pcvar_num(gg_api_mp_maxrounds);
		set_pcvar_num(gg_api_mp_winlimit,0); // skip winlimit check
		set_pcvar_num(gg_api_mp_maxrounds,-1); // trick plugin to think game is almost over

		// call the vote
		if(callfunc_begin_i(get_func_id("voteNextmap",plugin),plugin) == 1)
			callfunc_end();

		// set maxrounds back
		set_pcvar_num(gg_api_mp_winlimit,oldWinLimit);
		set_pcvar_num(gg_api_mp_maxrounds,oldMaxRounds);
	}

	// Deagles' Map Management 2.30b - deagsmapmanage230b.amxx
	else if((plugin = is_plugin_loaded("DeagsMapManage")) != -1)
	{
		dmmName = "DeagsMapManage";
	}

	// Deagles' Map Management 2.40 - deagsmapmanager.amxx
	else if((plugin = is_plugin_loaded("DeagsMapManager")) != -1)
	{
		dmmName = "DeagsMapManager";
	}

	//  Mapchooser4 - mapchooser4.amxx
	else if((plugin = is_plugin_loaded("Nextmap Chooser 4")) != -1)
	{
		gg_log("gungame","Starting a map vote from Nextmap Chooser 4");

		new oldWinLimit = get_pcvar_num(gg_api_mp_winlimit), oldMaxRounds = get_pcvar_num(gg_api_mp_maxrounds);
		set_pcvar_num(gg_api_mp_winlimit,0); // skip winlimit check
		set_pcvar_num(gg_api_mp_maxrounds,1); // trick plugin to think game is almost over

		// deactivate g_buyingtime variable
		if(callfunc_begin_i(get_func_id("buyFinished",plugin),plugin) == 1)
			callfunc_end();

		// call the vote
		if(callfunc_begin_i(get_func_id("voteNextmap",plugin),plugin) == 1)
		{
			callfunc_push_str("",false);
			callfunc_end();
		}

		// set maxrounds back
		set_pcvar_num(gg_api_mp_winlimit,oldWinLimit);
		set_pcvar_num(gg_api_mp_maxrounds,oldMaxRounds);
	}

	// NOTHING?
	else gg_log("error","Using gg_vote_setting without any compatible plugins: could not start a vote!");

	// do DMM stuff
	if(dmmName[0])
	{
		gg_log("gungame","Starting a map vote from %s",dmmName);

		// allow voting
		/*if(callfunc_begin("dmapvotemode",dmmName) == 1)
					{
			callfunc_push_int(0); // server
			callfunc_end();
		}*/

		new oldWinLimit = get_pcvar_num(gg_api_mp_winlimit), Float:oldTimeLimit = get_pcvar_float(gg_api_mp_timelimit);
		set_pcvar_num(gg_api_mp_winlimit,99999); // don't allow extending
		set_pcvar_float(gg_api_mp_timelimit,0.0); // don't wait for buying
		set_cvar_num("enforce_timelimit",1); // don't change map after vote

		// call the vote
		if(callfunc_begin_i(get_func_id("startthevote",plugin),plugin) == 1)
			callfunc_end();

		set_pcvar_num(gg_api_mp_winlimit,oldWinLimit);
		set_pcvar_float(gg_api_mp_timelimit,oldTimeLimit);

		// disallow further voting
		/*if(callfunc_begin("dmapcyclemode",dmmName) == 1)
		{
			callfunc_push_int(0); // server
			callfunc_end();
		}*/

		set_task_ex(20.1,"dmm_stop_mapchange");
	}
}

// stop DMM from changing maps after the vote has been tallied
/**
 * Stop dmm mapchange.
 */
public dmm_stop_mapchange()
{
	remove_task(333333,1); // outside
}

// set amx_nextmap to the next map
/**
 * Set nextmap.
 */
stock set_nextmap()
{
	new mapCycleFile[64];
	get_gg_mapcycle_file(mapCycleFile,63);

	// no mapcycle, leave amx_nextmap alone
	if(!mapCycleFile[0] || !file_exists(mapCycleFile))
	{
		set_localinfo("gg_cycle_num","0");
		return 0;
	}

	new strVal[10];

	// have not gotten cycleNum yet (only get it once, because
	// set_nextmap is generally called at least twice per map, and we
	// don't want to change it twice)
	if(cycleNum == -1)
	{
		get_localinfo("gg_cycle_num",strVal,9);
		cycleNum = str_to_num(strVal);
	}

	new firstMap[32], currentMap[32], lineData[32], i, line, foundMap;
	get_mapname(currentMap,31);

	new file = fopen(mapCycleFile,"rt");
	while(file && !feof(file))
	{
		fgets(file,lineData,31);

		trim(lineData);
		replace_stringex(lineData,31,".bsp",""); // remove extension
		new len = strlen(lineData) - 2;

		// stop at a comment
		for(i=0;i<len;i++)
		{
			// supports config-style (;) and coding-style (//)
			if(lineData[i] == ';' || (lineData[i] == '/' && lineData[i+1] == '/'))
			{
				copy(lineData,i,lineData);
				break;
			}
		}

		trim(lineData);
		if(!lineData[0]) continue;

		// save first map
		if(!firstMap[0]) copy(firstMap,31,lineData);

		// we reached the line after our current map's line
		if(line == cycleNum+1)
		{
			// remember so
			foundMap = 1;

			// get ready to change to it
			set_cvar_string("amx_nextmap",lineData);

			// remember this map's line for next time
			num_to_str(line,strVal,9);
			set_localinfo("gg_cycle_num",strVal);

			break;
		}

		line++;
	}
	if(file) fclose(file);

	// we didn't find next map
	if(!foundMap)
	{
		// reset line number to first (it's zero-based)
		set_localinfo("gg_cycle_num","0");

		// no maps listed, go to current
		if(!firstMap[0]) set_cvar_string("amx_nextmap",currentMap);

		// go to first map listed
		else set_cvar_string("amx_nextmap",firstMap);
	}

	return 1;
}

// go to amx_nextmap
/**
 * Handle goto nextmap processing.
 */
public goto_nextmap()
{
	// Only GunGame-completed matches are subject to this gate. Other map
	// changes (admin/engine/external plugins) are not intercepted here.
	if(won && gg_backend==1)
	{
		new Float:elapsed = get_gametime() - gg_health_match_started;
		new failures = gg_health_failed - gg_health_match_failed;
		new bool:pending = (gg_health_pending > 0 || gg_sql_save_pending || gg_rating_sql_pending || gg_win_sql_pending || gg_history_write_pending || gg_history_queue_count > 0);
		if(elapsed < 10.0 || (pending && elapsed < 30.0))
		{
			if(!gg_health_transition_logged)
			{
				gg_log("sql","[GG-SQL-HEALTH] map transition deferred: elapsed=%.1f pending=%d save=%d rating=%d motd=%d",elapsed,gg_health_pending,gg_sql_save_pending,gg_rating_sql_pending,gg_win_sql_pending);
				gg_health_transition_logged = true;
			}
			set_task_ex(1.0,"goto_nextmap");
			return;
		}
		if((pending || failures) && !gg_health_transition_timeout_logged)
		{
			gg_log("critical","[GG-SQL-HEALTH] map transition UNVERIFIED: elapsed=%.1f pending=%d failures=%d save=%d rating=%d motd=%d",elapsed,gg_health_pending,failures,gg_sql_save_pending,gg_rating_sql_pending,gg_win_sql_pending);
			if(gg_history_queue_count > 0)
				gg_log("critical","[GG-HISTORY] map transition may lose %d uncommitted match-history rows",gg_history_queue_count);
			gg_health_transition_timeout_logged = true;
		}
		else if(!pending && !failures && !gg_health_transition_logged)
			gg_log("sql","[GG-SQL-HEALTH] map transition: 10s elapsed; tracked SQL callbacks drained successfully");
	}
	if(gg_mapchange_dispatched)
	{
		gg_log("gungame","[GG-LIFECYCLE] duplicate mapchange dispatch ignored iteration=%d",mapIteration);
		return;
	}
	// External map managers own their own map selection. Do not validate
	// amx_nextmap until GunGame actually uses the native changelevel fallback.
	new mapCycleFile[64];
	get_gg_mapcycle_file(mapCycleFile,charsmax(mapCycleFile));
	if(!mapCycleFile[0] || !file_exists(mapCycleFile))
	{
		new custom[256];
		get_pcvar_string(gg_changelevel_custom,custom,charsmax(custom));
		if(custom[0])
		{
			gg_mapchange_dispatched = true;
			gg_log("gungame","[GG-LIFECYCLE] handing map transition to custom command");
			server_cmd("%s",custom);
			return;
		}
	}

	if(galileoID != -1)
	{
		new functionId = get_func_id("map_change",galileoID);
		if(functionId != -1 && callfunc_begin_i(functionId,galileoID) == 1)
		{
			gg_mapchange_dispatched = true;
			gg_log("gungame","[GG-LIFECYCLE] handing map transition to Galileo");
			callfunc_end();
			return;
		}
	}

	// Only the native fallback reads amx_nextmap.
	new nextMap[32];
	get_cvar_string("amx_nextmap",nextMap,charsmax(nextMap));
	if(!nextMap[0] || !is_map_valid(nextMap))
	{
		new currentMap[32];
		get_mapname(currentMap,charsmax(currentMap));
		if(!currentMap[0] || !is_map_valid(currentMap))
		{
			gg_log("critical","[GG-LIFECYCLE] no valid map for native changelevel; dispatch skipped");
			return;
		}
		gg_log("critical","[GG-LIFECYCLE] invalid amx_nextmap; using current map '%s'",currentMap);
		copy(nextMap,charsmax(nextMap),currentMap);
	}
	gg_mapchange_dispatched = true;
	gg_log("gungame","[GG-LIFECYCLE] native changelevel %s",nextMap);
	server_cmd("changelevel %s",nextMap);
}

// find a player's weapon entity

// ============================================================================
// WEAPON, STRING AND TEAM UTILITY FUNCTIONS
// ============================================================================

/**
 * Retrieve weapon ent.
 */
stock get_weapon_ent(id,wpnid=0,wpnName[]="")
{
	// who knows what wpnName will be
	static newName[24];

	// need to find the name
	if(wpnid) get_weaponname(wpnid,newName,23);

	// go with what we were told
	else copy(newName,23,wpnName);

	// prefix it if we need to
	if(!equal(newName,"weapon_",7))
		format(newName,23,"weapon_%s",newName);

	return fm_find_ent_by_owner(maxPlayers,newName,id);
}

// counts number of chars in a string, by (probably) Twilight Suzuka
/**
 * Count str.
 */
stock str_count(str[],searchchar)
{
	new i = 0;
	new maxlen = strlen(str);
	new count = 0;

	for(i=0;i<=maxlen;i++)
	{
		if(str[i] == searchchar)
			count++;
	}
	return count;
}

// find the nth occurance of a character in a string, based on str_count
/**
 * Find str num.
 */
stock str_find_num(str[],searchchar,number)
{
	new i;
	new maxlen = strlen(str);
	new found = 0;

	for(i=0;i<=maxlen;i++)
	{
		if(str[i] == searchchar)
		{
			if(++found == number)
				return i;
		}
	}
	return -1;
}

// works like contain, but looks only for a specific character
/**
 * Handle contain char processing.
 */
stock contain_char(str[],chara)
{
	new i;
	while(str[i] != 0)
	{
		if(str[i] == chara) return i;
		i++;
	}
	return -1;
}

// cuts a snippet out of a string
/**
 * Remove snippet.
 */
stock remove_snippet(string[],strLen,start,end)
{
	new i, newpos;
	for(i=start;i<strLen;i++)
	{
		if(!string[i]) break;
		newpos = i + end - start + 1;

		if(newpos >= strLen) string[i] = 0;
		else string[i] = string[newpos];
	}

	return 1;
}

// gets a player id that triggered certain logevents, by VEN
/**
 * Retrieve loguser index.
 */
stock get_loguser_index()
{
	static loguser[80], name[32];
	read_logargv(0,loguser,79);
	parse_loguser(loguser,name,31);

	return get_user_index(name);
}

// checks if a space is vacant, by VEN
/**
 * Handle is hull vacant processing.
 */
stock bool:is_hull_vacant(const Float:origin[3],hull)
{
	new tr = 0;
	engfunc(EngFunc_TraceHull,origin,origin,0,hull,0,tr);

	if(!get_tr2(tr,TR_StartSolid) && !get_tr2(tr,TR_AllSolid) && get_tr2(tr,TR_InOpen))
		return true;

	return false;
}

// gets a weapon's category, just a shortcut to the weaponSlots table basically
/**
 * Retrieve weapon category.
 */
stock get_weapon_category(id=0,name[]="")
{
	if(name[0])
	{
		if(equal(name,"weapon_",7)) id = get_weaponid(name);
		else
		{
			static newName[24];
			formatex(newName,23,"weapon_%s",name);
			id = get_weaponid(newName);
		}
	}

	if(id < 1 || id > 30) return -1;
	return weaponSlots[id];
}

// if a player is allowed to score (at least 1 rival player)
/**
 * Handle can score processing.
 */
stock can_score(id)
{
	if(!is_user_connected(id)) return 0;

	new penalty = get_pcvar_num(gg_tk_penalty);
	for(new player=1;player<=maxPlayers;player++)
	{
		// this player is on a real team, and he's on the opposite team, or we are playing FFA
		if( player != id && is_user_connected(player) && on_valid_team(player) && (penalty < 0 || cs_get_user_team(id) != cs_get_user_team(player)) )
				return 1;
	}

	return 0;
}

// returns 1 if there are only bots in the server, 0 if not
/**
 * Handle only bots processing.
 */
stock only_bots()
{
	new player;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && !is_user_bot(player))
			return 0;
	}

	// didn't find any humans
	return 1;
}

// gives a player a weapon efficiently
/**
 * Handle the give weapon HamSandwich hook.
 */
stock ham_give_weapon(id,const weapon[])
{
	if(!equal(weapon,"weapon_",7)) return 0;

	new wEnt = engfunc(EngFunc_CreateNamedEntity,engfunc(EngFunc_AllocString,weapon));
	if(!pev_valid(wEnt)) return 0;

	set_pev(wEnt,pev_spawnflags,SF_NORESPAWN);
	dllfunc(DLLFunc_Spawn,wEnt);

	if(!ExecuteHamB(Ham_AddPlayerItem,id,wEnt))
	{
		if(pev_valid(wEnt)) set_pev(wEnt,pev_flags,pev(wEnt,pev_flags) | FL_KILLME);
		return 0;
	}

	ExecuteHamB(Ham_Item_AttachToPlayer,wEnt,id)
	return 1;
}

// takes a weapon from a player efficiently
/**
 * Handle the strip weapon HamSandwich hook.
 */
stock ham_strip_weapon(id,const weapon[])
{
	if(!equal(weapon,"weapon_",7)) return 0;

	new wId = get_weaponid(weapon);
	if(!wId) return 0;

	new wEnt;
	while((wEnt = engfunc(EngFunc_FindEntityByString,wEnt,"classname",weapon)) && pev(wEnt,pev_owner) != id) {}
	if(!wEnt) return 0;

	if(get_user_weapon(id) == wId) ExecuteHamB(Ham_Weapon_RetireWeapon,wEnt);

	gg_shot_before_refill(id,wEnt,0);
	if(!ExecuteHamB(Ham_RemovePlayerItem,id,wEnt))
	{
		if(gg_shot_entity[id]==wEnt && pev_valid(wEnt)) gg_shot_clip[id]=cs_get_weapon_ammo(wEnt);
		return 0;
	}
	ExecuteHamB(Ham_Item_Kill,wEnt);

	set_pev(id,pev_weapons,pev(id,pev_weapons) & ~(1<<wId));

	if(wId == CSW_C4)
	{
		cs_set_user_plant(id,0,0);
		cs_set_user_bpammo(id,CSW_C4,0);
	}
	else if(wId == CSW_SMOKEGRENADE || wId == CSW_FLASHBANG || wId == CSW_HEGRENADE)
		cs_set_user_bpammo(id,wId,0);

	return 1;
}

// gets the weapon that a killer used, just like CHalfLifeMultiplay::DeathNotice
/**
 * Retrieve killer weapon.
 */
stock get_killer_weapon(killer,inflictor,retVar[],retLen)
{
	static killer_weapon_name[32];
	killer_weapon_name = "world"; // by default, the player is killed by the world

	if(pev_valid(killer) && (pev(killer,pev_flags) & FL_CLIENT))
	{
		if(pev_valid(inflictor))
		{
			if(inflictor == killer)
			{
				// if the inflictor is the killer, then it must be their current weapon doing the damage
				new weapon = get_user_weapon(killer);
				get_weaponname(weapon,killer_weapon_name,31);
			}
			else pev(inflictor,pev_classname,killer_weapon_name,31); // it's just that easy
		}
	}
	else
	{
		if(pev_valid(killer)) pev(inflictor,pev_classname,killer_weapon_name,31);
		else if(killer == 0) killer_weapon_name = "worldspawn";
	}

	// strip the monster_* or weapon_* from the inflictor's classname
	if(equal(killer_weapon_name,"weapon_",7))
		copy(killer_weapon_name,31,killer_weapon_name[7]);
	else if(equal(killer_weapon_name,"monster_",8))
		copy(killer_weapon_name,31,killer_weapon_name[8]);
	else if(equal(killer_weapon_name,"func_",5))
		copy(killer_weapon_name,31,killer_weapon_name[5]);

	// output
	copy(retVar,retLen,killer_weapon_name);
}

// gets a team's color
/**
 * Retrieve team color.
 */
stock get_team_color(CsTeams:team,ret[],retLen)
{
	switch(team)
	{
		case CS_TEAM_T: return formatex(ret,retLen,"FF3F3F");
		case CS_TEAM_CT: return formatex(ret,retLen,"99CCFF");
	}

	return formatex(ret,retLen,"FFFFFF");
}

// gets the name of a team
/**
 * Retrieve team name.
 */
stock get_team_name(CsTeams:team,ret[],retLen)
{
	switch(team)
	{
		case CS_TEAM_T: return formatex(ret,retLen,"TERRORIST");
		case CS_TEAM_CT: return formatex(ret,retLen,"CT");
		case CS_TEAM_SPECTATOR: return formatex(ret,retLen,"SPECTATOR");
	}

	return formatex(ret,retLen,"UNASSIGNED");
}

// gets the amount of players on a team
/**
 * Count team player.
 */
stock team_player_count(CsTeams:team)
{
	new player, count;
	for(player=1;player<=maxPlayers;player++)
	{
		if(is_user_connected(player) && cs_get_user_team(player) == team)
			count++;
	}

	return count;
}

// is this player on a valid team?
/**
 * Handle on valid team processing.
 */
on_valid_team(id)
{
	new CsTeams:team = cs_get_user_team(id);
	return (team == CS_TEAM_T || team == CS_TEAM_CT);
}

// gets a number's suffix. sort of bad, has to convert to string.
/**
 * Retrieve number suffix.
 */
stock get_number_suffix(number,ret[],retLen)
{
	static str[8];
	num_to_str(number,str,7);
	new len = strlen(str);

	if(number >= 10 && str[len-2] == '1') // second to last digit
		return formatex(ret,retLen,"th"); // 10-19 end in 'th

	switch(str[len-1]) // last digit
	{
		case '1': return formatex(ret,retLen,"st");
		case '2': return formatex(ret,retLen,"nd");
		case '3': return formatex(ret,retLen,"rd");
	}

	return formatex(ret,retLen,"th");
}


// Combat statistics. Separate from legacy points and wins.
stock bool:gg_combat_enabled()
{
	return ggActive && !won && !roundEnded && warmup <= 0 && get_pcvar_num(gg_combat_preview) != 0;
}

stock gg_combat_death(victim, killer, const weapon[])
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(1, "wip28_gg_combat_death");
	if (!gg_combat_enabled() || victim < 1 || victim > 32 || !is_user_connected(victim)) return;
	// Only a distinct living/connected identity may receive an assist.
	new helper=gg_assist_last_attacker[victim];
	if(helper>=1 && helper<=32 && helper!=killer && helper!=victim
		&& is_user_connected(helper) && gg_assist_last_userid[victim]==get_user_userid(helper)
		&& get_systime()-gg_assist_last_time[victim]<=10
		&& cs_get_user_team(helper)!=cs_get_user_team(victim)
		&& killer>=1 && killer<=32 && killer!=victim && is_user_connected(killer)
		&& cs_get_user_team(killer)!=cs_get_user_team(victim))
		{
			gg_season_gameplay_mutation(3, "assist_awarded");
			gg_mutq_capture_player_field(helper,"month_assists",gg_month_assists[helper],gg_month_assists[helper]+1);
			gg_month_assists[helper]++;
		}
	gg_assist_last_attacker[victim]=0;
	gg_assist_last_userid[victim]=0;
	gg_assist_last_time[victim]=0;
	gg_season_gameplay_mutation(4, "combat_death");
	gg_progress_add(gg_progress_open(victim),GP_DEATHS,1);
	gg_mutq_write_combat(victim,GCP_DEATHS,gg_combat[victim][GCP_DEATHS] + 1);
	gg_mutq_write_combat(victim,GCP_KILLRUN,0);
	gg_mutq_write_combat(victim,GCP_DEATHRUN,gg_combat[victim][GCP_DEATHRUN] + 1);
	gg_mutq_write_combat(victim,GCP_WORSTDEATH,max(gg_combat[victim][GCP_WORSTDEATH], gg_combat[victim][GCP_DEATHRUN]));
	if (killer == victim)
	{
		gg_mutq_write_combat(victim,GCP_SUICIDES,gg_combat[victim][GCP_SUICIDES] + 1);
		return;
	}
	if (killer < 1 || killer > 32 || !is_user_connected(killer)) return;
	if (cs_get_user_team(killer) == cs_get_user_team(victim))
	{
		gg_mutq_write_combat(killer,GCP_TEAMKILLS,gg_combat[killer][GCP_TEAMKILLS] + 1);
		return;
	}
	gg_progress_add(gg_progress_open(killer),GP_KILLS,1);
	gg_mutq_write_combat(killer,GCP_KILLS,gg_combat[killer][GCP_KILLS] + 1);
	gg_mutq_write_combat(killer,GCP_DEATHRUN,0);
	gg_mutq_write_combat(killer,GCP_KILLRUN,gg_combat[killer][GCP_KILLRUN] + 1);
	gg_mutq_write_combat(killer,GCP_BESTKILL,max(gg_combat[killer][GCP_BESTKILL], gg_combat[killer][GCP_KILLRUN]));
	if (equal(weapon, KNIFE)) gg_mutq_write_combat(killer,GCP_KNIFE,gg_combat[killer][GCP_KNIFE] + 1);
	if (equal(weapon, HEGRENADE)) gg_mutq_write_combat(killer,GCP_GRENADE,gg_combat[killer][GCP_GRENADE] + 1);
}

stock gg_combat_show(id)
{
	if(!gg_combat_loaded[id]) { client_print(id, print_chat, "[GG combat] Persistent statistics not loaded yet."); return; }
	new Float:ratio = float(gg_combat_total(id,GCP_KILLS)) / float(max(1, gg_combat_total(id,GCP_DEATHS)));
	client_print(id, print_chat, "[GG combat] Stored + current: Kills %d | Deaths %d | KD %.2f", gg_combat_total(id,GCP_KILLS), gg_combat_total(id,GCP_DEATHS), ratio);
	client_print(id, print_chat, "[GG combat] Shots %d | Successful %d | Accuracy %.2f%% | HS %.2f%%", gg_combat_total(id,GCP_SHOTS), gg_combat_total(id,GCP_SHOTS_HIT), gg_combat_percent(gg_combat_total(id,GCP_SHOTS_HIT),gg_combat_total(id,GCP_SHOTS_MEASURED)), gg_combat_percent(gg_combat_total(id,GCP_HEADSHOTS),gg_combat_total(id,GCP_KILLS)));
	client_print(id, print_chat, "[GG combat] Suicides %d | Team kills %d | Knife %d | Grenade %d", gg_combat_total(id,GCP_SUICIDES), gg_combat_total(id,GCP_TEAMKILLS), gg_combat_total(id,GCP_KNIFE), gg_combat_total(id,GCP_GRENADE));
	client_print(id, print_chat, "[GG combat] Knife level gains %d | Losses %d | Best kills %d | Worst deaths %d", gg_combat_total(id,GCP_STOLEN), gg_combat_total(id,GCP_LOST), gg_combat_total(id,GCP_BESTKILL), gg_combat_total(id,GCP_WORSTDEATH));
}

stock Float:gg_combat_percent(numerator, denominator)
{
	if(denominator<=0 || numerator<=0) return 0.0;
	return 100.0*float(min(numerator,denominator))/float(denominator);
}
stock gg_combat_total(id, field)
{
	if(field == GCP_BESTKILL || field == GCP_WORSTDEATH) return max(gg_combat_base[id][field],gg_combat[id][field]);
	return gg_combat_base[id][field]+gg_combat[id][field];
}
stock gg_combat_path(id,path[],size)
{
	new dir[192], key[65], pos;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame");
	if(!dir_exists(dir)) mkdir(dir);
	add(dir,charsmax(dir),"/combat");
	if(!dir_exists(dir)) mkdir(dir);
	for(new i=0;gg_combat_auth[id][i];i++) pos += formatex(key[pos],charsmax(key)-pos,"%02x",gg_combat_auth[id][i]&255);
	formatex(path,size,"%s/%s.dat",dir,key);
	if(!file_exists(path))
	{
		new old[256], root[192]; get_datadir(root,charsmax(root));
		formatex(old,charsmax(old),"%s/gungame_combat/%s.dat",root,key);
		if(file_exists(old) && !rename_file(old,path,1)) copy(path,size,old);
	}
}
stock gg_combat_load(id,const auth[])
{
	if(!get_pcvar_num(gg_combat_preview) || !auth[0] || equal(auth,"BOT") || equal(auth,"STEAM_ID_PENDING") || equal(auth,"VALVE_ID_PENDING")) return;
	if(gg_combat_loaded[id] || gg_combat_loading[id] || (gg_combat_auth[id][0] && gg_backend==1 && !sqlInit)) return;
	copy(gg_combat_auth[id],31,auth);
	if(gg_backend==0)
	{
		new path[256]; gg_combat_path(id,path,charsmax(path));
		new f=fopen(path,"rb");
		if(f)
		{
			new bytes=file_size(path,0);
			if(bytes!=40 && bytes!=64 && bytes!=80 && bytes!=84 && bytes!=92) { fclose(f); gg_log("error","Invalid combat file: %s",path); return; }
			for(new i=0;i<sizeof gg_combat_fields && i*4<bytes;i++) fread(f,gg_combat_base[id][gg_combat_fields[i]],BLOCK_INT);
			fclose(f);
		}
		gg_combat_loaded[id]=true;
	}
	else if(gg_backend==1 && sqlInit)
	{
		new escaped[64], query[1024], len, payload[2];
		if(gg_sql_quote(escaped,charsmax(escaped),auth)<0) return;
		len=formatex(query,charsmax(query),"SELECT ");
		for(new i=0;i<sizeof gg_combat_fields;i++) len+=formatex(query[len],charsmax(query)-len,"%s%s",i?",":"",gg_combat_columns[i]);
		formatex(query[len],charsmax(query)-len," FROM `%s` WHERE authid='%s' AND serverip='%s'",sqlCombatTable,escaped,serverip);
		payload[0]=id; payload[1]=++gg_combat_generation[id];
		gg_combat_loading[id]=true;
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		gg_health_track(); SQL_ThreadQuery(tuple,"gghcb1",query,payload,sizeof payload);
	}
}
public gg_combat_read(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(size!=2) return;
	new id=data[0];
	if(id<1 || id>32 || data[1]!=gg_combat_generation[id]) return;
	gg_combat_loading[id]=false;
	if(failstate) { gg_log("error","Combat read failed: %i %s",errnum,error); return; }
	if(SQL_NumResults(result)) for(new i=0;i<sizeof gg_combat_fields;i++) gg_combat_base[id][gg_combat_fields[i]]=SQL_ReadResult(result,i);
	gg_combat_loaded[id]=true;
}

// Durable SQL intent independent of optional health persistence.
new bool:gg_combat_replay_busy;
new gg_combat_replay_path[448], gg_combat_replay_next;
stock bool:gg_combat_journal_root(path[],limit)
{
	new root[256], key[128];
	get_datadir(root,charsmax(root));
	add(root,charsmax(root),"/gungame");
	if(!gg_ensure_directory(root)) return false;
	add(root,charsmax(root),"/combat_pending");
	if(!gg_ensure_directory(root)) return false;
	gg_identity_hex(serverip,key,charsmax(key));
	formatex(path,limit,"%s/%s",root,key);
	return gg_ensure_directory(path);
}
// One durable local intent per server. Absolute totals make replay idempotent.
stock bool:gg_combat_dual_finish(const root[])
{
	new pending[448],path[256],temp[260],key[41],dest[448],line[32];
	static statement[2048];
	new values[sizeof gg_combat_fields];
	formatex(pending,charsmax(pending),"%s/dual.pending",root);
	if(!file_exists(pending)) return true;
	new f=fopen(pending,"rt"); if(!f) return false;
	fgets(f,statement,charsmax(statement)); trim(statement);
	fgets(f,key,charsmax(key)); trim(key);
	fgets(f,path,charsmax(path)); trim(path);
	new bool:valid=(strlen(key)==40 && path[0] && contain(statement,"CALL gg_combat_checkpoint_v1('")==0 && equal(statement[30],key,40) && statement[70]==39);
	for(new i=0;i<sizeof gg_combat_fields;i++)
	{
		line[0]=0; fgets(f,line,charsmax(line)); trim(line);
		if(!line[0] || !is_str_num(line)) valid=false;
		values[i]=str_to_num(line);
	}
	fclose(f);
	if(!valid) return false;
	formatex(temp,charsmax(temp),"%s.tmp",path);
	f=fopen(temp,"wb"); if(!f) return false;
	for(new i=0;i<sizeof gg_combat_fields;i++)
		if(!FileWriteInt32(f,values[i])) { valid=false; break; }
	fclose(f);
	if(!valid || file_size(temp,0)!=sizeof gg_combat_fields*4 || !rename_file(temp,path,1))
	{ delete_file(temp); return false; }
	formatex(dest,charsmax(dest),"%s/%s.cpj",root,key);
	if(file_exists(dest)) return false;
	return bool:rename_file(pending,dest,1);
}
stock bool:gg_combat_dual_intent(id,const root[],const key[],const statement[])
{
	new path[256],pending[448],temp[464],values[sizeof gg_combat_fields];
	gg_combat_path(id,path,charsmax(path));
	new f=fopen(path,"rb");
	if(f)
	{
		new bytes=file_size(path,0);
		if(bytes!=40 && bytes!=64 && bytes!=80 && bytes!=84 && bytes!=92) { fclose(f); return false; }
		for(new i=0;i<sizeof gg_combat_fields && i*4<bytes;i++)
			if(!FileReadInt32(f,values[i])) { fclose(f); return false; }
		fclose(f);
	}
	else if(file_exists(path)) return false;
	for(new i=0;i<sizeof gg_combat_fields;i++)
	{
		new delta=gg_combat[id][gg_combat_fields[i]];
		if(i==8 || i==9) values[i]=max(values[i],delta);
		else { if(values[i]<0 || delta>2147483647-values[i]) return false; values[i]+=delta; }
	}
	formatex(pending,charsmax(pending),"%s/dual.pending",root);
	formatex(temp,charsmax(temp),"%s.tmp",pending);
	if(file_exists(pending)) return false;
	f=fopen(temp,"wt"); if(!f) return false;
	new bool:valid=(fprintf(f,"%s^n%s^n%s^n",statement,key,path)>0);
	for(new i=0;i<sizeof gg_combat_fields;i++) if(fprintf(f,"%d^n",values[i])<=0) valid=false;
	fclose(f);
	static check[2048];
	f=fopen(temp,"rt"); if(!f) { delete_file(temp); return false; }
	fgets(f,check,charsmax(check)); trim(check); if(!equal(check,statement)) valid=false;
	fgets(f,check,charsmax(check)); trim(check); if(!equal(check,key)) valid=false;
	fgets(f,check,charsmax(check)); trim(check); if(!equal(check,path)) valid=false;
	for(new i=0;i<sizeof gg_combat_fields;i++)
	{
		new expected[32]; num_to_str(values[i],expected,charsmax(expected));
		check[0]=0; fgets(f,check,charsmax(check)); trim(check); if(!equal(check,expected)) valid=false;
	}
	fclose(f);
	if(!valid || !rename_file(temp,pending,1)) { delete_file(temp); return false; }
	// Intent is durable even if local replacement or promotion fails now.
	if(!gg_combat_dual_finish(root)) gg_log("critical","[GG-COMBAT] dual intent retained for recovery");
	return true;
}
stock bool:gg_combat_journal(id)
{
	new root[384],path[448],tmp[464],key[41],auth[65],server[128],tablehex[257];
	static statement[2048],check[2048];
	if(!gg_combat_journal_root(root,charsmax(root))) return false;
	if(!gg_combat_dual_finish(root)) return false;
	if(strlen(sqlCombatTable)>64) return false;
	for(new i=0;i<sizeof gg_combat_fields;i++) if(gg_combat[id][gg_combat_fields[i]]<0) return false;
	gg_identity_hex(sqlCombatTable,tablehex,charsmax(tablehex));
	gg_identity_hex(gg_combat_auth[id],auth,charsmax(auth));
	gg_identity_hex(serverip,server,charsmax(server));
	formatex(key,charsmax(key),"%08x%08x%08x%08x%08x",get_systime(),random_num(1,2147483646),random_num(1,2147483646),random_num(1,2147483646),random_num(1,2147483646));
	formatex(path,charsmax(path),"%s/%s.cpj",root,key);
	if(file_exists(path)) return false;
	new len=formatex(statement,charsmax(statement),"CALL gg_combat_checkpoint_v1('%s',0x%s,0x%s,0x%s",key,tablehex,auth,server);
	for(new i=0;i<sizeof gg_combat_fields;i++)
		len+=formatex(statement[len],charsmax(statement)-len,",%d",gg_combat[id][gg_combat_fields[i]]);
	add(statement,charsmax(statement),")");
	if(gg_dev_dual_active()) return gg_combat_dual_intent(id,root,key,statement);
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer");
	new f=fopen(tmp,"wt"); if(!f) return false;
	new written=fprintf(f,"%s^n",statement); fclose(f);
	if(written<=0) { delete_file(tmp); return false; }
	f=fopen(tmp,"rt"); if(!f) { delete_file(tmp); return false; }
	check[0]=0; fgets(f,check,charsmax(check)); fclose(f); trim(check);
	if(!equal(check,statement) || !rename_file(tmp,path,1)) { delete_file(tmp); return false; }
	return true;
}
stock gg_combat_replay_tick()
{
	if(gg_backend!=1 || !sqlInit || gg_combat_replay_busy || get_systime()<gg_combat_replay_next) return;
	new root[384],entry[128];
	static statement[2048];
	if(!gg_combat_journal_root(root,charsmax(root))) return;
	if(!gg_combat_dual_finish(root)) { gg_combat_replay_next=get_systime()+5; gg_log("critical","[GG-COMBAT] dual intent recovery failed"); return; }
	new dir=open_dir(root,entry,charsmax(entry)); if(!dir) return;
	do {
		if(strlen(entry)!=44 || !equal(entry[40],".cpj")) continue;
		new path[448]; formatex(path,charsmax(path),"%s/%s",root,entry);
		new f=fopen(path,"rt"); if(!f) continue;
		statement[0]=0; fgets(f,statement,charsmax(statement)); fclose(f); trim(statement);
		if(contain(statement,"CALL gg_combat_checkpoint_v1('")!=0 || strlen(statement)>=charsmax(statement)-1 || statement[strlen(statement)-1]!=')')
		{ gg_log("critical","[GG-COMBAT] malformed journal retained: %s",path); continue; }
		if(strlen(path)>=sizeof gg_combat_replay_path) continue;
		copy(gg_combat_replay_path,charsmax(gg_combat_replay_path),path);
		gg_combat_replay_busy=true;
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch");
		gg_health_track(); SQL_ThreadQuery(tuple,"gg_combat_replay_done",statement);
		break;
	} while(next_file(dir,entry,charsmax(entry)));
	close_dir(dir);
}
public gg_combat_replay_done(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(0,failstate,queuetime);
	if(failstate) { gg_combat_replay_next=get_systime()+5; gg_log("critical","[GG-COMBAT] checkpoint retained: %d %s",errnum,error); }
	else if(!delete_file(gg_combat_replay_path)) gg_log("critical","[GG-COMBAT] acknowledged journal could not be removed: %s",gg_combat_replay_path);
	gg_combat_replay_busy=false;
}
stock gg_combat_save(id, bool:disconnecting = false)
{
	gg_season_mutation_admit(1, "gg_combat_save");
	if(!gg_combat_auth[id][0]) return;
	new dirty;
	for(new i=0;i<sizeof gg_combat_fields;i++) if(gg_combat[id][gg_combat_fields[i]]) { dirty=1; break; }
	if(!dirty) return;
	if(gg_backend==1 && !gg_combat_loaded[id] && !disconnecting) return;
	if(gg_backend==0 && gg_combat_loaded[id])
	{
		new path[256], temp[260]; gg_combat_path(id,path,charsmax(path));
		formatex(temp,charsmax(temp),"%s.tmp",path);
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		new f=fopen(temp,"wb");
		if(!f) { gg_log("critical","Combat file open failed: %s",temp); return; }
		new bool:complete=true;
		for(new i=0;i<sizeof gg_combat_fields;i++)
			if(!FileWriteInt32(f,gg_combat_total(id,gg_combat_fields[i]))) { complete=false; break; }
		fclose(f);
		if(!complete || file_size(temp,0)!=sizeof gg_combat_fields*4)
		{ delete_file(temp); gg_log("critical","Combat file incomplete: %s",path); return; }
		if(!rename_file(temp,path,1)) { gg_log("critical","Combat file rename failed: %s",path); return; }
	}
	else if(gg_backend==1 && sqlCombatTable[0] && serverip[0])
	{
		if(!gg_combat_journal(id)) { gg_log("critical","[GG-COMBAT] checkpoint not persisted slot=%d",id); return; }
	}
	else
	{
		if(disconnecting) gg_log("critical","Combat unsaved on disconnect: %s (backend unavailable or file not loaded)",gg_combat_auth[id]);
		return;
	}
	for(new i=0;i<sizeof gg_combat_fields;i++)
	{
		new field=gg_combat_fields[i];
		gg_combat_base[id][field]=gg_combat_total(id,field);
		gg_combat[id][field]=0;
	}
}

// Periodic checkpoint: two slots per second, one complete pass per minute.
// Manual flush and final lifecycle saves retain their immediate behavior.
public gg_combat_checkpoint_tick()
{
	static tick;
	if(gg_lt_shutdown || gg_mapchange_dispatched) return;
	gg_combat_replay_tick();
	gg_activity_replay_tick();
	if(++tick > 60) tick=1;
	if(tick==1) { gg_wr_save(); gg_rating_flush(); }
	if(!get_pcvar_num(gg_combat_preview) || tick>16) return;
	new first=(tick-1)*2+1;
	for(new id=first;id<first+2 && id<=maxPlayers;id++) gg_combat_checkpoint_player(id);
}

stock gg_combat_checkpoint_player(id)
{
	if(!is_user_connected(id) || gg_yapb_pending[id]) return;
	new auth[32];
	get_gg_authid(id,auth,charsmax(auth));
	gg_combat_load(id,auth);
	gg_activity_start(id,auth);
	gg_activity_save(id);
	gg_skill_save(id);
	gg_combat_save(id);
}

public gg_combat_checkpoint()
{
	gg_wr_save();
	gg_rating_flush();
	if(!get_pcvar_num(gg_combat_preview)) return;
	for(new id=1;id<=maxPlayers;id++) gg_combat_checkpoint_player(id);
}

// Development mirror: SQL primary, independent local combat totals.
stock bool:gg_dev_dual_active()
{
	return gg_backend == 1 && gg_backend_dual;
}
public gg_dev_status_cmd()
{
	server_print("[GG DEV] dual=%d backend=%d sqlReady=%d",gg_dev_dual_active(),gg_backend,sqlInit);
	server_print("[GG DEV] configured_backend=%d season_coordinator=%d reset_requested=%d ignore_bots=%d skill=%d",get_pcvar_num(gg_stats_backend),gg_lt_season_coordinator_enabled,get_pcvar_num(gg_stats_season_reset),get_pcvar_num(gg_ignore_bots),get_pcvar_num(gg_skill_enabled));
	server_print("[GG DEV] sql_pending=%d history_queue=%d history_write_pending=%d probe_pending=%d init_pending=%d",gg_health_pending,gg_history_queue_count,gg_history_write_pending,gg_sql_probe_pending,gg_sql_init_pending);
}
public gg_dev_flush_cmd()
{
	if(!gg_dev_dual_active()) { server_print("[GG DEV] SQL-primary dual mode required"); return; }
	gg_combat_checkpoint();
	server_print("[GG DEV] Flush requested; SQL writes are asynchronous");
}
public gg_dev_compare_cmd()
{
	if(!gg_dev_dual_active() || !sqlInit) { server_print("[GG DEV] SQL-primary dual mode not ready"); return; }
	new arg[16], userid;
	read_argv(1,arg,charsmax(arg));
	userid=str_to_num(arg);
	for(new id=1;id<=maxPlayers;id++)
		if(is_user_connected(id) && (!userid || get_user_userid(id)==userid)) gg_dev_compare_player(id,2);
}
stock gg_dev_compare_player(id,mode)
{
	if(!gg_combat_loaded[id] || !gg_combat_auth[id][0]) return;
	new path[256], payload[3+sizeof gg_combat_fields], f, escaped[64], query[1024], len;
	gg_combat_path(id,path,charsmax(path));
	f=fopen(path,"rb");
	if(!f) { gg_log("development","[GG DEV] Missing file: %s",gg_combat_auth[id]); return; }
	new bytes=file_size(path,0);
	if((bytes!=40 && bytes!=64 && bytes!=80 && bytes!=84 && bytes!=92)) { fclose(f); gg_log("development","[GG DEV] Invalid file: %s",path); return; }
	payload[0]=id; payload[1]=gg_combat_generation[id]; payload[2]=mode;
	for(new i=0;i<sizeof gg_combat_fields && i*4<bytes;i++) fread(f,payload[3+i],BLOCK_INT);
	fclose(f);
	if(gg_sql_quote(escaped,charsmax(escaped),gg_combat_auth[id])<0) return;
	len=formatex(query,charsmax(query),"SELECT ");
	for(new i=0;i<sizeof gg_combat_fields;i++) len+=formatex(query[len],charsmax(query)-len,"%s%s",i?",":"",gg_combat_columns[i]);
	formatex(query[len],charsmax(query)-len,",kd_ratio FROM `%s` WHERE authid='%s' AND serverip='%s'",sqlCombatTable,escaped,serverip);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb3",query,payload,sizeof payload);
}
public gg_dev_compare_read(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(size!=3+sizeof gg_combat_fields) return;
	new id=data[0];
	if(id<1 || id>32 || data[1]!=gg_combat_generation[id]) return;
	if(failstate) { gg_log("development","[GG DEV] Compare SQL error: %d %s",errnum,error); return; }
	if(!SQL_NumResults(result)) { gg_log("development","[GG DEV] Missing SQL row: %s",gg_combat_auth[id]); return; }
	new differences, value;
	for(new i=0;i<sizeof gg_combat_fields;i++)
	{
		value=SQL_ReadResult(result,i);
		if(value!=data[3+i]) { differences++; gg_log("development","[GG DEV] %s %s file=%d sql=%d",gg_combat_auth[id],gg_combat_columns[i],data[3+i],value); }
	}
	new Float:ratio, Float:expected=float(data[3])/float(max(1,data[4]));
	new numeric[64];
	SQL_ReadResult(result,sizeof gg_combat_fields,numeric,charsmax(numeric)); ratio=str_to_float(numeric);
	if(floatabs(ratio-expected)>0.00001) { differences++; gg_log("development","[GG DEV] %s kd_ratio file=%.6f sql=%.6f",gg_combat_auth[id],expected,ratio); }
	if(differences || data[2]>=2) gg_log("development","[GG DEV] %s comparison: %d/%d matched (async snapshot)",gg_combat_auth[id],sizeof gg_combat_fields+1-differences,sizeof gg_combat_fields+1);
}

// Dedicated daily GunGame logs. Native engine events and AMXX runtime errors stay native.
stock bool:gg_log_prepare()
{
	if(!gg_log_dir[0])
	{
		get_localinfo("amxx_logs", gg_log_dir, charsmax(gg_log_dir));
		if(!gg_log_dir[0]) copy(gg_log_dir, charsmax(gg_log_dir), "addons/amxmodx/logs");
		add(gg_log_dir, charsmax(gg_log_dir), "/gungame");
	}
	if(!dir_exists(gg_log_dir)) mkdir(gg_log_dir);
	if(dir_exists(gg_log_dir)) return true;
	if(!gg_log_warned) { log_amx("[GunGame] ERROR: Cannot create dedicated log directory."); gg_log_warned = 1; }
	return false;
}

stock gg_log(const category[], const fmt[], any:...)
{
	new message[1024], day[9], path[256];
	vformat(message, charsmax(message), fmt, 3);
	if(!category[0] || !message[0]) return;
	new bool:critical = equal(category, "critical") != 0;
	if(critical) log_amx("[GunGame] ERROR: Critical operation failed. See GunGame error log.");
	if(!get_pcvar_num(gg_log_enabled) && !critical && !equal(category, "error")) return;
	if(!gg_log_prepare()) return;
	get_time("%Y%m%d", day, charsmax(day));
	if(critical) formatex(path, charsmax(path), "%s/L%s_error.log", gg_log_dir, day);
	else formatex(path, charsmax(path), "%s/L%s_%s.log", gg_log_dir, day, category);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new file = fopen(path, "at");
	if(!file)
	{
		if(!gg_log_warned) { log_amx("[GunGame] ERROR: Cannot open dedicated log file."); gg_log_warned = 1; }
		return;
	}
	new stamp[24]; get_time("%Y-%m-%d %H:%M:%S", stamp, charsmax(stamp));
	fprintf(file, "L %s: %s^n", stamp, message);
	fclose(file);
}

stock gg_log_prune()
{
	new days = get_pcvar_num(gg_log_retention);
	if(!get_pcvar_num(gg_log_enabled) || days <= 0 || !gg_log_prepare()) return;
	if(days > 3650) days = 3650;
	new cutoff = get_systime() - days * 86400;
	new filename[128], path[256], date[9];
	new const categories[][] = {"gungame", "sql", "stats", "ranking", "cache", "motd", "development", "error", "handicap", "spawn"};
	new dir = open_dir(gg_log_dir, filename, charsmax(filename));
	if(!dir) return;
	do
	{
		for(new i=0; i<sizeof categories; i++)
		{
			new n = strlen(categories[i]);
			if(strlen(filename) != n+14 || filename[0] != 'L' || filename[9] != '_' || !equal(filename[10], categories[i], n) || !equal(filename[10+n], ".log")) continue;
			copy(date, 8, filename[1]);
			new bool:valid = true;
			for(new j=0;j<8;j++) if(date[j] < '0' || date[j] > '9') valid = false;
			if(!valid) continue;
			new timestamp = parse_time(date, "%Y%m%d");
			if(timestamp > 0 && timestamp + 86400 <= cutoff)
			{
				formatex(path, charsmax(path), "%s/%s", gg_log_dir, filename);
				delete_file(path);
			}
		}
	} while(next_file(dir, filename, charsmax(filename)));
	close_dir(dir);
}

stock bool:gg_combat_table_valid()
{
	new len = strlen(sqlCombatTable);
	if(!len || len > 64 || equali(sqlCombatTable, sqlTable) || equali(sqlCombatTable, sqlStreakTable) || equali(sqlCombatTable, sqlPlayersTable)) return false;
	for(new i=0;i<len;i++)
	{
		new c = sqlCombatTable[i];
		if(!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_')) return false;
	}
	return true;
}

// Experimental rating input journal. No rating points are awarded by this code.
stock bool:gg_rating_table_valid()
{
	new n=strlen(sqlRatingEventsTable);
	if(!n || n>64 || equali(sqlRatingEventsTable,sqlTable) || equali(sqlRatingEventsTable,sqlCombatTable) || equali(sqlRatingEventsTable,sqlStreakTable) || equali(sqlRatingEventsTable,sqlPlayersTable)) return false;
	for(new i=0;i<n;i++) { new c=sqlRatingEventsTable[i]; if(!((c>='a' && c<='z') || (c>='A' && c<='Z') || (c>='0' && c<='9') || c=='_')) return false; }
	return true;
}
stock gg_rating_event(killer,victim,const weapon[],teamplay,penalty)
{
	if(!get_pcvar_num(gg_rating_capture) || !gg_combat_enabled() || killer==victim || !gg_combat_auth[killer][0] || !gg_combat_auth[victim][0]) return;
	gg_season_gameplay_mutation(7, "rating_event");
	if(!gg_rating_session[0]) formatex(gg_rating_session,charsmax(gg_rating_session),"%d-%d-%d",get_systime(),random_num(1,2147483646),random_num(1,2147483646));
	new same = (cs_get_user_team(killer)==cs_get_user_team(victim));
	// Distinct client slots may share a YaPB fake SteamID.
	// Never treat this as a rated duel or as a suicide. Retain the event
	// for diagnosis, but mark it ineligible for rating/aggregate replay.
	new identity_collision = (killer != victim && equal(gg_combat_auth[killer],gg_combat_auth[victim]));
	if(identity_collision)
		gg_log("development","[GG ID COLLISION] killer slot=%d userid=%d victim slot=%d userid=%d auth=%s; rating event excluded",killer,get_user_userid(killer),victim,get_user_userid(victim),gg_combat_auth[killer]);
	new map[64]; get_mapname(map,charsmax(map));
	if(contain(gg_combat_auth[killer],",")!=-1 || contain(gg_combat_auth[victim],",")!=-1 || contain(map,",")!=-1 || contain(gg_combat_auth[killer],"^n")!=-1 || contain(gg_combat_auth[victim],"^n")!=-1 || contain(gg_combat_auth[killer],"^"")!=-1 || contain(gg_combat_auth[victim],"^"")!=-1) { gg_log("error","Rating journal unsupported identity characters"); return; }
	new row[768], rating[256], rules[64];
	gg_rating_ruleset(rules,charsmax(rules));
	if(!same && !identity_collision) gg_skill_duel(killer,victim,weapon,rating,charsmax(rating));
	formatex(row,charsmax(row),"%s,%d,%d,%s,%s,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%s,%d,%d,%d,%d",gg_rating_session,++gg_rating_sequence,get_systime(),gg_combat_auth[killer],gg_combat_auth[victim],weapon,gg_rating_vweapon[victim],level[killer],level[victim],get_level_goal(level[killer],killer),get_level_goal(level[victim],victim),score[killer],score[victim],is_user_bot(killer),is_user_bot(victim),same,(!identity_collision && (!same || penalty<0)),teamplay,get_pcvar_num(gg_dm),map,get_user_health(killer),gg_rating_vhealth[victim],get_user_armor(killer),gg_rating_varmor[victim]);
	if(rating[0]) { add(row,charsmax(row),","); add(row,charsmax(row),rating); }
	else add(row,charsmax(row),",,,,,,,,");
	add(row,charsmax(row),","); add(row,charsmax(row),rules);
	// Local journal is the replay source even when SQL is unavailable.
	// Buffer local records too: flush at checkpoint or capacity.
	if(strlen(gg_rating_batch)+strlen(row)+2>=charsmax(gg_rating_batch)) gg_rating_flush();
	if(strlen(gg_rating_batch)+strlen(row)+2>=charsmax(gg_rating_batch)) { gg_log("critical","Rating journal full; event dropped"); return; }
	add(gg_rating_batch,charsmax(gg_rating_batch),row); add(gg_rating_batch,charsmax(gg_rating_batch),"^n"); gg_rating_batch_count++;

}
stock gg_rating_flush()
{
	gg_season_mutation_admit(2, "gg_rating_flush");
	if(!gg_rating_batch_count) return;
	new dir[192],path[256]; get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame"); if(!dir_exists(dir)) mkdir(dir);
	add(dir,charsmax(dir),"/rating"); if(!dir_exists(dir)) mkdir(dir);
	formatex(path,charsmax(path),"%s/%s.csv",dir,gg_rating_session);
	// Durable local journal is also the SQL recovery source.
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new before=file_exists(path)?file_size(path,0):0;
	if(before<0) return;
	new f=fopen(path,"ab"); if(!f) { gg_log("critical","Rating journal open failed: %s",path); return; }
	new expected=strlen(gg_rating_batch);
	fputs(f,gg_rating_batch); fclose(f);
	new written=file_size(path,0)-before;
	if(written!=expected)
	{
		if(written>0 && written<expected)
		{
			for(new i=0;i<=expected-written;i++) gg_rating_batch[i]=gg_rating_batch[i+written];
		}
		gg_log("critical","Rating journal incomplete: %d/%d bytes",written,expected); return;
	}
	gg_rating_batch[0]=0; gg_rating_batch_count=0;
}

// Read a bounded batch from the durable journal. Replaying a batch is safe
// because the existing primary key identifies each event uniquely.
public gg_rating_sql_tick()
{
	if(gg_backend!=1 || !sqlInit || gg_rating_sql_pending) return;
	gg_rating_flush();
	if(gg_rating_batch_count) return;
	new dir[192],path[256],cursor[256],offset,f,bytes;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame/rating");
	if(!gg_rating_completed_files) gg_rating_completed_files=TrieCreate();
	new active[128]; formatex(active,charsmax(active),"%s.csv",gg_rating_session);
	// Retain the directory position across ticks; never scan an unbounded
	// number of old CSV/offset entries on the game thread.
	for(new scanned=0;scanned<32;scanned++)
	{
		if(!gg_rating_selected[0])
		{
			if(!gg_rating_scan_handle)
			{
				gg_rating_scan_handle=open_dir(dir,gg_rating_scan_entry,charsmax(gg_rating_scan_entry));
				if(!gg_rating_scan_handle) return;
			}
			copy(gg_rating_selected,charsmax(gg_rating_selected),gg_rating_scan_entry);
			new more=next_file(gg_rating_scan_handle,gg_rating_scan_entry,charsmax(gg_rating_scan_entry));
			if(!more) { close_dir(gg_rating_scan_handle); gg_rating_scan_handle=0; }
			new n=strlen(gg_rating_selected);
			if(n<5 || !equal(gg_rating_selected[n-4],".csv") || (gg_rating_completed_files && TrieKeyExists(gg_rating_completed_files,gg_rating_selected)))
			{
				gg_rating_selected[0]=0;
				if(!more) return;
				continue;
			}
		}
		formatex(path,charsmax(path),"%s/%s",dir,gg_rating_selected);
		formatex(cursor,charsmax(cursor),"%s.offset",path);
		offset=0;
		f=fopen(cursor,"rb");
		if(f) { if(file_size(cursor,0)!=4 || !FileReadInt32(f,offset)) offset=0; fclose(f); }
		bytes=file_size(path,0);
		if(offset<0 || offset>bytes) offset=0;
		if(bytes>=0 && offset<bytes) break;
		if(bytes>=0 && offset==bytes && !equal(gg_rating_selected,active) && gg_rating_completed_files) TrieSetCell(gg_rating_completed_files,gg_rating_selected,1);
		gg_rating_selected[0]=0;
		path[0]=0;
		if(!gg_rating_scan_handle) return;
	}
	if(!path[0] || !gg_rating_selected[0] || offset>=bytes) return;
	f=fopen(path,"rb"); if(!f) return;
	fseek(f,offset,SEEK_SET);
	new row[768],fields[33][64],len,count,pos,col,idx,c,escaped[128];
	len=formatex(gg_rating_sql_query,charsmax(gg_rating_sql_query),"INSERT INTO `%s` (serverip,session_id,seq,event_time,killer,victim,kill_weapon,victim_weapon,killer_level,victim_level,killer_goal,victim_goal,killer_progress,victim_progress,killer_bot,victim_bot,teamkill,allowed,teamplay,deathmatch,map_name,killer_health,victim_health,killer_armor,victim_armor,killer_skill_before,victim_skill_before,killer_weapon_rating,victim_weapon_rating,skill_delta,expected_result,k_factor,model_version,ruleset_id) VALUES ",sqlRatingEventsTable);
	while(count<20 && !feof(f))
	{
		row[0]=0; fgets(f,row,charsmax(row)); trim(row); if(!row[0]) break;
		col=0; idx=0; for(new j=0;j<33;j++) fields[j][0]=0;
		for(pos=0;row[pos];pos++)
		{
			c=row[pos];
			if(c==',')
			{
				col++;
				idx=0;
				if(col>=33) break;
			}
			else
			{
				if(idx>=63)
				{
					col=33;
					break;
				}
				fields[col][idx++]=c;
				fields[col][idx]=0;
			}
		}
		if(col!=23 && col!=31 && col!=32) { gg_log("error","Invalid rating CSV row at offset %d",offset); fclose(f); return; }
		len+=formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len,"%s('%s'",count?",":"",serverip);
		for(new j=0;j<33;j++)
		{
			if(j>col || (j>=24 && !fields[j][0])) { len+=formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len,",NULL"); continue; }
			if(j>=24 && j<=30) { len+=formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len,",%.6f",str_to_float(fields[j])); continue; }
			if(j==0 || j==3 || j==4 || j==5 || j==19 || j==31 || j==32)
			{
				if(gg_sql_quote(escaped,charsmax(escaped),fields[j])<0) { fclose(f); return; }
				len+=formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len,",'%s'",escaped);
			}
			else len+=formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len,",%d",str_to_num(fields[j]));
		}
		len+=formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len,")"); count++;
	}
	new payload[2]; payload[0]=ftell(f); payload[1]=count; fclose(f);
	if(!count) return;
	formatex(gg_rating_sql_query[len],charsmax(gg_rating_sql_query)-len," ON DUPLICATE KEY UPDATE seq=VALUES(seq)");
	copy(gg_rating_sql_cursor,charsmax(gg_rating_sql_cursor),cursor);
	gg_rating_sql_pending=1;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb5",gg_rating_sql_query,payload,sizeof payload);
}
public gg_rating_sql_done(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	gg_rating_sql_pending=0;
	if(failstate || size!=2) { gg_log("error","Rating SQL batch failed: %d %s",errnum,error); return; }
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new temp[260]; formatex(temp,charsmax(temp),"%s.tmp",gg_rating_sql_cursor);
	new f=fopen(temp,"wb"); if(!f) { gg_log("error","Rating SQL cursor write failed"); return; }
	new bool:written=FileWriteInt32(f,data[0]); fclose(f);
	if(!written || file_size(temp,0)!=4 || !rename_file(temp,gg_rating_sql_cursor,1)) { delete_file(temp); gg_log("error","Rating SQL cursor commit failed"); return; }
	if(gg_debug_active(gg_debug_dev,2)) gg_log("development","Rating SQL batch acknowledged: %d events",data[1]);
}

// Local activity snapshot, SQL monotonic mirror (one writer per server).
stock gg_activity_path(id,path[],size)
{
	new dir[192],key[65],pos;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame"); if(!dir_exists(dir)) mkdir(dir);
	add(dir,charsmax(dir),"/activity"); if(!dir_exists(dir)) mkdir(dir);
	for(new i=0;gg_activity_auth[id][i];i++) pos+=formatex(key[pos],charsmax(key)-pos,"%02x",gg_activity_auth[id][i]&255);
	formatex(path,size,"%s/%s.dat",dir,key);
}
// One replaceable absolute snapshot per player, independent of health.
new bool:gg_activity_replay_busy;
new gg_activity_replay_path[448], gg_activity_replay_values[8], gg_activity_replay_next;
stock bool:gg_activity_pending_root(path[],limit)
{
	new root[256],key[128];
	if(!serverip[0]) return false;
	get_datadir(root,charsmax(root));
	add(root,charsmax(root),"/gungame"); if(!gg_ensure_directory(root)) return false;
	add(root,charsmax(root),"/activity_pending"); if(!gg_ensure_directory(root)) return false;
	gg_identity_hex(serverip,key,charsmax(key));
	formatex(path,limit,"%s/%s",root,key);
	return gg_ensure_directory(path);
}
stock bool:gg_activity_read_file(const path[],values[],bool:legacy=false)
{
	new f=fopen(path,"rb"); if(!f) return false;
	new bytes=file_size(path,0),bool:ok=(bytes==32 || (legacy && bytes==24));
	arrayset(values,0,8);
	if(ok) for(new i=0;i<bytes/4;i++)
		if(!FileReadInt32(f,values[i]) || values[i]<0) { ok=false; break; }
	fclose(f);
	return ok;
}
stock bool:gg_activity_write_file(const path[],const values[])
{
	new temp[464],check[8];
	formatex(temp,charsmax(temp),"%s.tmp",path);
	new f=fopen(temp,"wb"); if(!f) return false;
	new bool:ok=true;
	for(new i=0;i<8;i++) if(!FileWriteInt32(f,values[i])) { ok=false; break; }
	fclose(f);
	if(ok) ok=gg_activity_read_file(temp,check);
	if(ok) for(new i=0;i<8;i++) if(check[i]!=values[i]) { ok=false; break; }
	if(!ok || !rename_file(temp,path,1)) { delete_file(temp); return false; }
	return true;
}
stock gg_activity_merge(values[],const other[])
{
	if(other[0] && (!values[0] || other[0]<values[0])) values[0]=other[0];
	for(new i=1;i<8;i++) values[i]=max(values[i],other[i]);
}
stock gg_activity_replay_tick()
{
	if(gg_backend!=1 || !sqlInit || gg_activity_replay_busy || get_systime()<gg_activity_replay_next || !gg_extended_table[6][0]) return;
	new root[384],entry[80],path[448],local[256],dirpath[192],values[8],old[8],server[128];
	if(!gg_activity_pending_root(root,charsmax(root))) return;
	new dir=open_dir(root,entry,charsmax(entry)); if(!dir) return;
	do {
		new len=strlen(entry)-4;
		if(len<2 || len>62 || len%2 || !equal(entry[len],".apj")) continue;
		new bool:valid=true;
		for(new i=0;i<len;i++) if(!((entry[i]>='0' && entry[i]<='9') || (entry[i]>='a' && entry[i]<='f'))) { valid=false; break; }
		if(!valid) continue;
		formatex(path,charsmax(path),"%s/%s",root,entry);
		if(!gg_activity_read_file(path,values)) { gg_log("critical","[GG-ACTIVITY] invalid journal retained: %s",path); continue; }
		entry[len]=0;
		get_datadir(dirpath,charsmax(dirpath)); add(dirpath,charsmax(dirpath),"/gungame/activity");
		if(!gg_ensure_directory(dirpath)) break;
		formatex(local,charsmax(local),"%s/%s.dat",dirpath,entry);
		if(file_exists(local)) {
			if(!gg_activity_read_file(local,old,true)) { gg_log("critical","[GG-ACTIVITY] invalid local file: %s",local); continue; }
			gg_activity_merge(old,values);
		} else for(new i=0;i<8;i++) old[i]=values[i];
		if(!gg_activity_write_file(local,old)) { gg_log("critical","[GG-ACTIVITY] local recovery failed: %s",local); continue; }
		gg_identity_hex(serverip,server,charsmax(server));
		static query[1536];
		formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,first_seen,last_seen,connections,online_time,play_time,spectator_time,matches_played,matches_completed) VALUES (0x%s,0x%s,%d,%d,%d,%d,%d,%d,%d,%d) ON DUPLICATE KEY UPDATE first_seen=IF(first_seen=0,VALUES(first_seen),LEAST(first_seen,VALUES(first_seen))),last_seen=GREATEST(last_seen,VALUES(last_seen)),connections=GREATEST(connections,VALUES(connections)),online_time=GREATEST(online_time,VALUES(online_time)),play_time=GREATEST(play_time,VALUES(play_time)),spectator_time=GREATEST(spectator_time,VALUES(spectator_time)),matches_played=GREATEST(matches_played,VALUES(matches_played)),matches_completed=GREATEST(matches_completed,VALUES(matches_completed))",gg_extended_table[6],entry,server,values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7]);
		copy(gg_activity_replay_path,charsmax(gg_activity_replay_path),path);
		for(new i=0;i<8;i++) gg_activity_replay_values[i]=values[i];
		gg_activity_replay_busy=true;
		gg_health_track(); SQL_ThreadQuery(tuple,"gg_activity_replay_done",query);
		break;
	} while(next_file(dir,entry,charsmax(entry)));
	close_dir(dir);
}
public gg_activity_replay_done(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(5,failstate,queuetime);
	gg_activity_replay_busy=false;
	if(failstate) { gg_activity_replay_next=get_systime()+5; gg_log("critical","[GG-ACTIVITY] checkpoint retained: %d %s",errnum,error); return; }
	new values[8];
	if(!gg_activity_read_file(gg_activity_replay_path,values)) return;
	for(new i=0;i<8;i++) if(values[i]!=gg_activity_replay_values[i]) return;
	if(!delete_file(gg_activity_replay_path)) gg_log("critical","[GG-ACTIVITY] acknowledged journal could not be removed");
}
stock gg_activity_start(id,const auth[])
{
	gg_season_mutation_admit(0, "wip28_03_gg_activity_start");
	if(!get_pcvar_num(gg_combat_preview) || !auth[0] || equal(auth,"BOT") || equal(auth,"STEAM_ID_PENDING") || equal(auth,"VALVE_ID_PENDING") || gg_activity_auth[id][0]) return;
	copy(gg_activity_auth[id],31,auth);
	new path[256]; gg_activity_path(id,path,charsmax(path));
	new bool:baseline=file_exists(path)!=0;
	if(baseline && !gg_activity_read_file(path,gg_activity_values[id],true))
	{ gg_activity_auth[id][0]=0; gg_log("critical","Invalid activity file: %s",path); return; }
	if(gg_backend==1)
	{
		new root[384],key[65],pending[448],values[8];
		if(!gg_activity_pending_root(root,charsmax(root))) { gg_activity_auth[id][0]=0; return; }
		gg_identity_hex(auth,key,charsmax(key));
		formatex(pending,charsmax(pending),"%s/%s.apj",root,key);
		if(file_exists(pending)) {
			if(!gg_activity_read_file(pending,values)) { gg_activity_auth[id][0]=0; gg_log("critical","[GG-ACTIVITY] invalid pending baseline"); return; }
			gg_activity_merge(gg_activity_values[id],values);
			baseline=true;
		}
		if(!baseline)
		{
			gg_activity_auth[id][0]=0;
			gg_activity_load_sql(id,auth);
			return;
		}
	}
	gg_activity_activate(id);
}
stock gg_activity_activate(id)
{
	new now=get_systime();
	if(!gg_activity_values[id][0]) gg_activity_values[id][0]=now;
	gg_month_time_base[id]=gg_activity_values[id][4];
	gg_activity_values[id][2]++;
	gg_activity_last[id]=now;
	gg_activity_team[id]=is_user_connected(id) ? (_:cs_get_user_team(id)) : 0;
	gg_weapon_extra_load(id);
	gg_weapon_time_switch(id,is_user_alive(id) ? get_user_weapon(id) : 0);
}
// Missing local baseline: do not start cumulative counters until SQL answers.
stock gg_activity_load_sql(id,const auth[])
{
	if(!sqlInit || gg_lt_shutdown || gg_mapchange_dispatched || !is_user_connected(id) || !gg_extended_table[6][0]) return;
	new userid=get_user_userid(id);
	if(gg_activity_load_userid[id]==userid || get_systime()<gg_activity_load_retry[id]) return;
	new key[65],server[128],query[512],payload[34];
	gg_identity_hex(auth,key,charsmax(key)); gg_identity_hex(serverip,server,charsmax(server));
	if(!key[0] || !server[0]) return;
	formatex(query,charsmax(query),"SELECT first_seen,last_seen,connections,online_time,play_time,spectator_time,matches_played,matches_completed FROM `%s` WHERE authid=0x%s AND serverip=0x%s",gg_extended_table[6],key,server);
	payload[0]=id; payload[1]=userid; copy(payload[2],31,auth);
	gg_activity_load_userid[id]=userid;
	gg_health_track(); SQL_ThreadQuery(tuple,"gg_activity_load_done",query,payload,sizeof payload);
}
public gg_activity_load_done(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	if(size!=34) return;
	new id=data[0];
	if(id<1 || id>32 || gg_activity_load_userid[id]!=data[1]) return;
	gg_activity_load_userid[id]=0;
	if(!is_user_connected(id) || get_user_userid(id)!=data[1] || gg_activity_auth[id][0] || gg_lt_shutdown || gg_mapchange_dispatched) return;
	new auth[32]; get_gg_authid(id,auth,charsmax(auth));
	if(!equal(auth,data[2])) return;
	gg_activity_load_retry[id]=get_systime()+5;
	if(failstate) { gg_log("critical","[GG-ACTIVITY] baseline load failed: %d %s",errnum,error); return; }
	new values[8];
	if(SQL_NumResults(query)>0)
	{
		if(SQL_NumResults(query)!=1 || !SQL_MoreResults(query)) return;
		for(new i=0;i<8;i++) { values[i]=SQL_ReadResult(query,i); if(values[i]<0) return; }
	}
	copy(gg_activity_auth[id],31,auth);
	new path[256]; gg_activity_path(id,path,charsmax(path));
	if(!gg_activity_write_file(path,values)) { gg_activity_auth[id][0]=0; gg_log("critical","[GG-ACTIVITY] baseline persistence failed"); return; }
	for(new i=0;i<8;i++) gg_activity_values[id][i]=values[i];
	gg_activity_activate(id);
	gg_activity_save(id);
}
stock gg_activity_account(id)
{
	gg_season_mutation_admit(0, "wip28_03_gg_activity_account");
	if(!gg_activity_auth[id][0]) return;
	new now=get_systime(),elapsed=max(0,now-gg_activity_last[id]);
	gg_activity_last[id]=now;
	gg_activity_values[id][1]=now;
	gg_activity_values[id][3]+=elapsed;
	if(gg_activity_team[id]==1 || gg_activity_team[id]==2)
	{
		gg_activity_values[id][4]+=elapsed;
		if(elapsed && get_pcvar_num(gg_skill_enabled) && (!get_pcvar_num(gg_ignore_bots) || !is_user_bot(id)) && gg_skill_load(id))
			gg_history_playtime(id,now-elapsed,now);
	}
	else if(gg_activity_team[id]==3) gg_activity_values[id][5]+=elapsed;
}
stock gg_activity_save(id)
{
	gg_season_mutation_admit(3, "gg_activity_save");
	if(!gg_activity_auth[id][0]) return;
	gg_activity_account(id);
	if(is_user_connected(id)) gg_activity_team[id]=_:cs_get_user_team(id);
	gg_weapon_time_switch(id,is_user_alive(id) ? get_user_weapon(id) : 0);
	gg_weapon_extra_save(id);
	new path[256]; gg_activity_path(id,path,charsmax(path));
	if(gg_backend==1)
	{
		new root[384],key[65],pending[448];
		if(!gg_activity_pending_root(root,charsmax(root))) { gg_log("critical","[GG-ACTIVITY] journal directory unavailable"); return; }
		gg_identity_hex(gg_activity_auth[id],key,charsmax(key));
		formatex(pending,charsmax(pending),"%s/%s.apj",root,key);
		if(!gg_activity_write_file(pending,gg_activity_values[id])) { gg_log("critical","[GG-ACTIVITY] checkpoint not persisted"); return; }
	}
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer");
	if(!gg_activity_write_file(path,gg_activity_values[id])) gg_log("critical","Activity file replace failed: %s",path);
}
public gg_activity_written(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	if(failstate) gg_log("error","Extended statistics SQL snapshot failed: %d %s",errnum,error);
}

// Opt-in development projection of the durable SQL rating journal.
// No gameplay queries; monotonic snapshots are safe to repeat while history is retained.
public gg_weapon_projection_tick()
{
	if(gg_backend!=1 || !sqlInit || gg_weapon_projection_pending || !get_pcvar_num(gg_combat_preview) || !get_pcvar_num(gg_rating_capture)) return;
	gg_weapon_projection_submit(0);
}
stock gg_weapon_projection_submit(stage)
{
	if(gg_backend!=1 || !sqlInit) return;
	static query[4096];
	new escaped[129];
	if(gg_sql_quote(escaped,charsmax(escaped),serverip)<0) return;
	if(stage==0)
		formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,weapon_id,kills,deaths,killed_by) SELECT IF(n=1,killer,victim),'%s',IF(n=2,vw,kw),SUM(n=1),SUM(n=2),SUM(n=3) FROM (SELECT killer,victim,FIELD(kill_weapon,'p228','__unused2','scout','hegrenade','xm1014','c4','mac10','aug','smokegrenade','elite','fiveseven','ump45','sg550','galil','famas','usp','glock18','awp','mp5navy','m249','m3','m4a1','tmp','g3sg1','flashbang','deagle','sg552','ak47','knife','p90') AS kw,victim_weapon AS vw FROM `%s` WHERE serverip='%s' AND allowed=1) e CROSS JOIN (SELECT 1 n UNION ALL SELECT 2 UNION ALL SELECT 3) x WHERE IF(n=2,vw,kw) BETWEEN 1 AND 30 GROUP BY IF(n=1,killer,victim),IF(n=2,vw,kw) ON DUPLICATE KEY UPDATE kills=GREATEST(kills,VALUES(kills)),deaths=GREATEST(deaths,VALUES(deaths)),killed_by=GREATEST(killed_by,VALUES(killed_by))",gg_extended_table[2],escaped,sqlRatingEventsTable,escaped);
	else
		formatex(query,charsmax(query),"INSERT INTO `%s` (serverip,weapon_id,opponent_weapon_id,wins,losses,rated_events,expected_wins) SELECT '%s',IF(n=1,kw,vw),IF(n=1,vw,kw),SUM(n=1),SUM(n=2),COUNT(skill_delta),SUM(CASE WHEN skill_delta IS NULL THEN 0 WHEN n=1 THEN expected_result ELSE 1-expected_result END) FROM (SELECT killer,victim,skill_delta,expected_result,FIELD(kill_weapon,'p228','__unused2','scout','hegrenade','xm1014','c4','mac10','aug','smokegrenade','elite','fiveseven','ump45','sg550','galil','famas','usp','glock18','awp','mp5navy','m249','m3','m4a1','tmp','g3sg1','flashbang','deagle','sg552','ak47','knife','p90') AS kw,victim_weapon AS vw FROM `%s` WHERE serverip='%s' AND allowed=1) e CROSS JOIN (SELECT 1 n UNION ALL SELECT 2) x WHERE kw BETWEEN 1 AND 30 AND vw BETWEEN 1 AND 30 GROUP BY IF(n=1,kw,vw),IF(n=1,vw,kw) ON DUPLICATE KEY UPDATE wins=GREATEST(wins,VALUES(wins)),losses=GREATEST(losses,VALUES(losses)),expected_wins=IF(VALUES(rated_events)>=rated_events,VALUES(expected_wins),expected_wins),rated_events=GREATEST(rated_events,VALUES(rated_events))",gg_extended_table[4],escaped,sqlRatingEventsTable,escaped);
	new payload[1]; payload[0]=stage;
	gg_weapon_projection_pending=1;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb21",query,payload,sizeof payload);
}
public gg_weapon_projection_done(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	gg_weapon_projection_pending=0;
	if(failstate || size!=1) { gg_log("error","Weapon projection failed: %d %s",errnum,error); return; }
	if(data[0]==0) gg_weapon_projection_submit(1);
	else if(gg_debug_active(gg_debug_dev,2)) gg_log("development","Weapon journal projections updated");
}

// Enemy-only damage observations. Health loss excludes absorbed armor,
// overkill, blocked damage and non-player damage. One hit per damage callback.
public gg_damage_pre(victim, inflictor, attacker, Float:damage, damagebits)
{
	gg_season_mutation_admit(0, "wip28_03_gg_damage_pre");
	if(victim<1 || victim>32) return HAM_IGNORED;
	gg_damage_attacker[victim]=0;
	gg_damage_shot[victim]=-1;
	if(!gg_combat_enabled() || attacker<1 || attacker>32 || attacker==victim) return HAM_IGNORED;
	if(!is_user_alive(victim) || !is_user_connected(attacker)) return HAM_IGNORED;
	if(cs_get_user_team(attacker)==cs_get_user_team(victim)) return HAM_IGNORED;
	pev(victim,pev_health,gg_damage_before[victim]);
	gg_damage_attacker[victim]=attacker;
	// Capture before lethal damage can refill or remove the firing weapon.
	new entity=gg_shot_entity[attacker];
	if(inflictor==attacker && (damagebits & (1<<1)) && entity && pev_valid(entity))
		gg_damage_shot[victim]=gg_shot_consumed[attacker]+max(0,gg_shot_clip[attacker]-cs_get_weapon_ammo(entity));
	return HAM_IGNORED;
}
public gg_damage_post(victim, inflictor, attacker, Float:damage, damagebits)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(1, "wip28_gg_damage_post");
	if(victim<1 || victim>32 || attacker<1 || attacker>32) return HAM_IGNORED;
	if(gg_damage_attacker[victim]!=attacker) return HAM_IGNORED;
	gg_damage_attacker[victim]=0;
	if(!is_user_connected(victim) || !is_user_connected(attacker)) return HAM_IGNORED;
	new Float:after;
	pev(victim,pev_health,after);
	if(after<0.0) after=0.0;
	new amount=floatround(gg_damage_before[victim]-after);
	if(amount>0)
	{
		gg_season_gameplay_mutation(5, "combat_damage");
		gg_mutq_write_combat(attacker,GCP_HITS,gg_combat[attacker][GCP_HITS] + 1);
		gg_mutq_write_combat(attacker,GCP_DAMAGE_DEALT,gg_combat[attacker][GCP_DAMAGE_DEALT] + (amount));
		gg_mutq_write_combat(victim,GCP_DAMAGE_TAKEN,gg_combat[victim][GCP_DAMAGE_TAKEN] + (amount));
		// Last eligible enemy damage contributor; guarded against slot reuse.
		gg_assist_last_attacker[victim]=attacker;
		gg_assist_last_userid[victim]=get_user_userid(attacker);
		gg_assist_last_time[victim]=get_systime();
		// Only direct bullet damage: do not attribute delayed grenades to current weapon.
		if(inflictor==attacker && (damagebits & (1<<1)))
		{
			// Multiple damage callbacks at the same ammo ordinal are one shot.
			// Different ordinals within a burst frame can each score a hit.
			new ordinal=gg_damage_shot[victim];
			if(gg_shot_entity[attacker] && ordinal>=0 && ordinal>gg_shot_last_hit[attacker])
			{
				gg_shot_hits[attacker]++;
				gg_shot_last_hit[attacker]=ordinal;
			}
			new weapon=gg_shot_entity[attacker]?gg_shot_weapon[attacker]:get_user_weapon(attacker);
			gg_weapon_extra_add(attacker,weapon,2,1);
			gg_weapon_extra_add(attacker,weapon,3,amount);
			gg_weapon_extra_add(victim,weapon,4,amount);
		}
	}
	return HAM_IGNORED;
}
public gg_headshot_event()
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(1, "wip28_gg_headshot_event");
	if(!gg_combat_enabled()) return;
	new killer=read_data(1), victim=read_data(2);
	if(killer<1 || killer>32 || victim<1 || victim>32 || killer==victim) return;
	if(!is_user_connected(killer) || !is_user_connected(victim)) return;
	if(cs_get_user_team(killer)==cs_get_user_team(victim)) return;
	gg_season_gameplay_mutation(6, "combat_headshot");
	gg_mutq_write_combat(killer,GCP_HEADSHOTS,gg_combat[killer][GCP_HEADSHOTS] + 1);
	new name[32], full[40];
	read_data(4,name,charsmax(name));
	formatex(full,charsmax(full),"weapon_%s",name);
	gg_weapon_extra_add(killer,get_weaponid(full),1,1);
}

// Primary attack clip consumption; Glock/FAMAS use weapon ItemPostFrame.
public gg_shot_pre(entity)
{
	gg_season_mutation_admit(0, "wip28_03_gg_shot_pre");
	if(!pev_valid(entity)) return HAM_IGNORED;
	new id=pev(entity,pev_owner);
	if(id<1 || id>32) return HAM_IGNORED;
	gg_shot_entity[id]=0;
	gg_shot_hits[id]=0; gg_shot_last_hit[id]=-1;
	if(!gg_combat_enabled() || !is_user_alive(id) || !gg_combat_auth[id][0]) return HAM_IGNORED;
	new clip=cs_get_weapon_ammo(entity);
	if(clip<0) return HAM_IGNORED;
	gg_shot_clip[id]=clip;
	gg_shot_consumed[id]=0;
	gg_shot_weapon[id]=cs_get_weapon_id(entity);
	gg_shot_entity[id]=entity;
	return HAM_IGNORED;
}
// Reload completion can increase the clip before PrimaryAttack in ItemPostFrame.
// Rebase only on an increase; preserve any earlier observed consumption.
public gg_shot_burst_primary_pre(entity)
{
	if(!pev_valid(entity)) return HAM_IGNORED;
	new id=pev(entity,pev_owner);
	if(id<1 || id>32 || gg_shot_entity[id]!=entity) return HAM_IGNORED;
	new clip=cs_get_weapon_ammo(entity);
	if(clip>gg_shot_clip[id]) gg_shot_clip[id]=clip;
	return HAM_IGNORED;
}
// Preserve consumption before GunGame changes the magazine inside a kill callback.
stock gg_shot_before_refill(id,entity,newclip)
{
	if(id<1 || id>32 || gg_shot_entity[id]!=entity || !pev_valid(entity)) return;
	gg_shot_consumed[id]+=max(0,gg_shot_clip[id]-cs_get_weapon_ammo(entity));
	gg_shot_clip[id]=newclip;
}
public gg_shot_post(entity)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(1, "wip28_gg_shot_post");
	// The original weapon may have been removed or lost its owner during a kill.
	new id;
	if(pev_valid(entity)) id=pev(entity,pev_owner);
	if(id<1 || id>32 || gg_shot_entity[id]!=entity)
	{
		id=0;
		for(new player=1;player<=maxPlayers;player++)
			if(gg_shot_entity[player]==entity) { id=player; break; }
	}
	if(!id) return HAM_IGNORED;
	new consumed=gg_shot_consumed[id];
	if(pev_valid(entity) && pev(entity,pev_owner)==id)
		consumed+=max(0,gg_shot_clip[id]-cs_get_weapon_ammo(entity));
	// Direct bullet damage proves at least one discharge even if the clip was replaced.
	if(gg_shot_hits[id] && consumed==0) consumed=1;
	new successful=min(consumed,gg_shot_hits[id]);
	gg_shot_entity[id]=0;
	gg_shot_consumed[id]=0;
	if(consumed>0)
	{
		gg_mutq_write_combat(id,GCP_SHOTS,gg_combat[id][GCP_SHOTS] + (consumed));
		gg_mutq_write_combat(id,GCP_SHOTS_MEASURED,gg_combat[id][GCP_SHOTS_MEASURED] + (consumed));
		gg_mutq_write_combat(id,GCP_SHOTS_HIT,gg_combat[id][GCP_SHOTS_HIT] + (successful));
		gg_weapon_extra_add(id,gg_shot_weapon[id],0,consumed);
		gg_weapon_extra_add(id,gg_shot_weapon[id],6,successful);
		gg_weapon_extra_add(id,gg_shot_weapon[id],7,consumed);
	}
	return HAM_IGNORED;
}

// Live level observations, independent of historical journal projections.
stock bool:gg_progress_path(const row[GGProgressRow], path[], size)
{
	path[0]=0;
	new dir[224], key[65], auth[32], rules[64];
	if(!gg_progress_datadir[0] || !dir_exists(gg_progress_datadir)) return false;
	if(formatex(dir,charsmax(dir),"%s/gungame",gg_progress_datadir)>=charsmax(dir)) return false;
	if(!dir_exists(dir)) mkdir(dir);
	if(!dir_exists(dir)) return false;
	add(dir,charsmax(dir),"/progression");
	if(!dir_exists(dir)) mkdir(dir);
	if(!dir_exists(dir)) return false;
	for(new i=0;i<31;i++) auth[i]=row[GP_AUTH+i];
	auth[31]=0;
	for(new i=0;i<63;i++) rules[i]=row[GP_RULE+i];
	rules[63]=0;
	gg_identity_hex(auth,key,charsmax(key));
	if(!key[0] || !rules[0]) return false;
	new length=formatex(path,size,"%s/%s-%s-%d-%d-%d.dat",dir,key,rules,row[GP_WEAPON],row[GP_LEVEL],row[GP_GOAL]);
	return length>0 && length<size;
}
stock gg_progress_add(slot,field,amount)
{
	if(!slot || !amount) return;
	new row[GGProgressRow]; ArrayGetArray(gg_progress_rows,slot-1,row);
	row[field]+=amount; row[GP_DIRTY]++;
	ArraySetArray(gg_progress_rows,slot-1,row);
}
stock gg_progress_close(id)
{
	if(gg_progress_slot[id]) gg_progress_add(gg_progress_slot[id],GP_TIME,max(0,get_systime()-gg_progress_clock[id]));
	gg_progress_slot[id]=0;
}
stock gg_progress_open(id)
{
	if(!gg_combat_enabled() || !is_user_connected(id) || !gg_combat_auth[id][0] || gg_yapb_pending[id] || level[id]<1 || level[id]>weaponNum) return 0;
	new team=_:cs_get_user_team(id); if(team!=1 && team!=2) return 0;
	if(equal(gg_combat_auth[id],"BOT") || contain(gg_combat_auth[id],"PENDING")!=-1) return 0;
	if(gg_progress_slot[id]) return gg_progress_slot[id];
	new row[GGProgressRow], candidate[GGProgressRow], full[32], rules[64];
	copy(row[GP_AUTH],31,gg_combat_auth[id]);
	gg_rating_ruleset(rules,charsmax(rules)); rules[1]='2';
	copy(row[GP_RULE],63,rules); copy(row[GP_ORDER],8,rules[3]);
	formatex(full,charsmax(full),"weapon_%s",weaponName[level[id]-1]);
	row[GP_WEAPON]=get_weaponid(full); if(row[GP_WEAPON]<1) return 0;
	row[GP_LEVEL]=level[id]; row[GP_GOAL]=max(1,get_level_goal(level[id],id));
	if(!gg_progress_rows) gg_progress_rows=ArrayCreate(GGProgressRow);
	new slot;
	for(new i=0;i<ArraySize(gg_progress_rows);i++)
	{
		ArrayGetArray(gg_progress_rows,i,candidate);
		if(candidate[GP_LEVEL]==row[GP_LEVEL] && candidate[GP_GOAL]==row[GP_GOAL] && candidate[GP_WEAPON]==row[GP_WEAPON] && equal(candidate[GP_AUTH],row[GP_AUTH]) && equal(candidate[GP_RULE],row[GP_RULE])) { slot=i+1; break; }
	}
	if(!slot)
	{
		new path[384];
		if(!gg_progress_path(row,path,charsmax(path))) { gg_log("error","[GG-PROGRESSION] invalid data directory or path"); return 0; }
		new f=fopen(path,"rb");
		if(f)
		{
			new bool:ok=(file_size(path,0)==32);
			if(ok) for(new j=GP_PROGRESS;j<=GP_LOST;j++) if(!FileReadInt32(f,row[j]) || row[j]<0) { ok=false; break; }
			fclose(f);
			if(!ok) { gg_log("critical","Progression file invalid: %s",path); return 0; }
		}
		else if(file_exists(path)) { gg_log("critical","Progression file read failed: %s",path); return 0; }
		slot=ArrayPushArray(gg_progress_rows,row)+1;
	}
	gg_progress_slot[id]=slot; gg_progress_clock[id]=get_systime();
	gg_progress_add(slot,GP_ATTEMPTS,1);
	return slot;
}
stock gg_progress_transition(id,newLevel,bool:credit)
{
	if(newLevel==level[id]) return;
	new slot=gg_progress_open(id);
	if(credit && newLevel>level[id]) gg_progress_add(slot,GP_COMPLETIONS,1);
	if(credit && gg_progress_steal[id] && newLevel>level[id] && !get_pcvar_num(gg_teamplay) && get_pcvar_num(gg_knife_pro)!=3 && level[id]>0) gg_progress_add(slot,GP_PROGRESS,max(0,get_level_goal(level[id],id)-score[id]));
	if(credit && gg_progress_steal[id]) gg_progress_add(slot,newLevel>level[id]?GP_STOLEN:GP_LOST,abs(newLevel-level[id]));
	gg_progress_close(id);
}
public gg_progression_tick()
{

	for(new id=1;id<=maxPlayers;id++)
	{
		if(gg_progress_slot[id])
		{
			gg_progress_add(gg_progress_slot[id],GP_TIME,max(0,get_systime()-gg_progress_clock[id]));
			gg_progress_clock[id]=get_systime();
			if(!gg_combat_enabled() || !is_user_connected(id)) gg_progress_close(id);
		}
		if(!gg_lt_shutdown && !gg_mapchange_dispatched && is_user_connected(id)) gg_progress_open(id);
	}
	if(!gg_progress_rows) return;
	new row[GGProgressRow],path[384],temp[392],auth[64],server[129],tupletext[512],batch[6],count;
	static query[GG_HISTORY_SQL_LENGTH];
	for(new i=0;i<ArraySize(gg_progress_rows);i++)
	{
		ArrayGetArray(gg_progress_rows,i,row);
		if(!row[GP_DIRTY]) continue;
		if(!gg_progress_path(row,path,charsmax(path))) { gg_log("error","[GG-PROGRESSION] invalid data directory or path; dirty row retained"); continue; }
		formatex(temp,charsmax(temp),"%s.tmp",path);
		if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
		new f=fopen(temp,"wb"); if(!f) { gg_log("error","Progression file open failed: %s",temp); continue; }
		new bool:ok=true;
		for(new j=GP_PROGRESS;j<=GP_LOST;j++) if(!FileWriteInt32(f,row[j])) { ok=false; break; }
		fclose(f);
		if(!ok || file_size(temp,0)!=32) { delete_file(temp); gg_log("critical","Progression file write incomplete: %s",path); continue; }
		if(!rename_file(temp,path,1)) { gg_log("error","Progression file replace failed: %s",path); continue; }
		if(gg_backend==0) { row[GP_DIRTY]=0; ArraySetArray(gg_progress_rows,i,row); continue; }
		if(gg_backend!=1 || !serverip[0] || !gg_extended_table[5][0]) continue;
		gg_identity_hex(row[GP_AUTH],auth,charsmax(auth));
		gg_identity_hex(serverip,server,charsmax(server));
		if(!count) formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,weapon_id,level,required_progress,weapon_order_id,ruleset_id,achieved_progress,level_attempts,level_completions,level_kills,level_deaths,level_time,levels_stolen,levels_lost) VALUES ",gg_extended_table[5]);
		formatex(tupletext,charsmax(tupletext),"(0x%s,0x%s,%d,%d,%d,'%s','%s',%d,%d,%d,%d,%d,%d,%d,%d)",auth,server,row[GP_WEAPON],row[GP_LEVEL],row[GP_GOAL],row[GP_ORDER],row[GP_RULE],row[GP_PROGRESS],row[GP_ATTEMPTS],row[GP_COMPLETIONS],row[GP_KILLS],row[GP_DEATHS],row[GP_TIME],row[GP_STOLEN],row[GP_LOST]);
		if(count) add(query,charsmax(query),",");
		add(query,charsmax(query),tupletext);
		batch[count++]=i;
		if(count==sizeof batch) { gg_progression_submit_batch(query,batch,count); count=0; }
	}
	if(count) gg_progression_submit_batch(query,batch,count);
}

stock gg_progression_submit_batch(query[],const batch[],count)
{
	add(query,GG_HISTORY_SQL_LENGTH-1," ON DUPLICATE KEY UPDATE achieved_progress=GREATEST(achieved_progress,VALUES(achieved_progress)),level_attempts=GREATEST(level_attempts,VALUES(level_attempts)),level_completions=GREATEST(level_completions,VALUES(level_completions)),level_kills=GREATEST(level_kills,VALUES(level_kills)),level_deaths=GREATEST(level_deaths,VALUES(level_deaths)),level_time=GREATEST(level_time,VALUES(level_time)),levels_stolen=GREATEST(levels_stolen,VALUES(levels_stolen)),levels_lost=GREATEST(levels_lost,VALUES(levels_lost))");
	if(!gg_month_sql_queue(query)) { gg_log("critical","[GG-PROGRESSION] SQL batch not journaled rows=%d",count); return; }
	new row[GGProgressRow];
	for(new i=0;i<count;i++)
	{
		ArrayGetArray(gg_progress_rows,batch[i],row);
		row[GP_DIRTY]=0;
		ArraySetArray(gg_progress_rows,batch[i],row);
	}
}

// Independent cumulative weapon observations; journal kill projection unchanged.
stock gg_weapon_extra_path(id,path[],size)
{
	new dir[192],key[65],pos;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame"); if(!dir_exists(dir)) mkdir(dir);
	add(dir,charsmax(dir),"/weapons"); if(!dir_exists(dir)) mkdir(dir);
	for(new i=0;gg_activity_auth[id][i];i++) pos+=formatex(key[pos],charsmax(key)-pos,"%02x",gg_activity_auth[id][i]&255);
	formatex(path,size,"%s/%s.dat",dir,key);
}
stock gg_weapon_extra_load(id)
{
	new path[256]; gg_weapon_extra_path(id,path,charsmax(path));
	new f=fopen(path,"rb");
	if(!f) return;
	new bytes=file_size(path,0);
	new fields=bytes/120;
	if(bytes!=480 && bytes!=600 && bytes!=720 && bytes!=960) { fclose(f); gg_log("error","Invalid weapon observation file: %s",path); return; }
	new bool:ok=true;
	for(new w=1;w<=30 && ok;w++) for(new i=0;i<fields;i++) if(!FileReadInt32(f,gg_weapon_extra[id][w][i])) { ok=false; break; }
	if(!ok) { fclose(f); for(new w=1;w<=30;w++) arrayset(gg_weapon_extra[id][w],0,8); gg_log("critical","Weapon observation read incomplete: %s",path); return; }
	fclose(f);
	for(new w=1;w<=30;w++) for(new i=0;i<8;i++) if(gg_weapon_extra[id][w][i]) gg_weapon_dirty[id][w]=true;
}
stock gg_weapon_extra_add(id,weapon,field,amount)
{
	gg_season_mutation_admit(0, "wip28_03_gg_weapon_extra_add");
	if(!gg_activity_auth[id][0] || weapon<1 || weapon>30) return;
	gg_weapon_extra[id][weapon][field]+=amount;
	gg_weapon_dirty[id][weapon]=true;
}
stock gg_weapon_extra_save(id)
{
	gg_season_mutation_admit(4, "gg_weapon_extra_save");
	new dirty;
	for(new w=1;w<=30;w++) if(gg_weapon_dirty[id][w]) dirty=1;
	if(!dirty) return;
	new path[256],temp[260]; gg_weapon_extra_path(id,path,charsmax(path));
	formatex(temp,charsmax(temp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new f=fopen(temp,"wb"); if(!f) return;
	new bool:ok=true;
	for(new w=1;w<=30 && ok;w++) for(new i=0;i<8;i++) if(!FileWriteInt32(f,gg_weapon_extra[id][w][i])) { ok=false; break; }
	fclose(f);
	if(!ok || file_size(temp,0)!=960) { delete_file(temp); gg_log("critical","Weapon observation write incomplete: %s",path); return; }
	if(!rename_file(temp,path,1)) return;
	if(gg_backend==0) { for(new w=1;w<=30;w++) gg_weapon_dirty[id][w]=false; return; }

	new auth[64],escaped[129];
	if(gg_match_history_escape(auth,charsmax(auth),gg_activity_auth[id])<0 || gg_match_history_escape(escaped,charsmax(escaped),serverip)<0) return;
	static query[GG_HISTORY_SQL_LENGTH];
	new batch[4];
	new len=formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,weapon_id,shots,headshots,hits,damage_dealt,damage_taken,time_used,shots_hit,shots_measured) VALUES ",gg_extended_table[2]);
	new count;
	for(new w=1;w<=30;w++)
	{
		if(!gg_weapon_dirty[id][w]) continue;
		len+=formatex(query[len],charsmax(query)-len,"%s('%s','%s',%d,%d,%d,%d,%d,%d,%d,%d,%d)",count?",":"",auth,escaped,w,gg_weapon_extra[id][w][0],gg_weapon_extra[id][w][1],gg_weapon_extra[id][w][2],gg_weapon_extra[id][w][3],gg_weapon_extra[id][w][4],gg_weapon_extra[id][w][5],gg_weapon_extra[id][w][6],gg_weapon_extra[id][w][7]);
		batch[count++]=w;
		// Bound journal statement size.
		if(count>=4)
		{
			add(query,charsmax(query)," ON DUPLICATE KEY UPDATE shots=GREATEST(shots,VALUES(shots)),headshots=GREATEST(headshots,VALUES(headshots)),hits=GREATEST(hits,VALUES(hits)),damage_dealt=GREATEST(damage_dealt,VALUES(damage_dealt)),damage_taken=GREATEST(damage_taken,VALUES(damage_taken)),time_used=GREATEST(time_used,VALUES(time_used)),shots_hit=GREATEST(shots_hit,VALUES(shots_hit)),shots_measured=GREATEST(shots_measured,VALUES(shots_measured))");
			if(gg_month_sql_queue(query)) { for(new j=0;j<count;j++) gg_weapon_dirty[id][batch[j]]=false; }
			else gg_log("critical","Weapon SQL checkpoint not journaled");
			len=formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,weapon_id,shots,headshots,hits,damage_dealt,damage_taken,time_used,shots_hit,shots_measured) VALUES ",gg_extended_table[2]);
			count=0;
		}
	}
	if(count)
	{
		add(query,charsmax(query)," ON DUPLICATE KEY UPDATE shots=GREATEST(shots,VALUES(shots)),headshots=GREATEST(headshots,VALUES(headshots)),hits=GREATEST(hits,VALUES(hits)),damage_dealt=GREATEST(damage_dealt,VALUES(damage_dealt)),damage_taken=GREATEST(damage_taken,VALUES(damage_taken)),time_used=GREATEST(time_used,VALUES(time_used)),shots_hit=GREATEST(shots_hit,VALUES(shots_hit)),shots_measured=GREATEST(shots_measured,VALUES(shots_measured))");
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch");
		if(gg_month_sql_queue(query)) { for(new j=0;j<count;j++) gg_weapon_dirty[id][batch[j]]=false; }
			else gg_log("critical","Weapon SQL checkpoint not journaled");
	}
	// Failed batches remain dirty for retry.
}

// Initialize identities only; no rating model selected yet.
public gg_skill_seed_tick()
{
	if(gg_backend!=1 || !sqlInit || gg_skill_seed_pending || !get_pcvar_num(gg_combat_preview) || !get_pcvar_num(gg_skill_enabled)) return;
	static query[2048];
	new escaped[129];
	if(gg_sql_quote(escaped,charsmax(escaped),serverip)<0) return;
	formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip) SELECT authid,serverip FROM `%s` WHERE serverip='%s' AND authid NOT IN ('','BOT','STEAM_ID_PENDING','VALVE_ID_PENDING','HLTV') ON DUPLICATE KEY UPDATE skill_updated=skill_updated",gg_extended_table[0],gg_extended_table[6],escaped);
	gg_skill_seed_pending=1;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb9",query);
}
public gg_skill_seed_done(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	gg_skill_seed_pending=0;
	if(failstate) gg_log("error","Skill identity initialization failed: %d %s",errnum,error);
	else if(gg_debug_active(gg_debug_dev,2)) gg_log("development","Skill identities initialized (unrated)");
}

// Live Elo, local authoritative snapshots, SQL mirror.
stock gg_skill_path(const auth[],path[],size)
{
	new dir[192],key[65],pos;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame"); if(!dir_exists(dir)) mkdir(dir);
	add(dir,charsmax(dir),"/skill"); if(!dir_exists(dir)) mkdir(dir);
	for(new i=0;auth[i];i++) pos+=formatex(key[pos],charsmax(key)-pos,"%02x",auth[i]&255);
	formatex(path,size,"%s/%s.dat",dir,key);
}
stock bool:gg_skill_load(id)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(5, "wip28_gg_skill_load");
	if(equal(gg_skill_auth[id],gg_combat_auth[id]) && gg_skill_auth[id][0]) return true;
	if(!gg_combat_auth[id][0]) return false;
	new path[256]; gg_skill_path(gg_combat_auth[id],path,charsmax(path));
	arrayset(gg_skill_state[id],0,10);
	gg_skill_state[id][0]=_:1000.0;
	gg_skill_state[id][1]=_:1000.0;
	gg_skill_state[id][2]=_:1000.0;
	if(file_exists(path))
	{
		new bytes=file_size(path,0);
		if(bytes!=32 && bytes!=36 && bytes!=40) return false;
		new f=fopen(path,"rb"); if(!f) return false;
		new bool:ok=true;
		for(new i=0;i<bytes/4;i++) if(!FileReadInt32(f,gg_skill_state[id][i])) { ok=false; break; }
		fclose(f);
		if(!ok) { gg_log("critical","Skill file read failed"); return false; }
	}
	copy(gg_skill_auth[id],31,gg_combat_auth[id]);
	return true;
}
stock gg_skill_duel(killer,victim,const weapon[],rating[],size)
{
	if(!get_pcvar_num(gg_skill_enabled)) return;
	if(get_pcvar_num(gg_ignore_bots) && (is_user_bot(killer)||is_user_bot(victim))) return;
	if(equal(gg_combat_auth[killer],gg_combat_auth[victim])) return;
	if(!gg_skill_load(killer)||!gg_skill_load(victim)) return;
	new n=min(gg_skill_state[killer][5]+gg_skill_state[killer][6],gg_skill_state[victim][5]+gg_skill_state[victim][6]);
	new Float:k=4.0+28.0/(1.0+float(n)/500.0);
	new Float:a=Float:gg_skill_state[killer][0], Float:b=Float:gg_skill_state[victim][0];
	new full[40];
	if(equal(weapon,"weapon_",7)) copy(full,charsmax(full),weapon);
	else formatex(full,charsmax(full),"weapon_%s",weapon);
	new kw=get_weaponid(full), vw=gg_rating_vweapon[victim];
	new bool:learn=gg_wr_load() && kw>=1 && kw<=30 && vw>=1 && vw<=30;
	new Float:wa=0.0, Float:wb=0.0;
	if(learn) { wa=Float:gg_wr_state[kw][0]; wb=Float:gg_wr_state[vw][0]; }
	new Float:z=(a+wa-b-wb)/400.0;
	if(z>30.0) z=30.0; else if(z< -30.0) z=-30.0;
	new Float:delta=k/(1.0+floatpower(10.0,z));
	formatex(rating,size,"%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,elo-weapon-1",a,b,wa,wb,delta,1.0-delta/k,k);
	gg_skill_update(killer,delta,true);
	gg_skill_update(victim,-delta,false);
	if(learn && kw!=vw)
	{
		new samples=min(gg_wr_state[kw][3],gg_wr_state[vw][3]);
		new Float:step=(0.25+1.75/(1.0+float(samples)/500.0))/(1.0+floatpower(10.0,z));
		// Symmetric bounded transfer keeps the sum of weapon offsets unchanged.
		step=floatmin(step,floatmin(250.0-wa,wb+250.0));
		gg_wr_update(kw,step); gg_wr_update(vw,-step);
	}
}
// Adaptive suicide skill penalty, no manual penalty CVAR.
// Learns from the player's actual Elo duel deltas (EWMA squared changes).
// Prior: 5 points until enough rated encounters have been observed.
// This is an adaptive statistical model, not machine learning or an Elo duel.
stock Float:gg_skill_suicide_amount(id)
{
	new samples = gg_skill_state[id][5] + gg_skill_state[id][6];
	new Float:observed = floatsqroot(floatmax(0.0,Float:gg_skill_state[id][8]));
	// Shrink toward the prior for new players; avoid a single duel dominating.
	new Float:weight = float(samples) / (float(samples) + 50.0);
	new Float:penalty = 5.0 * (1.0-weight) + observed * weight;
	return floatmax(1.0,floatmin(16.0,penalty));
}
stock gg_skill_suicide(id)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(5, "wip28_gg_skill_suicide");
	if(id < 1 || id > 32 || !is_user_connected(id) || !get_pcvar_num(gg_skill_enabled)) return;
	if(get_pcvar_num(gg_ignore_bots) && is_user_bot(id)) return;
	if(!gg_skill_load(id)) return;
	gg_season_gameplay_mutation(8, "skill_suicide");
	new Float:penalty = gg_skill_suicide_amount(id);
	new Float:before = Float:gg_skill_state[id][0];
	new Float:after = floatmax(0.0, before - penalty);
	new Float:actual = before - after;
	if(actual <= 0.0) return;
	gg_activity_account(id);
	new day[11]; get_time("%Y-%m-%d",day,charsmax(day));
	if(gg_history_open(id,day))
	{
		gg_history_state[id][1] = _:after;
		if(after < Float:gg_history_state[id][3]) gg_history_state[id][3] = _:after;
		gg_history_state[id][7]++;
		gg_history_dirty[id] = true;
	}
	gg_skill_state[id][0] = _:after;
	if(after < Float:gg_skill_state[id][2]) gg_skill_state[id][2] = _:after;
	gg_skill_state[id][4] = _:(Float:gg_skill_state[id][4] + actual);
	gg_skill_state[id][7] = get_systime();
	gg_skill_state[id][9]++;
	gg_skill_dirty[id] = true;
	gg_log("ranking","Adaptive suicide skill penalty: %s %.3f -> %.3f (-%.3f; rated duels %d)",gg_skill_auth[id],before,after,actual,gg_skill_state[id][5]+gg_skill_state[id][6]);
}
stock gg_skill_update(id,Float:delta,bool:won)
{
	// Conservative pre-write admission for all paths in this function.
	gg_season_mutation_admit(5, "wip28_gg_skill_update");
	new Float:r=Float:gg_skill_state[id][0]+delta;
	gg_activity_account(id);
	gg_history_record(id,r,won);
	gg_skill_state[id][0]=_:r;
	if(r>Float:gg_skill_state[id][1]) gg_skill_state[id][1]=_:r;
	if(r<Float:gg_skill_state[id][2]) gg_skill_state[id][2]=_:r;
	if(won) { gg_skill_state[id][3]=_:(Float:gg_skill_state[id][3]+delta); gg_skill_state[id][5]++; }
	else { gg_skill_state[id][4]=_:(Float:gg_skill_state[id][4]-delta); gg_skill_state[id][6]++; }
	// EWMA of squared rating changes, independent of the Elo update.
	new Float:variance=Float:gg_skill_state[id][8];
	gg_skill_state[id][8]=_:(0.95*variance+0.05*delta*delta);
	gg_skill_state[id][7]=get_systime();
	gg_skill_state[id][9]++;
	gg_skill_dirty[id]=true;
}
// Sample-count confidence proxy, not a Glicko rating deviation.
stock Float:gg_rating_uncertainty(samples)
{
	return 350.0/floatsqroot(1.0+float(max(0,samples))/50.0);
}
stock gg_skill_save(id)
{
	gg_season_mutation_admit(5, "gg_skill_save");
	gg_history_save(id);
	if(!gg_skill_dirty[id] || !gg_skill_auth[id][0]) return;
	new path[256],temp[260]; gg_skill_path(gg_skill_auth[id],path,charsmax(path));
	formatex(temp,charsmax(temp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new f=fopen(temp,"wb"); if(!f) { gg_log("error","Skill file open failed"); return; }
	new bool:ok=true;
	for(new i=0;i<10;i++) if(!FileWriteInt32(f,gg_skill_state[id][i])) { ok=false; break; }
	fclose(f);
	if(!ok || file_size(temp,0)!=40) { delete_file(temp); gg_log("critical","Skill file write incomplete"); return; }
	if(!rename_file(temp,path,1)) { gg_log("error","Skill file replace failed"); return; }
	if(gg_backend!=1) { gg_skill_dirty[id]=false; return; }
	new auth[64],srv[129],query[2048];
	if(!serverip[0] || !gg_extended_table[0][0]) return;
	gg_identity_hex(gg_skill_auth[id],auth,charsmax(auth));
	gg_identity_hex(serverip,srv,charsmax(srv));
	formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,skill,skill_highest,skill_lowest,skill_gained,skill_lost,rated_kills,rated_deaths,skill_updated,skill_uncertainty,skill_volatility,model_version,skill_revision) VALUES (0x%s,0x%s,%.6f,%.6f,%.6f,%.6f,%.6f,%d,%d,%d,%.6f,%.6f,'elo-weapon-1',%d) ON DUPLICATE KEY UPDATE skill=IF(VALUES(skill_revision)>skill_revision,VALUES(skill),skill),skill_uncertainty=IF(VALUES(skill_revision)>skill_revision,VALUES(skill_uncertainty),skill_uncertainty),skill_volatility=IF(VALUES(skill_revision)>skill_revision,VALUES(skill_volatility),skill_volatility),skill_highest=GREATEST(COALESCE(skill_highest,VALUES(skill_highest)),VALUES(skill_highest)),skill_lowest=LEAST(COALESCE(skill_lowest,VALUES(skill_lowest)),VALUES(skill_lowest)),skill_gained=GREATEST(COALESCE(skill_gained,0),VALUES(skill_gained)),skill_lost=GREATEST(COALESCE(skill_lost,0),VALUES(skill_lost)),rated_kills=GREATEST(rated_kills,VALUES(rated_kills)),rated_deaths=GREATEST(rated_deaths,VALUES(rated_deaths)),skill_updated=GREATEST(skill_updated,VALUES(skill_updated)),model_version=IF(VALUES(skill_revision)>skill_revision,VALUES(model_version),model_version),skill_revision=GREATEST(skill_revision,VALUES(skill_revision))",gg_extended_table[0],auth,srv,Float:gg_skill_state[id][0],Float:gg_skill_state[id][1],Float:gg_skill_state[id][2],Float:gg_skill_state[id][3],Float:gg_skill_state[id][4],gg_skill_state[id][5],gg_skill_state[id][6],gg_skill_state[id][7],gg_rating_uncertainty(gg_skill_state[id][5]+gg_skill_state[id][6]),floatsqroot(floatmax(0.0,Float:gg_skill_state[id][8])),gg_skill_state[id][9]);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	if(gg_month_sql_queue(query)) gg_skill_dirty[id]=false;
	else gg_log("critical","[GG-SKILL] skill SQL checkpoint not journaled slot=%d",id);
}

// Experimental server-local learned weapon offsets.
stock gg_wr_path(path[],size)
{
	new dir[192]; get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame"); if(!dir_exists(dir)) mkdir(dir);
	formatex(path,size,"%s/weapon_rating.dat",dir);
}
stock bool:gg_wr_load()
{
	if(gg_wr_loaded) return true;
	new path[256]; gg_wr_path(path,charsmax(path));
	if(file_exists(path))
	{
		if(file_size(path,0)!=620) return false;
		new f=fopen(path,"rb"); if(!f) return false;
		new bool:ok=true;
		for(new w=0;w<31 && ok;w++) for(new i=0;i<5;i++) if(!FileReadInt32(f,gg_wr_state[w][i])) { ok=false; break; }
		if(!ok) { fclose(f); for(new w=0;w<31;w++) arrayset(gg_wr_state[w],0,5); gg_log("critical","Weapon rating read incomplete"); return false; }
		fclose(f);
	}
	gg_wr_loaded=true;
	return true;
}
stock gg_wr_update(w,Float:delta)
{
	gg_season_mutation_admit(0, "wip28_03_gg_wr_update");
	new Float:r=Float:gg_wr_state[w][0]+delta;
	gg_wr_state[w][0]=_:r;
	if(r>Float:gg_wr_state[w][1]) gg_wr_state[w][1]=_:r;
	if(r<Float:gg_wr_state[w][2]) gg_wr_state[w][2]=_:r;
	gg_wr_state[w][3]++;
	gg_wr_state[w][4]=get_systime();
	gg_wr_dirty=true;
}
stock gg_wr_save()
{
	gg_season_mutation_admit(6, "gg_wr_save");
	if(!gg_wr_loaded || !gg_wr_dirty) return;
	new path[256],temp[260]; gg_wr_path(path,charsmax(path));
	formatex(temp,charsmax(temp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new f=fopen(temp,"wb"); if(!f) return;
	new bool:ok=true;
	for(new w=0;w<31 && ok;w++) for(new i=0;i<5;i++) if(!FileWriteInt32(f,gg_wr_state[w][i])) { ok=false; break; }
	fclose(f);
	if(!ok || file_size(temp,0)!=620) { delete_file(temp); gg_log("critical","Weapon rating write incomplete"); return; }
	if(!rename_file(temp,path,1)) return;
	if(gg_backend!=1) { gg_wr_dirty=false; return; }

	new srv[129],query[1200];
	if(gg_match_history_escape(srv,charsmax(srv),serverip)<0) return;
	for(new w=1;w<=30;w++)
	{
		if(!gg_wr_state[w][3]) continue;
		formatex(query,charsmax(query),"INSERT INTO `%s` (serverip,weapon_id,rating_initial,rating_current,rating_highest,rating_lowest,rated_events,last_update,uncertainty,model_version) VALUES ('%s',%d,0,%.6f,%.6f,%.6f,%d,%d,%.6f,'elo-weapon-1') ON DUPLICATE KEY UPDATE rating_current=IF(VALUES(rated_events)>=rated_events,VALUES(rating_current),rating_current),uncertainty=IF(VALUES(rated_events)>=rated_events,VALUES(uncertainty),uncertainty),rating_highest=GREATEST(COALESCE(rating_highest,0),VALUES(rating_highest)),rating_lowest=LEAST(COALESCE(rating_lowest,0),VALUES(rating_lowest)),last_update=GREATEST(last_update,VALUES(last_update)),rated_events=GREATEST(rated_events,VALUES(rated_events)),model_version='elo-weapon-1'",gg_extended_table[3],srv,w,Float:gg_wr_state[w][0],Float:gg_wr_state[w][1],Float:gg_wr_state[w][2],gg_wr_state[w][3],gg_wr_state[w][4],gg_rating_uncertainty(gg_wr_state[w][3]));
		if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
		if(!gg_month_sql_queue(query)) { gg_log("critical","Weapon rating SQL checkpoint not journaled"); return; }
	}
	gg_wr_dirty=false;
}

// Daily local skill snapshots, mirrored as absolute SQL values.
stock gg_history_path(id,const day[],path[],size)
{
	new dir[192],key[65],pos;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame"); if(!dir_exists(dir)) mkdir(dir);
	add(dir,charsmax(dir),"/skill_history"); if(!dir_exists(dir)) mkdir(dir);
	for(new i=0;gg_skill_auth[id][i];i++) pos+=formatex(key[pos],charsmax(key)-pos,"%02x",gg_skill_auth[id][i]&255);
	formatex(path,size,"%s/%s-%s.dat",dir,key,day);
}
stock bool:gg_history_open(id,const day[])
{
	gg_season_mutation_admit(0, "wip28_03_gg_history_open");
	if(equal(day,gg_history_day[id])) return true;
	gg_history_save(id);
	if(gg_history_dirty[id]) return false;
	new path[256]; gg_history_path(id,day,path,charsmax(path));
	arrayset(gg_history_state[id],0,8);
	for(new i=0;i<4;i++) gg_history_state[id][i]=gg_skill_state[id][0];
	if(file_exists(path))
	{
		new bytes=file_size(path,0);
		if(bytes!=24 && bytes!=28 && bytes!=32) { gg_log("error","Invalid skill history file size"); return false; }
		new f=fopen(path,"rb"); if(!f) return false;
		new bool:ok=true;
		for(new i=0;i<bytes/4;i++) if(!FileReadInt32(f,gg_history_state[id][i])) { ok=false; break; }
		fclose(f);
		if(!ok) { gg_log("critical","Skill history file read failed"); return false; }
	}
	copy(gg_history_day[id],10,day);
	return true;
}
stock gg_history_playtime(id,start,finish)
{
	gg_season_mutation_admit(0, "wip28_03_gg_history_playtime");
	new day[11],lastday[11],end;
	while(start<finish)
	{
		format_time(day,charsmax(day),"%Y-%m-%d",start);
		format_time(lastday,charsmax(lastday),"%Y-%m-%d",finish-1);
		end=finish;
		if(!equal(day,lastday))
		{
			// Locate local midnight without assuming a 24-hour DST day.
			new lo=start+1,hi=finish-1,mid,probe[11];
			while(lo<hi)
			{
				mid=lo+(hi-lo)/2;
				format_time(probe,charsmax(probe),"%Y-%m-%d",mid);
				if(equal(day,probe)) lo=mid+1; else hi=mid;
			}
			end=lo;
		}
		if(!gg_history_open(id,day)) return;
		gg_history_state[id][6]+=end-start;
		gg_history_state[id][7]++;
		gg_history_dirty[id]=true;
		start=end;
	}
}
stock gg_history_record(id,Float:rating,bool:won)
{
	gg_season_mutation_admit(0, "wip28_03_gg_history_record");
	new day[11]; get_time("%Y-%m-%d",day,charsmax(day));
	if(!gg_history_open(id,day)) return;
	gg_history_state[id][1]=_:rating;
	if(rating>Float:gg_history_state[id][2]) gg_history_state[id][2]=_:rating;
	if(rating<Float:gg_history_state[id][3]) gg_history_state[id][3]=_:rating;
	if(won) gg_history_state[id][4]++; else gg_history_state[id][5]++;
	gg_history_state[id][7]++;
	gg_history_dirty[id]=true;
}
stock gg_history_save(id)
{
	gg_season_mutation_admit(7, "gg_history_save");
	if(!gg_history_dirty[id] || !gg_skill_auth[id][0] || !gg_history_day[id][0]) return;
	new path[256],temp[260]; gg_history_path(id,gg_history_day[id],path,charsmax(path));
	formatex(temp,charsmax(temp),"%s.tmp",path);
	if(gg_season_pending[0]) gg_season_write_touch("file_open_writer"); // WIP-09
	new f=fopen(temp,"wb"); if(!f) return;
	new bool:ok=true;
	for(new i=0;i<8;i++) if(!FileWriteInt32(f,gg_history_state[id][i])) { ok=false; break; }
	fclose(f);
	if(!ok || file_size(temp,0)!=32) { delete_file(temp); gg_log("critical","Skill history file write incomplete"); return; }
	if(!rename_file(temp,path,1)) { gg_log("error","Skill history file replace failed"); return; }
	if(gg_backend!=1) { gg_history_dirty[id]=false; return; }
	new auth[64],srv[129],query[1536];
	if(!serverip[0] || !gg_extended_table[1][0]) return;
	gg_identity_hex(gg_skill_auth[id],auth,charsmax(auth));
	gg_identity_hex(serverip,srv,charsmax(srv));
	formatex(query,charsmax(query),"INSERT INTO `%s` (authid,serverip,history_date,skill_start,skill_end,skill_highest,skill_lowest,rated_kills,rated_deaths,play_time,skill_revision) VALUES (0x%s,0x%s,'%s',%.6f,%.6f,%.6f,%.6f,%d,%d,%d,%d) ON DUPLICATE KEY UPDATE skill_end=IF(VALUES(skill_revision)>skill_revision,VALUES(skill_end),skill_end),skill_highest=GREATEST(COALESCE(skill_highest,VALUES(skill_highest)),VALUES(skill_highest)),skill_lowest=LEAST(COALESCE(skill_lowest,VALUES(skill_lowest)),VALUES(skill_lowest)),rated_kills=GREATEST(rated_kills,VALUES(rated_kills)),rated_deaths=GREATEST(rated_deaths,VALUES(rated_deaths)),play_time=GREATEST(play_time,VALUES(play_time)),skill_revision=GREATEST(skill_revision,VALUES(skill_revision))",gg_extended_table[1],auth,srv,gg_history_day[id],Float:gg_history_state[id][0],Float:gg_history_state[id][1],Float:gg_history_state[id][2],Float:gg_history_state[id][3],gg_history_state[id][4],gg_history_state[id][5],gg_history_state[id][6],gg_history_state[id][7]);
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	if(gg_month_sql_queue(query)) gg_history_dirty[id]=false;
	else gg_log("critical","[GG-SKILL] skill_history SQL checkpoint not journaled slot=%d",id);
}

// Bounded historical cleanup, never delete journal dependencies.
public gg_retention_tick()
{
	new days = get_pcvar_num(gg_stats_retention);
	if(days <= 0 || gg_retention_pending) return;
	if(days > 3650) days = 3650;
	new cutoff = get_systime() - days * 86400;
	if(cutoff <= 0) return;
	if(gg_backend == 0)
	{
		gg_retention_local_history(cutoff);
		return;
	}
	if(gg_backend != 1 || !sqlInit || tuple == Empty_Handle) return;
	new srv[129], query[512];
	if(gg_sql_quote(srv,charsmax(srv),serverip)<0) return;
	formatex(query,charsmax(query),"DELETE FROM `%s` WHERE serverip='%s' AND timestamp>0 AND timestamp<%d LIMIT 1000",sqlPlayersTable,srv,cutoff);
	gg_retention_pending=1;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb6",query);
}
public gg_retention_done(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	gg_retention_pending=0;
	if(failstate) { gg_log("error","History retention failed: %d %s",errnum,error); return; }
	if(!sqlInit || gg_backend!=1 || tuple==Empty_Handle || gg_sql_init_pending || get_pcvar_num(gg_stats_retention)<=0) return;
	new days=get_pcvar_num(gg_stats_retention);
	if(days>3650) days=3650;
	new cutoff=get_systime()-days*86400, day[11], srv[129], query[512];
	if(cutoff<=0 || gg_sql_quote(srv,charsmax(srv),serverip)<0) return;
	format_time(day,charsmax(day),"%Y-%m-%d",cutoff);
	formatex(query,charsmax(query),"DELETE FROM `%s` WHERE serverip='%s' AND history_date<'%s' LIMIT 1000",gg_extended_table[1],srv,day);
	gg_retention_pending=1;
	if(gg_season_pending[0]) gg_season_write_touch("async_sql_dispatch"); // WIP-09: conservative, includes read queries
	gg_health_track(); SQL_ThreadQuery(tuple,"gghcb7",query);
}
public gg_retention_history_done(failstate,Handle:result,error[],errnum,data[],size,Float:queuetime)
{
	gg_retention_pending=0;
	if(failstate) gg_log("error","Skill history retention failed: %d %s",errnum,error);
}
stock gg_retention_local_history(cutoff)
{
	new dir[192],name[128],path[256],day[11],limit;
	get_datadir(dir,charsmax(dir));
	add(dir,charsmax(dir),"/gungame/skill_history");
	if(!dir_exists(dir)) return;
	new handle=open_dir(dir,name,charsmax(name));
	if(!handle) return;
	do
	{
		new n=strlen(name), pos=n-15;
		if(pos<2 || pos>62 || pos%2 || name[pos]!='-' || !equal(name[n-4],".dat")) continue;
		new bool:valid=true;
		for(new i=0;i<pos;i++) if(!((name[i]>='0' && name[i]<='9') || (name[i]>='a' && name[i]<='f'))) valid=false;
		if(!valid) continue;
		copy(day,10,name[pos+1]);
		if(day[4]!='-' || day[7]!='-') continue;
		for(new i=0;i<10;i++) if(i!=4 && i!=7 && (day[i]<'0' || day[i]>'9')) valid=false;
		if(!valid) continue;
		new stamp=parse_time(day,"%Y-%m-%d");
		if(stamp<=0 || stamp+86400>cutoff) continue;
		formatex(path,charsmax(path),"%s/%s",dir,name);
		if((file_size(path,0)==24 || file_size(path,0)==28) && delete_file(path)) limit++;
		if(limit>=1000) break;
	} while(next_file(handle,name,charsmax(name)));
	close_dir(handle);
}

// Equipped weapon duration, seconds; event boundaries plus checkpoint.
stock gg_weapon_time_switch(id,weapon)
{
	if(id<1 || id>32) return;
	new now=get_systime();
	if(gg_weapon_clock[id] && gg_activity_auth[id][0] && get_pcvar_num(gg_combat_preview))
	{
		new elapsed=max(0,now-gg_weapon_clock[id]);
		if(elapsed) gg_weapon_extra_add(id,gg_weapon_equipped[id],5,elapsed);
	}
	gg_weapon_clock[id]=now;
	gg_weapon_equipped[id]=weapon;
}

// Fingerprint the effective order and selected gameplay settings.
stock gg_rating_ruleset(output[],size)
{
	new hash=5381, text[128];
	for(new i=0;i<weaponNum;i++)
	{
		formatex(text,charsmax(text),"%s:%d;",weaponName[i],_:weaponGoal[i]);
		for(new j=0;text[j];j++) hash=(hash*33)^text[j];
	}
	new order=hash;
	formatex(text,charsmax(text),"%d:%d:%d:%d:%d:%d:%d:%d:%d",get_pcvar_num(gg_teamplay),get_pcvar_num(gg_dm),get_pcvar_num(gg_turbo),get_pcvar_num(gg_knife_pro),get_pcvar_num(gg_tk_penalty),_:get_pcvar_float(gg_kills_botmod),_:get_pcvar_float(gg_teamplay_knife_mod),_:get_pcvar_float(gg_teamplay_nade_mod),get_pcvar_num(gg_suicide_penalty));
	for(new j=0;text[j];j++) hash=(hash*33)^text[j];
	formatex(output,size,"r1-%08x-%08x",order,hash);
}


// SQL health callback adapters. The original callbacks remain unchanged.
public gghcb0(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(5,failstate,queuetime);
	gg_activity_written(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb1(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(0,failstate,queuetime);
	gg_combat_read(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb3(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(5,failstate,queuetime);
	gg_dev_compare_read(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb5(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(1,failstate,queuetime);
	gg_rating_sql_done(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb6(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(5,failstate,queuetime);
	gg_retention_done(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb7(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(5,failstate,queuetime);
	gg_retention_history_done(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb8(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(4,failstate,queuetime);
	gg_schema_probe_done(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb9(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(1,failstate,queuetime);
	gg_skill_seed_done(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb10(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(4,failstate,queuetime);
	gg_sql_init_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb11(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_player_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb12(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(4,failstate,queuetime);
	gg_sql_probe_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb13(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_save_current_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb14(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_save_delete_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb15(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_save_record_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb16(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_stats_read_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb17(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_stats_write_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb18(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_sql_streak_write_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb19(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(4,failstate,queuetime);
	gg_sql_timestamp_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb20(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_top_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb21(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(2,failstate,queuetime);
	gg_weapon_projection_done(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb22(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(3,failstate,queuetime);
	gg_win_sql_callback(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb23(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(4,failstate,queuetime);
	sql_qhandler_dummy(failstate,query,error,errnum,data,size,queuetime);
}
public gghcb24(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(4,failstate,queuetime);
	sql_qhandler_prune(failstate,query,error,errnum,data,size,queuetime);
}


// Match History threaded write health adapter.
public gghcb25(failstate,Handle:query,error[],errnum,data[],size,Float:queuetime)
{
	gg_health_complete(failstate,queuetime);
	gg_health_group_complete(3,failstate,queuetime);
	gg_history_written(failstate,query,error,errnum,data,size,queuetime);
}


// Persistent, bounded, ordered mutation event ledger.
// A record is an intent, not proof of an applied mutation. Replay is task 10.
stock gg_mutq_path(out[],len)
{
	new dir[192];get_datadir(dir,charsmax(dir));
	formatex(out,len,"%s/gungame/mutation_queue_v1.log",dir);
}
stock bool:gg_mutq_token_valid(const token[])
{
	if(!token[0]) return false;
	for(new i=0;token[i];i++)
	{
		if((token[i]>='0' && token[i]<='9') ||
		   (token[i]>='A' && token[i]<='Z') ||
		   (token[i]>='a' && token[i]<='z') ||
		   token[i]=='_' || token[i]=='-' || token[i]==':') continue;
		return false;
	}
	return true;
}
stock bool:gg_mutq_append(const line[])
{
	new path[320];gg_mutq_path(path,charsmax(path));
	new fp=fopen(path,"at");
	if(!fp) {gg_mutq_fault=true;return false;}
	new bool:written=(fprintf(fp,"%s^n",line)>0);
	fclose(fp);
	if(!written) { gg_mutq_fault=true; return false; }
	return true;
}
stock gg_mutq_load()
{
	if(gg_mutq_loaded) return;
	gg_mutq_loaded=true;
	new path[320];gg_mutq_path(path,charsmax(path));
	if(!file_exists(path)) return;
	new fp=fopen(path,"rt");
	if(!fp) {gg_mutq_fault=true;return;}
	new line[256],kind[8],seqstr[24],ident[GG_MUTQ_IDLEN],field[GG_MUTQ_FIELDLEN],oldstr[24],newstr[24];
	new seq,idx;
	while(!feof(fp))
	{
		line[0]=0;
		fgets(fp,line,charsmax(line));
		if(!line[0] && feof(fp)) break;
		new rawlen=strlen(line);
		if(!rawlen || line[rawlen-1]!=10) {gg_mutq_fault=true;break;}
		trim(line);
		if(!line[0]) {gg_mutq_fault=true;break;}
		kind[0]=0;seqstr[0]=0;ident[0]=0;field[0]=0;oldstr[0]=0;newstr[0]=0;
		parse(line,kind,charsmax(kind),seqstr,charsmax(seqstr),ident,charsmax(ident),field,charsmax(field),oldstr,charsmax(oldstr),newstr,charsmax(newstr));
		seq=str_to_num(seqstr);
		if(seq<=0 || seq>=2147483647) {gg_mutq_fault=true;break;}
		new canonical[192];
		if(equal(kind,"E"))
		{
			formatex(canonical,charsmax(canonical),"E %d %s %s %d %d",seq,ident,field,str_to_num(oldstr),str_to_num(newstr));
			if(!equal(line,canonical) || seq!=gg_mutq_nextseq || !gg_mutq_token_valid(ident) || !gg_mutq_token_valid(field) ||
			   !oldstr[0] || !newstr[0] || gg_mutq_count>=GG_MUTQ_MAX)
			{gg_mutq_fault=true;break;}
			// Duplicate event identifiers are invalid; never silently apply twice.
			for(idx=0;idx<gg_mutq_count;idx++) if(gg_mutq_seq[idx]==seq) break;
			if(idx<gg_mutq_count) {gg_mutq_fault=true;break;}
			gg_mutq_nextseq++;
			idx=gg_mutq_count++;
			gg_mutq_seq[idx]=seq;gg_mutq_old[idx]=str_to_num(oldstr);gg_mutq_new[idx]=str_to_num(newstr);
			copy(gg_mutq_identity[idx],GG_MUTQ_IDLEN-1,ident);
			copy(gg_mutq_field[idx],GG_MUTQ_FIELDLEN-1,field);
		}
		else if(equal(kind,"A"))
		{
			// Legacy acknowledgments cannot prove a backend commit. Preserve
			// the journal and block reconciliation rather than discard events.
			gg_mutq_fault=true;
			break;
		}
		else {gg_mutq_fault=true;break;}
	}
	fclose(fp);
	if(gg_mutq_fault) gg_log("critical","[GG-MUTQ] Invalid durable queue; destructive actions blocked");
}
// Caller must enqueue BEFORE applying the corresponding field mutation.
// A true return means the intent was written, not that replay is implemented.
stock bool:gg_mutq_enqueue(const identity[],const field[],oldvalue,newvalue)
{
	gg_mutq_load();
	if(gg_mutq_fault || gg_mutq_nextseq>=2147483647 || gg_mutq_count>=GG_MUTQ_MAX ||
	   !gg_mutq_token_valid(identity) || !gg_mutq_token_valid(field) ||
	   strlen(identity)>=GG_MUTQ_IDLEN || strlen(field)>=GG_MUTQ_FIELDLEN)
	{gg_mutq_fault=true;return false;}
	new line[192],seq=gg_mutq_nextseq;
	formatex(line,charsmax(line),"E %d %s %s %d %d",seq,identity,field,oldvalue,newvalue);
	if(!gg_mutq_append(line)) return false;
	new idx=gg_mutq_count++;
	gg_mutq_seq[idx]=seq;gg_mutq_old[idx]=oldvalue;gg_mutq_new[idx]=newvalue;
	copy(gg_mutq_identity[idx],GG_MUTQ_IDLEN-1,identity);
	copy(gg_mutq_field[idx],GG_MUTQ_FIELDLEN-1,field);
	gg_mutq_nextseq++;
	return true;
}
// Identity and typed value capture at actual central writes.
// This helper does not acknowledge or replay events; an unresolved event blocks rollover.
stock bool:gg_mutq_capture_player_field(id,const field[],oldvalue,newvalue)
{
	if(!gg_lt_season_coordinator_enabled) return true;
	if(oldvalue==newvalue || !gg_season_pending[0]) return true;
	if(id<1 || id>32 || !is_user_connected(id))
	{
		gg_mutq_fault=true;
		gg_log("critical","[GG-MUTQ] Invalid player identity for field=%s; rollover blocked",field);
		return false;
	}
	new auth[GG_MUTQ_IDLEN],identity[GG_MUTQ_IDLEN];
	get_gg_authid(id,auth,charsmax(auth),0);
	if(!auth[0] || equal(auth,"STEAM_ID_PENDING") || equal(auth,"VALVE_ID_PENDING") || equal(auth,"BOT") || equal(auth,"HLTV") || equal(auth,"STEAM_ID_LAN") || equal(auth,"VALVE_ID_LAN"))
	{
		// Slot IDs are not stable across restarts. Never persist one as an identity.
		gg_mutq_fault=true;
		gg_log("critical","[GG-MUTQ] No stable auth identity for player=%d field=%s",id,field);
		return false;
	}
	copy(identity,charsmax(identity),auth);
	if(!gg_mutq_enqueue(identity,field,oldvalue,newvalue)) return false;
	return true;
}
stock bool:gg_mutq_set_score(id,newvalue)
{
	if(!gg_mutq_capture_player_field(id,"score",score[id],newvalue)) return false;
	score[id]=newvalue;
	return true;
}
stock bool:gg_mutq_set_level(id,newvalue)
{
	if(!gg_mutq_capture_player_field(id,"level",level[id],newvalue)) return false;
	if(gg_engine_started) { if(newvalue>level[id]) gg_engine_up++; else if(newvalue<level[id]) gg_engine_down++; }
	level[id]=newvalue;
	return true;
}
// V1 has no atomic backend receipt. Never acknowledge it.

// Capture-only instrumentation; not a write barrier or replay.
stock gg_mutq_write_combat(id,field,newvalue)
{
	new key[GG_MUTQ_FIELDLEN];
	formatex(key,charsmax(key),"combat_%d",field);
	gg_mutq_capture_player_field(id,key,gg_combat[id][field],newvalue);
	if(gg_engine_started && newvalue>gg_combat[id][field])
	{
		new delta=newvalue-gg_combat[id][field];
		switch(field)
		{
			case GCP_SHOTS: gg_engine_combat[0]+=delta;
			case GCP_HITS: gg_engine_combat[1]+=delta;
			case GCP_DAMAGE_DEALT: gg_engine_combat[2]+=delta;
			case GCP_KILLS: gg_engine_combat[3]+=delta;
			case GCP_DEATHS: gg_engine_combat[4]+=delta;
			case GCP_HEADSHOTS: gg_engine_combat[5]+=delta;
			case GCP_KNIFE: gg_engine_combat[6]+=delta;
		}
	}
	gg_combat[id][field]=newvalue;
}
stock bool:gg_mutq_capture_team_field(team,const field[],oldvalue,newvalue)
{
	if(!gg_lt_season_coordinator_enabled) return true;
	if(oldvalue==newvalue || !gg_season_pending[0]) return true;
	if(team!=1 && team!=2) {gg_mutq_fault=true;return false;}
	new identity[GG_MUTQ_IDLEN];
	formatex(identity,charsmax(identity),"TEAM:%d",team);
	return gg_mutq_enqueue(identity,field,oldvalue,newvalue);
}

// Read-only replay preflight. V1 intents cannot prove whether
// their effects already reached either backend. Never acknowledge them here.
stock gg_mutq_replay_diagnose(id)
{
	gg_mutq_load();
	if(gg_mutq_fault)
	{
		console_print(id,"[GG-MUTQ] replay=BLOCKED_INVALID_JOURNAL");
		return;
	}
	console_print(id,"[GG-MUTQ] crash_guard=V1_ACK_DISABLED atomic_receipts=0 nextseq=%d",gg_mutq_nextseq);
	if(!gg_mutq_count)
	{
		console_print(id,"[GG-MUTQ] replay=EMPTY_V1_QUEUE (not proof of complete capture)");
		return;
	}
	new known,unknown,chainbreaks;
	for(new i=0;i<gg_mutq_count;i++)
	{
		new bool:recognized=false;
		if(equal(gg_mutq_identity[i],"TEAM:1") || equal(gg_mutq_identity[i],"TEAM:2"))
			recognized=equal(gg_mutq_field[i],"team_score") || equal(gg_mutq_field[i],"team_level");
		else if(equal(gg_mutq_field[i],"score") || equal(gg_mutq_field[i],"level") || equal(gg_mutq_field[i],"month_assists"))
			recognized=true;
		else if(equal(gg_mutq_field[i],"combat_",7))
		{
			new fieldnum=str_to_num(gg_mutq_field[i][7]), canonical[40];
			formatex(canonical,charsmax(canonical),"combat_%d",fieldnum);
			recognized=fieldnum>=0 && fieldnum<GGCombatPreview && equal(canonical,gg_mutq_field[i]);
		}
		if(recognized) known++; else unknown++;
		for(new j=i-1;j>=0;j--)
		{
			if(!equal(gg_mutq_identity[i],gg_mutq_identity[j]) || !equal(gg_mutq_field[i],gg_mutq_field[j])) continue;
			if(gg_mutq_old[i]!=gg_mutq_new[j]) chainbreaks++;
			break;
		}
	}
	console_print(id,"[GG-MUTQ] replay=BLOCKED_AMBIGUOUS_V1 pending=%d known=%d unknown=%d chainbreaks=%d",gg_mutq_count,known,unknown,chainbreaks);
	console_print(id,"[GG-MUTQ] head=%d tail=%d; no mutation applied or acknowledged",gg_mutq_seq[0],gg_mutq_seq[gg_mutq_count-1]);
}


// Player identity: immutable event bundles, independent of classic statistics.
// SQL spool is transferred to the existing durable FIFO only with reserved capacity.
stock gg_identity_hex(const input[], output[], limit)
{
	static const digits[]="0123456789abcdef";
	new pos=0, c;
	for(new i=0;input[i] && pos+2<=limit;i++)
	{
		c=input[i]&255;
		output[pos++]=digits[c>>4];
		output[pos++]=digits[c&15];
	}
	output[pos]=0;
}
stock bool:gg_identity_root(path[], limit, bool:pending)
{
	new data[128], root[192], fingerprint=0;
	get_datadir(data,charsmax(data));
	formatex(root,charsmax(root),"%s/gungame",data);
	if(!gg_ensure_directory(root)) return false;
	formatex(root,charsmax(root),"%s/gungame/players",data);
	if(!gg_ensure_directory(root)) return false;
	for(new i=0;serverip[i];i++) fingerprint=(fingerprint^serverip[i])*16777619;
	formatex(path,limit,"%s/%08x",root,fingerprint);
	if(!gg_ensure_directory(path)) return false;
	if(pending) add(path,limit,"/pending");
	else add(path,limit,"/events");
	return gg_ensure_directory(path);
}
stock bool:gg_identity_write(const path[], const a[],const b[],const c[],const d[])
{
	new tmp[320]; formatex(tmp,charsmax(tmp),"%s.tmp",path);
	new h=fopen(tmp,"wb"); if(!h) return false;
	new ok=1;
	if(fprintf(h,"%s^n",a)<=0) ok=0;
	if(fprintf(h,"%s^n",b)<=0) ok=0;
	if(c[0] && fprintf(h,"%s^n",c)<=0) ok=0;
	if(fprintf(h,"%s^n",d)<=0) ok=0;
	fclose(h);
	new expected=strlen(a)+strlen(b)+strlen(d)+3;
	if(c[0]) expected+=strlen(c)+1;
	if(!ok || file_size(tmp,0)!=expected || !rename_file(tmp,path,1)) { delete_file(tmp); return false; }
	return file_exists(path)!=0;
}
// Persist the high-water mark before publishing any identity event.
stock bool:gg_identity_mark_name(id)
{
	new root[256], path[320], tmp[336], line[64], sec[16], count[16], canonical[64];
	if(!gg_identity_root(root,charsmax(root),false)) return false;
	root[strlen(root)-7]=0; // strip /events
	formatex(path,charsmax(path),"%s/name-order.dat",root);
	formatex(tmp,charsmax(tmp),"%s.tmp",path);
	new now=get_systime();
	if(!gg_identity_order_loaded)
	{
		if(file_exists(path))
		{
			new f=fopen(path,"rt"); if(!f) return false;
			fgets(f,line,charsmax(line)); fclose(f); trim(line);
			parse(line,sec,charsmax(sec),count,charsmax(count));
			new saved_second=str_to_num(sec), saved_count=str_to_num(count);
			formatex(canonical,charsmax(canonical),"%d %d",saved_second,saved_count);
			if(!equal(line,canonical) || saved_second<=0 || saved_count<0 || saved_count>=1000000)
			{ gg_log("error","[GG-IDENTITY] invalid name order state; identity observation deferred"); return false; }
			gg_identity_order_second=saved_second; gg_identity_order_counter=saved_count;
		}
		else
		{
			// First upgrade: reserve a later logical second than legacy same-second events.
			gg_identity_order_second=now+1; gg_identity_order_counter=0;
		}
		gg_identity_order_loaded=true;
	}
	new next_second=gg_identity_order_second, next_count=gg_identity_order_counter+1;
	if(now>next_second) { next_second=now; next_count=1; }
	if(next_count>=1000000) { next_second++; next_count=1; }
	new f=fopen(tmp,"wb"); if(!f) return false;
	formatex(canonical,charsmax(canonical),"%d %d",next_second,next_count);
	new ok=fprintf(f,"%s^n",canonical); fclose(f);
	if(ok<=0 || file_size(tmp,0)!=strlen(canonical)+1 || !rename_file(tmp,path,1)) { delete_file(tmp); return false; }
	gg_identity_order_second=next_second; gg_identity_order_counter=next_count;
	gg_identity_name_time[id]=now;
	gg_identity_name_second[id]=next_second;
	gg_identity_name_order[id]=next_count;
	return true;
}
// Structured local rows, keyed by game/auth and exact hex alias or session ID.
// All values are whitespace-free; '-' represents an unknown country.
stock bool:gg_identity_row_write(const path[],const row[])
{
	new tmp[800]; formatex(tmp,charsmax(tmp),"%s.tmp",path);
	new f=fopen(tmp,"wb"); if(!f) return false;
	new ok=fprintf(f,"%s^n",row); fclose(f);
	if(ok<=0 || file_size(tmp,0)!=strlen(row)+1 || !rename_file(tmp,path,1)) { delete_file(tmp); return false; }
	return true;
}
stock bool:gg_identity_row_read(const path[],row[],limit)
{
	row[0]=0;
	if(!file_exists(path)) return true;
	new f=fopen(path,"rt"); if(!f) return false;
	fgets(f,row,limit); fclose(f); trim(row);
	return row[0]!=0;
}
stock bool:gg_identity_range(const path[],first,last)
{
	new row[96],a[24],b[24];
	if(!gg_identity_row_read(path,row,charsmax(row))) return false;
	if(row[0]) {
		if(parse(row,a,charsmax(a),b,charsmax(b))!=2) return false;
		new old=str_to_num(a); if(old>0 && old<first) first=old;
		last=max(last,str_to_num(b));
	}
	formatex(row,charsmax(row),"%d %d",first,last);
	return gg_identity_row_write(path,row);
}
stock bool:gg_identity_local(const auth[],const name[],const join_name[],const country[],const sid[],const game[],now,start_time,name_time,name_second,name_order,bot_status,revision,bool:closing)
{
	static root[256],base[448],path[768],alias[768],part[129],row[1024],oldname[258],oldcountry[8];
	new a[24],b[24],c[24],d[24],e[24],f[24];
	if(!gg_identity_root(root,charsmax(root),false)) return false;
	root[strlen(root)-7]=0;
	formatex(base,charsmax(base),"%s/records",root); if(!gg_ensure_directory(base)) return false;
	formatex(base,charsmax(base),"%s/records/%s",root,game); if(!gg_ensure_directory(base)) return false;
	formatex(base,charsmax(base),"%s/records/%s/%s",root,game,auth); if(!gg_ensure_directory(base)) return false;
	formatex(path,charsmax(path),"%s/player.dat",base);
	if(!gg_identity_row_read(path,row,charsmax(row))) return false;
	new first=start_time,last=now,sec=name_second,ord=name_order,changed=0,bot=bot_status;
	new current[258],cc[8]; copy(current,charsmax(current),name); copy(cc,charsmax(cc),country); if(!cc[0]) copy(cc,charsmax(cc),"-");
	if(row[0]) {
		if(parse(row,a,23,b,23,c,23,d,23,e,23,f,23,oldcountry,7,oldname,257)!=8) return false;
		new prev=str_to_num(a); if(prev>0 && prev<first) first=prev;
		last=max(last,str_to_num(b)); changed=str_to_num(e);
		new os=str_to_num(c),oo=str_to_num(d);
		if(os>sec || (os==sec && oo>ord)) { sec=os; ord=oo; bot=str_to_num(f); copy(current,257,oldname); copy(cc,7,oldcountry); }
		else { if((os<sec || (os==sec && oo<ord)) && !equal(oldname,name)) changed=name_time; if(equal(cc,"-")) copy(cc,7,oldcountry); }
	}
	formatex(row,charsmax(row),"%d %d %d %d %d %d %s %s",first,last,sec,ord,changed,bot,cc,current);
	if(!gg_identity_row_write(path,row)) return false;
	formatex(alias,charsmax(alias),"%s/names",base); if(!gg_ensure_directory(alias)) return false;
	copy(part,128,name); formatex(alias,charsmax(alias),"%s/names/%s",base,part); if(!gg_ensure_directory(alias)) return false;
	if(strlen(name)>128) formatex(path,charsmax(path),"%s/%s.dat",alias,name[128]); else formatex(path,charsmax(path),"%s/_.dat",alias);
	if(!gg_identity_range(path,name_time,now)) return false;
	if(country[0]) { formatex(path,charsmax(path),"%s/country-%s.dat",base,country); if(!gg_identity_range(path,start_time,now)) return false; }
	formatex(path,charsmax(path),"%s/sessions",base); if(!gg_ensure_directory(path)) return false;
	formatex(path,charsmax(path),"%s/sessions/%s.dat",base,sid);
	if(!gg_identity_row_read(path,row,charsmax(row))) return false;
	new start=start_time,end=closing?now:0;
	copy(current,257,join_name); copy(cc,7,country); if(!cc[0]) copy(cc,7,"-"); bot=bot_status;
	if(row[0]) {
		if(parse(row,a,23,b,23,c,23,d,23,oldcountry,7,oldname,257)!=6) return false;
		if(str_to_num(c)>revision) return true;
		start=str_to_num(a); bot=str_to_num(d); copy(cc,7,oldcountry); copy(current,257,oldname);
	}
	formatex(row,charsmax(row),"%d %d %d %d %s %s",start,end,revision,bot,cc,current);
	return gg_identity_row_write(path,row);
}

// Local write-ahead record: replay uses the same idempotent row updates.
stock bool:gg_identity_local_replay(const path[])
{
	static row[1400],auth[130],name[258],join_name[258],country[8],sid[130],game[17];
	new a[16],b[16],c[16],d[16],e[16],f[16],g[16],h[16];
	if(!gg_identity_row_read(path,row,charsmax(row))) return false;
	if(parse(row,auth,129,name,257,join_name,257,country,7,sid,129,game,16,a,15,b,15,c,15,d,15,e,15,f,15,g,15,h,15)!=14) return false;
	if(equal(country,"-")) country[0]=0;
	if(!gg_identity_local(auth,name,join_name,country,sid,game,str_to_num(a),str_to_num(b),str_to_num(c),str_to_num(d),str_to_num(e),str_to_num(f),str_to_num(g),str_to_num(h)!=0)) return false;
	return delete_file(path)!=0;
}
stock bool:gg_identity_local_commit(const auth[],const name[],const join_name[],const country[],const sid[],const game[],now,start_time,name_time,name_second,name_order,bot_status,revision,bool:closing)
{
	static root[256],path[512],row[1400],cc[8];
	if(!gg_identity_root(root,charsmax(root),false)) return false;
	root[strlen(root)-7]=0; add(root,charsmax(root),"/local_pending");
	if(!gg_ensure_directory(root)) return false;
	formatex(path,charsmax(path),"%s/%s-%d-%d-%d-%d.local",root,sid,revision,name_second,name_order,now);
	copy(cc,charsmax(cc),country); if(!cc[0]) copy(cc,charsmax(cc),"-");
	formatex(row,charsmax(row),"%s %s %s %s %s %s %d %d %d %d %d %d %d %d",auth,name,join_name,cc,sid,game,now,start_time,name_time,name_second,name_order,bot_status,revision,closing);
	if(!gg_identity_row_write(path,row)) return false;
	// Durable intent is sufficient; tick retries failed row writes.
	gg_identity_local_replay(path);
	return true;
}
stock gg_identity_local_tick()
{
	new root[256],entry[256],path[512],processed=0,scanned=0;
	if(!gg_identity_root(root,charsmax(root),false)) return;
	root[strlen(root)-7]=0; add(root,charsmax(root),"/local_pending");
	if(!dir_exists(root)) return;
	new dir=open_dir(root,entry,charsmax(entry)); if(!dir) return;
	do {
		if(++scanned>32) break;
		if(strlen(entry)<7 || !equal(entry[strlen(entry)-6],".local")) continue;
		formatex(path,charsmax(path),"%s/%s",root,entry);
		if(!gg_identity_local_replay(path)) gg_log("critical","[GG-IDENTITY] local recovery retained: %s",path);
		if(++processed>=4) break;
	} while(next_file(dir,entry,charsmax(entry)));
	close_dir(dir);
}

stock bool:gg_identity_sql(const auth[],const name[],const join_name[],const country[],const sid[],const game[],const raw_sid[],now,start_time,name_time,name_second,name_order,bot_status,revision,bool:closing)
{
	static a[3072],b[1024],c[1024],d[1536];
	new server[128],country_sql[32];
	gg_identity_hex(serverip,server,charsmax(server));
	if(country[0]) formatex(country_sql,charsmax(country_sql),"0x%s",country);
	else copy(country_sql,charsmax(country_sql),"NULL");
	new ended[24];
	if(closing) num_to_str(now,ended,charsmax(ended)); else copy(ended,charsmax(ended),"NULL");
	formatex(a,charsmax(a),"INSERT INTO `gg_players` (authid,serverip,game,name,is_bot,country_code,first_seen,last_seen,name_seen) VALUES (0x%s,0x%s,'%s',0x%s,%d,%s,%d,%d,CAST(%d AS UNSIGNED)*1000000+%d) ON DUPLICATE KEY UPDATE first_seen=IF(first_seen=0,VALUES(first_seen),LEAST(first_seen,VALUES(first_seen))),last_name_change=IF(VALUES(name_seen)>IF(name_seen<1000000000000,name_seen*1000000,name_seen) AND BINARY name<>BINARY VALUES(name),%d,last_name_change),name=IF(VALUES(name_seen)>=IF(name_seen<1000000000000,name_seen*1000000,name_seen),VALUES(name),name),is_bot=IF(VALUES(name_seen)>=IF(name_seen<1000000000000,name_seen*1000000,name_seen),VALUES(is_bot),is_bot),country_code=IF(VALUES(name_seen)>=IF(name_seen<1000000000000,name_seen*1000000,name_seen),COALESCE(VALUES(country_code),country_code),country_code),name_seen=GREATEST(IF(name_seen<1000000000000,name_seen*1000000,name_seen),VALUES(name_seen)),last_seen=GREATEST(last_seen,VALUES(last_seen))",auth,server,game,name,bot_status,country_sql,start_time,now,name_second,name_order,name_time);
	formatex(b,charsmax(b),"INSERT INTO `gg_player_names` (authid,serverip,game,name,first_seen,last_seen) VALUES (0x%s,0x%s,'%s',0x%s,%d,%d) ON DUPLICATE KEY UPDATE first_seen=IF(first_seen=0,VALUES(first_seen),LEAST(first_seen,VALUES(first_seen))),last_seen=GREATEST(last_seen,VALUES(last_seen))",auth,server,game,name,name_time,now);
	c[0]=0;
	if(country[0]) formatex(c,charsmax(c),"INSERT INTO `gg_player_countries` (authid,serverip,game,country_code,first_seen,last_seen) VALUES (0x%s,0x%s,'%s',0x%s,%d,%d) ON DUPLICATE KEY UPDATE first_seen=LEAST(first_seen,VALUES(first_seen)),last_seen=GREATEST(last_seen,VALUES(last_seen))",auth,server,game,country,start_time,now);
	formatex(d,charsmax(d),"INSERT INTO `gg_player_sessions` (serverip,game,session_id,authid,name,is_bot,country_code,connected_at,disconnected_at,session_revision) VALUES (0x%s,'%s',0x%s,0x%s,0x%s,%d,%s,%d,%s,%d) ON DUPLICATE KEY UPDATE disconnected_at=IF(VALUES(session_revision)>=session_revision,VALUES(disconnected_at),disconnected_at),session_revision=GREATEST(session_revision,VALUES(session_revision))",server,game,sid,auth,join_name,bot_status,country_sql,start_time,ended,revision);
	new root[256],path[320],event[96];
	formatex(event,charsmax(event),"%s-r%d-%d.sql",raw_sid,revision,++gg_identity_seq);
	if(!gg_identity_root(root,charsmax(root),true)) return false;
	formatex(path,charsmax(path),"%s/%s",root,event);
	return gg_identity_write(path,a,b,c,d);
}
stock bool:gg_identity_event(id,bool:closing)
{
	new auth[130],name[258],join_name[258],game[17],country[8],sid[130];
	gg_identity_hex(gg_identity_auth[id],auth,charsmax(auth));
	gg_identity_hex(gg_identity_name[id],name,charsmax(name));
	gg_identity_hex(gg_identity_join_name[id],join_name,charsmax(join_name));
	gg_identity_hex(gg_identity_session[id],sid,charsmax(sid));
	get_modname(game,charsmax(game));
	gg_identity_hex(gg_identity_country[id],country,charsmax(country));
	new now=get_systime();
	if(closing && gg_identity_closed_at[id]) now=gg_identity_closed_at[id];
	new start_time=gg_identity_start[id],name_time=gg_identity_name_time[id],name_second=gg_identity_name_second[id],name_order=gg_identity_name_order[id],bot_status=gg_identity_bot[id],revision=gg_identity_session_rev[id]+(closing?1:0);
	new bool:ok=true;
	if(gg_backend==0 || gg_backend_dual)
		if(!gg_identity_local_commit(auth,name,join_name,country,sid,game,now,start_time,name_time,name_second,name_order,bot_status,revision,closing)) ok=false;
	if(gg_backend==1)
		if(!gg_identity_sql(auth,name,join_name,country,sid,game,gg_identity_session[id],now,start_time,name_time,name_second,name_order,bot_status,revision,closing)) ok=false;
	if(!ok) gg_log("critical","[GG-IDENTITY] event persistence failed slot=%d",id);
	if(ok) gg_identity_last_write[id]=now;
	return ok;
}
// Process-local handoff: only a known map transition and the same engine userid
// plus authid can resume. Never infer continuity from authid/time alone.
stock gg_identity_handoff_clear(slot)
{
	new key[32];
	formatex(key,charsmax(key),"gg_is_a%d",slot); set_localinfo(key,"");
	formatex(key,charsmax(key),"gg_is_s%d",slot); set_localinfo(key,"");
	formatex(key,charsmax(key),"gg_is_m%d",slot); set_localinfo(key,"");
}
stock gg_identity_handoff_save(id)
{
	new key[32], meta[96];
	gg_identity_handoff_clear(id);
	formatex(key,charsmax(key),"gg_is_s%d",id); set_localinfo(key,gg_identity_session[id]);
	formatex(meta,charsmax(meta),"%d %d %d %d",gg_identity_uid[id],gg_identity_start[id],gg_identity_session_rev[id],gg_identity_closed_at[id]);
	formatex(key,charsmax(key),"gg_is_m%d",id); set_localinfo(key,meta);
	formatex(key,charsmax(key),"gg_is_a%d",id); set_localinfo(key,gg_identity_auth[id]);
}
stock bool:gg_identity_handoff_resume(id)
{
	new key[32], auth[65], meta[96], sid[65], u[16], start[16], rev[16], ended[16];
	for(new slot=1;slot<=32;slot++)
	{
		formatex(key,charsmax(key),"gg_is_a%d",slot); get_localinfo(key,auth,charsmax(auth));
		if(!auth[0]) continue;
		formatex(key,charsmax(key),"gg_is_m%d",slot); get_localinfo(key,meta,charsmax(meta));
		if(parse(meta,u,charsmax(u),start,charsmax(start),rev,charsmax(rev),ended,charsmax(ended))!=4 || str_to_num(ended)>get_systime() || get_systime()-str_to_num(ended)>120)
		{ gg_identity_handoff_clear(slot); continue; }
		if(!equal(auth,gg_identity_auth[id]) || str_to_num(u)!=gg_identity_uid[id]) continue;
		formatex(key,charsmax(key),"gg_is_s%d",slot); get_localinfo(key,sid,charsmax(sid));
		gg_identity_handoff_clear(slot);
		if(!sid[0] || str_to_num(start)<=0 || str_to_num(rev)<0) return false;
		copy(gg_identity_session[id],64,sid);
		gg_identity_start[id]=str_to_num(start);
		gg_identity_session_rev[id]=str_to_num(rev)+2;
		gg_log("gungame","[GG-IDENTITY] resumed map session slot=%d revision=%d",id,gg_identity_session_rev[id]);
		return true;
	}
	return false;
}
stock gg_identity_close(id)
{
	if(!gg_identity_uid[id]) return;
	if(!gg_identity_closed_at[id])
	{
		gg_identity_closed_at[id]=get_systime();
		if(gg_mapchange_dispatched) gg_log("gungame","[GG-IDENTITY] map-transition session close slot=%d",id);
		else if(gg_lt_shutdown) gg_log("gungame","[GG-IDENTITY] server-deactivate session close slot=%d",id);
	}
	if(gg_identity_event(id,true))
	{
		if(gg_mapchange_dispatched && !gg_identity_bot[id]) gg_identity_handoff_save(id);
		gg_identity_uid[id]=0;
		gg_identity_closed_at[id]=0;
	}
}
stock gg_identity_observe(id)
{
	if(gg_lt_shutdown || gg_mapchange_dispatched || gg_backend<0 || !serverip[0] || !is_user_connected(id) || is_user_hltv(id) || gg_yapb_pending[id]) return;
	new auth[65],name[129],uid=get_user_userid(id);
	// Use real/fake auth ID, not name/IP statistics mode.
	get_gg_authid(id,auth,charsmax(auth),0);
	if(!auth[0] || equal(auth,"BOT") || equal(auth,"HLTV") || contain(auth,"PENDING")!=-1 || contain(auth,"_LAN")!=-1) return;
	get_user_name(id,name,charsmax(name)); if(!name[0]) return;
	if(gg_identity_closed_at[id])
	{
		gg_identity_close(id);
		if(gg_identity_uid[id]) return;
	}
	if(gg_identity_uid[id]==uid && equal(gg_identity_auth[id],auth))
	{
		if(equal(gg_identity_name[id],name))
		{
			if(!gg_identity_last_write[id] || get_systime()-gg_identity_last_write[id]>=300) gg_identity_event(id,false);
			return;
		}
		new old[129], old_time=gg_identity_name_time[id], old_order=gg_identity_name_order[id], old_second=gg_identity_name_second[id]; copy(old,charsmax(old),gg_identity_name[id]);
		if(!gg_identity_mark_name(id)) return;
		copy(gg_identity_name[id],128,name);
		if(!gg_identity_event(id,false)) { copy(gg_identity_name[id],128,old); gg_identity_name_time[id]=old_time; gg_identity_name_order[id]=old_order; gg_identity_name_second[id]=old_second; }
		return;
	}
	if(gg_identity_uid[id])
	{
		gg_identity_close(id);
		if(gg_identity_uid[id]) return;
	}
	if(!gg_identity_mark_name(id)) return;
	gg_identity_uid[id]=uid; gg_identity_start[id]=get_systime();
	gg_identity_last_write[id]=0;
	copy(gg_identity_join_name[id],128,name);
	copy(gg_identity_auth[id],64,auth); copy(gg_identity_name[id],128,name);
	gg_identity_bot[id]=is_user_bot(id); gg_identity_country[id][0]=0;
	if(!gg_identity_geo_missing)
	{
		if(gg_identity_bot[id])
		{
			if(!gg_identity_server_geo_checked)
			{
				new ip[64]; get_user_ip(0,ip,charsmax(ip),1);
				gg_identity_server_geo_checked=true;
				if(!geoip_code2_ex(ip,gg_identity_server_country)) gg_identity_server_country[0]=0;
			}
			copy(gg_identity_country[id],2,gg_identity_server_country);
		}
		else
		{
			new ip[48]; get_user_ip(id,ip,charsmax(ip),1);
			if(!geoip_code2_ex(ip,gg_identity_country[id])) gg_identity_country[id][0]=0;
		}
	}
	gg_identity_session_rev[id]=0;
	if(gg_identity_bot[id] || !gg_identity_handoff_resume(id))
		formatex(gg_identity_session[id],64,"%d-%d-%d-%d",gg_identity_start[id],uid,random_num(1,2147483646),++gg_identity_seq);
	gg_identity_event(id,false);
}
public gg_identity_tick()
{
	if(gg_lt_shutdown || gg_mapchange_dispatched) return;
	for(new id=1;id<=maxPlayers;id++)
	{
		if(gg_identity_closed_at[id]) gg_identity_close(id);
		if(is_user_connected(id) && !gg_identity_closed_at[id]) gg_identity_observe(id);
	}
	if(gg_backend==0 || gg_backend_dual) gg_identity_local_tick();
	if(gg_backend!=1 || !sqlInit || gg_history_queue_count>GG_HISTORY_QUEUE_SIZE-68) return;
	new root[256],entry[128],path[320];
	if(!gg_identity_root(root,charsmax(root),true)) return;
	new dir=open_dir(root,entry,charsmax(entry)); if(!dir) return;
	new processed=0;
	do {
		if(strlen(entry)<5 || !equal(entry[strlen(entry)-4],".sql")) continue;
		formatex(path,charsmax(path),"%s/%s",root,entry);
		new h=fopen(path,"rt"); if(!h) continue;
		// Validate the complete event before transferring any statement.
		static lines[4][GG_HISTORY_SQL_LENGTH], line[GG_HISTORY_SQL_LENGTH];
		new bool:ok=true, count=0, kind;
		while(!feof(h)) {
			line[0]=0; fgets(h,line,charsmax(line)); trim(line); if(!line[0]) continue;
			kind=gg_history_kind(line);
			if(count>=4 || (count==0 && kind!=6) || (count==1 && kind!=7)
				|| (count==2 && kind!=8 && kind!=9) || (count==3 && (kind!=9 || gg_history_kind(lines[2])!=8))) { ok=false; break; }
			copy(lines[count++],GG_HISTORY_SQL_LENGTH-1,line);
		}
		fclose(h);
		if(!ok || count<3 || gg_history_kind(lines[count-1])!=9)
		{
			// Preserve malformed events for inspection without retrying every tick.
			new invalid[336]; formatex(invalid,charsmax(invalid),"%s.invalid",path);
			if(!file_exists(invalid) && rename_file(path,invalid,1))
				gg_log("critical","[GG-IDENTITY] invalid pending event quarantined: %s",invalid);
			else gg_log("critical","[GG-IDENTITY] invalid pending event retained: %s",path);
		}
		else
		{
			for(new i=0;i<count;i++)
			{
				if(gg_history_queue_count>=GG_HISTORY_QUEUE_SIZE-64 || !gg_month_sql_queue(lines[i])) { ok=false; break; }
			}
			if(ok) delete_file(path);
		}
		if(++processed>=4 || gg_history_queue_count>GG_HISTORY_QUEUE_SIZE-68) break;
	} while(next_file(dir,entry,charsmax(entry)));
	close_dir(dir);
}

// Portable engine telemetry. Engine frame time is not a wall-clock profiler.
public gg_engine_frame()
{
	if(!get_pcvar_num(gg_health_persist)) { gg_engine_started=0; return FMRES_IGNORED; }
	if(!gg_engine_started) { gg_engine_reset(get_systime()); return FMRES_IGNORED; }
	new Float:ms; global_get(glb_frametime,ms); ms*=1000.0;
	if(ms<=0.0) return FMRES_IGNORED;
	if(!gg_engine_frames || ms<gg_engine_min) gg_engine_min=ms;
	if(ms>gg_engine_max) gg_engine_max=ms;
	gg_engine_frames++; gg_engine_sum+=ms;
	if(ms>=50.0) gg_engine_spikes++;
	new b; while(b<sizeof gg_engine_bounds && ms>gg_engine_bounds[b]) b++;
	gg_engine_hist[b]++;
	return FMRES_IGNORED;
}
public gg_engine_movement()
{
	if(!gg_engine_started || !get_pcvar_num(gg_health_persist)) return;
	if(get_systime()>=gg_quality_next) gg_engine_quality_sample();
	new Float:v[3];
	for(new id=1;id<=maxPlayers;id++) if(is_user_alive(id))
	{
		pev(id,pev_velocity,v); gg_engine_samples++;
		if(v[0]*v[0]+v[1]*v[1]>=1.0) gg_engine_moving++;
	}
}
stock gg_engine_quality_sample()
{
	gg_quality_next=get_systime()+10;
	for(new id=1;id<=maxPlayers;id++)
	{
		if(!is_user_connected(id) || is_user_bot(id) || is_user_hltv(id)) continue;
		new ping, loss; get_user_ping(id,ping,loss);
		if(ping<0 || loss<0 || loss>100) continue;
		if(!gg_quality_count || ping<gg_quality_ping_min) gg_quality_ping_min=ping;
		if(ping>gg_quality_ping_max) gg_quality_ping_max=ping;
		if(loss>gg_quality_loss_max) gg_quality_loss_max=loss;
		if(!gg_quality_pings) gg_quality_pings=ArrayCreate(1,192);
		ArrayPushCell(gg_quality_pings,ping);
		new auth[65];
		get_user_authid(id,auth,charsmax(auth));
		if(!auth[0] || contain(auth,"PENDING")!=-1 || contain(auth,"_LAN")!=-1 || equal(auth,"BOT") || equal(auth,"HLTV") || equal(auth,"UNKNOWN"))
		{
			gg_quality_unknown=1;
			if(loss>0) gg_quality_loss_unknown=1;
		}
		else
		{
			if(!gg_quality_players) gg_quality_players=TrieCreate();
			// Trie value: 0 = measured without loss, 1 = loss observed.
			new observed_loss;
			if(!TrieGetCell(gg_quality_players,auth,observed_loss))
			{
				if(TrieSetCell(gg_quality_players,auth,loss>0 ? 1 : 0))
				{
					gg_quality_unique++;
					if(loss>0) gg_quality_loss_players++;
				}
				else
				{
					gg_quality_unknown=1;
					if(loss>0) gg_quality_loss_unknown=1;
				}
			}
			else if(loss>0 && !observed_loss)
			{
				if(TrieSetCell(gg_quality_players,auth,1)) gg_quality_loss_players++;
				else gg_quality_loss_unknown=1;
			}
		}
		gg_quality_count++; gg_quality_ping_sum+=ping; gg_quality_loss_sum+=loss;
	}
	new count=engfunc(EngFunc_NumberOfEntities), limit=global_get(glb_maxEntities);
	if(count<0 || limit<=0 || count>limit) return;
	if(!gg_entity_count || count<gg_entity_min) gg_entity_min=count;
	if(count>gg_entity_peak) gg_entity_peak=count;
	gg_entity_count++; gg_entity_sum+=count; gg_entity_current=count; gg_entity_limit=limit;
	// Count live grenade projectiles (including lingering smoke), not planted C4.
	gg_entity_grenades=0; gg_entity_weapons=0;
	new ent=0, model[64];
	while((ent=fm_find_ent_by_class(ent,"grenade")))
	{
		if(!pev_valid(ent) || (pev(ent,pev_flags)&FL_KILLME)) continue;
		pev(ent,pev_model,model,charsmax(model));
		if(equal(model,"models/w_hegrenade.mdl") || equal(model,"models/w_flashbang.mdl") || equal(model,"models/w_smokegrenade.mdl")) gg_entity_grenades++;
	}
	// Count grounded, visible dropped weapon containers, excluding C4.
	ent=0;
	while((ent=fm_find_ent_by_class(ent,"weaponbox")))
	{
		if(!pev_valid(ent) || (pev(ent,pev_flags)&FL_KILLME) || !(pev(ent,pev_flags)&FL_ONGROUND) || (pev(ent,pev_effects)&EF_NODRAW)) continue;
		pev(ent,pev_model,model,charsmax(model));
		if(!model[0] || equal(model,"models/w_c4.mdl") || equal(model,"models/w_backpack.mdl") || equal(model,"models/w_weaponbox.mdl")) continue;
		gg_entity_weapons++;
	}
	ent=0;
	while((ent=fm_find_ent_by_class(ent,"weapon_shield")))
	{
		if(!pev_valid(ent) || (pev(ent,pev_flags)&FL_KILLME) || !(pev(ent,pev_flags)&FL_ONGROUND) || (pev(ent,pev_effects)&EF_NODRAW)) continue;
		gg_entity_weapons++;
	}
}
stock gg_engine_reset(now)
{
	gg_cpu_samples=0; gg_cpu_sum=0.0; gg_cpu_min=0.0; gg_cpu_max=0.0;
	gg_net_samples=0; gg_net_covered=0;
	gg_net_in_sum=0.0; gg_net_out_sum=0.0; gg_net_in_max=0.0; gg_net_out_max=0.0;
	gg_net_in_total=0.0; gg_net_out_total=0.0;
	if(gg_quality_pings) ArrayClear(gg_quality_pings);
	if(gg_quality_players) TrieClear(gg_quality_players);
	gg_quality_unique=0; gg_quality_unknown=0;
	gg_quality_loss_players=0; gg_quality_loss_unknown=0;
	gg_quality_next=now; gg_quality_count=0; gg_quality_ping_sum=0; gg_quality_ping_min=0; gg_quality_ping_max=0; gg_quality_loss_sum=0; gg_quality_loss_max=0;
	gg_entity_count=0; gg_entity_sum=0; gg_entity_min=0; gg_entity_peak=0; gg_entity_current=0; gg_entity_limit=0; gg_entity_grenades=0; gg_entity_weapons=0;
	gg_engine_started=now; gg_engine_frames=0; gg_engine_spikes=0;
	gg_engine_sum=0.0; gg_engine_min=0.0; gg_engine_max=0.0;
	gg_engine_moving=0; gg_engine_samples=0; gg_engine_spawns=0; gg_engine_up=0; gg_engine_down=0;
	arrayset(gg_engine_hist,0,sizeof gg_engine_hist); arrayset(gg_engine_combat,0,sizeof gg_engine_combat);
}
stock Float:gg_engine_percentile(p)
{
	new target=(gg_engine_frames/100)*p+((gg_engine_frames%100)*p+99)/100, total;
	for(new i=0;i<sizeof gg_engine_bounds;i++) { total+=gg_engine_hist[i]; if(total>=target) return floatmin(gg_engine_bounds[i],gg_engine_max); }
	return gg_engine_max;
}
public gg_quality_ping_sort(Array:values, a, b)
{
	new x=ArrayGetCell(values,a), y=ArrayGetCell(values,b);
	return (x>y)-(x<y);
}
stock gg_quality_ping_percentile(p, count)
{
	// Nearest rank, using the sorted individual observations.
	return ArrayGetCell(gg_quality_pings,(count*p+99)/100-1);
}
stock gg_net_integrate(now)
{
	if(!gg_engine_started || !gg_rcon_seen || !get_pcvar_num(gg_rcon_enabled)) return;
	new start=max(max(gg_net_cursor,gg_rcon_seen),gg_engine_started);
	new end=min(now,gg_rcon_seen+clamp(get_pcvar_num(gg_rcon_interval),10,300));
	if(end<=start) return;
	new elapsed=end-start;
	gg_net_in_total+=gg_rcon_in*float(elapsed); gg_net_out_total+=gg_rcon_out*float(elapsed);
	gg_net_covered+=elapsed; gg_net_cursor=end;
	if(gg_rcon_in>gg_net_in_max) gg_net_in_max=gg_rcon_in;
	if(gg_rcon_out>gg_net_out_max) gg_net_out_max=gg_rcon_out;
}
stock gg_engine_snapshot(now)
{
	if(!gg_engine_started || now<=gg_engine_started || !gg_engine_frames) return;
	new slots=get_maxplayers(), humans, bots, spectators, used;
	for(new id=1;id<=slots;id++) if(is_user_connected(id))
	{
		used++;
		if(is_user_bot(id)) bots++; else if(!is_user_hltv(id)) humans++;
		if(cs_get_user_team(id)==CS_TEAM_SPECTATOR || is_user_hltv(id)) spectators++;
	}
	new tic[24]="NULL", limit[24]="NULL", combat[128];
	if(gg_engine_ticrate) formatex(tic,charsmax(tic),"%.3f",get_pcvar_float(gg_engine_ticrate));
	if(gg_engine_fps_limit) formatex(limit,charsmax(limit),"%.3f",get_pcvar_float(gg_engine_fps_limit));
	if(get_pcvar_num(gg_combat_preview)) formatex(combat,charsmax(combat),"%d,%d,%d,%d,%d,%d,%d",gg_engine_combat[0],gg_engine_combat[1],gg_engine_combat[2],gg_engine_combat[3],gg_engine_combat[4],gg_engine_combat[5],gg_engine_combat[6]);
	else copy(combat,charsmax(combat),"NULL,NULL,NULL,NULL,NULL,NULL,NULL");
	new cpu[32]="NULL", netin[32]="NULL", netout[32]="NULL", engine_uptime[32]="NULL", engine_fps[32]="NULL";
	if(get_pcvar_num(gg_rcon_enabled) && gg_rcon_seen && now-gg_rcon_seen<=clamp(get_pcvar_num(gg_rcon_interval),10,300)+4)
	{
		formatex(cpu,charsmax(cpu),"%.3f",gg_rcon_cpu);
		formatex(netin,charsmax(netin),"%.3f",gg_rcon_in);
		formatex(netout,charsmax(netout),"%.3f",gg_rcon_out);
		num_to_str(gg_rcon_uptime,engine_uptime,charsmax(engine_uptime));
		formatex(engine_fps,charsmax(engine_fps),"%.3f",gg_rcon_fps);
	}
	new percentiles[48]="NULL,NULL,NULL";
	if(gg_quality_pings && ArraySize(gg_quality_pings)>0)
	{
		new count=ArraySize(gg_quality_pings);
		ArraySort(gg_quality_pings,"gg_quality_ping_sort");
		formatex(percentiles,charsmax(percentiles),"%d,%d,%d",gg_quality_ping_percentile(50,count),gg_quality_ping_percentile(95,count),gg_quality_ping_percentile(99,count));
	}
	new quality[160]="NULL,NULL,NULL,NULL,NULL,0", entities[160]="NULL,NULL,NULL,NULL,NULL,NULL";
	if(gg_quality_count) formatex(quality,charsmax(quality),"%.3f,%d,%d,%.3f,%d,%d",float(gg_quality_ping_sum)/float(gg_quality_count),gg_quality_ping_min,gg_quality_ping_max,float(gg_quality_loss_sum)/float(gg_quality_count),gg_quality_loss_max,gg_quality_count);
	if(gg_entity_count) formatex(entities,charsmax(entities),"%d,%.3f,%d,%d,%d,%.3f",gg_entity_current,float(gg_entity_sum)/float(gg_entity_count),gg_entity_min,gg_entity_peak,gg_entity_limit,100.0*float(gg_entity_current)/float(gg_entity_limit));
	new unique_players[16]="NULL";
	if(!gg_quality_unknown) num_to_str(gg_quality_unique,unique_players,charsmax(unique_players));
	new loss_players[16]="NULL";
	if(!gg_quality_loss_unknown) num_to_str(gg_quality_loss_players,loss_players,charsmax(loss_players));
	new world_items[32]="NULL,NULL";
	if(gg_entity_count) formatex(world_items,charsmax(world_items),"%d,%d",gg_entity_grenades,gg_entity_weapons);
	new cpu_interval[96]="NULL,NULL,NULL,0";
	if(gg_cpu_samples) formatex(cpu_interval,charsmax(cpu_interval),"%.3f,%.3f,%.3f,%d",gg_cpu_sum/float(gg_cpu_samples),gg_cpu_min,gg_cpu_max,gg_cpu_samples);
	gg_net_integrate(now);
	new net_interval[256], net_rates[128]="NULL,NULL,NULL,NULL", net_totals[96]="NULL,NULL";
	if(gg_net_covered) formatex(net_rates,charsmax(net_rates),"%.3f,%.3f,%.3f,%.3f",gg_net_in_total/float(gg_net_covered),gg_net_in_max,gg_net_out_total/float(gg_net_covered),gg_net_out_max);
	else if(gg_net_samples) formatex(net_rates,charsmax(net_rates),"%.3f,%.3f,%.3f,%.3f",gg_net_in_sum/float(gg_net_samples),gg_net_in_max,gg_net_out_sum/float(gg_net_samples),gg_net_out_max);
	if(gg_net_covered) formatex(net_totals,charsmax(net_totals),"%.3f,%.3f",gg_net_in_total,gg_net_out_total);
	formatex(net_interval,charsmax(net_interval),"%s,%s,%d,%d",net_rates,net_totals,gg_net_samples,gg_net_covered);
	static values[1536], query[4096], record[2048];
	new month[16], filename[64];
	formatex(values,charsmax(values),"%d,%d,%d,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%s,%s,%d,%d,%d,%d,%d,%d,%d,%d,%s,%d,%d,%d,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s",now,now-gg_engine_started,now-gg_health_server_start,gg_engine_frames,1000.0*float(gg_engine_frames)/gg_engine_sum,1000.0/gg_engine_max,1000.0/gg_engine_min,gg_engine_sum/float(gg_engine_frames),gg_engine_min,gg_engine_max,gg_engine_percentile(50),gg_engine_percentile(95),gg_engine_percentile(99),gg_engine_spikes,tic,limit,humans,bots,spectators,slots,used,slots-used,gg_engine_moving,gg_engine_samples,combat,gg_engine_spawns,gg_engine_up,gg_engine_down,cpu,netin,netout,quality,entities,percentiles,unique_players,loss_players,world_items,cpu_interval,net_interval,engine_uptime,engine_fps);
	formatex(query,charsmax(query),"INSERT INTO `gg_health_engine` (serverip,recorded_at,interval_sec,map_uptime_sec,frames,fps_avg,fps_min,fps_max_measured,frame_avg_ms,frame_min_ms,frame_max_ms,frame_p50_ms,frame_p95_ms,frame_p99_ms,frame_spikes,sys_ticrate,fps_max_cvar,players,bots,spectators,slots_max,slots_used,slots_free,moving_samples,movement_samples,shots,hits,damage,kills,deaths,headshots,knife_kills,spawns,level_ups,level_downs,cpu_pct,network_in_kibps,network_out_kibps,ping_avg_ms,ping_min_ms,ping_max_ms,loss_avg_pct,loss_max_pct,ping_samples,entities_current,entities_avg,entities_min,entities_peak,entities_limit,entities_usage_pct,ping_p50_ms,ping_p95_ms,ping_p99_ms,ping_samples_players,loss_players,entities_grenades,entities_weapons,cpu_avg_pct,cpu_min_pct,cpu_max_pct,cpu_samples,network_in_avg_kibps,network_in_max_kibps,network_out_avg_kibps,network_out_max_kibps,network_in_est_kib,network_out_est_kib,network_samples,network_covered_sec,engine_uptime_min,engine_fps) VALUES ('%s',%s) ON DUPLICATE KEY UPDATE recorded_at=VALUES(recorded_at)",serverip,values);
	formatex(record,charsmax(record),"%s^t%s",serverip,values);
	replace_all(record,charsmax(record),",","^t");
	format_time(month,charsmax(month),"%Y-%m",now); formatex(filename,charsmax(filename),"engine-v9-%s.tsv",month);
	new bool:accepted;
	if(gg_health_dual_active()) accepted=gg_health_dual_enqueue(filename,record,query);
	else if(gg_backend==1) accepted=gg_health_sql_spool(query);
	else if(gg_health_file_active()) accepted=gg_health_file_append(filename,record);
	if(accepted) gg_engine_reset(now);
}

// Optional, nonblocking local GoldSrc RCON statistics collector.
stock gg_rcon_close()
{
	if(gg_rcon_socket>0 && !gg_rcon_missing) socket_close(gg_rcon_socket);
	gg_rcon_socket=0; gg_rcon_state=0;
}
stock bool:gg_rcon_number(const value[], bool:decimal)
{
	new digits, dots;
	for(new i=0;value[i];i++)
	{
		if(value[i]>='0' && value[i]<='9') digits++;
		else if(decimal && value[i]=='.' && !dots) dots++;
		else return false;
	}
	return digits>0;
}
public gg_rcon_tick()
{
	if(gg_rcon_missing) return;
	if(!get_pcvar_num(gg_health_persist) || !get_pcvar_num(gg_rcon_enabled) || gg_lt_shutdown || gg_mapchange_dispatched)
	{
		gg_rcon_close(); gg_rcon_seen=0; return;
	}
	if(gg_rcon_failed) return;
	new now=get_systime();
	if(!gg_rcon_state)
	{
		if(now<gg_rcon_next) return;
		gg_rcon_next=now+clamp(get_pcvar_num(gg_rcon_interval),10,300);
		new password[128]; get_cvar_string("rcon_password",password,charsmax(password));
		if(!password[0]) return;
		// Never send credentials to a remote host. Loopback-only by design.
		new port=get_cvar_num("hostport"), err;
		if(port<1) { new colon=contain(serverip,":"); if(colon>=0) port=str_to_num(serverip[colon+1]); }
		if(port<1 || port>65535) return;
		gg_rcon_socket=socket_open("127.0.0.1",port,SOCKET_UDP,err,SOCK_NON_BLOCKING);
		if(gg_rcon_socket<=0) { gg_rcon_socket=0; return; }
		new packet[32]; packet[0]=255; packet[1]=255; packet[2]=255; packet[3]=255;
		copy(packet[4],27,"challenge rcon^n");
		if(socket_send2(gg_rcon_socket,packet,strlen(packet))<=0) { gg_rcon_close(); return; }
		gg_rcon_state=1; gg_rcon_deadline=now+3; return;
	}
	if(now>=gg_rcon_deadline) { gg_net_integrate(now); gg_rcon_close(); gg_rcon_seen=0; gg_rcon_next=now+max(60,clamp(get_pcvar_num(gg_rcon_interval),10,300)); return; }
	if(!socket_is_readable(gg_rcon_socket,0)) return;
	new response[1024], n=socket_recv(gg_rcon_socket,response,charsmax(response));
	if(n<5) return;
	response[n]=0;
	for(new i=0;i<4;i++) if((response[i]&255)!=255) return;
	if(gg_rcon_state==1)
	{
		new a[32], b[32], challenge[32];
		parse(response[4],a,charsmax(a),b,charsmax(b),challenge,charsmax(challenge));
		if(!equal(a,"challenge") || !equal(b,"rcon")) return;
		new offset=(challenge[0]=='-')?1:0;
		if(!gg_rcon_number(challenge[offset],false)) { gg_rcon_close(); return; }
		new password[128], packet[256]; get_cvar_string("rcon_password",password,charsmax(password));
		if(!password[0] || strlen(password)>=charsmax(password) || contain(password,"^"")>=0 || contain(password,"^n")>=0 || contain(password,"^r")>=0) { gg_rcon_close(); gg_rcon_failed=true; return; }
		packet[0]=255; packet[1]=255; packet[2]=255; packet[3]=255;
		formatex(packet[4],251,"rcon %s ^"%s^" stats^n",challenge,password);
		if(socket_send2(gg_rcon_socket,packet,strlen(packet))<=0) { gg_rcon_close(); return; }
		gg_rcon_state=2; gg_rcon_deadline=now+3; return;
	}
	// GoldSrc A2A_PRINT response (0x6c), followed by text.
	if(response[4]!='l') return;
	if(containi(response[5],"bad rcon")>=0 || containi(response[5],"password")>=0 || containi(response[5],"banned")>=0)
	{ gg_rcon_failed=true; gg_rcon_seen=0; gg_rcon_close(); return; }
	new header=containi(response[5],"CPU");
	if(header<0) return;
	new start=5+header;
	while(response[start] && response[start]!='^n') start++;
	if(!response[start]) return;
	new cpu[32], incoming[32], outgoing[32], uptime[32], users[32], fps[32], players[32];
	if(parse(response[start+1],cpu,31,incoming,31,outgoing,31,uptime,31,users,31,fps,31,players,31)!=7) return;
	if(!gg_rcon_number(cpu,true) || !gg_rcon_number(incoming,true) || !gg_rcon_number(outgoing,true) || !gg_rcon_number(uptime,false) || !gg_rcon_number(users,false) || !gg_rcon_number(fps,true) || !gg_rcon_number(players,false)) return;
	new Float:cpu_value=str_to_float(cpu), Float:in_value=str_to_float(incoming), Float:out_value=str_to_float(outgoing), Float:fps_value=str_to_float(fps);
	if(strlen(uptime)>9 || !(cpu_value>=0.0 && cpu_value<=10000.0 && in_value>=0.0 && in_value<=100000000.0 && out_value>=0.0 && out_value<=100000000.0 && fps_value>=0.0 && fps_value<=1000000.0)) return;
	gg_net_integrate(now);
	gg_rcon_cpu=cpu_value; gg_rcon_in=in_value; gg_rcon_out=out_value;
	gg_rcon_uptime=str_to_num(uptime); gg_rcon_fps=str_to_float(fps);
	if(gg_engine_started && now>=gg_engine_started)
	{
		if(!gg_cpu_samples || gg_rcon_cpu<gg_cpu_min) gg_cpu_min=gg_rcon_cpu;
		if(!gg_cpu_samples || gg_rcon_cpu>gg_cpu_max) gg_cpu_max=gg_rcon_cpu;
		gg_cpu_sum+=gg_rcon_cpu; gg_cpu_samples++;
		if(gg_rcon_in>gg_net_in_max) gg_net_in_max=gg_rcon_in;
		if(gg_rcon_out>gg_net_out_max) gg_net_out_max=gg_rcon_out;
		gg_net_in_sum+=gg_rcon_in; gg_net_out_sum+=gg_rcon_out; gg_net_samples++;

	}
	gg_rcon_seen=now; gg_rcon_close();
}
