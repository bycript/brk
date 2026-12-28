using System.Collections.Generic;
using Alteruna.Multiplayer.Core;
using UnityEngine;
using UnityEngine.UI;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>Pantallas de menú estilo Rockstar: PLAY/DEPLOY, SERVERS, LOCKER, SETTINGS y LOADING.</summary>
    public static class UiMenus
    {
        public class ScreenBase
        {
            public GameObject root;
            public virtual void Tick() { }
            public void Show(bool on) { if (root != null) root.SetActive(on); }
        }

        static RectTransform CenterCard(Transform parent, string name, float w, float h)
        {
            return UiTheme.Panel(parent, name, GameConfig.C_BG1, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-w / 2f, -h / 2f), new Vector2(w / 2f, h / 2f), true);
        }

        static RectTransform Cycle(Transform parent, string name, Vector2 aMin, Vector2 aMax, Vector2 offMin, Vector2 offMax, System.Action left, System.Action right, string value)
        {
            var rt = UiTheme.Panel(parent, name, GameConfig.C_CARD, aMin, aMax, offMin, offMax, true);
            UiTheme.Button(rt, "l", "<", Vector2.zero, new Vector2(0.14f, 1f), Vector2.zero, Vector2.zero, 20, left);
            var t = UiTheme.Text(rt, "v", value, 21, GameConfig.C_TEXT, new Vector2(0.14f, 0f), new Vector2(0.86f, 1f), Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
            t.name = "val";
            UiTheme.Button(rt, "r", ">", new Vector2(0.86f, 0f), Vector2.one, Vector2.zero, Vector2.zero, 20, right);
            return rt;
        }

        public static void SetCycleValue(RectTransform cycle, string v)
        {
            var tT = cycle.Find("v");
            var t = tT != null ? tT.GetComponent<Text>() : null;
            if (t != null) t.text = v;
        }

        // =================================================================== MAIN MENU
        public class MainMenu : ScreenBase
        {
            public MainMenu(Transform parent)
            {
                root = UiTheme.Panel(parent, "MainMenu", GameConfig.C_BG0, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
                // visor 3D del personaje en vivo al centro
                var vpImg = root.AddComponent<RawImage>();
                vpImg.texture = GameApp.Instance.viewport.texture;
                // barra superior fija
                var bar = UiTheme.Panel(root.transform, "topbar", GameConfig.C_BG1, new Vector2(0f, 1f), Vector2.one, new Vector2(0f, -64f), Vector2.zero);
                string[] labels = { Loc.T("play"), Loc.T("servers"), Loc.T("locker"), Loc.T("settings"), Loc.T("quit") };
                System.Action[] actions =
                {
                    () => GameApp.Instance.ShowScreen("deploy"),
                    () => GameApp.Instance.ShowScreen("servers"),
                    () => GameApp.Instance.ShowScreen("locker"),
                    () => GameApp.Instance.ShowScreen("settings"),
                    () => Application.Quit()
                };
                float w = 1f / labels.Length;
                for (int i = 0; i < labels.Length; i++)
                {
                    int idx = i;
                    UiTheme.Button(bar, "b" + i, labels[i], new Vector2(i * w, 0f), new Vector2((i + 1) * w, 1f), Vector2.zero, Vector2.zero, 24, actions[idx]);
                }
                UiTheme.Text(root.transform, "logo", "BROKE STRIKE", 64, GameConfig.C_AMBER, new Vector2(0.5f, 0.86f), new Vector2(0.5f, 0.86f), new Vector2(-420f, 40f), new Vector2(420f, 130f), TextAnchor.MiddleCenter);
                UiTheme.Text(root.transform, "sub", "TACTICAL FPS  //  BRK NETWORK  //  v1.0 UNITY", 22, GameConfig.C_TEXT2, new Vector2(0.5f, 0.86f), new Vector2(0.5f, 0.86f), new Vector2(-420f, 0f), new Vector2(420f, 40f), TextAnchor.MiddleCenter);
                // selector rápido de cámara 1P/3P (visible directamente en el menú)
                var camBtn = UiTheme.Button(root.transform, "cam", "", new Vector2(0.5f, 0.14f), new Vector2(0.5f, 0.14f), new Vector2(-150f, 24f), new Vector2(150f, 68f), 24, () =>
                {
                    SettingsManager.Cur.cam3p = !SettingsManager.Cur.cam3p;
                    SettingsManager.Save();
                    RefreshCamLabel();
                });
                camBtn.name = "camBtn";
                RefreshCamLabel();
                // jugar directo (botón grande)
                UiTheme.Button(root.transform, "playbig", Loc.T("play") + "  >  " + Loc.T("offline_play"), new Vector2(0.5f, 0.2f), new Vector2(0.5f, 0.2f), new Vector2(-260f, 24f), new Vector2(260f, 80f), 28, () => GameApp.Instance.ShowScreen("deploy"));
            }

            void RefreshCamLabel()
            {
                var lblT = root.transform.Find("camBtn/label");
                var b = lblT != null ? lblT.GetComponent<Text>() : null;
                if (b != null) b.text = Loc.T("camera") + ":  " + (SettingsManager.Cur.cam3p ? Loc.T("fps_3") : Loc.T("fps_1"));
            }
        }

        // =================================================================== DEPLOY (pre-partida)
        public class Deploy : ScreenBase
        {
            RectTransform _mapC, _modeC, _diffC, _botsC, _teamC, _opC, _primC, _camC;
            public Deploy(Transform parent)
            {
                root = UiTheme.Panel(parent, "Deploy", GameConfig.C_BG0, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
                var card = CenterCard(root.transform, "card", 820, 720);
                UiTheme.Text(card, "title", Loc.T("deploy"), 40, GameConfig.C_AMBER, new Vector2(0f, 0.9f), Vector2.one, new Vector2(24f, 0f), new Vector2(-24f, -56f));

                _mapC = Cycle(card, "map", new Vector2(0.06f, 0.78f), new Vector2(0.94f, 0.86f), Vector2.zero, Vector2.zero,
                    () => CycleMap(-1), () => CycleMap(1), MapDisplays[SettingsManager.DeployCfg.map]);
                _modeC = Cycle(card, "mode", new Vector2(0.06f, 0.69f), new Vector2(0.94f, 0.77f), Vector2.zero, Vector2.zero,
                    () => CycleEnum(ref SettingsManager.DeployCfg.mode, 3, -1, _modeC, new[] { Loc.T("mode_defuse"), Loc.T("mode_dm"), Loc.T("mode_aim") }),
                    () => CycleEnum(ref SettingsManager.DeployCfg.mode, 3, 1, _modeC, new[] { Loc.T("mode_defuse"), Loc.T("mode_dm"), Loc.T("mode_aim") }),
                    Loc.T("mode_defuse"));
                _diffC = Cycle(card, "diff", new Vector2(0.06f, 0.60f), new Vector2(0.94f, 0.68f), Vector2.zero, Vector2.zero,
                    () => CycleEnum(ref SettingsManager.DeployCfg.difficulty, 3, -1, _diffC, new[] { Loc.T("easy"), Loc.T("medium"), Loc.T("hard") }),
                    () => CycleEnum(ref SettingsManager.DeployCfg.difficulty, 3, 1, _diffC, new[] { Loc.T("easy"), Loc.T("medium"), Loc.T("hard") }),
                    Loc.T("medium"));
                _botsC = Cycle(card, "bots", new Vector2(0.06f, 0.51f), new Vector2(0.94f, 0.59f), Vector2.zero, Vector2.zero,
                    () => { SettingsManager.DeployCfg.bots = Mathf.Clamp(SettingsManager.DeployCfg.bots - 2, 0, 10); SetCycleValue(_botsC, SettingsManager.DeployCfg.bots + " " + Loc.T("bots")); },
                    () => { SettingsManager.DeployCfg.bots = Mathf.Clamp(SettingsManager.DeployCfg.bots + 2, 0, 10); SetCycleValue(_botsC, SettingsManager.DeployCfg.bots + " " + Loc.T("bots")); },
                    "6 " + Loc.T("bots"));
                _teamC = Cycle(card, "team", new Vector2(0.06f, 0.42f), new Vector2(0.94f, 0.50f), Vector2.zero, Vector2.zero,
                    () => CycleTeam(-1), () => CycleTeam(1), "CT");
                _opC = Cycle(card, "op", new Vector2(0.06f, 0.33f), new Vector2(0.94f, 0.41f), Vector2.zero, Vector2.zero,
                    () => CycleOp(-1), () => CycleOp(1), OperatorName());
                _primC = Cycle(card, "prim", new Vector2(0.06f, 0.24f), new Vector2(0.94f, 0.32f), Vector2.zero, Vector2.zero,
                    () => CyclePrimary(-1), () => CyclePrimary(1), PrimaryName());
                _camC = Cycle(card, "cam", new Vector2(0.06f, 0.15f), new Vector2(0.94f, 0.23f), Vector2.zero, Vector2.zero,
                    () => CycleCam(-1), () => CycleCam(1), CamName());

                UiTheme.Button(card, "go", Loc.T("deploy"), new Vector2(0.5f, 0.035f), new Vector2(0.5f, 0.035f), new Vector2(-180f, 28f), new Vector2(180f, 88f), 30, () =>
                {
                    SettingsManager.Save();
                    GameApp.Instance.StartOfflineFromDeploy();
                });
                UiTheme.Button(root.transform, "back", Loc.T("back"), new Vector2(0.02f, 0.92f), new Vector2(0.02f, 0.92f), Vector2.zero, new Vector2(150f, 50f), 22, () => GameApp.Instance.ShowScreen("menu"));
            }

            void CycleMap(int d) { SettingsManager.DeployCfg.map = (SettingsManager.DeployCfg.map + d + 3) % 3; SetCycleValue(_mapC, MapDisplays[SettingsManager.DeployCfg.map]); }
            static void CycleEnum(ref int val, int max, int d, RectTransform c, string[] names) { val = (val + d + max) % max; SetCycleValue(c, names[val]); }
            void CycleTeam(int d) { SettingsManager.DeployCfg.teamCT = !SettingsManager.DeployCfg.teamCT; SetCycleValue(_teamC, SettingsManager.DeployCfg.teamCT ? "CT" : "T"); GameApp.Instance.viewport.SetOperator(SettingsManager.Cur.opId); }
            void CycleOp(int d)
            {
                var team = SettingsManager.DeployCfg.teamCT ? Team.CT : Team.T;
                var ops = new List<OperatorDef>();
                foreach (var o in Operators) if (o.team == team) ops.Add(o);
                int idx = ops.FindIndex(o => o.id == SettingsManager.Cur.opId);
                if (idx < 0) idx = 0;
                idx = (idx + d + ops.Count) % ops.Count;
                SettingsManager.Cur.opId = ops[idx].id;
                SetCycleValue(_opC, ops[idx].display);
                GameApp.Instance.viewport.SetOperator(ops[idx].id);
            }
            string OperatorName()
            {
                foreach (var o in Operators) if (o.id == SettingsManager.Cur.opId) return o.display;
                return Operators[0].display;
            }
            void CyclePrimary(int d)
            {
                var primaries = new List<WeaponId> { WeaponId.AK47, WeaponId.M4, WeaponId.MP5, WeaponId.AWP };
                int idx = primaries.IndexOf(SettingsManager.DeployCfg.primary);
                if (idx < 0) idx = 0;
                idx = (idx + d + primaries.Count) % primaries.Count;
                SettingsManager.DeployCfg.primary = primaries[idx];
                WeaponDef w; Weapons.TryGetValue(primaries[idx], out w);
                SetCycleValue(_primC, w != null ? w.display : "?");
            }
            string PrimaryName()
            {
                WeaponDef w; Weapons.TryGetValue(SettingsManager.DeployCfg.primary, out w);
                return w != null ? w.display : "AK-47";
            }
            void CycleCam(int d) { SettingsManager.Cur.cam3p = !SettingsManager.Cur.cam3p; SetCycleValue(_camC, CamName()); }
            string CamName() { return SettingsManager.Cur.cam3p ? Loc.T("fps_3") : Loc.T("fps_1"); }
        }

        // =================================================================== SERVERS
        public class Servers : ScreenBase
        {
            RectTransform _list;
            Text _status;
            InputHack _codeInput;
            public Servers(Transform parent)
            {
                root = UiTheme.Panel(parent, "Servers", GameConfig.C_BG0, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
                var card = CenterCard(root.transform, "card", 900, 700);
                UiTheme.Text(card, "title", Loc.T("servers"), 40, GameConfig.C_AMBER, new Vector2(0f, 0.92f), Vector2.one, new Vector2(24f, 0f), new Vector2(-24f, -56f));
                _status = UiTheme.Text(card, "status", Loc.T("connecting"), 20, GameConfig.C_TEXT2, new Vector2(0f, 0.86f), Vector2.one, new Vector2(24f, 0f), new Vector2(-24f, -90f));
                _list = UiTheme.Panel(card, "list", new Color(0, 0, 0, 0.25f), new Vector2(0.03f, 0.34f), new Vector2(0.97f, 0.82f), Vector2.zero, Vector2.zero);
                UiTheme.Button(card, "refresh", Loc.T("refresh"), new Vector2(0.03f, 0.24f), new Vector2(0.33f, 0.32f), Vector2.zero, Vector2.zero, 22, () => NetLobby.Instance.RefreshRooms());
                // crear servidor
                UiTheme.Button(card, "create", Loc.T("create_server"), new Vector2(0.36f, 0.24f), new Vector2(0.66f, 0.32f), Vector2.zero, Vector2.zero, 22, () => GameApp.Instance.CreateServerFromUI());
                // unirse por código
                var codeRow = UiTheme.Panel(card, "coderow", new Color(0, 0, 0, 0), new Vector2(0.03f, 0.12f), new Vector2(0.97f, 0.22f), Vector2.zero, Vector2.zero);
                _codeInput = InputHack.Build(codeRow, "BRK-XXXX", new Vector2(0f, 0f), new Vector2(0.55f, 1f));
                UiTheme.Button(codeRow, "join", Loc.T("join"), new Vector2(0.58f, 0f), new Vector2(0.8f, 1f), Vector2.zero, Vector2.zero, 22, () =>
                {
                    var code = _codeInput.Value;
                    NetLobby.Instance.JoinByCode(code);
                });
                UiTheme.Text(codeRow, "hint", Loc.T("server_hint"), 16, GameConfig.C_TEXT2, new Vector2(0.82f, 0f), Vector2.one, Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
                UiTheme.Button(root.transform, "back", Loc.T("back"), new Vector2(0.02f, 0.92f), new Vector2(0.02f, 0.92f), Vector2.zero, new Vector2(150f, 50f), 22, () => GameApp.Instance.ShowScreen("menu"));
            }

            public void SetStatus(string s) { if (_status != null) _status.text = s; }

            public void FillRooms(List<Room> rooms)
            {
                foreach (Transform c in _list) Object.Destroy(c.gameObject);
                if (rooms == null || rooms.Count == 0)
                {
                    UiTheme.Text(_list, "none", Loc.T("select_server"), 22, GameConfig.C_TEXT2, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
                    return;
                }
                for (int i = 0; i < rooms.Count; i++)
                {
                    var r = rooms[i];
                    string code = r.DisplayName != null && r.DisplayName.StartsWith("BRK-") ? r.DisplayName : "BRK-????";
                    int players = r.CurrentUsers;
                    int max = r.MaxUsers;
                    Room roomRef = r;
                    var row = UiTheme.Button(_list, "room" + i, code + "   " + players + "/" + max + "   " + r.CustomData,
                        new Vector2(0f, 1f), Vector2.one, new Vector2(4f, -(i * 46f + 6f)), new Vector2(-4f, -(i * 46f + 48f)), 20,
                        () => { try { roomRef.Join(); } catch { } });
                    var lblT = row.transform.Find("label");
                    var lbl = lblT != null ? lblT.GetComponent<Text>() : null;
                    if (lbl != null) lbl.alignment = TextAnchor.MiddleLeft;
                }
            }

            public override void Tick()
            {
                if (NetLobby.Instance != null)
                {
                    SetStatus(NetLobby.Instance.StatusText);
                    if (NetLobby.Instance.Status == NetLobby.NetStatus.Connecting) NetLobby.Instance.RefreshRooms();
                }
            }
        }

        // =================================================================== LOCKER
        public class Locker : ScreenBase
        {
            RectTransform _opGrid;
            Text _sprayInfo;
            public Locker(Transform parent)
            {
                root = UiTheme.Panel(parent, "Locker", GameConfig.C_BG0, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
                var card = CenterCard(root.transform, "card", 900, 700);
                UiTheme.Text(card, "title", Loc.T("locker"), 40, GameConfig.C_AMBER, new Vector2(0f, 0.92f), Vector2.one, new Vector2(24f, 0f), new Vector2(-24f, -56f));
                // visor del viewport al centro-izquierda
                var vpRt = UiTheme.Panel(card, "vp", new Color(0, 0, 0, 0.4f), new Vector2(0.03f, 0.2f), new Vector2(0.42f, 0.86f), Vector2.zero, Vector2.zero);
                var raw = vpRt.gameObject.AddComponent<RawImage>();
                raw.texture = GameApp.Instance.viewport.texture;
                // equipo actual
                _opGrid = UiTheme.Panel(card, "ops", new Color(0, 0, 0, 0), new Vector2(0.45f, 0.42f), new Vector2(0.97f, 0.86f), Vector2.zero, Vector2.zero);
                UiTheme.Text(card, "opsTitle", Loc.T("operator"), 22, GameConfig.C_TEXT, new Vector2(0.45f, 0.87f), Vector2.one, new Vector2(12f, 0f), Vector2.zero);
                // sprays
                UiTheme.Text(card, "sprayTitle", Loc.T("spray"), 22, GameConfig.C_TEXT, new Vector2(0.03f, 0.14f), new Vector2(0.42f, 0.19f), Vector2.zero, Vector2.zero);
                var sprayRow = UiTheme.Panel(card, "sprays", new Color(0, 0, 0, 0), new Vector2(0.03f, 0.05f), new Vector2(0.42f, 0.14f), Vector2.zero, Vector2.zero);
                for (int i = 1; i <= 4; i++)
                {
                    int idx = i;
                    var tex = Resources.Load<Texture2D>("Sprays/spray_" + i);
                    var btn = UiTheme.ImageEl(sprayRow, "spray" + i, tex, new Vector2((i - 1) * 0.25f, 0f), new Vector2(i * 0.25f - 0.02f, 1f), Vector2.zero, Vector2.zero);
                    var b = btn.gameObject.AddComponent<Button>();
                    b.onClick.AddListener(() => { SettingsManager.Cur.spray = idx; SettingsManager.Save(); if (_sprayInfo != null) _sprayInfo.text = Loc.T("spray") + ": " + idx; });
                }
                _sprayInfo = UiTheme.Text(card, "sprayInfo", Loc.T("spray") + ": " + SettingsManager.Cur.spray, 18, GameConfig.C_TEXT2, new Vector2(0.45f, 0.05f), Vector2.one, Vector2.zero, Vector2.zero);
                UiTheme.Button(root.transform, "back", Loc.T("back"), new Vector2(0.02f, 0.92f), new Vector2(0.02f, 0.92f), Vector2.zero, new Vector2(150f, 50f), 22, () => GameApp.Instance.ShowScreen("menu"));
                FillOps();
            }

            void FillOps()
            {
                foreach (Transform c in _opGrid) Object.Destroy(c.gameObject);
                var team = SettingsManager.DeployCfg.teamCT ? Team.CT : Team.T;
                int row = 0, col = 0;
                foreach (var o in Operators)
                {
                    if (o.team != team) continue;
                    var opRef = o;
                    UiTheme.Button(_opGrid, "op_" + o.id, o.display, new Vector2(col * 0.5f, 1f), new Vector2(col * 0.5f + 0.5f, 1f),
                        new Vector2(4f, -(row * 56f + 8f)), new Vector2(-4f, -(row * 56f + 60f)), 20, () =>
                        {
                            SettingsManager.Cur.opId = opRef.id;
                            SettingsManager.Save();
                            GameApp.Instance.viewport.SetOperator(opRef.id);
                            if (!string.IsNullOrEmpty(opRef.showcase)) GameApp.Instance.viewport.SetShowcase(opRef.showcase);
                        });
                    col++;
                    if (col >= 2) { col = 0; row++; }
                }
            }

            public void RefreshTeam() { FillOps(); }
        }

        // =================================================================== SETTINGS
        public class Settings : ScreenBase
        {
            RectTransform _kbList;
            SettingsManager.Action _pending;
            Text _pendingText;
            RectTransform _preview;
            Image[] _pvParts;
            public Settings(Transform parent)
            {
                root = UiTheme.Panel(parent, "Settings", GameConfig.C_BG0, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
                var card = CenterCard(root.transform, "card", 1060, 760);
                UiTheme.Text(card, "title", Loc.T("settings"), 40, GameConfig.C_AMBER, new Vector2(0f, 0.94f), Vector2.one, new Vector2(24f, 0f), new Vector2(-24f, -60f));

                // ---- mirilla con vista previa en vivo
                var ch = SettingsManager.Cur.ch;
                var chCard = UiTheme.Panel(card, "crosshairCard", GameConfig.C_CARD, new Vector2(0.02f, 0.47f), new Vector2(0.52f, 0.90f), Vector2.zero, Vector2.zero, true);
                UiTheme.Text(chCard, "t", Loc.T("crosshair"), 22, GameConfig.C_TEXT, new Vector2(0f, 0.86f), Vector2.one, new Vector2(12f, 0f), Vector2.zero);
                var presets = new[] { "Classic", "Dot", "Thin", "T-Shape" };
                for (int i = 0; i < 4; i++)
                {
                    int p = i;
                    UiTheme.Button(chCard, "p" + i, presets[i], new Vector2(0.02f + i * 0.245f, 0.72f), new Vector2(0.02f + i * 0.245f + 0.235f, 0.82f), Vector2.zero, Vector2.zero, 17, () => { ch.preset = p; });
                }
                string[] colors = { "#fcaf17", "#ffffff", "#00ff66", "#ff3355", "#33aaff" };
                for (int i = 0; i < colors.Length; i++)
                {
                    string c = colors[i];
                    var sw = UiTheme.Panel(chCard, "c" + i, GameConfig.Hex(c), new Vector2(0.02f + i * 0.06f, 0.60f), new Vector2(0.02f + i * 0.06f + 0.05f, 0.68f), Vector2.zero, Vector2.zero);
                    var b = sw.gameObject.AddComponent<Button>();
                    b.onClick.AddListener(() => { ch.colorHex = c; });
                }
                UiTheme.Text(chCard, "lsize", "SIZE", 16, GameConfig.C_TEXT2, new Vector2(0.02f, 0.50f), new Vector2(0.14f, 0.58f), Vector2.zero, Vector2.zero);
                UiTheme.Slider(chCard, "sSize", new Vector2(0.16f, 0.50f), new Vector2(0.48f, 0.58f), Vector2.zero, Vector2.zero, Mathf.InverseLerp(2f, 30f, ch.size), v => ch.size = Mathf.Lerp(2f, 30f, v));
                UiTheme.Text(chCard, "lth", "WIDTH", 16, GameConfig.C_TEXT2, new Vector2(0.02f, 0.40f), new Vector2(0.14f, 0.48f), Vector2.zero, Vector2.zero);
                UiTheme.Slider(chCard, "sTh", new Vector2(0.16f, 0.40f), new Vector2(0.48f, 0.48f), Vector2.zero, Vector2.zero, Mathf.InverseLerp(1f, 8f, ch.thickness), v => ch.thickness = Mathf.Lerp(1f, 8f, v));
                UiTheme.Text(chCard, "lgap", "GAP", 16, GameConfig.C_TEXT2, new Vector2(0.02f, 0.30f), new Vector2(0.14f, 0.38f), Vector2.zero, Vector2.zero);
                UiTheme.Slider(chCard, "sGap", new Vector2(0.16f, 0.30f), new Vector2(0.48f, 0.38f), Vector2.zero, Vector2.zero, Mathf.InverseLerp(0f, 20f, ch.gap), v => ch.gap = Mathf.Lerp(0f, 20f, v));
                UiTheme.Button(chCard, "dot", "DOT " + (ch.centerDot ? "ON" : "OFF"), new Vector2(0.52f, 0.50f), new Vector2(0.72f, 0.58f), Vector2.zero, Vector2.zero, 16, () => { ch.centerDot = !ch.centerDot; });
                UiTheme.Button(chCard, "dyn", "DYN " + (ch.dynamic ? "ON" : "OFF"), new Vector2(0.74f, 0.50f), new Vector2(0.96f, 0.58f), Vector2.zero, Vector2.zero, 16, () => { ch.dynamic = !ch.dynamic; });
                _preview = UiTheme.Panel(chCard, "preview", new Color(0.05f, 0.05f, 0.06f, 1f), new Vector2(0.52f, 0.62f), new Vector2(0.97f, 0.95f), Vector2.zero, Vector2.zero);
                _pvParts = new Image[5];
                for (int i = 0; i < 5; i++) _pvParts[i] = UiTheme.Panel(_preview, "pv" + i, Color.white, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).GetComponent<Image>();

                // ---- controles (keybinds)
                var kbCard = UiTheme.Panel(card, "kbCard", GameConfig.C_CARD, new Vector2(0.54f, 0.24f), new Vector2(0.98f, 0.90f), Vector2.zero, Vector2.zero, true);
                UiTheme.Text(kbCard, "t", Loc.T("keybinds"), 22, GameConfig.C_TEXT, new Vector2(0f, 0.93f), Vector2.one, new Vector2(12f, 0f), Vector2.zero);
                _kbList = UiTheme.Panel(kbCard, "list", new Color(0, 0, 0, 0.2f), new Vector2(0.02f, 0.02f), new Vector2(0.98f, 0.88f), Vector2.zero, Vector2.zero);
                var actions = (SettingsManager.Action[])System.Enum.GetValues(typeof(SettingsManager.Action));
                int row = 0;
                foreach (var a in actions)
                {
                    if (row > 22) break;
                    var act = a;
                    var btn = UiTheme.Button(_kbList, "kb_" + a, a.ToString() + ":  " + SettingsManager.Get(a), new Vector2(0f, 1f), Vector2.one,
                        new Vector2(4f, -(row * 34f + 4f)), new Vector2(-4f, -(row * 34f + 36f)), 15, () => { _pending = act; if (_pendingText != null) _pendingText.text = Loc.T("press_key"); });
                    var lblT2 = btn.transform.Find("label");
                    var lbl = lblT2 != null ? lblT2.GetComponent<Text>() : null;
                    if (lbl != null) lbl.alignment = TextAnchor.MiddleLeft;
                    row++;
                }
                _pendingText = UiTheme.Text(kbCard, "pending", "", 18, GameConfig.C_AMBER, new Vector2(0f, 0.88f), Vector2.one, new Vector2(12f, 0f), Vector2.zero);

                // ---- audio / video / idioma / cámara
                var avCard = UiTheme.Panel(card, "avCard", GameConfig.C_CARD, new Vector2(0.02f, 0.02f), new Vector2(0.52f, 0.45f), Vector2.zero, Vector2.zero, true);
                UiTheme.Text(avCard, "t", Loc.T("audio") + " / VIDEO / " + Loc.T("language"), 22, GameConfig.C_TEXT, new Vector2(0f, 0.88f), Vector2.one, new Vector2(12f, 0f), Vector2.zero);
                AddSlider(avCard, "master", Loc.T("volume_master"), 0.76f, SettingsManager.Cur.volMaster, v => { SettingsManager.Cur.volMaster = v; AudioManager.ApplyVolumes(); });
                AddSlider(avCard, "sfx", Loc.T("volume_sfx"), 0.64f, SettingsManager.Cur.volSfx, v => { SettingsManager.Cur.volSfx = v; AudioManager.ApplyVolumes(); });
                AddSlider(avCard, "ui", Loc.T("volume_ui"), 0.52f, SettingsManager.Cur.volUi, v => { SettingsManager.Cur.volUi = v; AudioManager.ApplyVolumes(); });
                AddSlider(avCard, "sens", Loc.T("sens"), 0.40f, Mathf.InverseLerp(0.1f, 3f, SettingsManager.Cur.sens), v => SettingsManager.Cur.sens = Mathf.Lerp(0.1f, 3f, v));
                UiTheme.Button(avCard, "fs", Loc.T("fullscreen") + " " + (SettingsManager.Cur.fullscreen ? "ON" : "OFF"), new Vector2(0.03f, 0.28f), new Vector2(0.47f, 0.36f), Vector2.zero, Vector2.zero, 18, () =>
                {
                    SettingsManager.Cur.fullscreen = !SettingsManager.Cur.fullscreen;
                    UnityEngine.Screen.fullScreen = SettingsManager.Cur.fullscreen;
                });
                var langs = new[] { "AUTO", "EN", "ES", "PT" };
                for (int i = 0; i < langs.Length; i++)
                {
                    string l = langs[i];
                    UiTheme.Button(avCard, "lang" + i, l, new Vector2(0.03f + i * 0.235f, 0.16f), new Vector2(0.03f + i * 0.235f + 0.22f, 0.26f), Vector2.zero, Vector2.zero, 17, () =>
                    {
                        SettingsManager.Cur.lang = l;
                        Loc.SetLanguage(l);
                    });
                }
                UiTheme.Button(avCard, "cam", Loc.T("camera") + " " + (SettingsManager.Cur.cam3p ? Loc.T("fps_3") : Loc.T("fps_1")), new Vector2(0.03f, 0.04f), new Vector2(0.47f, 0.14f), Vector2.zero, Vector2.zero, 18, () =>
                {
                    SettingsManager.Cur.cam3p = !SettingsManager.Cur.cam3p;
                });

                UiTheme.Button(root.transform, "back", Loc.T("back"), new Vector2(0.02f, 0.92f), new Vector2(0.02f, 0.92f), Vector2.zero, new Vector2(150f, 50f), 22, () =>
                {
                    SettingsManager.Save();
                    GameApp.Instance.ShowScreen("menu");
                });
            }

            void AddSlider(Transform parent, string n, string label, float y, float val, System.Action<float> set)
            {
                UiTheme.Text(parent, "l" + n, label, 16, GameConfig.C_TEXT2, new Vector2(0.03f, y - 0.05f), new Vector2(0.25f, y + 0.05f), Vector2.zero, Vector2.zero);
                UiTheme.Slider(parent, "s" + n, new Vector2(0.26f, y - 0.05f), new Vector2(0.97f, y + 0.05f), Vector2.zero, Vector2.zero, val, set);
            }

            public override void Tick()
            {
                // rebinding de teclas
                if (_pending != default(SettingsManager.Action))
                {
                    foreach (KeyCode k in System.Enum.GetValues(typeof(KeyCode)))
                    {
                        if (Input.GetKeyDown(k))
                        {
                            SettingsManager.SetBind(_pending, k);
                            _pending = default(SettingsManager.Action);
                            RefreshKbList();
                            break;
                        }
                    }
                }
                // vista previa de la mirilla
                if (_pvParts == null) return;
                var ch = SettingsManager.Cur.ch;
                Color col;
                ColorUtility.TryParseHtmlString(ch.colorHex, out col);
                float sz = ch.size * 0.6f, th = ch.thickness, gap = ch.gap * 0.6f;
                float cx = _preview.rect.width * 0.5f, cy = _preview.rect.height * 0.5f;
                Place(_pvParts[0], cx, cy + gap + sz * 0.5f, th, sz);
                Place(_pvParts[1], cx, cy - gap - sz * 0.5f, th, sz);
                Place(_pvParts[2], cx - gap - sz * 0.5f, cy, sz, th);
                Place(_pvParts[3], cx + gap + sz * 0.5f, cy, sz, th);
                Place(_pvParts[4], cx, cy, th + 2f, th + 2f);
                bool dotOn = ch.centerDot || ch.preset == 1;
                bool tShape = ch.preset == 3;
                _pvParts[0].gameObject.SetActive(!dotOn && !tShape);
                _pvParts[1].gameObject.SetActive(!dotOn);
                _pvParts[2].gameObject.SetActive(!dotOn);
                _pvParts[3].gameObject.SetActive(!dotOn);
                _pvParts[4].gameObject.SetActive(dotOn);
                for (int i = 0; i < 5; i++) _pvParts[i].color = col;
            }

            void Place(Image img, float x, float y, float w, float h)
            {
                img.rectTransform.anchorMin = new Vector2(0.5f, 0.5f);
                img.rectTransform.anchorMax = new Vector2(0.5f, 0.5f);
                img.rectTransform.sizeDelta = new Vector2(w, h);
                img.rectTransform.anchoredPosition = new Vector2(x - _preview.rect.width * 0.5f, y - _preview.rect.height * 0.5f);
            }

            void RefreshKbList()
            {
                foreach (Transform c in _kbList) Object.Destroy(c.gameObject);
                var actions = (SettingsManager.Action[])System.Enum.GetValues(typeof(SettingsManager.Action));
                int row = 0;
                foreach (var a in actions)
                {
                    if (row > 22) break;
                    var act = a;
                    var btn = UiTheme.Button(_kbList, "kb_" + a, a.ToString() + ":  " + SettingsManager.Get(a), new Vector2(0f, 1f), Vector2.one,
                        new Vector2(4f, -(row * 34f + 4f)), new Vector2(-4f, -(row * 34f + 36f)), 15, () => { _pending = act; if (_pendingText != null) _pendingText.text = Loc.T("press_key"); });
                    var lblT2 = btn.transform.Find("label");
                    var lbl = lblT2 != null ? lblT2.GetComponent<Text>() : null;
                    if (lbl != null) lbl.alignment = TextAnchor.MiddleLeft;
                    row++;
                }
            }
        }

        // =================================================================== LOADING
        public class Loading
        {
            public GameObject root;
            Text _label, _tip, _mapName;
            RectTransform _barFill;
            Image _logo;

            public Loading(Transform parent)
            {
                root = UiTheme.Panel(parent, "Loading", GameConfig.C_BG0, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
                var logoTex = Resources.Load<Texture2D>("Textures/ui_logo");
                if (logoTex != null) _logo = UiTheme.ImageEl(root.transform, "logo", logoTex, new Vector2(0.5f, 0.68f), new Vector2(0.5f, 0.68f), new Vector2(-380f, -70f), new Vector2(380f, 70f));
                _mapName = UiTheme.Text(root.transform, "map", "", 34, GameConfig.C_TEXT, new Vector2(0.5f, 0.56f), new Vector2(0.5f, 0.56f), new Vector2(-380f, 22f), new Vector2(380f, 74f), TextAnchor.MiddleCenter);
                _tip = UiTheme.Text(root.transform, "tip", "", 20, GameConfig.C_TEXT2, new Vector2(0.5f, 0.30f), new Vector2(0.5f, 0.30f), new Vector2(-420f, 20f), new Vector2(420f, 60f), TextAnchor.MiddleCenter);
                var barBg = UiTheme.Panel(root.transform, "bar", GameConfig.C_BORDER, new Vector2(0.5f, 0.40f), new Vector2(0.5f, 0.40f), new Vector2(-320f, -14f), new Vector2(320f, 14f), true);
                _barFill = UiTheme.Panel(barBg, "fill", GameConfig.C_AMBER, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero);
                _label = UiTheme.Text(root.transform, "lbl", Loc.T("loading"), 20, GameConfig.C_TEXT2, new Vector2(0.5f, 0.40f), new Vector2(0.5f, 0.40f), new Vector2(-320f, 16f), new Vector2(320f, 46f), TextAnchor.MiddleCenter);
            }

            public void Set(float progress, string label, string mapName, string tip)
            {
                var fill = root.transform.Find("bar/fill") as RectTransform;
                if (fill != null) UiTheme.SetRect(fill, new Vector2(0f, 0.1f), new Vector2(Mathf.Clamp01(progress), 0.9f), Vector2.zero, Vector2.zero);
                if (_label != null) _label.text = label;
                if (_mapName != null) _mapName.text = mapName;
                if (_tip != null && !string.IsNullOrEmpty(tip)) _tip.text = tip;
            }

            public void Hide() { if (root != null) root.SetActive(false); }
            public void Show() { if (root != null) root.SetActive(true); }
        }

        // =================================================================== input de texto minimalista
        public class InputHack
        {
            Text _text;
            string _value;
            static InputHack _active;
            public string Value { get { return _value; } }

            public static InputHack Build(Transform parent, string placeholder, Vector2 aMin, Vector2 aMax)
            {
                var panel = UiTheme.Panel(parent, "input", GameConfig.C_BG0, aMin, aMax, Vector2.zero, Vector2.zero, true);
                var txt = UiTheme.Text(panel, "txt", placeholder, 22, GameConfig.C_TEXT2, Vector2.zero, Vector2.one, new Vector2(10f, 0f), Vector2.zero, TextAnchor.MiddleLeft);
                var hack = new InputHack { _text = txt, _value = "" };
                var btn = panel.gameObject.AddComponent<Button>();
                btn.onClick.AddListener(() => { _active = hack; txt.text = "> " + placeholder; });
                return hack;
            }

            public static void Tick()
            {
                if (_active == null) return;
                foreach (char c in Input.inputString)
                {
                    if (c == '\b')
                    {
                        if (_active._value.Length > 0) _active._value = _active._value.Substring(0, _active._value.Length - 1);
                    }
                    else if (c == '\n' || c == '\r')
                    {
                        _active = null;
                    }
                    else if (char.IsLetterOrDigit(c) || c == '-')
                    {
                        _active._value += char.ToUpperInvariant(c);
                    }
                }
                _active._text.text = "> " + _active._value;
                _active._text.color = _active._value.Length > 0 ? GameConfig.C_TEXT : GameConfig.C_TEXT2;
            }
        }
    }
}
