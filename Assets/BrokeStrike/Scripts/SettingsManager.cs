using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Ajustes persistentes (JSON en persistentDataPath/settings.cfg): keybinds, mirilla, audio, idioma, cámara.</summary>
    public static class SettingsManager
    {
        public enum Action
        {
            Forward, Back, Left, Right, Jump, Crouch, Walk,
            Fire1, Fire2, Reload, Inspect, Loot, Spray,
            Slot1, Slot2, Slot3, Slot4, Slot5, Slot6, Slot7,
            Scoreboard, CameraToggle, Pause
        }

        [Serializable]
        public class CrosshairCfg
        {
            public int preset = 0;          // 0 Clásica dinámica, 1 Punto, 2 Cruz fina, 3 T-shape
            public string colorHex = "#fcaf17";
            public float size = 10f;
            public float thickness = 2f;
            public float gap = 3f;
            public bool centerDot = false;
            public bool outline = true;
            public bool dynamic = true;
        }

        [Serializable]
        public class Data
        {
            public Dictionary<string, string> kb = new Dictionary<string, string>();
            public CrosshairCfg ch = new CrosshairCfg();
            public float volMaster = 1f, volSfx = 1f, volUi = 1f;
            public string lang = "AUTO";
            public bool cam3p = false;
            public float sens = 1.0f;
            public bool fullscreen = true;
            public int spray = 1;
            public string opId = "ct_urban";
            public int quality = 1;
        }

        public static Data Cur = new Data();
        public static Dictionary<Action, KeyCode> Keybinds = new Dictionary<Action, KeyCode>();
        public static bool RebindCapturing = false;

        /// <summary>Config de la pantalla DEPLOY (pre-partida).</summary>
        public class DeployConfig
        {
            public int map = 0;
            public int mode = 0;
            public int difficulty = 1;
            public int bots = 6;
            public bool teamCT = true;
            public GameConfig.WeaponId primary = GameConfig.WeaponId.AK47;
        }

        public static DeployConfig DeployCfg = new DeployConfig();

        static string PathCfg
        {
            get { return Application.persistentDataPath + "/settings.cfg"; }
        }

        public static readonly Dictionary<Action, KeyCode> Defaults = new Dictionary<Action, KeyCode>
        {
            { Action.Forward, KeyCode.W }, { Action.Back, KeyCode.S }, { Action.Left, KeyCode.A }, { Action.Right, KeyCode.D },
            { Action.Jump, KeyCode.Space }, { Action.Crouch, KeyCode.LeftControl }, { Action.Walk, KeyCode.LeftShift },
            { Action.Fire1, KeyCode.Mouse0 }, { Action.Fire2, KeyCode.Mouse1 }, { Action.Reload, KeyCode.R },
            { Action.Inspect, KeyCode.F }, { Action.Loot, KeyCode.E }, { Action.Spray, KeyCode.T },
            { Action.Slot1, KeyCode.Alpha1 }, { Action.Slot2, KeyCode.Alpha2 }, { Action.Slot3, KeyCode.Alpha3 },
            { Action.Slot4, KeyCode.Alpha4 }, { Action.Slot5, KeyCode.Alpha5 }, { Action.Slot6, KeyCode.Alpha6 },
            { Action.Slot7, KeyCode.Alpha7 }, { Action.Scoreboard, KeyCode.Tab }, { Action.CameraToggle, KeyCode.V },
            { Action.Pause, KeyCode.Escape }
        };

        public static void Load()
        {
            try
            {
                if (File.Exists(PathCfg))
                {
                    var json = File.ReadAllText(PathCfg);
                    var d = JsonUtility.FromJson<JsonWrap>(json);
                    if (d != null && d.data != null) Cur = JsonUtility.FromJson<Data>(d.data);
                }
            }
            catch (Exception e) { Debug.LogWarning("Settings load failed: " + e.Message); }
            if (Cur == null) Cur = new Data();
            RebuildBinds();
            Loc.SetLanguage(Cur.lang);
            if (Cur.opId == null || Cur.opId.Length == 0) Cur.opId = "ct_urban";
        }

        public static void Save()
        {
            try
            {
                var wrap = new JsonWrap { data = JsonUtility.ToJson(Cur) };
                File.WriteAllText(PathCfg, JsonUtility.ToJson(wrap));
            }
            catch (Exception e) { Debug.LogWarning("Settings save failed: " + e.Message); }
        }

        [Serializable]
        class JsonWrap { public string data; }

        public static void RebuildBinds()
        {
            Keybinds.Clear();
            foreach (var kv in Defaults) Keybinds[kv.Key] = kv.Value;
            if (Cur.kb != null)
                foreach (var kv in Cur.kb)
                {
                    Action a; if (Enum.TryParse(kv.Key, out a))
                    {
                        KeyCode k; if (Enum.TryParse(kv.Value, out k)) Keybinds[a] = k;
                    }
                }
        }

        public static void SetBind(Action a, KeyCode k)
        {
            Keybinds[a] = k;
            Cur.kb[a.ToString()] = k.ToString();
            Save();
        }

        public static bool Down(Action a) { return Input.GetKeyDown(Get(a)); }
        public static bool Pressing(Action a) { return Input.GetKey(Get(a)); }
        public static bool Up(Action a) { return Input.GetKeyUp(Get(a)); }

        public static KeyCode Get(Action a)
        {
            KeyCode k; return Keybinds.TryGetValue(a, out k) ? k : KeyCode.None;
        }

        public static float Sens()
        {
            float baseS = Cur.cam3p ? 1.35f : 1.0f; // tercera persona un poco más lenta
            return Cur.sens * baseS;
        }
    }
}
