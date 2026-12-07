<?php
/** Shared local game artwork lookup. GameQ protocol identifiers remain independent. */
function ggGameFolder(string $game): string {
    return ['cs16'=>'cstrike','cstrike'=>'cstrike','cscz'=>'czero','czero'=>'czero','css'=>'css','csgo'=>'csgo','cs2'=>'cs2'][strtolower(trim($game))] ?? '';
}
function ggGameAsset(string $game, bool $large=false): string {
    $folder=ggGameFolder($game);
    $path='assets/images/games/'.$folder.($large?'-big.png':'.gif');
    return $folder!=='' && is_file(dirname(__DIR__).'/'.$path) ? $path : '';
}
function ggMapImage(string $game, string $map): string {
    $base='assets/images/maps/'; $game=ggGameFolder($game); $map=strtolower(trim($map));
    if (!preg_match('/^[a-z0-9_-]{1,128}$/D',$map)) return $base.'noimage.jpg';
    $folders=$game===''?['cstrike','czero']:($game==='czero'?['czero','cstrike']:[$game]);
    foreach($folders as $folder) {
        $names=[$map]; if($folder==='czero' && !str_ends_with($map,'_cz')) $names[]=$map.'_cz';
        if($folder==='cstrike' && str_ends_with($map,'_cz')) $names[]=substr($map,0,-3);
        foreach($names as $name) foreach(['webp','jpg','png'] as $ext) {
            $path=$base.$folder.'/'.$name.'.'.$ext;
            if(is_file(dirname(__DIR__).'/'.$path)) return $path;
        }
    }
    return $base.'noimage.jpg';
}
function ggAssetServerGame(string $server): string {
    if (array_key_exists($server,$GLOBALS['ggIdentityGames']??[])) return $GLOBALS['ggIdentityGames'][$server];
    $configured=$GLOBALS['c']['gameservers']['game_folders'][$server]??'';
    if($game=ggGameFolder((string)$configured)) return $game;
    static $games=null;
    if($games===null){$file=dirname(__DIR__).'/cache/servers.json';$data=is_readable($file)?json_decode((string)file_get_contents($file),true):null;$games=[];foreach($data['servers']??[] as $card) $games[$card['address']??'']=ggGameFolder((string)($card['game']??''));}
    return $games[$server]??'';
}
function ggWeaponImage(string $game,int $id): string {
    $game=ggGameFolder($game);
    // AMXX CSW IDs are GoldSrc-specific; never apply them to Source/GO.
    if(!in_array($game,['','cstrike','czero'],true)) return '';
    $names=[1=>'p228',3=>'scout',4=>'grenade',5=>'xm1014',7=>'mac10',8=>'aug',9=>'smokegrenade',10=>'elite',11=>'fiveseven',12=>'ump45',13=>'sg550',14=>'galil',15=>'famas',16=>'usp',17=>'glock18',18=>'awp',19=>'mp5navy',20=>'m249',21=>'m3',22=>'m4a1',23=>'tmp',24=>'g3sg1',25=>'flashbang',26=>'deagle',27=>'sg552',28=>'ak47',29=>'knife',30=>'p90'];
    if(!isset($names[$id])) return '';
    foreach($game==='czero'?['czero','cstrike']:['cstrike','czero'] as $folder) foreach(array_unique([$names[$id],$id===10?'elites':$names[$id],$id===12?'ump':$names[$id]]) as $name){$path='assets/images/weapons/'.$folder.'/'.$name.'.png';if(is_file(dirname(__DIR__).'/'.$path)) return $path;}
    return '';
}

/** Canonical names for future Source adapters; no cross-engine numeric ID guessing. */
function ggWeaponImageByName(string $game,string $weapon): string {
 $game=ggGameFolder($game);$weapon=strtolower(trim($weapon));if(str_starts_with($weapon,'weapon_'))$weapon=substr($weapon,7);if($game===''||!preg_match('/^[a-z0-9_-]{1,64}$/D',$weapon))return '';
 foreach(['png','webp','jpg'] as $ext){$path='assets/images/weapons/'.$game.'/'.$weapon.'.'.$ext;if(is_file(dirname(__DIR__).'/'.$path))return $path;}return '';
}

function gg_game_label(string $game): string {
 return ['cstrike'=>'Counter-Strike 1.6','czero'=>'Counter-Strike: Condition Zero','css'=>'Counter-Strike: Source','csgo'=>'Counter-Strike: Global Offensive','cs2'=>'Counter-Strike 2'][ggGameFolder($game)]??translate('game.unknown');
}
