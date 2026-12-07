<?php
if (!defined('GUNGAME_WEB')) { http_response_code(404); exit; }
require_once __DIR__.'/../includes/monitoring.php';
gg_monitor($db,$ggSchema??[], $server, $languagePreference, $c['gameservers']??[]);
