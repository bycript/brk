using UnityEngine;
using System.Collections;

namespace BrokeStrike
{
    /// <summary>Bomba C4 plantada: temporizador, pitidos acelerados, defuse por CT y explosión.</summary>
    public class C4Bomb : MonoBehaviour
    {
        public float timeLeft = GameConfig.BombTime;
        public bool defused;
        public FpsPawn planter;
        public GameConfig.WeaponId weaponId = GameConfig.WeaponId.C4;
        float _beepTimer;
        float _beepInterval = 1f;
        AudioSource _beep;
        MeshRenderer _led;
        public bool Exploded { get; private set; }

        void Start()
        {
            _beep = gameObject.AddComponent<AudioSource>();
            _beep.playOnAwake = false;
            _beep.spatialBlend = 1f;
            _beep.maxDistance = 60f;
            _beep.minDistance = 1.5f;
            _beep.rolloffMode = AudioRolloffMode.Linear;
            _led = GetComponentInChildren<MeshRenderer>();
        }

        void Update()
        {
            if (defused || Exploded) return;
            timeLeft -= Time.deltaTime;
            _beepInterval = Mathf.Lerp(0.12f, 1.0f, Mathf.Clamp01(timeLeft / GameConfig.BombTime));
            _beepTimer -= Time.deltaTime;
            if (_beepTimer <= 0f)
            {
                _beepTimer = _beepInterval;
                var c = AudioManager.Get("plant_beep");
                if (c != null && _beep != null) _beep.PlayOneShot(c, 0.8f);
                if (_led != null) _led.enabled = !_led.enabled;
            }
            if (timeLeft <= 0f) Detonate();
        }

        void Detonate()
        {
            if (Exploded || defused) return;
            Exploded = true;
            var pos = transform.position;
            Grenade.ExplosionDamage(pos, 16f, 420f, planter, GameConfig.WeaponId.C4);
            FxPool.Explosion(pos, 16f);
            AudioManager.PlayAt("bomb_explode", pos, 1f, 0.02f, 200f);
            if (MatchManager.Instance != null) MatchManager.Instance.OnBombExploded();
        }

        public bool TryDefuse(FpsPawn ct, float deltaTime)
        {
            if (defused || Exploded || ct == null || ct.Team != GameConfig.Team.CT || !ct.IsAlive) return false;
            timeLeft -= deltaTime;
            return timeLeft <= 0f;
        }

        public void MarkDefused()
        {
            if (defused || Exploded) return;
            defused = true;
            AudioManager.PlayAt("bomb_defused", transform.position, 1f, 0f, 80f);
            if (MatchManager.Instance != null) MatchManager.Instance.OnBombDefused();
        }

        public static C4Bomb Plant(FpsPawn planter, Vector3 pos)
        {
            var proto = MapBuilder.LoadModel("AmmoBox", 0.35f);
            GameObject go;
            if (proto != null) { go = Object.Instantiate(proto); go.SetActive(true); }
            else go = new GameObject("c4");
            go.transform.position = pos + Vector3.up * 0.06f;
            go.transform.rotation = Quaternion.Euler(0f, Random.value * 360f, 0f);
            // LED de la bomba (indicador luminoso propio, no primitiva de personaje)
            var ledGo = new GameObject("led");
            ledGo.transform.SetParent(go.transform, false);
            ledGo.transform.localPosition = new Vector3(0f, 0.2f, 0f);
            var mr = ledGo.AddComponent<MeshRenderer>();
            var mf = ledGo.AddComponent<MeshFilter>();
            mf.sharedMesh = FxPool.Quad();
            var mat = new Material(ShaderUtil.PickUnlit());
            mat.color = new Color(1f, 0.2f, 0.2f);
            mr.material = mat;
            var bomb = go.AddComponent<C4Bomb>();
            bomb.planter = planter;
            return bomb;
        }
    }
}
