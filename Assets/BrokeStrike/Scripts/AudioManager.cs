using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Gestor de audio: clips por nombre desde Resources/Audio, variación de pitch,
    /// 2D para el jugador local, 3D para el resto del mundo. Bus Master/SFX/UI por volumen multiplicativo.
    /// </summary>
    public static class AudioManager
    {
        static Dictionary<string, AudioClip> _cache = new Dictionary<string, AudioClip>();
        static GameObject _root;
        static AudioSource _ui;   // 2D local
        static AudioSource _fx2d; // 2D local para disparos del jugador local
        static readonly List<AudioSource> _temp3d = new List<AudioSource>();
        public static bool ValidateLogged = false;

        public static void Init(Transform parent)
        {
            if (_root != null) return;
            _root = new GameObject("AudioRoot");
            _root.transform.SetParent(parent, false);
            _ui = _root.AddComponent<AudioSource>();
            _ui.playOnAwake = false;
            _ui.spatialBlend = 0f;
            _fx2d = _root.AddComponent<AudioSource>();
            _fx2d.playOnAwake = false;
            _fx2d.spatialBlend = 0f;
            _fx2d.maxPolyphony = 8;
        }

        public static AudioClip Get(string name)
        {
            if (string.IsNullOrEmpty(name)) return null;
            AudioClip c;
            if (_cache.TryGetValue(name, out c) && c != null) return c;
            c = Resources.Load<AudioClip>("Audio/" + name);
            if (c == null)
            {
                // tolerancia a sufijos: rifle_fire_1, footstep_concrete_1, etc. ya vienen por nombre exacto
                Debug.LogWarning("[Audio] Missing clip: " + name);
                return null;
            }
            _cache[name] = c;
            return c;
        }

        /// <summary>Validación estilo autotest: stream != null && length > 0.05s.</summary>
        public static void ValidateAll()
        {
            int ok = 0, bad = 0;
            foreach (var name in AllSoundKeys())
            {
                var c = Get(name);
                if (c != null && c.length > 0.05f) ok++;
                else bad++;
            }
            Debug.Log("[Audio][autotest] loaded OK=" + ok + " BAD=" + bad + " (stream!=null && duration>0.05s)");
            ValidateLogged = true;
        }

        static readonly string[] SoundKeys =
        {
            "pistol_fire","rifle_fire","sniper_fire","smg_fire","knife_swing","knife_hit","knife_stab",
            "pistol_magout","pistol_magin","pistol_slide","rifle_magout","rifle_magin","rifle_slide","rifle_bolt",
            "sniper_magout","sniper_magin","sniper_bolt1","sniper_bolt2","pistol_dry","rifle_dry","sniper_dry",
            "weapon_draw","loot_pickup","ui_click","ui_back","ui_error","grenade_bounce_concrete","grenade_bounce_metal",
            "grenade_bounce_dirt","flash_bounce","he_explode","bomb_explode","bomb_defused","smoke_release",
            "flash_tinnitus","flash_pop","plant_beep","c4_plant","c4_defuse_start","body_fall","backpack_open",
            "sprayer","spawn_select","hitmarker","headshot_icon","round_start","round_win","round_lose",
            "footstep_concrete_1","footstep_concrete_2","footstep_concrete_3","footstep_concrete_4",
            "footstep_metal_1","footstep_metal_2","footstep_metal_3","footstep_metal_4",
            "footstep_dirt_1","footstep_dirt_2","footstep_wood_1","footstep_wood_2",
            "bullet_impact_metal","bullet_impact_wood","bullet_impact_concrete"
        };

        static IEnumerable<string> AllSoundKeys() { return SoundKeys; }

        public static void ApplyVolumes()
        {
            var s = SettingsManager.Cur;
            if (_ui != null) _ui.volume = Mathf.Clamp01(s.volMaster * s.volUi);
            if (_fx2d != null) _fx2d.volume = Mathf.Clamp01(s.volMaster * s.volSfx);
        }

        /// <summary>Sonido 2D local (UI o disparo del jugador local) con variación de pitch.</summary>
        public static void Play2d(string name, float volume = 1f, float pitchVar = 0f)
        {
            var c = Get(name);
            if (c == null || _ui == null) return;
            float pv = pitchVar > 0f ? Random.Range(-pitchVar, pitchVar) : 0f;
            if (pitchVar > 0f && _fx2d != null && volume > 0.99f)
            {
                _fx2d.pitch = 1f + pv;
                _fx2d.PlayOneShot(c, 1f);
                return;
            }
            _ui.pitch = 1f + pv;
            _ui.PlayOneShot(c, volume);
        }

        /// <summary>Sonido 3D posicional (otros jugadores/bots/impactos).</summary>
        public static void PlayAt(string name, Vector3 pos, float volume = 1f, float pitchVar = 0.06f, float maxDist = 55f)
        {
            var c = Get(name);
            if (c == null) return;
            _temp3d.RemoveAll(a => a == null);
            if (_temp3d.Count > 28)
            {
                var old = _temp3d[0];
                _temp3d.RemoveAt(0);
                if (old != null) UnityEngine.Object.Destroy(old.gameObject);
            }
            var go = new GameObject("sfx_" + name);
            go.transform.position = pos;
            var src = go.AddComponent<AudioSource>();
            src.clip = c;
            src.spatialBlend = 1f;
            src.rolloffMode = AudioRolloffMode.Linear;
            src.minDistance = 2f;
            src.maxDistance = maxDist;
            src.volume = Mathf.Clamp01(volume);
            src.pitch = 1f + (pitchVar > 0f ? Random.Range(-pitchVar, pitchVar) : 0f);
            src.dopplerLevel = 0f;
            src.Play();
            _temp3d.Add(src);
            var holder = go.AddComponent<AutoDestroy>();
            holder.life = c.length + 0.2f;
        }

        public static string FootstepName(string surface, bool crouch)
        {
            string s = "concrete";
            if (surface == "Metal" || surface == "metal") s = "metal";
            else if (surface == "Dirt" || surface == "sand" || surface == "dirt") s = "dirt";
            else if (surface == "Wood" || surface == "wood") s = "wood";
            int i = Random.Range(1, s == "dirt" ? 3 : 5);
            string n = "footstep_" + s + "_" + i;
            return n;
        }
    }

    /// <summary>Destruye el GameObject tras N segundos (para fuentes de audio temporales).</summary>
    public class AutoDestroy : MonoBehaviour
    {
        public float life = 3f;
        float _t;
        void Update() { _t += Time.deltaTime; if (_t >= life) Destroy(gameObject); }
    }
}
