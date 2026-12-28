using System.Collections;
using System.Collections.Generic;
using Alteruna.Multiplayer.Core;
using UnityEngine;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>
    /// Bootstrap de la escena Boot: secuencia de carga con barra dorada, cámara, menús,
    /// arranque de partidas offline/online y limpieza al volver al menú.
    /// </summary>
    public class GameApp : MonoBehaviour
    {
        public static GameApp Instance;

        public FpsCamera LocalCamera { get; private set; }
        public FpsPawn LocalPawn { get; private set; }
        public LiveViewport viewport;

        UiMenus.MainMenu _main;
        UiMenus.Deploy _deploy;
        UiMenus.Servers _servers;
        UiMenus.Locker _locker;
        UiMenus.Settings _settings;
        UiMenus.Loading _loading;
        UiHud _hud;
        Canvas _menuCanvas;
        Camera _cam;
        string _screen = "";
        GameObject _matchMgrGo;
        WeaponView _view;
        WeaponId _offlinePrimary = WeaponId.AK47;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);
            SettingsManager.Load();
            Application.targetFrameRate = 60;
            QualitySettings.vSyncCount = 1;
            QualitySettings.shadowDistance = 40f;
            Screen.fullScreen = SettingsManager.Cur.fullscreen;
            AudioManager.Init(transform);
            FxPool.Init(transform);
        }

        IEnumerator Start()
        {
            CreateMainCamera();
            _menuCanvas = UiTheme.MakeCanvas(null, "MenuCanvas", 10);
            UiTheme.EnsureEventSystem();
            _loading = new UiMenus.Loading(_menuCanvas.transform);
            _loading.Show();

            // MatchManager inactivo desde el boot (registra pawns de avatares online)
            _matchMgrGo = new GameObject("MatchManager");
            _matchMgrGo.AddComponent<MatchManager>();

            yield return Step(0.15f, "Loading settings & audio...", "", () =>
            {
                AudioManager.ValidateAll();
                AudioManager.ApplyVolumes();
            });
            yield return Step(0.4f, "Loading characters & weapons...", MapNames[0], () =>
            {
                Resources.LoadAll<GameObject>("Models/Characters");
                Resources.LoadAll<GameObject>("Models/Weapons");
                Resources.LoadAll<GameObject>("Models/Props");
            });
            yield return Step(0.65f, "Loading world textures...", "", () =>
            {
                Resources.LoadAll<Texture2D>("Textures");
                Resources.LoadAll<Texture2D>("Sprays");
            });
            yield return Step(0.85f, "Building interface...", "", () =>
            {
                viewport = new LiveViewport();
                viewport.Build(_menuCanvas.transform);
                _main = new UiMenus.MainMenu(_menuCanvas.transform);
                _deploy = new UiMenus.Deploy(_menuCanvas.transform);
                _servers = new UiMenus.Servers(_menuCanvas.transform);
                _locker = new UiMenus.Locker(_menuCanvas.transform);
                _settings = new UiMenus.Settings(_menuCanvas.transform);
                var hudGo = UiHud.Build(_menuCanvas.transform);
                _hud = hudGo;
                ShowScreen("menu");
            });
            yield return Step(1f, "Ready", "", () => { });
            _loading.Hide();
        }

        IEnumerator Step(float progress, string label, string mapName, System.Action work)
        {
            var tip = MapTips[Random.Range(0, MapTips.Length)];
            _loading.Set(progress, label, mapName, tip);
            yield return null;
            if (work != null) work();
            yield return null;
        }

        void CreateMainCamera()
        {
            var go = new GameObject("MainCamera");
            go.tag = "MainCamera";
            _cam = go.AddComponent<Camera>();
            _cam.backgroundColor = new Color(0.52f, 0.55f, 0.60f);
            _cam.clearFlags = CameraClearFlags.SolidColor;
            _cam.fieldOfView = FpsCamera.BaseFov;
            go.AddComponent<AudioListener>();
            LocalCamera = go.AddComponent<FpsCamera>();
            _cam.farClipPlane = 160f;
            _cam.nearClipPlane = 0.05f;
        }

        // ---------------------------------------------------------------- pantallas
        public void ServerRefresh()
        {
            if (_servers != null) _servers.Tick();
        }

        public void ServerFillRooms(System.Collections.Generic.List<Room> rooms)
        {
            if (_servers != null) _servers.FillRooms(rooms);
        }

        public void ShowScreen(string name)
        {
            _screen = name;
            if (_main != null) _main.Show(name == "menu");
            if (_deploy != null) _deploy.Show(name == "deploy");
            if (_servers != null) _servers.Show(name == "servers");
            if (_locker != null) _locker.Show(name == "locker");
            if (_settings != null) _settings.Show(name == "settings");
            if (name == "servers")
            {
                NetLobby.Ensure(transform);
                NetLobby.Instance.Connect();
            }
            bool inMenu = name != "match";
            Cursor.lockState = inMenu ? CursorLockMode.None : CursorLockMode.Locked;
            Cursor.visible = inMenu;
            if (_hud != null && name != "match") _hud.ShowHud(false);
            if (viewport != null) viewport.autoSpin = name == "menu" || name == "locker" || name == "deploy";
        }

        void Update()
        {
            if (viewport != null) viewport.Update();
            if (_screen == "servers" && _servers != null) { _servers.Tick(); UiMenus.InputHack.Tick(); }
            if (_screen == "settings" && _settings != null) _settings.Tick();
        }

        // ---------------------------------------------------------------- offline
        public void StartOfflineFromDeploy()
        {
            StartCoroutine(OfflineFlow());
        }

        IEnumerator OfflineFlow()
        {
            ShowScreen("loading");
            _loading.Show();
            _loading.Set(0.2f, Loc.T("loading_map"), MapDisplays[SettingsManager.DeployCfg.map], MapTips[Random.Range(0, MapTips.Length)]);
            yield return null;
            var mm = _matchMgrGo.GetComponent<MatchManager>();
            var team = SettingsManager.DeployCfg.teamCT ? Team.CT : Team.T;
            _offlinePrimary = SettingsManager.DeployCfg.primary;
            yield return null;
            _loading.Set(0.7f, Loc.T("loading_map"), MapDisplays[SettingsManager.DeployCfg.map], "");
            yield return null;
            mm.StartMatchOffline(SettingsManager.DeployCfg.map, (GameMode)SettingsManager.DeployCfg.mode,
                (Difficulty)SettingsManager.DeployCfg.difficulty, SettingsManager.DeployCfg.bots, team, SettingsManager.Cur.opId, _offlinePrimary);
            _loading.Hide();
            ShowScreen("match");
            if (_hud != null) _hud.ShowHud(true);
        }

        // ---------------------------------------------------------------- online
        public void CreateServerFromUI()
        {
            var code = NetLobby.MakeRoomCode();
            NetLobby.Instance.CreateServer(code, SettingsManager.DeployCfg.map, SettingsManager.DeployCfg.mode, 10);
            if (_servers != null) _servers.SetStatus("Creating room " + code + "...");
        }

        public void OnOnlineRoomJoined(int map, GameMode mode, bool isHost)
        {
            StartCoroutine(OnlineLobbyFlow(map, mode, isHost));
        }

        IEnumerator OnlineLobbyFlow(int map, GameMode mode, bool isHost)
        {
            ShowScreen("loading");
            _loading.Show();
            _loading.Set(0.5f, Loc.T("waiting_players"), MapDisplays[Mathf.Clamp(map, 0, 2)], MapTips[Random.Range(0, MapTips.Length)]);
            yield return null;
            var mm = _matchMgrGo.GetComponent<MatchManager>();
            mm.IsOnline = true;
            mm.mapIndex = map;
            mm.mode = mode;
            yield return null;
            NetLobby.Instance.SendReady();
        }

        public void OnOnlineMatchStart(int map, GameMode mode)
        {
            var mm = MatchManager.Instance;
            if (mm == null) return;
            mm.StartMatchOnline(map, mode);
            // mover avatares ya spawneados a sus spawns de equipo y descongelar
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null) continue;
                p.Frozen = false;
                var spawn = MatchManager.PickUniqueSpawn(p.team == Team.CT ? mm.Map.def.spawnCT : mm.Map.def.spawnT, p.team);
                p.Respawn(spawn, p.team, p.opId);
            }
            if (LocalPawn != null)
            {
                LocalCamera.Setup(LocalPawn, SettingsManager.Cur.cam3p);
                AttachViewmodel(LocalPawn);
            }
            _loading.Hide();
            ShowScreen("match");
            if (_hud != null) _hud.ShowHud(true);
        }

        public void BindLocalPlayer(FpsPawn pawn)
        {
            LocalPawn = pawn;
            if (LocalCamera != null) LocalCamera.Setup(pawn, SettingsManager.Cur.cam3p);
            AttachViewmodel(pawn);
        }

        public void AttachViewmodel(FpsPawn pawn)
        {
            if (pawn == null || LocalCamera == null) return;
            if (_view != null) Destroy(_view);
            _view = pawn.gameObject.AddComponent<WeaponView>();
            _view.Setup(pawn, _cam);
            var def = pawn.weapons.CurrentDef();
            var slot = pawn.weapons.GetSlot(pawn.weapons.CurrentSlotIndex());
            _view.Equip(def, slot != null ? slot.mag : 0);
        }

        public void BackToMenu()
        {
            // limpiar la partida
            foreach (var p in MatchManager.AllPawns())
                if (p != null) Destroy(p.gameObject);
            foreach (var g in Object.FindObjectsOfType<Grenade>()) Destroy(g.gameObject);
            foreach (var c in Object.FindObjectsOfType<C4Bomb>()) Destroy(c.gameObject);
            LootSystem.ClearAll();
            SpraySystem.ClearAll();
            FxPool.ClearAll();
            var mapGo = GameObject.Find("Map_de_warehouse") ?? GameObject.Find("Map_de_dustyard") ?? GameObject.Find("Map_aim_map");
            if (mapGo != null) Destroy(mapGo);
            var matchGo = GameObject.Find("Match");
            if (matchGo != null) Destroy(matchGo);
            if (_matchMgrGo != null) Destroy(_matchMgrGo);
            _matchMgrGo = new GameObject("MatchManager");
            _matchMgrGo.AddComponent<MatchManager>();
            LocalPawn = null;
            if (_view != null) { Destroy(_view); _view = null; }
            if (LocalCamera != null) { LocalCamera.StopSpectate(); }
            NetLobby.Instance?.LeaveRoom();
            ShowScreen("menu");
        }
    }
}
