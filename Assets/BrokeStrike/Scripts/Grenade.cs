using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Granada física estilo CS:GO: rebote por superficie con cooldown, HE/Flash/Smoke.</summary>
    public class Grenade : MonoBehaviour
    {
        public GameConfig.WeaponId weaponId;
        public float fuse = 1.8f;
        public FpsPawn thrower;
        public float age;
        float _bounceCd;
        Rigidbody _rb;
        bool _armed;

        void Awake()
        {
            _rb = GetComponent<Rigidbody>();
            if (_rb == null) _rb = gameObject.AddComponent<Rigidbody>();
            _rb.mass = 0.4f;
            _rb.drag = 0.05f;
            _rb.angularDrag = 0.15f;
            _rb.interpolation = RigidbodyInterpolation.Interpolate;
            var col = GetComponent<SphereCollider>();
            if (col == null) col = gameObject.AddComponent<SphereCollider>();
            col.radius = 0.08f;
            var pm = new PhysicMaterial("nade");
            pm.bounciness = 0.5f;
            pm.dynamicFriction = 0.4f;
            pm.staticFriction = 0.4f;
            pm.bounceCombine = PhysicMaterialCombine.Average;
            col.material = pm;
            _armed = true;
            _rb.angularVelocity = new Vector3(Random.Range(-8f, 8f), Random.Range(-8f, 8f), Random.Range(-8f, 8f));
        }

        void Update()
        {
            age += Time.deltaTime;
            if (_bounceCd > 0f) _bounceCd -= Time.deltaTime;
            if (age >= fuse) { Detonate(); }
        }

        void OnCollisionEnter(Collision c)
        {
            if (_bounceCd <= 0f && c.relativeVelocity.magnitude > 1.2f)
            {
                _bounceCd = 0.15f;
                string surf = Ballistics.SurfaceOf(c.collider);
                string snd = surf == "metal" ? "grenade_bounce_metal" : surf == "dirt" ? "grenade_bounce_dirt" : "grenade_bounce_concrete";
                AudioManager.PlayAt(snd, transform.position, Mathf.Clamp01(c.relativeVelocity.magnitude / 8f), 0.12f, 35f);
                if (weaponId == GameConfig.WeaponId.Flash && c.relativeVelocity.magnitude > 3f) AudioManager.PlayAt("flash_bounce", transform.position, 0.5f, 0.1f, 25f);
            }
        }

        void Detonate()
        {
            var pos = transform.position;
            switch (weaponId)
            {
                case GameConfig.WeaponId.HE:
                    ExplosionDamage(pos, 9f, 98f, thrower, GameConfig.WeaponId.HE);
                    FxPool.Explosion(pos, 9f);
                    AudioManager.PlayAt("he_explode", pos, 1f, 0.05f, 120f);
                    break;
                case GameConfig.WeaponId.Flash:
                    DoFlash(pos, thrower);
                    FxPool.Explosion(pos, 3f);
                    AudioManager.PlayAt("flash_pop", pos, 1f, 0.05f, 100f);
                    break;
                case GameConfig.WeaponId.Smoke:
                    FxPool.SmokeCloud(pos + Vector3.up * 0.2f, 16f);
                    AudioManager.PlayAt("smoke_release", pos, 0.9f, 0.03f, 60f);
                    break;
            }
            Destroy(gameObject);
        }

        public static void ExplosionDamage(Vector3 pos, float radius, float maxDmg, FpsPawn attacker, GameConfig.WeaponId wid)
        {
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null || !p.IsAlive) continue;
                var d = p.transform.position + Vector3.up * 0.9f - pos;
                float dist = d.magnitude;
                if (dist > radius) continue;
                // línea de visión (sin paredes)
                var dir = d.normalized;
                if (Physics.Raycast(pos, dir, dist - 0.3f, LayerMasks.Geometry)) continue;
                float dmg = Mathf.Lerp(maxDmg, maxDmg * 0.15f, dist / radius);
                p.ApplyDamage(dmg, Zone.Chest, attacker, wid, false, true);
            }
        }

        public static void DoFlash(Vector3 pos, FpsPawn attacker)
        {
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null || !p.IsAlive) continue;
                var eye = p.EyePos();
                var d = eye - pos;
                float dist = d.magnitude;
                if (dist > 26f) continue;
                // LOS sin paredes NI humo
                var dir = d / dist;
                if (Physics.Raycast(pos, dir, dist - 0.4f, LayerMasks.Geometry | (1 << LayerMasks.Smoke))) continue;
                // ángulo de la cámara respecto a la bomba
                var camDir = p.AimDir();
                float dot = Vector3.Dot(camDir, -dir);
                float facing = Mathf.Clamp01(dot * 0.5f + 0.5f);
                float dur = Mathf.Lerp(1.5f, 4.0f, facing) * Mathf.Lerp(1f, 0.35f, Mathf.Clamp01(dist / 26f));
                p.Blind(dur);
            }
        }

        /// <summary>Spawnea y lanza una granada (local/offline; online vía RPC).</summary>
        public static GameObject Spawn(GameConfig.WeaponId wid, FpsPawn thrower, Vector3 pos, Vector3 vel)
        {
            GameConfig.WeaponDef w; GameConfig.Weapons.TryGetValue(wid, out w);
            var proto = MapBuilder.LoadModel(w != null ? w.model : "Grenade", 0.09f);
            GameObject go;
            if (proto != null)
            {
                go = Object.Instantiate(proto);
                go.transform.position = pos;
                go.transform.rotation = Quaternion.identity;
                go.SetActive(true);
            }
            else
            {
                go = new GameObject("nade");
                go.transform.position = pos;
            }
            go.layer = 0;
            var g = go.AddComponent<Grenade>();
            g.weaponId = wid;
            g.thrower = thrower;
            g.fuse = w != null ? w.fuse : 2f;
            var rb = go.GetComponent<Rigidbody>();
            if (rb != null) rb.velocity = vel;
            return go;
        }
    }
}
