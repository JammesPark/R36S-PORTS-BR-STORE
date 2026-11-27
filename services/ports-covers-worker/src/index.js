// R36SPORTSBR STORE - capas do catalogo proprio (somente leitura publica).
// Base da loja: R36S PORT HUB por Lag do Lira - GPL-3.0.
// O bucket R2 permanece privado; apenas chaves enumeradas neste arquivo podem ser lidas.
// Nunca publicar os arquivos .7z atraves deste Worker.
const SOURCES = Object.freeze({
  "covers/action-squad_8a5d57e5.png": "https://archive.org/download/action-squad-1795482224/Action%20Squad.png",
  "covers/aestheta_991213be.png": "https://archive.org/download/aestheta/Aestheta.png",
  "covers/alice-in-clicheland_ed0c2aa9.png": "https://archive.org/download/alice-in-clicheland-1795483869/Alice%20In%20Clicheland.png",
  "covers/alien-shooter_3274f969.png": "https://archive.org/download/alien-shooter-1795484170/Alien%20Shooter.png",
  "covers/animal-crossing_49388d25.png": "https://archive.org/download/animal-crossing-1795486035/Animal%20Crossing.png",
  "covers/apple-rabble-dazzle_0de96050.png": "https://archive.org/download/apple-rabble-dazzle/Apple%20Rabble%20Dazzle.png",
  "covers/aquaria_fbe1a0e6.png": "https://archive.org/download/aquaria-1795486504/Aquaria.png",
  "covers/arcane-vale_8ad9cf18.png": "https://archive.org/download/arcane-vale/Arcane%20Vale.png",
  "covers/arco_7db0bfb2.png": "https://archive.org/download/arco-1795488296/Arco.png",
  "covers/avgn_9f82c961.png": "https://archive.org/download/avgn-1795488684/AVGN.png",
  "covers/axion-verge_4d9dffe4.png": "https://archive.org/download/axion-verge/Axion%20Verge.png",
  "covers/balatro_aa726609.png": "https://archive.org/download/balatro-1795489214/Balatro.png",
  "covers/banjo-kazooie-lighthouse_590ae857.png": "https://archive.org/download/banjo-kazooie-lighthouse/Banjo%20Kazooie%20%28Lighthouse%29.png",
  "covers/barony_9cdda978.jpg": "https://archive.org/download/barony-1795489581/Barony.jpg",
  "covers/bastion_6d9ef3e1.png": "https://archive.org/download/bastion-1795490818/Bastion.png",
  "covers/battletech-tabletop_1f27b52a.png": "https://archive.org/download/battletech-tabletop/BattleTech%20TableTop.png",
  "covers/beard-blade_7282e67e.png": "https://archive.org/download/beard-blade-1795491670/Beard%20Blade.png",
  "covers/billy-frontier_dc92955e.png": "https://archive.org/download/billy-frontier/Billy%20Frontier.png",
  "covers/biomass_a9bd165d.png": "https://archive.org/download/biomass-1795492078/Biomass.png",
  "covers/bit-trip-runner-2_69d06850.png": "https://archive.org/download/bit-trip-runner-2/Bit%20Trip%20Runner%202.png",
  "covers/blackout_012bf491.png": "https://archive.org/download/blackout-1795493398/Blackout.png",
  "covers/blazing-beaks_5e30720e.png": "https://archive.org/download/blazing-beaks/Blazing%20Beaks.png",
  "covers/blood_96cdf29d.png": "https://archive.org/download/blood-1795494513/Blood.png",
  "covers/bloodstained-curse-of-the-moon_7ff81e16.png": "https://archive.org/download/bloodstained-curse-of-the-moon/Bloodstained%20-%20Curse%20of%20the%20Moon.png",
  "covers/blossom-tales-the-sleeping-king_711086f6.png": "https://archive.org/download/blossom-tales-the-sleeping-king/Blossom%20Tales%20-%20The%20Sleeping%20King.png",
  "covers/bomb-chicken_1d21cd7e.png": "https://archive.org/download/bomb-chicken/Bomb%20Chicken.png",
  "covers/bot-vice_88cec84c.png": "https://archive.org/download/bot-vice/Bot%20Vice.png",
  "covers/braid_6bf1042d.png": "https://archive.org/download/braid-1795497693/Braid.png",
  "covers/brave-dogs-road_e0944f96.png": "https://archive.org/download/brave-dogs-road-1795696619/Brave%20Dogs%20Road.png",
  "covers/brotato-abyssal-terrors_d8f091d2.png": "https://archive.org/download/brotato-abyssal-terrors/Brotato%20-%20Abyssal%20Terrors.png",
  "covers/brotato-v2_2de05b53.png": "https://archive.org/download/brotato-v2/BrotatoV2.png",
  "covers/brother-brother_d0cb524c.png": "https://archive.org/download/brother-brother/Brother%20Brother.png",
  "covers/bully-anniversary-edition_d275a6d2.png": "https://archive.org/download/bully-anniversary-edition-1795499845/Bully%20-%20Anniversary%20Edition.png",
  "covers/castle-of-illusion_4555ea1c.png": "https://archive.org/download/castle-of-illusion-1795504440/Castle%20of%20Illusion.png",
  "covers/castlevania-tales-of-night-moon_5863ea7c.png": "https://archive.org/download/castlevania-tales-of-night-moon/Castlevania%20-%20Tales%20of%20Night%20Moon.png",
  "covers/cattails_c0e3a403.png": "https://archive.org/download/cattails-1795505804/Cattails.png",
  "covers/celeste_648e5de7.png": "https://archive.org/download/celeste-1795506843/Celeste.png",
  "covers/celeste64-fragments-of-the-mountain_8be637b2.png": "https://archive.org/download/celeste64-fragments-of-the-mountain/Celeste64%20-%20Fragments%20of%20the%20Mountain.png",
  "covers/charlie-murder_f05b483e.png": "https://archive.org/download/charlie-murder-1795508066/Charlie%20Murder.png",
  "covers/chasm_d2eb6c6b.png": "https://archive.org/download/chasm-1795510334/Chasm.png",
  "covers/chasm-the-rift_799d4c5c.png": "https://archive.org/download/chasm-the-rift-1795509173/Chasm%20-%20The%20Rift.png",
  "covers/chrono-trigger_40275f22.png": "https://archive.org/download/chrono-trigger-1795511118/Chrono%20Trigger.png",
  "covers/cod-black-ops-zombies_1240e1e0.png": "https://archive.org/download/cod-black-ops-zombies-1795512009/COD%20-%20Black%20Ops%20Zombies.png",
  "covers/coin-crypt_3cc86626.png": "https://archive.org/download/coin-crypt-1795512566/Coin%20Crypt.png",
  "covers/counter-strike-1-6_24558412.png": "https://archive.org/download/counter-strike-1-6-1795513782/Counter%20Strike%201.6.png",
  "covers/crashlands_48ebd21c.png": "https://archive.org/download/crashlands-1795515251/Crashlands.png",
  "covers/crazy-taxi-classic_0922eae1.png": "https://archive.org/download/crazy-taxi-classic-1795515630/Crazy%20Taxi%20Classic.png",
  "covers/cro-mag-rally_e011a1fa.png": "https://archive.org/download/cro-mag-rally-1795516030/Cro-Mag%20Rally.png",
  "covers/crypt-of-the-necrodancer_d20ed254.png": "https://archive.org/download/crypt-of-the-necrodancer/Crypt%20of%20the%20NecroDancer.png",
  "covers/crystalien-conflict-remake_5df506db.png": "https://archive.org/download/crystalien-conflict-remake-1795698384/Crystalien%20Conflict%20Remake.png",
  "covers/daikatana_c0c6b999.png": "https://archive.org/download/daikatana-1795518372/Daikatana.png",
  "covers/dan-the-man_8704d87a.png": "https://archive.org/download/dan-the-man-1795699977/Dan%20The%20Man.png",
  "covers/dead-cells_ce3e8dac.png": "https://archive.org/download/dead-cells-1795521434/Dead%20Cells.png",
  "covers/dead-knight_862d43d1.png": "https://archive.org/download/dead-knight-1795524315/Dead%20Knight.png",
  "covers/dead-space_398c6d06.png": "https://archive.org/download/dead-space-1795524655/Dead%20Space.png",
  "covers/death-road-to-canada_34a895a9.png": "https://archive.org/download/death-road-to-canada-1795524944/Death%20Road%20to%20Canada.png",
  "covers/deep-rune_b7e26ce4.png": "https://archive.org/download/deep-rune/Deep%20Rune.png",
  "covers/deirdre_d5083c78.png": "https://archive.org/download/deirdre-1795525407/Deirdre.png",
  "covers/deltarune_1d2b360b.png": "https://archive.org/download/deltarune-1795525956/Deltarune.png",
  "covers/descent-1795118297_0b4d64ab.png": "https://archive.org/download/descent-1795118297/Descent.png",
  "covers/descent-1795118971_2f86b8aa.png": "https://archive.org/download/descent-1795118971/Descent.png",
  "covers/descent-1795527815_a5375bcb.png": "https://archive.org/download/descent-1795527815/Descent.png",
  "covers/descent-2_3dcdd266.png": "https://archive.org/download/descent-2-1795526639/Descent%202.png",
  "covers/descent-3_63975c46.png": "https://archive.org/download/descent-3/Descent%203.png",
  "covers/destructivator-2_220849de.png": "https://archive.org/download/destructivator-2/Destructivator%202.png",
  "covers/devilutionx_0e21a91d.png": "https://archive.org/download/devilutionx-1795528777/DevilutionX.png",
  "covers/digital-tamers-reborn_24726500.png": "https://archive.org/download/digital-tamers-reborn/Digital%20Tamers%20-%20Reborn.png",
  "covers/disc-creatures_23424b36.png": "https://archive.org/download/disc-creatures/Disc%20Creatures.png",
  "covers/disc-room_705e2734.png": "https://archive.org/download/disc-room/Disc%20Room.png",
  "covers/dodd-goes-to-the-museum_920a0e42.png": "https://archive.org/download/dodd-goes-to-the-museum/Dodd%20Goes%20to%20the%20Museum.png",
  "covers/dokimon-quest_d6d8b33a.png": "https://archive.org/download/dokimon-quest/Dokimon%20Quest.png",
  "covers/don-t-starve_06cc8a66.jpg": "https://archive.org/download/don-t-starve/Don%C2%B4t%20Starve.jpg",
  "covers/doom-3-doom-3-roe-dublados_5a06158f.jpg": "https://archive.org/download/doom-3-doom-3-roe-dublados/DOOM%203%20%2B%20DOOM%203%20ROE%20%28DUBLADOS%29.jpg",
  "covers/doukutsu-rs_73c6decc.png": "https://archive.org/download/doukutsu-rs-1795537608/Doukutsu-rs.png",
  "covers/duke-nukem-3d_5979376e.png": "https://archive.org/download/duke-nukem-3d-1795538289/Duke%20Nukem%203D.png",
  "covers/dumpy-bumpy_0e91b660.png": "https://archive.org/download/dumpy-bumpy/Dumpy%20%26%20Bumpy.png",
  "covers/dungeon-antiqua_b657c73a.png": "https://archive.org/download/dungeon-antiqua/Dungeon%20Antiqua.png",
  "covers/dungeon-antiqua-2_f03a3692.png": "https://archive.org/download/dungeon-antiqua-2/Dungeon%20Antiqua%202.png",
  "covers/dungeon-quest_d3ba7778.png": "https://archive.org/download/dungeon-quest/Dungeon%20Quest.png",
  "covers/dust-an-elysian-tail_e99cb6ca.png": "https://archive.org/download/dust-an-elysian-tail-1795539820/Dust%20-%20an%20Elysian%20Tail.png",
  "covers/dysmantle_98a64702.png": "https://archive.org/download/dysmantle/Dysmantle.png",
  "covers/eldritch_978656fc.png": "https://archive.org/download/eldritch-1795542466/Eldritch.png",
  "covers/endacopia_428896a8.png": "https://archive.org/download/endacopia/Endacopia.png",
  "covers/evil-egg_992f32fa.png": "https://archive.org/download/evil-egg/EVIL%20EGG.png",
  "covers/evoland-legendary-edition_0297b5a4.png": "https://archive.org/download/evoland-legendary-edition-1795701683/Evoland%20Legendary%20Edition.png",
  "covers/f-zero-pocket_d1346d86.png": "https://archive.org/download/f-zero-pocket/F-Zero%20Pocket.png",
  "covers/fables-of-talumos_97963036.png": "https://archive.org/download/fables-of-talumos/Fables%20of%20Talumos.png",
  "covers/fallen-leaf_d6bdcc08.png": "https://archive.org/download/fallen-leaf/Fallen%20Leaf.png",
  "covers/fallout-2_4d3863cc.png": "https://archive.org/download/fallout-2-1795547694/Fallout%202.png",
  "covers/farm-keeper_6f5988f8.png": "https://archive.org/download/farm-keeper/Farm%20Keeper.png",
  "covers/farming-simulator-14_66ed3e23.webp": "https://archive.org/download/farming-simulator-14/Farming%20Simulator%2014.webp",
  "covers/fatebreak_6b2436ea.png": "https://archive.org/download/fatebreak/Fatebreak.png",
  "covers/fez_ab332444.png": "https://archive.org/download/fez-1795550652/Fez.png",
  "covers/finding-paradise_11738f60.png": "https://archive.org/download/finding-paradise-1795561067/Finding%20Paradise.png",
  "covers/flappy-bird_645abccb.png": "https://archive.org/download/flappy-bird-1795562373/Flappy%20Bird.png",
  "covers/flinthook_30ba987c.png": "https://archive.org/download/flinthook/Flinthook.png",
  "covers/forager_142953f2.png": "https://archive.org/download/forager-1795718874/Forager.png",
  "covers/freeciv_e53d87ed.png": "https://archive.org/download/freeciv-1795719737/FreeCiv.png",
  "covers/freedom-planet_5b33e696.png": "https://archive.org/download/freedom-planet-1795720037/Freedom%20Planet.png",
  "covers/friday-night-funkin_d0a5abcb.png": "https://archive.org/download/friday-night-funkin-1795722175/Friday%20Night%20Funkin.png",
  "covers/gato-roboto_81aad32f.png": "https://archive.org/download/gato-roboto-1795722580/Gato%20Roboto.png",
  "covers/geometry-dash_f9ec0b25.png": "https://archive.org/download/geometry-dash-1795723343/Geometry%20Dash.png",
  "covers/glass-moon_b87d8cba.png": "https://archive.org/download/glass-moon/Glass%20Moon.png",
  "covers/god-of-war-collection-v7-v1-8-0_f9ead1f8.jpg": "https://archive.org/download/god-of-war-collection-v7-v1-8-0/God%20of%20War%20Collection%20V7%20v1.8.0.jpg",
  "covers/godstone_550224a6.png": "https://archive.org/download/godstone/Godstone.png",
  "covers/gravity-circuit_8b779e60.png": "https://archive.org/download/gravity-circuit-1795734711/Gravity%20Circuit.png",
  "covers/gravity-storm-first-mission_42553b3a.png": "https://archive.org/download/gravity-storm-first-mission/Gravity%20Storm%20-%20First%20Mission.png",
  "covers/gunbrick-reloaded_5941071e.png": "https://archive.org/download/gunbrick-reloaded/Gunbrick%20Reloaded.png",
  "covers/half-life-restored_cb4faaf4.png": "https://archive.org/download/half-life-restored/Half-Life%20Restored.png",
  "covers/heart-of-darkness_55e44622.png": "https://archive.org/download/heart-of-darkness-1795748943-1795749885/Heart%20of%20Darkness.png",
  "covers/hexen-2-hexen-2-portal-of-praevus_c82fd94e.png": "https://archive.org/download/hexen-2-hexen-2-portal-of-praevus/Hexen%202%20%2B%20Hexen%202%20-%20Portal%20of%20Praevus.png",
  "covers/hiper-dbz_5d187764.png": "https://archive.org/download/hiper-dbz/Hiper%20DBZ.png",
  "covers/hojiya_935d47c8.png": "https://archive.org/download/hojiya/Hojiya.png",
  "covers/horizon-chase_b12de86e.png": "https://archive.org/download/horizon-chase-1795752861/Horizon%20Chase.png",
  "covers/hyper-light-drifter_ebbc0b6e.png": "https://archive.org/download/hyper-light-drifter-1795753884/Hyper%20Light%20Drifter.png",
  "covers/ice-rage_f242e214.png": "https://archive.org/download/ice-rage/Ice%20Rage.png",
  "covers/into-the-breach_2a602648.png": "https://archive.org/download/into-the-breach-1795757109/Into%20The%20Breach.png",
  "covers/itta_12f2992b.png": "https://archive.org/download/itta-1795759366/ITTA.png",
  "covers/jazz2-resurrection_a4bbbc74.png": "https://archive.org/download/jazz2-resurrection/Jazz2%20-%20Resurrection.png",
  "covers/jedi-academy_09d60b2f.png": "https://archive.org/download/jedi-academy-1795760839-1795762615/JediAcademy.png",
  "covers/jedi-outcast_752b1012.png": "https://archive.org/download/jedi-outcast/Jedi%20Outcast.png",
  "covers/l-abbaye-des-morts_b823ee65.png": "https://archive.org/download/l-abbaye-des-morts/L%27Abbaye%20des%20Morts.png",
  "covers/lego-racers_8b6d45ae.png": "https://archive.org/download/lego-racers-1795778379/LEGO%20Racers.png",
  "covers/limbo_ceaf3814.png": "https://archive.org/download/limbo-1795778669/Limbo.png",
  "covers/am2r_eb4c2880.png": "https://archive.org/download/am2r-1795485521/AM2R.png",
  "covers/final-fight-lns-ultimate_2834788c.png": "https://archive.org/download/final-fight-lns-ultimate/Final%20Fight%20-%20LNS%20Ultimate.png",
  "covers/flatout2_724054f9.jpg": "https://archive.org/download/flatout2-1795715335/FlatOut2.jpg",
  "covers/gauge-of-rage_1c3e9cc2.png": "https://archive.org/download/gauge-of-rage/Gauge%20Of%20Rage.png",
  "covers/guitar-nix_d9ccea83.png": "https://archive.org/download/guitar-nix/GuitarNix.png",
  "covers/half-life-2-ep1-ep2-lost-portal_e7ed0ceb.jpg": "https://archive.org/download/half-life-2-ep1-ep2-lost-portal-dublado-hf2-ep1-lost-e-portal/Half-Life%202%20-%20EP1%2C%20EP2%2C%20Lost%20%2B%20Portal%20%28%20DUBLADO%20HF2%2C%20EP1%2C%20LOST%20E%20PORTAL%20%29.jpg",
  "covers/hammerwatch_43d37602.png": "https://archive.org/download/hammerwatch/Hammerwatch.png",
  "covers/humming-out_9e8a0ece.png": "https://archive.org/download/humming-out/Humming%20Out.png",
  "covers/iconoclasts_a3071ae1.png": "https://archive.org/download/iconoclasts-1795755603/Iconoclasts.png",
  "covers/isles-of-sea-and-sky_72fdf600.png": "https://archive.org/download/isles-of-sea-and-sky/Isles%20of%20Sea%20and%20Sky.png",
  "covers/la-mulana_afd3fd5a.png": "https://archive.org/download/la-mulana-1795777756/La-Mulana.png",
  "covers/lasagna-boy-classic_0302b38e.png": "https://archive.org/download/lasagna-boy-classic/Lasagna%20Boy%20Classic.png",
  "covers/lisa-the-bashful_7be9b91a.png": "https://archive.org/download/lisa-the-bashful/LISA%20-%20The%20Bashful.png",
  "covers/lisa-the-hopeful_5d3cd436.png": "https://archive.org/download/lisa-the-hopeful/LISA%20-%20The%20Hopeful.png"
});
const MAX_BYTES = 2 * 1024 * 1024;
const MIME = {png:"image/png",jpg:"image/jpeg",webp:"image/webp"};

