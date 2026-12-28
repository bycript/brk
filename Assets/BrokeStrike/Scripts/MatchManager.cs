using System.Collections.Generic;
using UnityEngine;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>
    /// Corazón de la partida: fases de ronda, marcador, bomba C4 (plantar/desactivar/explotar),
    /// spawns únicos (>= 1.6 m), muerte/espectador/respawn, killfeed, loot y sprays por ronda.
    /// Offline con bots; online el host es autoridad y replica estado vía NetLobby.
    /// </summary>
    public class MatchManager : MonoBehaviour
    {
        public static MatchManager Instance;
        public enum Phase { Warmup, Freeze, Live, RoundEnd, MatchEnd }

        public GameMode mode = GameMode.Defuse;
        public int mapIndex = 0;
        public Difficulty difficulty = Difficulty.Medium;
        public int botCount = 6;
        public bool IsOnline;

        public Phase State { get; private set; } = Phase.Warmup;
        public float PhaseTimer { get; private set; }
        public int ctScore, tScore;
        public int ctAlive, tAlive;
        public float RoundTimeLeft;
        public C4Bomb PlantedBomb { get; private set; }
        public bool BombPlanted { get { return PlantedBomb != null && !PlantedBomb.defused && !PlantedBomb.Exploded; } }
        int _bombCarrierIdx = -1;
        int _plantProgress = 0; float _plantTime;
        float _defuseProgress;
        FpsPawn _defuser;
        readonly List<FpsPawn> _pawns = new List<FpsPawn>();
        MapBuilder.BuiltMap _map;
        Transform _matchRoot;
        public Vector2Int roundRosterSeed;

        public static List<FpsPawn> AllPawns()
        {
            return Instance != null ? Instance._pawns : new List<FpsPawn>();
        }

        public static void Register(FpsPawn p) { if (Instance != null && p != null && !Instance._pawns.Contains(p)) Instance._pawns.Add(p); }
        public static void Unregister(FpsPawn p) { if (Instance != null) Instance._pawns.Remove(p); }

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        void OnDestroy()
        {
            if (Instance == this) Instance = null;
        }

        // ------------------------------------------------------------------ arranque
        public void StartMatchOffline(int mapIdx, GameMode m, Difficulty diff, int bots, Team localTeam, string opId, WeaponId primary)
        {
            mode = m;
            mapIndex = mapIdx;
            difficulty = diff;
            botCount = Mathf.Clamp(bots, 0, 9);
            IsOnline = false;
            BuildWorld();
            var local = SpawnPlayer("Vos", localTeam, opId, 0, primary, false);
            var cam = GameApp.Instance.LocalCamera;
            cam.Setup(local, SettingsManager.Cur.cam3p);
            GameApp.Instance.AttachViewmodel(local);
            int botsPer = botCount / 2;
            int extra = botCount % 2;
            for (int i = 0; i < botsPer + (localTeam == Team.CT ? extra : 0); i++)
                SpawnBot(Team.CT, i);
            for (int i = 0; i < botsPer + (localTeam == Team.T ? extra : 0); i++)
                SpawnBot(Team.T, i);
            AssignBombCarrier();
            BeginRound(true);
            if (UiHud.Instance != null) UiHud.Instance.ShowHud(true);
            Cursor.lockState = CursorLockMode.Locked;
            Cursor.visible = false;
        }

        public void StartMatchOnline(int mapIdx, GameMode m)
        {
            mode = m;
            mapIndex = mapIdx;
            IsOnline = true;
            botCount = 0;
            BuildWorld();
            BeginRound(true);
            if (UiHud.Instance != null) UiHud.Instance.ShowHud(true);
        }

        void BuildWorld()
        {
            _matchRoot = new GameObject("Match").transform;
            BotNav.ResetCache();
            _map = MapBuilder.Build(mapIndex, _matchRoot);
            BotNav.Map = _map;
            MapBuilder.SetupLighting(_matchRoot, Vector3.zero);
            var bounds = new Bounds();
            bool any = false;
            foreach (var wp in _map.waypoints)
            {
                if (any) bounds.Encapsulate(wp); else { bounds = new Bounds(wp, Vector3.zero); any = true; }
            }
            _map.boundsMin = bounds.min; _map.boundsMax = bounds.max;
        }

        public MapBuilder.BuiltMap Map { get { return _map; } }

        // ------------------------------------------------------------------ spawns seguros
        public static Vector3 PickUniqueSpawn(Vector3[] points, Team team)
        {
            if (points == null || points.Length == 0) return Vector3.zero;
            var best = points[0];
            float bestMin = -1f;
            for (int attempt = 0; attempt < 8; attempt++)
            {
                var cand = points[Random.Range(0, points.Length)];
                float minDist = float.MaxValue;
                foreach (var p in AllPawns())
                {
                    if (p == null) continue;
                    minDist = Mathf.Min(minDist, Vector3.Distance(p.transform.position, cand));
                }
                if (minDist >= 1.6f) return cand;
                if (minDist > bestMin) { bestMin = minDist; best = cand; }
            }
            return best;
        }

        public FpsPawn SpawnPlayer(string name, Team team, string opId, int userIndex, WeaponId primary, bool remote)
        {
            var go = new GameObject("Pawn_" + name);
            if (_matchRoot != null) go.transform.SetParent(_matchRoot, false);
            go.AddComponent<CharacterController>();
            var pawn = go.AddComponent<FpsPawn>();
            pawn.Setup(remote ? FpsPawn.Mode.Remote : FpsPawn.Mode.Local, team, opId, name, userIndex);
            var spawn = PickUniqueSpawn(team == Team.CT ? _map.def.spawnCT : _map.def.spawnT, team);
            pawn.transform.position = spawn;
            pawn.lookYaw = team == Team.CT ? 0f : 180f;
            pawn.lookPitch = 0f;
            if (!remote)
            {
                pawn.weapons.GiveLoadout(team, primary, team == Team.T ? WeaponId.Glock : WeaponId.USP, false);
                pawn.weapons.Equip(1, true);
            }
            return pawn;
        }

        void SpawnBot(Team team, int i)
        {
            var go = new GameObject("Bot_" + team + i);
            if (_matchRoot != null) go.transform.SetParent(_matchRoot, false);
            go.AddComponent<CharacterController>();
            var pawn = go.AddComponent<FpsPawn>();
            var ops = GameConfig.Operators;
            string op = "";
            foreach (var o in ops) if (o.team == team) { op = o.id; break; }
            var opList = new List<string>();
            foreach (var o in ops) if (o.team == team) opList.Add(o.id);
            op = opList[Random.Range(0, opList.Count)];
            pawn.Setup(FpsPawn.Mode.Bot, team, op, (team == Team.CT ? "BOT_CT_" : "BOT_T_") + (i + 1), -1 - i);
            var spawn = PickUniqueSpawn(team == Team.CT ? _map.def.spawnCT : _map.def.spawnT, team);
            pawn.transform.position = spawn;
            pawn.lookYaw = team == Team.CT ? 0f : 180f;
            var brain = go.AddComponent<BotBrain>();
            pawn.bot = brain;
            brain.Init(pawn, difficulty);
            pawn.weapons.GiveLoadout(team, PickPrimary(team), team == Team.T ? WeaponId.Glock : WeaponId.USP, false);
            pawn.weapons.Equip(1, true);
        }

        public WeaponId PickPrimary(Team team)
        {
            return team == Team.T ? WeaponId.AK47 : WeaponId.M4;
        }

        void AssignBombCarrier()
        {
            if (mode != GameMode.Defuse) return;
            _bombCarrierIdx = -1;
            foreach (var p in _pawns)
            {
                if (p.team == Team.T && p.IsAlive) { _bombCarrierIdx = p.GetInstanceID(); break; }
            }
            foreach (var p in _pawns)
            {
                if (p.weapons == null) continue;
                bool carrier = p.team == Team.T && p.GetInstanceID() == _bombCarrierIdx;
                var slot7 = p.weapons.GetSlot(7);
                if (carrier && slot7 != null && !slot7.has) p.weapons.SetSlotPublic(7, WeaponId.C4);
                if (!carrier && slot7 != null && slot7.has && slot7.id == WeaponId.C4) p.weapons.SetSlotPublic(7, WeaponId.None);
            }
        }

        public bool IsBombCarrier(FpsPawn p)
        {
            return p != null && p.team == Team.T && p.GetInstanceID() == _bombCarrierIdx;
        }

        public bool HasC4(FpsPawn p)
        {
            if (!IsBombCarrier(p) || !p.IsAlive) return false;
            var s = p.weapons.GetSlot(7);
            return s != null && s.has && s.id == WeaponId.C4;
        }

        // ------------------------------------------------------------------ ronda
        public void BeginRound(bool first)
        {
            if (mode == GameMode.Defuse) { State = Phase.Freeze; PhaseTimer = GameConfig.FreezeTime; }
            else { State = Phase.Live; PhaseTimer = GameConfig.RoundTime; }
            RoundTimeLeft = GameConfig.RoundTime;
            LootSystem.ClearAll();
            SpraySystem.ClearAll();
            if (PlantedBomb != null) Destroy(PlantedBomb.gameObject);
            PlantedBomb = null;
            _defuser = null;
            _defuseProgress = 0f;

            if (mode == GameMode.Defuse)
            {
                foreach (var p in _pawns)
                {
                    if (p == null) continue;
                    p.IsRespawnBlocked = false;
                    p.Respawn(PickUniqueSpawn(p.team == Team.CT ? _map.def.spawnCT : _map.def.spawnT, p.team), p.team, p.opId);
                }
                AssignBombCarrier();
            }
            else
            {
                foreach (var p in _pawns) if (p != null && !p.IsAlive) RespawnOne(p);
            }
            AudioManager.Play2d("round_start", 0.7f, 0f);
            if (UiHud.Instance != null) UiHud.Instance.OnRoundStart();
            NetLobby.Instance?.BroadcastRoundState();
        }

        public bool CanAct(FpsPawn p)
        {
            if (mode != GameMode.Defuse) return State != Phase.MatchEnd;
            return State == Phase.Live;
        }

        public bool CanPlant(FpsPawn p)
        {
            if (mode != GameMode.Defuse || State != Phase.Live || !HasC4(p) || BombPlanted) return false;
            return InSite(p.transform.position);
        }

        bool InSite(Vector3 pos)
        {
            var d = _map.def;
            return Vector2.Distance(new Vector2(pos.x, pos.z), new Vector2(d.siteA.x, d.siteA.z)) < d.siteRadius ||
                   Vector2.Distance(new Vector2(pos.x, pos.z), new Vector2(d.siteB.x, d.siteB.z)) < d.siteRadius;
        }

        public Vector3 RandomSitePoint()
        {
            var d = _map.def;
            var site = Random.value < 0.5f ? d.siteA : d.siteB;
            return BotNav.RandomPointNear(site, d.siteRadius * 0.6f);
        }

        public void FeedPlant(FpsPawn p, float dt)
        {
            if (!CanPlant(p)) { if (UiHud.Instance != null) UiHud.Instance.SetProgressBar(0f, ""); return; }
            _plantTime += dt;
            if (UiHud.Instance != null) UiHud.Instance.SetProgressBar(_plantTime / GameConfig.PlantTime, Loc.T("planting"));
            if (_plantTime >= GameConfig.PlantTime)
            {
                _plantTime = 0f;
                PlantBomb(p);
            }
        }

        void PlantBomb(FpsPawn p)
        {
            PlantedBomb = C4Bomb.Plant(p, p.transform.position);
            // quitar el C4 del inventario
            p.weapons.SetSlotPublic(7, WeaponId.None);
            p.weapons.Equip(3, true);
            AudioManager.Play2d("c4_plant", 0.9f, 0f);
            if (UiHud.Instance != null) UiHud.Instance.SetProgressBar(0f, "");
            if (UiHud.Instance != null) UiHud.Instance.ShowCenterMsg(Loc.T("bomb_planted"), 3f);
            NetLobby.Instance?.BroadcastRoundState();
        }

        public void FeedDefuse(FpsPawn p, float dt)
        {
            if (!BombPlanted || PlantedBomb == null) { if (UiHud.Instance != null) UiHud.Instance.SetProgressBar(0f, ""); return; }
            float dist = Vector3.Distance(p.transform.position, PlantedBomb.transform.position);
            if (dist > 1.8f) { if (UiHud.Instance != null) UiHud.Instance.SetProgressBar(0f, ""); return; }
            if (_defuser == null) { _defuser = p; AudioManager.Play2d("c4_defuse_start", 0.7f, 0f); }
            if (_defuser != p) return;
            _defuseProgress += dt;
            if (UiHud.Instance != null) UiHud.Instance.SetProgressBar(_defuseProgress / GameConfig.DefuseTime, Loc.T("defusing"));
            if (_defuseProgress >= GameConfig.DefuseTime)
            {
                _defuseProgress = 0f;
                _defuser = null;
                PlantedBomb.MarkDefused();
            }
        }

        public void OnBombExploded()
        {
            if (State != Phase.Live) return;
            EndRound(Team.T, "round_t");
        }

        public void OnBombDefused()
        {
            if (State != Phase.Live) return;
            EndRound(Team.CT, "round_ct");
        }

        public void AddTeamKill(Team team)
        {
            if (team == Team.CT) ctScore++;
            else tScore++;
        }

        public void OnKill(FpsPawn killer, FpsPawn victim, WeaponId wid, bool headshot)
        {
            if (UiHud.Instance != null)
                UiHud.Instance.AddKill(killer != null ? killer.displayName : "?", victim.displayName, wid, headshot);
            // muertes por eliminación
            CountAlive();
            if (mode == GameMode.Defuse && State == Phase.Live)
            {
                if (ctAlive == 0 && tAlive > 0) EndRound(Team.T, "round_t");
                else if (tAlive == 0 && ctAlive > 0 && !BombPlanted) EndRound(Team.CT, "round_ct");
            }
            if (killer != null && mode != GameMode.Defuse && killer.kills >= GameConfig.DmKillTarget)
                EndMatch(killer.team);
            NetLobby.Instance?.BroadcastRoundState();
        }

        void CountAlive()
        {
            ctAlive = tAlive = 0;
            foreach (var p in _pawns)
            {
                if (p == null || !p.IsAlive) continue;
                if (p.team == Team.CT) ctAlive++;
                else if (p.team == Team.T) tAlive++;
            }
        }

        void EndRound(Team winner, string locKey)
        {
            if (State != Phase.Live) return;
            State = Phase.RoundEnd;
            PhaseTimer = GameConfig.RoundEndTime;
            if (winner == Team.CT) ctScore++; else tScore++;
            AudioManager.Play2d(winner == Team.CT ? "round_win" : "round_lose", 0.8f, 0f);
            if (UiHud.Instance != null) UiHud.Instance.ShowCenterMsg(Loc.T(locKey), 3f);
            NetLobby.Instance?.BroadcastRoundState();
        }

        void EndMatch(Team winner)
        {
            State = Phase.MatchEnd;
            PhaseTimer = 6f;
            if (UiHud.Instance != null) UiHud.Instance.ShowCenterMsg(Loc.T(winner == Team.CT ? "match_ct" : "match_t"), 6f);
        }

        // ------------------------------------------------------------------ respawn / espectador
        void RespawnOne(FpsPawn p)
        {
            var spawn = PickUniqueSpawn(p.team == Team.CT ? _map.def.spawnCT : _map.def.spawnT, p.team);
            p.Respawn(spawn, p.team, p.opId);
            if (p.mode == FpsPawn.Mode.Bot && p.bot == null)
            {
                var brain = p.gameObject.AddComponent<BotBrain>();
                p.bot = brain;
                brain.Init(p, difficulty);
            }
        }

        public void SpectateNext(int dir)
        {
            var cam = GameApp.Instance != null ? GameApp.Instance.LocalCamera : null;
            if (cam == null) return;
            FpsPawn best = null;
            bool found = false;
            foreach (var p in _pawns)
            {
                if (p == null || !p.IsAlive || p == cam.specTarget || p.team != LocalTeam()) continue;
                if (dir >= 0 || best == null) { best = p; found = true; if (dir > 0) break; }
            }
            if (found && best != null) cam.StartSpectate(best);
            else cam.StartSpectate(null);
        }

        Team LocalTeam()
        {
            var cam = GameApp.Instance != null ? GameApp.Instance.LocalCamera : null;
            return cam != null && cam.pawn != null ? cam.pawn.team : Team.CT;
        }

        // ------------------------------------------------------------------ loop principal
        void Update()
        {
            if (_map == null) return; // sin mapa todavía (arranque online pre-partida)
            switch (State)
            {
                case Phase.Warmup:
                    PhaseTimer -= Time.deltaTime;
                    if (PhaseTimer <= 0f) BeginRound(false);
                    break;
                case Phase.Freeze:
                    PhaseTimer -= Time.deltaTime;
                    if (PhaseTimer <= 0f) { State = Phase.Live; PhaseTimer = GameConfig.RoundTime; }
                    break;
                case Phase.Live:
                    if (mode == GameMode.Defuse)
                    {
                        if (!BombPlanted)
                        {
                            RoundTimeLeft -= Time.deltaTime;
                            if (RoundTimeLeft <= 0f) EndRound(Team.CT, "round_ct");
                        }
                    }
                    else
                    {
                        RoundTimeLeft -= Time.deltaTime;
                        if (RoundTimeLeft <= 0f) EndMatch(ctScore >= tScore ? Team.CT : Team.T);
                    }
                    break;
                case Phase.RoundEnd:
                    PhaseTimer -= Time.deltaTime;
                    if (PhaseTimer <= 0f)
                    {
                        if (ctScore >= GameConfig.RoundsToWin || tScore >= GameConfig.RoundsToWin) EndMatch(ctScore >= GameConfig.RoundsToWin ? Team.CT : Team.T);
                        else BeginRound(false);
                    }
                    break;
                case Phase.MatchEnd:
                    PhaseTimer -= Time.deltaTime;
                    if (PhaseTimer <= 0f) GameApp.Instance?.BackToMenu();
                    break;
            }

            // respawn en DM / aim
            if (State == Phase.Live && mode != GameMode.Defuse)
            {
                foreach (var p in _pawns)
                {
                    if (p != null && !p.IsAlive && !p.IsRespawnBlocked)
                    {
                        p.respawnAt -= Time.deltaTime;
                        if (p.respawnAt <= 0f) RespawnOne(p);
                    }
                }
            }

            // loot prompt (local)
            var camL = GameApp.Instance != null ? GameApp.Instance.LocalCamera : null;
            if (camL != null && camL.pawn != null)
            {
                LootSystem.Tick(camL.pawn);
                // abrir mochila con E
                if (camL.pawn.IsAlive && camL.pawn.wantLoot && LootSystem.Nearest != null && State != Phase.MatchEnd)
                {
                    if (SettingsManager.Down(SettingsManager.Action.Loot))
                    {
                        var bag = LootSystem.OpenNearest(camL.pawn);
                        if (bag != null && UiHud.Instance != null) UiHud.Instance.OpenBackpack(bag);
                    }
                }
                // spray
                if (SettingsManager.Down(SettingsManager.Action.Spray) && camL.pawn.IsAlive && State == Phase.Live)
                    SpraySystem.TrySpray(camL.pawn, SettingsManager.Cur.spray);
            }
        }

        public float LocalRespawnRemaining(FpsPawn p)
        {
            return Mathf.Max(0f, p.respawnAt);
        }

        /// <summary>Aplica el estado de ronda replicado por el host (solo clientes).</summary>
        public void ApplyRemoteRoundState(Phase phase, float phaseTimer, float roundLeft, int ct, int t)
        {
            if (IsOnline && State != Phase.MatchEnd)
            {
                State = phase;
                PhaseTimer = phaseTimer;
                RoundTimeLeft = roundLeft;
                ctScore = ct;
                tScore = t;
            }
        }
    }
}
