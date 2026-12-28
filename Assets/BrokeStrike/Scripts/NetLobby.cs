using System;
using System.Collections.Generic;
using System.Reflection;
using Alteruna.Multiplayer.Core;
using Alteruna.Multiplayer.Core.MethodArguments;
using Alteruna.Multiplayer.Unity;
using Alteruna.Multiplayer.Unity.EventArgument;
using UnityEngine;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>
    /// Conexión con Alteruna Multiplayer: servidor local/LAN, salas públicas con código BRK-XXXX,
    /// lista de salas, metadatos por sala (mapa/modo), protocolo listo→empezar, estado de ronda
    /// host-autoritativo y RPCs globales (killfeed, sprays).
    /// </summary>
    public class NetLobby : MonoBehaviour
    {
        public static NetLobby Instance;
        public static NetLobby Ensure(Transform parent)
        {
            if (Instance != null) return Instance;
            var go = new GameObject("NetLobby");
            go.transform.SetParent(parent, false);
            Instance = go.AddComponent<NetLobby>();
            return Instance;
        }

        public enum NetStatus { Idle, Connecting, Connected, InRoom, Failed }
        public NetStatus Status = NetStatus.Idle;
        public string StatusText = "";

        MultiplayerManager _mp;
        bool _amHost;
        RoomInfo _pendingConfig;
        int _readyCount;
        bool _readySent;
        float _roomRefreshAt;
        List<Room> _rooms = new List<Room>();
        public int MyIndex { get { return _mp != null && _mp.Me != null ? _mp.Me.Index : 0; } }
        public float Ping { get { return _mp != null ? _mp.Latency : 0f; } }
        public bool InRoom { get { return _mp != null && _mp.InRoom; } }
        public static bool InRoomGuard() { return Instance != null; }

        [Serializable]
        public class RoomInfo { public int map = 0; public int mode = 0; public int maxUsers = 10; public string name = ""; }

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            _inst = this;
            _mp = gameObject.AddComponent<AlterunaComponents.MultiplayerManager>();
            ConfigureManager();
            HookEvents();
        }

        void ConfigureManager()
        {
            var t = _mp.GetType();
            SetInst(t, "ConnectOnStart", false); // la conexión se hace al abrir SERVERS / crear sala
            SetInst(t, "_maxPlayers", 10);
            // AvatarSpawning = SpawnOnJoin (enum por reflection para no depender del nombre del enum)
            var fi = t.GetField("AvatarSpawning");
            if (fi != null && fi.FieldType.IsEnum) fi.SetValue(_mp, Enum.ToObject(fi.FieldType, 1));
            // AvatarPrefab = componente Avatar del prefab PlayerRoot
            var playerRoot = Resources.Load<GameObject>("Prefabs/PlayerRoot");
            if (playerRoot != null)
            {
                var apField = t.GetField("AvatarPrefab");
                if (apField != null)
                {
                    if (apField.FieldType == typeof(GameObject)) apField.SetValue(_mp, playerRoot);
                    else
                    {
                        var avatarComp = playerRoot.GetComponentInChildren(typeof(Alteruna.Multiplayer.Unity.Avatar), true);
                        if (avatarComp != null) apField.SetValue(_mp, avatarComp);
                    }
                }
            }
            // ubicaciones de spawn de avatares (lobby)
            var listField = t.GetField("AvatarSpawnLocations");
            if (listField != null && listField.FieldType.IsGenericType)
            {
                var list = new List<Transform>();
                for (int i = 0; i < 8; i++)
                {
                    var tGo = new GameObject("NetSpawn" + i);
                    tGo.transform.SetParent(transform, false);
                    tGo.transform.localPosition = new Vector3((i % 4) * 2.5f - 3.75f, 0.2f, (i / 4) * 2.5f);
                    list.Add(tGo.transform);
                }
                listField.SetValue(_mp, list);
            }
        }

        static void SetInst(Type t, string name, object val)
        {
            var f = t.GetField(name, BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance);
            if (f != null)
            {
                if (f.FieldType.IsEnum && val is int) f.SetValue(_inst, Enum.ToObject(f.FieldType, (int)val));
                else f.SetValue(_inst, val);
            }
        }

        static NetLobby _inst;

        // ---------------------------------------------------------------- eventos del SDK
        void HookEvents()
        {
            _mp.OnConnected.AddListener(OnConnected);
            _mp.OnDisconnected.AddListener(OnDisconnected);
            _mp.OnRoomListUpdated.AddListener(OnRoomListUpdated);
            _mp.OnRoomJoined.AddListener(OnRoomJoined);
            _mp.OnRoomLeft.AddListener(OnRoomLeft);
            _mp.OnRoomCreated.AddListener(OnRoomCreated);
            _mp.OnJoinRejected.AddListener(OnJoinRejected);
            _mp.OnNetworkError.AddListener(OnNetError);
            _mp.OnOtherUserJoined.AddListener(OnOtherJoined);
            _mp.OnOtherUserLeft.AddListener(OnOtherLeft);
        }

        void OnStartedSafe() { }

        void OnConnected(ConnectedEvent ev)
        {
            Status = NetStatus.Connected;
            StatusText = "Connected";
            RegisterRpcs();
            GameApp.Instance?.ServerRefresh();
        }

        void OnDisconnected(DisconnectedEvent ev)
        {
            Status = NetStatus.Failed;
            StatusText = "Disconnected: " + ev.Reason;
            _amHost = false;
        }

        void OnNetError(NetworkErrorEvent ev)
        {
            Status = NetStatus.Failed;
            StatusText = "Network error";
        }

        void OnRoomListUpdated(RoomListUpdatedEvent ev)
        {
            _rooms.Clear();
            foreach (var r in ev.Controller.AvailableRooms) _rooms.Add(r);
            GameApp.Instance?.ServerFillRooms(_rooms);
        }

        void OnRoomCreated(RoomCreatedEvent ev)
        {
            _amHost = ev.Success;
            Status = NetStatus.InRoom;
        }

        void OnRoomJoined(RoomJoinedEvent ev)
        {
            Status = NetStatus.InRoom;
            _amHost = ev.User != null && ev.User.IsHost;
            // config de la sala
            RoomInfo cfg = null;
            try
            {
                if (!string.IsNullOrEmpty(ev.Room.CustomData))
                    cfg = JsonUtility.FromJson<RoomInfo>(ev.Room.CustomData);
            }
            catch (Exception) { }
            if (cfg == null) cfg = new RoomInfo();
            _pendingConfig = cfg;
            _readySent = false;
            _readyCount = 0;
            GameApp.Instance?.OnOnlineRoomJoined(cfg.map, (GameMode)cfg.mode, _amHost);
        }

        void OnRoomLeft(RoomLeftEvent ev)
        {
            Status = NetStatus.Connected;
            _amHost = false;
        }

        void OnJoinRejected(JoinRejectedEvent ev)
        {
            StatusText = "Rejected: " + ev.Reason;
        }

        void OnOtherJoined(OtherUserJoinedEvent ev)
        {
            if (_amHost && MatchManager.Instance != null && MatchManager.Instance.State != MatchManager.Phase.Warmup)
                BroadcastRoundState();
        }

        void OnOtherLeft(OtherUserLeftEvent ev)
        {
            // el avatar remoto se limpia solo por el SDK
        }

        // ---------------------------------------------------------------- operaciones públicas
        public void Connect()
        {
            if (!_mp.IsConnected && !_mp.IsConnecting)
            {
                Status = NetStatus.Connecting;
                StatusText = Loc.T("connecting");
                _mp.SetUsername("Player" + UnityEngine.Random.Range(100, 999));
                _mp.Connect();
            }
        }

        public static string MakeRoomCode()
        {
            return "BRK-" + UnityEngine.Random.Range(1000, 9999).ToString("D4");
        }

        public bool IsRoomCode(string s)
        {
            if (string.IsNullOrEmpty(s)) return false;
            s = s.Trim().ToUpperInvariant();
            if (s.Length == 8 && s.StartsWith("BRK-")) return true;
            if (s.Length == 4)
            {
                int n; return int.TryParse(s, out n);
            }
            return false;
        }

        public void CreateServer(string displayName, int mapIdx, int mode, int maxUsers)
        {
            Connect();
            _amHost = true;
            var cfg = new RoomInfo { map = mapIdx, mode = mode, maxUsers = maxUsers, name = displayName };
            _mp.CreateRoom(new RoomArgs
            {
                DisplayName = displayName,
                MaxUsers = (ushort)maxUsers,
                Private = false,
                OnDemand = true,
                JoinRoom = true,
                CustomData = JsonUtility.ToJson(cfg)
            });
        }

        public void JoinByCode(string code)
        {
            Connect();
            code = code.Trim().ToUpperInvariant();
            if (code.Length == 4) code = "BRK-" + code;
            foreach (var r in _rooms)
            {
                if (r.DisplayName != null && r.DisplayName.ToUpperInvariant() == code)
                {
                    r.Join();
                    return;
                }
            }
            // no está en la lista: refrescar y reintentar en el próximo ciclo
            _mp.RefreshRoomList();
            StatusText = "Searching room " + code + "...";
            _pendingJoinCode = code;
        }

        string _pendingJoinCode;
        public string PendingJoinCode { get { return _pendingJoinCode; } set { _pendingJoinCode = value; } }

        public void LeaveRoom()
        {
            if (_mp.CurrentRoom != null) _mp.CurrentRoom.Leave();
        }

        public void RefreshRooms()
        {
            if (_mp.IsConnected) _mp.RefreshRoomList();
        }

        void Update()
        {
            if (_pendingJoinCode != null && _rooms.Count > 0)
            {
                var code = _pendingJoinCode;
                _pendingJoinCode = null;
                JoinByCode(code);
            }
        }

        // ---------------------------------------------------------------- RPCs globales
        bool _rpcsRegistered;
        void RegisterRpcs()
        {
            if (_rpcsRegistered) return;
            _rpcsRegistered = true;
            _mp.RegisterRemoteProcedure("bs_ready", OnRpcReady);
            _mp.RegisterRemoteProcedure("bs_matchstart", OnRpcMatchStart);
            _mp.RegisterRemoteProcedure("bs_round", OnRpcRound);
            _mp.RegisterRemoteProcedure("bs_killed", OnRpcKilled);
            _mp.RegisterRemoteProcedure("bs_spray", OnRpcSpray);
        }

        static void Invoke(string name, string payload)
        {
            if (Instance == null || !Instance._mp.IsConnected) return;
            var p = new ProcedureParameters();
            p.Set("d", payload);
            Instance._mp.InvokeRemoteProcedure(name, UserId.All, p);
        }

        [Serializable]
        class SmallPayload { public string a; public int b; public float c; public float d2; public int e; public bool f; }

        public void SendReady()
        {
            if (_readySent) return;
            _readySent = true;
            Invoke("bs_ready", "1");
        }

        void OnRpcReady(ushort fromUser, ProcedureParameters parameters, uint callId, global::Alteruna.Multiplayer.Core.PacketProcessing.ITransportStreamReader processor)
        {
            if (_amHost)
            {
                _readyCount++;
                TryStartOnlineMatch();
            }
        }

        void TryStartOnlineMatch()
        {
            int total = _mp.GetUsers().Count;
            if (_readyCount >= total - 1 && GameApp.Instance != null)
            {
                HostStartMatch(_pendingConfig != null ? _pendingConfig.map : 0,
                               _pendingConfig != null ? (GameMode)_pendingConfig.mode : GameMode.Defuse);
            }
        }

        public void HostStartMatch(int mapIdx, GameMode mode)
        {
            SmallPayload pl = new SmallPayload { a = "start", b = mapIdx, e = (int)mode };
            Invoke("bs_matchstart", JsonUtility.ToJson(pl));
        }

        void OnRpcMatchStart(ushort fromUser, ProcedureParameters parameters, uint callId, global::Alteruna.Multiplayer.Core.PacketProcessing.ITransportStreamReader processor)
        {
            var json = parameters.Get("d", "");
            var pl = JsonUtility.FromJson<SmallPayload>(json);
            if (pl != null && GameApp.Instance != null)
                GameApp.Instance.OnOnlineMatchStart(pl.b, (GameMode)pl.e);
        }

        public void BroadcastRoundState()
        {
            if (Instance == null || !Instance._amHost || MatchManager.Instance == null) return;
            var mm = MatchManager.Instance;
            SmallPayload pl = new SmallPayload
            {
                a = "round",
                b = (int)mm.State,
                c = mm.PhaseTimer,
                d2 = mm.RoundTimeLeft,
                e = mm.ctScore * 100 + mm.tScore
            };
            Invoke("bs_round", JsonUtility.ToJson(pl));
        }

        void OnRpcRound(ushort fromUser, ProcedureParameters parameters, uint callId, global::Alteruna.Multiplayer.Core.PacketProcessing.ITransportStreamReader processor)
        {
            if (_amHost || MatchManager.Instance == null) return;
            var pl = JsonUtility.FromJson<SmallPayload>(parameters.Get("d", ""));
            if (pl == null) return;
            var mm = MatchManager.Instance;
            mm.ApplyRemoteRoundState((MatchManager.Phase)pl.b, pl.c, pl.d2, pl.e / 100, pl.e % 100);
        }

        public void BroadcastKill(string killer, string victim, int wid, bool hs)
        {
            SmallPayload pl = new SmallPayload { a = killer + ">" + victim, b = wid, f = hs };
            Invoke("bs_killed", JsonUtility.ToJson(pl));
        }

        void OnRpcKilled(ushort fromUser, ProcedureParameters parameters, uint callId, global::Alteruna.Multiplayer.Core.PacketProcessing.ITransportStreamReader processor)
        {
            var pl = JsonUtility.FromJson<SmallPayload>(parameters.Get("d", ""));
            if (pl == null || UiHud.Instance == null) return;
            var parts = pl.a.Split('>');
            if (parts.Length == 2) UiHud.Instance.AddKill(parts[0], parts[1], (WeaponId)pl.b, pl.f);
        }

        public void BroadcastSpray(int idx, Vector3 pos, Vector3 normal)
        {
            SmallPayload pl = new SmallPayload { b = idx, c = pos.x, d2 = normal.x };
            // pos/normal completos via JSON
            var p2 = new SprayPayload { idx = idx, px = pos.x, py = pos.y, pz = pos.z, nx = normal.x, ny = normal.y, nz = normal.z };
            Invoke("bs_spray", JsonUtility.ToJson(p2));
        }

        [Serializable]
        class SprayPayload { public int idx; public float px, py, pz, nx, ny, nz; }

        void OnRpcSpray(ushort fromUser, ProcedureParameters parameters, uint callId, global::Alteruna.Multiplayer.Core.PacketProcessing.ITransportStreamReader processor)
        {
            var pl = JsonUtility.FromJson<SprayPayload>(parameters.Get("d", ""));
            if (pl == null) return;
            SpraySystem.SprayRemote(pl.idx, new Vector3(pl.px, pl.py, pl.pz), new Vector3(pl.nx, pl.ny, pl.nz));
        }
    }
}