function detectImage(bytes) {
  if (!bytes || bytes.byteLength < 16 || bytes.byteLength > MAX_BYTES) return null;
  const b = new Uint8Array(bytes);
  if (b[0]===137 && b[1]===80 && b[2]===78 && b[3]===71 && b[4]===13 && b[5]===10 && b[6]===26 && b[7]===10) return "image/png";
  if (b[0]===255 && b[1]===216 && b[2]===255) return "image/jpeg";
  if (String.fromCharCode(...b.subarray(0,4))==="RIFF" && String.fromCharCode(...b.subarray(8,12))==="WEBP") return "image/webp";
  return null;
}

const sharedHeaders = {
  "Cache-Control":"public, max-age=86400, stale-while-revalidate=604800",
  "X-Content-Type-Options":"nosniff",
  "Access-Control-Allow-Origin":"*"
};

export default {
  async fetch(request,env) {
    if (request.method!=="GET" && request.method!=="HEAD") return new Response("Method Not Allowed",{status:405,headers:{"Allow":"GET, HEAD"}});
    const path=new URL(request.url).pathname;
    if (path==="/health") return new Response(JSON.stringify({ok:true,service:"r36s-ports-br-covers",items:Object.keys(SOURCES).length}),{headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
    const key=path.startsWith("/")?path.slice(1):path;
    const origin=Object.prototype.hasOwnProperty.call(SOURCES,key)?SOURCES[key]:null;
    if (!origin) return new Response("Not found",{status:404});
    const ext=key.slice(key.lastIndexOf(".")+1);
    const headers={...sharedHeaders,"Content-Type":MIME[ext]};
    try {
      const cached=await env.COVERS.get(key);
      if (cached) {
        headers["Content-Type"]=cached.httpMetadata?.contentType || MIME[ext];
        headers["X-Cover-Cache"]="R2";
        if (request.method==="HEAD") return new Response(null,{status:200,headers});
        return new Response(cached.body,{status:200,headers});
      }
      if (request.method==="HEAD") return new Response(null,{status:404,headers:{"Cache-Control":"no-store"}});
      const controller=new AbortController();
      const timer=setTimeout(()=>controller.abort(),18000);
      let resp;
      try {resp=await fetch(origin,{signal:controller.signal,redirect:"follow",headers:{"User-Agent":"R36SPORTSBR-STORE-Covers/1.0"}});}
      finally {clearTimeout(timer);}
      if (!resp.ok) return new Response("Origin unavailable",{status:502,headers:{"Cache-Control":"no-store"}});
      const stated=Number(resp.headers.get("Content-Length")||0);
      if (stated>MAX_BYTES) return new Response("Image too large",{status:502});
      const bytes=await resp.arrayBuffer();
      const actualMime=detectImage(bytes);
      if (!actualMime) return new Response("Invalid image",{status:502,headers:{"Cache-Control":"no-store"}});
      await env.COVERS.put(key,bytes,{httpMetadata:{contentType:actualMime},customMetadata:{source:"archive.org"}});
      headers["Content-Type"]=actualMime;
      headers["X-Cover-Cache"]="Archive-to-R2";
      return new Response(bytes,{status:200,headers});
    } catch (e) {
      console.warn("cover failed:",key,String(e));
      return new Response("Temporarily unavailable",{status:503,headers:{"Cache-Control":"no-store"}});
    }
  }
};
