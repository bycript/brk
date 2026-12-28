using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>HUD competitivo: marcador/reloj/vivos, minimapa, killfeed, HP/armadura/postura/cámara,
    /// arma/munición/slots, mirilla personalizable + hitmarker, barras de progreso, prompt [E],
    /// overlays (flash, humo, daño, mira telescópica), scoreboard Tab, pausa Esc y panel de mochila.</summary>
    public class UiHud : MonoBehaviour
    {
        public static UiHud Instance;

        Canvas _canvas;
        Text _scoreCt, _scoreT, _timer, _alive;
        Text _hp, _armor, _posture, _camMode;
        Text _weaponName, _ammo;
        Text[] _slots = new Text[8];
        RectTransform _crosshair;
        Image[] _crossParts;
        Image _hitmarker;
        GameObject _progressBar;
        Text _progressLabel;
        Text _centerMsg;
        Text _deathMsg;
        Text _prompt;
        Image _flashOverlay, _smokeOverlay, _damageOverlay;
        GameObject _scopeOverlay;
        RectTransform _minimap;
        RectTransform _killfeed;
        GameObject _scoreboard;
        Text _scoreboardRows;
        GameObject _pausePanel;
        GameObject _backpackPanel;
        Text _backpackTitle;
        RectTransform _backpackList;
        Text _spectateHint;
        float _hitmarkT;
        float _centerMsgT;
        float _flashLeft;
        float _camNotifyT;
        List<KillRow> _kills = new List<KillRow>();
        List<Image> _minimapDots = new List<Image>();
        Texture2D _dotTex, _headshotTex;
        RectTransform _bombAlert;
        Text _bombAlertText;
        float _bombBlink;

        class KillRow { public Text t; public float life; }

        public static UiHud Build(Transform parent)
        {
            var go = new GameObject("HUD");
            go.transform.SetParent(parent, false);
            var hud = go.AddComponent<UiHud>();
            hud.BuildAll();
            return hud;
        }

        void Awake() { Instance = this; }

        void BuildAll()
        {
            _canvas = UiTheme.MakeCanvas(null, "HudCanvas", 20);
            transform.SetParent(_canvas.transform, false);
            var root = (RectTransform)transform;
            UiTheme.SetRect(root, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero);

            // ---------- overlays de pantalla completa (detrás del resto)
            _flashOverlay = UiTheme.Panel(root, "flash", new Color(1f, 1f, 1f, 0f), Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).GetComponent<Image>();
            _smokeOverlay = UiTheme.Panel(root, "smoke", new Color(0.6f, 0.6f, 0.62f, 0f), Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).GetComponent<Image>();
            _damageOverlay = UiTheme.Panel(root, "damage", new Color(0.8f, 0f, 0f, 0f), Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).GetComponent<Image>();
            _flashOverlay.transform.SetAsFirstSibling();
            _smokeOverlay.transform.SetAsFirstSibling();
            _damageOverlay.transform.SetAsFirstSibling();

            // ---------- mira telescópica
            _scopeOverlay = UiTheme.Panel(root, "scope", new Color(0f, 0f, 0f, 0f), Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
            _scopeOverlay.SetActive(false);
            BuildScope(_scopeOverlay.transform);

            // ---------- arriba centro: marcador
            var top = UiTheme.Panel(root, "topbar", new Color(0.09f, 0.09f, 0.10f, 0.86f), new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(-260f, -54f), new Vector2(260f, -8f), true);
            _scoreCt = UiTheme.Text(top, "ct", "CT 0", 30, GameConfig.C_CT, new Vector2(0f, 0f), new Vector2(0.32f, 1f), new Vector2(12f, 0f), Vector2.zero, TextAnchor.MiddleLeft);
            _timer = UiTheme.Text(top, "timer", "1:55", 30, GameConfig.C_TEXT, new Vector2(0.33f, 0f), new Vector2(0.67f, 1f), Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
            _scoreT = UiTheme.Text(top, "t", "0 T", 30, GameConfig.C_T, new Vector2(0.68f, 0f), Vector2.one, new Vector2(-12f, 0f), Vector2.zero, TextAnchor.MiddleRight);
            _alive = UiTheme.Text(root, "alive", "", 20, GameConfig.C_TEXT2, new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(-140f, -84f), new Vector2(140f, -58f), TextAnchor.MiddleCenter);

            _bombAlert = UiTheme.Panel(root, "bomb", new Color(0.6f, 0.1f, 0.1f, 0.85f), new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(-160f, -128f), new Vector2(160f, -96f), true);
            _bombAlert.gameObject.SetActive(false);
            _bombAlertText = UiTheme.Text(_bombAlert, "txt", "BOMB PLANTED", 22, Color.white, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);

            // ---------- arriba izquierda: minimapa
            var mmBg = UiTheme.Panel(root, "minimap", new Color(0.09f, 0.09f, 0.10f, 0.75f), new Vector2(0f, 1f), new Vector2(0f, 1f), new Vector2(12f, -172f), new Vector2(172f, -12f), true);
            _minimap = mmBg;
            UiTheme.Text(_minimap, "a", "A", 18, GameConfig.C_AMBER, new Vector2(0.15f, 0.12f), new Vector2(0.25f, 0.28f), Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
            UiTheme.Text(_minimap, "b", "B", 18, GameConfig.C_AMBER, new Vector2(0.75f, 0.72f), new Vector2(0.85f, 0.88f), Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);

            // ---------- arriba derecha: killfeed
            _killfeed = UiTheme.Panel(root, "killfeed", new Color(0, 0, 0, 0), new Vector2(1f, 1f), new Vector2(1f, 1f), new Vector2(-460f, -250f), new Vector2(-16f, -16f));
            _headshotTex = Resources.Load<Texture2D>("Textures/icon_headshot");

            // ---------- abajo izquierda: vida/armadura/postura/cámara
            var bl = UiTheme.Panel(root, "bottomleft", new Color(0.09f, 0.09f, 0.10f, 0.86f), new Vector2(0f, 0f), new Vector2(0f, 0f), new Vector2(16f, 16f), new Vector2(320f, 110f), true);
            _hp = UiTheme.Text(bl, "hp", "HP 100", 30, GameConfig.C_TEXT, new Vector2(0f, 0.42f), Vector2.one, new Vector2(14f, 0f), Vector2.zero);
            _armor = UiTheme.Text(bl, "ar", "ARMOR 100", 22, GameConfig.C_TEXT2, new Vector2(0.36f, 0.42f), Vector2.one, Vector2.zero, Vector2.zero);
            _posture = UiTheme.Text(bl, "post", "STAND", 20, GameConfig.C_TEXT2, new Vector2(0f, 0.0f), new Vector2(0.55f, 0.42f), new Vector2(14f, 2f), Vector2.zero);
            _camMode = UiTheme.Text(bl, "cam", "CAM 1P", 20, GameConfig.C_AMBER, new Vector2(0.55f, 0f), Vector2.one, Vector2.zero, new Vector2(-10f, 2f), TextAnchor.MiddleRight);

            // ---------- abajo derecha: arma/munición/slots
            var br = UiTheme.Panel(root, "bottomright", new Color(0.09f, 0.09f, 0.10f, 0.86f), new Vector2(1f, 0f), new Vector2(1f, 0f), new Vector2(-380f, 16f), new Vector2(-16f, 110f), true);
            _weaponName = UiTheme.Text(br, "wname", "AK-47", 24, GameConfig.C_TEXT, new Vector2(0f, 0.55f), Vector2.one, new Vector2(14f, 0f), Vector2.zero);
            _ammo = UiTheme.Text(br, "ammo", "30 / 90", 34, GameConfig.C_AMBER, new Vector2(0f, 0.05f), new Vector2(0.72f, 0.6f), new Vector2(14f, 0f), Vector2.zero, TextAnchor.MiddleRight);
            for (int i = 1; i <= 7; i++)
            {
                var st = UiTheme.Text(root, "slot" + i, i + ":", 20, GameConfig.C_TEXT2,
                    new Vector2(1f, 0f), new Vector2(1f, 0f),
                    new Vector2(-368f + (i - 1) * 50f, 66f), new Vector2(-322f + (i - 1) * 50f, 96f), TextAnchor.MiddleCenter);
                _slots[i] = st;
            }

            // ---------- centro: mira, hitmarker, prompt, barra, mensaje
            BuildCrosshair(root);
            _hitmarker = UiTheme.Panel(root, "hit", new Color(1f, 1f, 1f, 0f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-26f, -2f), new Vector2(26f, 22f)).GetComponent<Image>();
            _hitmarker.rectTransform.sizeDelta = new Vector2(52f, 24f);
            _prompt = UiTheme.Text(root, "prompt", "", 26, GameConfig.C_TEXT, new Vector2(0.5f, 0.42f), new Vector2(0.5f, 0.42f), new Vector2(-260f, 40f), new Vector2(260f, 78f), TextAnchor.MiddleCenter);
            _progressBar = UiTheme.ProgressBar(root, "progress");
            _progressLabel = UiTheme.Text(_progressBar.transform, "lbl", "", 18, GameConfig.C_TEXT, new Vector2(0f, 0.4f), new Vector2(0f, 0.4f), new Vector2(-220f, 30f), new Vector2(220f, 58f), TextAnchor.MiddleCenter);
            _centerMsg = UiTheme.Text(root, "center", "", 40, GameConfig.C_AMBER, new Vector2(0.5f, 0.62f), new Vector2(0.5f, 0.62f), new Vector2(-420f, 30f), new Vector2(420f, 96f), TextAnchor.MiddleCenter);
            _deathMsg = UiTheme.Text(root, "death", "", 44, GameConfig.C_RED, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-400f, 40f), new Vector2(400f, 110f), TextAnchor.MiddleCenter);
            _spectateHint = UiTheme.Text(root, "spec", "", 22, GameConfig.C_TEXT2, new Vector2(0.5f, 0.28f), new Vector2(0.5f, 0.28f), new Vector2(-360f, 20f), new Vector2(360f, 60f), TextAnchor.MiddleCenter);

            // ---------- scoreboard (Tab)
            _scoreboard = UiTheme.Panel(root, "scoreboard", new Color(0.05f, 0.05f, 0.06f, 0.92f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-420f, -320f), new Vector2(420f, 320f), true).gameObject;
            _scoreboard.SetActive(false);
            var stHead = UiTheme.Text(_scoreboard.transform, "head", "PLAYER        K    D    SCORE    PING", 24, GameConfig.C_AMBER, new Vector2(0f, 0.9f), Vector2.one, new Vector2(24f, 0f), new Vector2(-24f, -40f));
            _scoreboardRows = UiTheme.Text(_scoreboard.transform, "rows", "", 21, GameConfig.C_TEXT, new Vector2(0f, 0.02f), new Vector2(1f, 0.9f), new Vector2(24f, 0f), new Vector2(-24f, -8f), TextAnchor.UpperLeft);

            // ---------- pausa (Esc)
            _pausePanel = UiTheme.Panel(root, "pause", new Color(0.04f, 0.04f, 0.05f, 0.94f), Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).gameObject;
            _pausePanel.SetActive(false);
            UiTheme.Text(_pausePanel.transform, "title", Loc.T("paused"), 46, GameConfig.C_TEXT, new Vector2(0.5f, 0.72f), new Vector2(0.5f, 0.72f), new Vector2(-200f, 30f), new Vector2(200f, 90f), TextAnchor.MiddleCenter);
            UiTheme.Button(_pausePanel.transform, "resume", Loc.T("resume"), new Vector2(0.5f, 0.56f), new Vector2(0.5f, 0.56f), new Vector2(-160f, 26f), new Vector2(160f, 76f), 26, () => TogglePause(false));
            UiTheme.Button(_pausePanel.transform, "leave", Loc.T("leave_match"), new Vector2(0.5f, 0.44f), new Vector2(0.5f, 0.44f), new Vector2(-160f, 26f), new Vector2(160f, 76f), 26, () => GameApp.Instance.BackToMenu());

            // ---------- mochila (loot)
            _backpackPanel = UiTheme.Panel(root, "backpack", new Color(0.06f, 0.06f, 0.07f, 0.95f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-260f, -280f), new Vector2(260f, 280f), true).gameObject;
            _backpackPanel.SetActive(false);
            _backpackTitle = UiTheme.Text(_backpackPanel.transform, "title", Loc.T("backpack"), 30, GameConfig.C_AMBER, new Vector2(0f, 0.88f), Vector2.one, new Vector2(20f, 0f), new Vector2(-20f, -12f));
            UiTheme.Button(_backpackPanel.transform, "close", Loc.T("close"), new Vector2(0.3f, 0.03f), new Vector2(0.7f, 0.13f), Vector2.zero, Vector2.zero, 22, () => _backpackPanel.SetActive(false));
            _backpackList = UiTheme.Panel(_backpackPanel.transform, "list", new Color(0, 0, 0, 0), new Vector2(0f, 0.16f), new Vector2(1f, 0.86f), new Vector2(12f, 0f), new Vector2(-12f, 0f));

            gameObject.SetActive(false);
        }

        void BuildScope(Transform parent)
        {
            // círculo con agujero: 4 bloques negros + anillo
            UiTheme.Panel(parent, "top", new Color(0f, 0f, 0f, 0.98f), new Vector2(0f, 0.5f), Vector2.one, Vector2.zero, new Vector2(0f, 220f));
            UiTheme.Panel(parent, "bottom", new Color(0f, 0f, 0f, 0.98f), Vector2.zero, new Vector2(1f, 0.5f), Vector2.zero, new Vector2(0f, -220f));
            UiTheme.Panel(parent, "left", new Color(0f, 0f, 0f, 0.98f), new Vector2(0f, 0.5f), new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(-220f, 220f));
            UiTheme.Panel(parent, "right", new Color(0f, 0f, 0f, 0.98f), new Vector2(0.5f, 0.5f), Vector2.one, new Vector2(220f, 220f), Vector2.zero);
            UiTheme.Panel(parent, "crossV", new Color(0.1f, 0.1f, 0.1f, 1f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-1.2f, -220f), new Vector2(1.2f, 220f));
            UiTheme.Panel(parent, "crossH", new Color(0.1f, 0.1f, 0.1f, 1f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-220f, -1.2f), new Vector2(220f, 1.2f));
        }

        void BuildCrosshair(RectTransform root)
        {
            _crosshair = UiTheme.Panel(root, "crosshair", new Color(0, 0, 0, 0), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-60f, -60f), new Vector2(60f, 60f));
            _crossParts = new Image[5];
            for (int i = 0; i < 5; i++)
            {
                var img = UiTheme.Panel(_crosshair, "p" + i, new Color(1, 1, 1, 0.9f), Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero).GetComponent<Image>();
                _crossParts[i] = img;
            }
        }

        // ---------------------------------------------------------------- API
        public void ShowHud(bool show) { gameObject.SetActive(show); }

        public void AddKill(string killer, string victim, WeaponId wid, bool headshot)
        {
            var rowGo = new GameObject("kill");
            rowGo.transform.SetParent(_killfeed, false);
            var rt = rowGo.AddComponent<RectTransform>();
            UiTheme.SetRect(rt, new Vector2(0f, 1f), Vector2.one, new Vector2(0f, -_kills.Count * 34f - 34f), new Vector2(0f, -_kills.Count * 34f));
            var col = new Color(1f, 1f, 1f, 0.95f);
            string wname = "";
            GameConfig.WeaponDef w;
            if (GameConfig.Weapons.TryGetValue(wid, out w)) wname = w.display;
            string hs = headshot ? " [HS]" : "";
            var t = UiTheme.Text(rt, "t", killer + "  [" + wname + "]" + hs + "  >  " + victim, 20, col, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero, TextAnchor.UpperRight);
            AudioManager.Play2d(headshot ? "headshot_icon" : "hitmarker", 0.4f, 0f);
            _kills.Add(new KillRow { t = t, life = 6f });
        }

        public void Hitmarker(bool headshot)
        {
            _hitmarkT = 0.18f;
            _hitmarker.color = headshot ? new Color(1f, 0.35f, 0.2f, 1f) : new Color(1f, 1f, 1f, 0.95f);
        }

        public void DamageFlash() { _damageOverlay.color = new Color(0.75f, 0.02f, 0.02f, 0.28f); }

        public void Flash(float seconds) { _flashLeft = seconds; }

        public void SetSmokeOverlay(bool inside)
        {
            _smokeOverlay.color = inside ? new Color(0.62f, 0.62f, 0.64f, 0.75f) : new Color(0, 0, 0, 0);
        }

        public void SetScopeOverlay(bool on) { _scopeOverlay.SetActive(on); }

        public void SetProgressBar(float v, string label)
        {
            bool show = v > 0.01f && v < 0.999f;
            _progressBar.SetActive(show);
            UiTheme.SetProgress(_progressBar, v);
            if (_progressLabel != null) _progressLabel.text = label;
        }

        public void ShowCenterMsg(string msg, float dur)
        {
            _centerMsg.text = msg;
            _centerMsgT = dur;
        }

        public void OnRoundStart()
        {
            SetProgressBar(0f, "");
            _deathMsg.text = "";
            _spectateHint.text = "";
        }

        public void OnLocalDeath()
        {
            var mm = MatchManager.Instance;
            if (mm != null && mm.mode == GameMode.Defuse)
            {
                _deathMsg.text = Loc.T("you_died");
                _spectateHint.text = Loc.T("spectating") + "  -  CLICK/Q-E";
            }
        }

        public void NotifyCamMode(bool third)
        {
            _camNotifyT = 1.6f;
            _camMode.text = third ? "CAM 3P" : "CAM 1P";
        }

        public void OpenBackpack(LootBag bag)
        {
            _backpackPanel.SetActive(true);
            _backpackTitle.text = Loc.T("backpack");
            foreach (Transform c in _backpackList) Destroy(c.gameObject);
            if (bag == null || bag.items.Count == 0)
            {
                UiTheme.Text(_backpackList, "empty", Loc.T("empty"), 22, GameConfig.C_TEXT2, Vector2.zero, Vector2.one, Vector2.zero, Vector2.zero, TextAnchor.MiddleCenter);
                return;
            }
            for (int i = 0; i < bag.items.Count; i++)
            {
                var it = bag.items[i];
                GameConfig.WeaponDef w;
                string name = GameConfig.Weapons.TryGetValue(it.id, out w) ? w.display : it.id.ToString();
                string desc = w != null && w.wclass != WeaponClass.Grenade ? name + "  " + it.mag + " / " + it.reserve : name + " x" + it.mag;
                int uid = it.uid;
                LootBag bagRef = bag;
                UiTheme.Button(_backpackList, "item" + i, Loc.T("take") + "  " + desc, new Vector2(0f, 1f), Vector2.one,
                    new Vector2(0f, -(i * 52f + 8f)), new Vector2(0f, -(i * 52f + 56f)), 20,
                    () => { LootSystem.TakeItem(GameApp.Instance.LocalPawn, bagRef, uid); OpenBackpack(bagRef); });
            }
        }

        void TogglePause(bool show)
        {
            _pausePanel.SetActive(show);
            if (show) { Cursor.lockState = CursorLockMode.None; Cursor.visible = true; }
            else { Cursor.lockState = CursorLockMode.Locked; Cursor.visible = false; }
        }

        // ---------------------------------------------------------------- update
        void Update()
        {
            var cam = GameApp.Instance != null ? GameApp.Instance.LocalCamera : null;
            var pawn = cam != null ? cam.pawn : null;
            var mm = MatchManager.Instance;
            if (mm == null) return;

            // marcador / reloj / vivos
            _scoreCt.text = "CT " + mm.ctScore;
            _scoreT.text = mm.tScore + " T";
            float tShow = mm.State == MatchManager.Phase.Freeze ? mm.PhaseTimer : (mm.BombPlanted ? 0f : mm.RoundTimeLeft);
            _timer.text = mm.BombPlanted ? "--:--" : FormatTime(tShow);
            _alive.text = Loc.T("alive") + ":  CT " + mm.ctAlive + "  |  " + mm.tAlive + " T";
            if (mm.State == MatchManager.Phase.Freeze)
                _centerMsg.text = Loc.T("locked_freeze") + "  " + Mathf.CeilToInt(mm.PhaseTimer);
            else if (_centerMsgT > 0f)
            {
                _centerMsgT -= Time.deltaTime;
                if (_centerMsgT <= 0f) _centerMsg.text = "";
            }

            // alerta bomba
            _bombBlink -= Time.deltaTime;
            _bombAlert.gameObject.SetActive(mm.BombPlanted && Mathf.Repeat(_bombBlink, 1f) > 0.35f);

            // pausa
            if (SettingsManager.Down(SettingsManager.Action.Pause) && (mm.State == MatchManager.Phase.Live || mm.State == MatchManager.Phase.Freeze || mm.State == MatchManager.Phase.RoundEnd))
                TogglePause(!_pausePanel.activeSelf);

            // scoreboard
            bool sb = SettingsManager.Pressing(SettingsManager.Action.Scoreboard);
            if (_scoreboard.activeSelf != sb) _scoreboard.SetActive(sb);
            if (sb) FillScoreboard();

            if (pawn == null) return;

            // vida / armadura / postura / cámara
            _hp.text = "HP " + Mathf.CeilToInt(pawn.health);
            _hp.color = pawn.health > 60f ? GameConfig.C_TEXT : (pawn.health > 25f ? GameConfig.C_AMBER : GameConfig.C_RED);
            _armor.text = "ARMOR " + Mathf.CeilToInt(pawn.armor);
            _posture.text = pawn.crouching ? Loc.T("crouch") : Loc.T("stand");
            bool third = cam.thirdPerson;
            if (_camNotifyT <= 0f) _camMode.text = third ? "CAM 3P" : "CAM 1P";
            else _camNotifyT -= Time.deltaTime;

            // arma / munición / slots
            var def = pawn.weapons.CurrentDef();
            var slot = pawn.weapons.GetSlot(pawn.weapons.CurrentSlotIndex());
            if (def != null && slot != null)
            {
                _weaponName.text = def.display + (pawn.weapons.IsScoped ? "  [ZOOM]" : "");
                if (def.wclass == WeaponClass.Knife) _ammo.text = "---";
                else if (def.wclass == WeaponClass.C4) _ammo.text = "C4";
                else _ammo.text = slot.mag + " " + Loc.T("ammo_res") + " " + slot.reserve;
            }
            for (int i = 1; i <= 7; i++)
            {
                var s = pawn.weapons.GetSlot(i);
                bool has = s != null && s.has;
                bool cur = has && s.id == pawn.weapons.current;
                _slots[i].text = has ? (i + (cur ? " >" : "")) : "";
                _slots[i].color = cur ? GameConfig.C_AMBER : GameConfig.C_TEXT2;
            }

            // overlays
            if (_flashLeft > 0f)
            {
                _flashLeft -= Time.deltaTime;
                float a = Mathf.Clamp01(_flashLeft / 3.5f);
                _flashOverlay.color = new Color(1f, 1f, 1f, a * 0.97f);
            }
            else _flashOverlay.color = new Color(1, 1, 1, 0);
            _damageOverlay.color = Color.Lerp(_damageOverlay.color, new Color(0, 0, 0, 0), Time.deltaTime * 2.6f);

            // hitmarker
            if (_hitmarkT > 0f)
            {
                _hitmarkT -= Time.deltaTime;
                _hitmarker.color = new Color(_hitmarker.color.r, _hitmarker.color.g, _hitmarker.color.b, Mathf.Clamp01(_hitmarkT / 0.18f));
            }

            // mira personalizable (dinámica con bloom)
            UpdateCrosshair(pawn, def);

            // prompt de loot
            if (LootSystem.Nearest != null && pawn.IsAlive && mm.State == MatchManager.Phase.Live)
                _prompt.text = Loc.T("loot_prompt");
            else if (pawn.team == Team.CT && mm.BombPlanted && mm.PlantedBomb != null &&
                     Vector3.Distance(pawn.transform.position, mm.PlantedBomb.transform.position) < 1.8f)
                _prompt.text = "[E] " + Loc.T("defusing");
            else _prompt.text = "";

            // muerte / respawn / espectador
            if (!pawn.IsAlive)
            {
                if (mm.mode != GameMode.Defuse)
                {
                    _deathMsg.text = Loc.T("you_died") + "  -  " + Loc.T("respawn_in") + " " + Mathf.CeilToInt(mm.LocalRespawnRemaining(pawn)) + "s";
                    _spectateHint.text = "";
                }
                if (!cam.spectating && mm.mode == GameMode.Defuse) cam.StartSpectate(FindSpecTarget(pawn));
            }
            else
            {
                if (_deathMsg.text != "") { _deathMsg.text = ""; _spectateHint.text = ""; }
                if (cam.spectating) cam.StopSpectate();
            }

            // killfeed fade
            for (int i = _kills.Count - 1; i >= 0; i--)
            {
                _kills[i].life -= Time.deltaTime;
                if (_kills[i].life <= 0f)
                {
                    Destroy(_kills[i].t.gameObject);
                    _kills.RemoveAt(i);
                }
            }

            UpdateMinimap(pawn, mm);
        }

        static string FormatTime(float t)
        {
            t = Mathf.Max(0f, t);
            int m = Mathf.FloorToInt(t / 60f);
            int s = Mathf.FloorToInt(t % 60f);
            return m + ":" + s.ToString("D2");
        }

        FpsPawn FindSpecTarget(FpsPawn self)
        {
            foreach (var p in MatchManager.AllPawns())
                if (p != null && p != self && p.IsAlive && p.team == self.team) return p;
            return null;
        }

        void UpdateCrosshair(FpsPawn pawn, GameConfig.WeaponDef def)
        {
            var ch = SettingsManager.Cur.ch;
            Color col;
            ColorUtility.TryParseHtmlString(ch.colorHex, out col);
            float bloom = pawn.weapons != null ? pawn.weapons.CurrentBloom : 0f;
            float gap = ch.gap + (ch.dynamic ? bloom * 900f : 0f);
            float sz = ch.size;
            float th = ch.thickness;
            // 0 arriba, 1 abajo, 2 izq, 3 der, 4 punto central
            SetCrossPart(_crossParts[0], new Vector2(th, sz), new Vector2(-th / 2f, gap + sz));
            SetCrossPart(_crossParts[1], new Vector2(th, sz), new Vector2(-th / 2f, -gap - sz));
            SetCrossPart(_crossParts[2], new Vector2(sz, th), new Vector2(-gap - sz, -th / 2f));
            SetCrossPart(_crossParts[3], new Vector2(sz, th), new Vector2(gap + sz, -th / 2f));
            SetCrossPart(_crossParts[4], new Vector2(th + 2f, th + 2f), new Vector2(-th / 2f, -th / 2f));
            bool dotOn = ch.centerDot || ch.preset == 1;
            bool horizontalOnly = ch.preset == 3; // T-shape
            _crossParts[0].gameObject.SetActive(dotOn ? false : !horizontalOnly);
            _crossParts[1].gameObject.SetActive(dotOn ? false : true);
            _crossParts[2].gameObject.SetActive(dotOn ? false : true);
            _crossParts[3].gameObject.SetActive(dotOn ? false : true);
            _crossParts[4].gameObject.SetActive(dotOn);
            for (int i = 0; i < 5; i++) _crossParts[i].color = col;
        }

        static void SetCrossPart(Image img, Vector2 size, Vector2 pos)
        {
            img.rectTransform.anchorMin = new Vector2(0.5f, 0.5f);
            img.rectTransform.anchorMax = new Vector2(0.5f, 0.5f);
            img.rectTransform.pivot = new Vector2(0.5f, 0.5f);
            img.rectTransform.sizeDelta = size;
            img.rectTransform.anchoredPosition = pos;
        }

        void FillScoreboard()
        {
            var sb = new System.Text.StringBuilder();
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null) continue;
                bool local = p.mode == FpsPawn.Mode.Local;
                string col = local ? "<color=#fcaf17>" : (p.team == Team.CT ? "<color=#59a7e8>" : "<color=#f2c14e>");
                sb.Append(col).Append(p.displayName.PadRight(16)).Append("  ")
                  .Append(p.kills.ToString().PadRight(4)).Append(" ")
                  .Append(p.deaths.ToString().PadRight(4)).Append(" ")
                  .Append(p.score.ToString().PadRight(8)).Append("  ")
                  .Append(local ? "-" : (NetLobby.Instance != null ? Mathf.RoundToInt(NetLobby.Instance.Ping).ToString() : "-"))
                  .Append("</color>").AppendLine();
            }
            _scoreboardRows.text = sb.ToString();
        }

        void UpdateMinimap(FpsPawn local, MatchManager mm)
        {
            var map = mm.Map;
            if (map == null) return;
            while (_minimapDots.Count < 24)
            {
                var d = UiTheme.Panel(_minimap, "dot" + _minimapDots.Count, Color.white, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-4f, -4f), new Vector2(4f, 4f)).GetComponent<Image>();
                _minimapDots.Add(d);
            }
            int idx = 0;
            Vector2 min = new Vector2(map.boundsMin.x, map.boundsMin.z);
            Vector2 max = new Vector2(map.boundsMax.x, map.boundsMax.z);
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null || idx >= _minimapDots.Count) continue;
                bool teammate = p.team == local.team;
                bool spotted = teammate;
                if (!teammate && p.IsAlive)
                {
                    var eye = local.EyePos();
                    if (Vector3.Distance(eye, p.transform.position) < 28f && BotNav.CanSee(eye, p.EyePos())) spotted = true;
                }
                if (!spotted) continue;
                var dot = _minimapDots[idx++];
                var vp = new Vector2(Mathf.InverseLerp(min.x, max.x, p.transform.position.x), Mathf.InverseLerp(min.y, max.y, p.transform.position.z));
                dot.rectTransform.anchorMin = new Vector2(vp.x, vp.y);
                dot.rectTransform.anchorMax = new Vector2(vp.x, vp.y);
                dot.rectTransform.sizeDelta = new Vector2(p == local ? 10f : 7f, p == local ? 10f : 7f);
                dot.color = p == local ? Color.white : (teammate ? (local.team == Team.CT ? GameConfig.C_CT : GameConfig.C_T) : GameConfig.C_RED);
                dot.gameObject.SetActive(p.IsAlive || p == local);
            }
            for (int i = idx; i < _minimapDots.Count; i++) _minimapDots[i].gameObject.SetActive(false);
        }
    }
}
