using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Pools de efectos: trazadoras, impactos, casquillos, fogonazos, sangre, humo, sombras blob.</summary>
    public static class FxPool
    {
        class Pool { public string key; public System.Func<GameObject> factory; public Queue<GameObject> free = new Queue<GameObject>(); }
        static Dictionary<string, Pool> _pools = new Dictionary<string, Pool>();
        static Transform _root;

        public static void Init(Transform parent)
        {
            if (_root != null) return;
            var go = new GameObject("FxPool");
            _root = go.transform;
            _root.SetParent(parent, false);
        }

        static GameObject Take(string key, System.Func<GameObject> factory)
        {
            Pool p;
            if (!_pools.TryGetValue(key, out p)) { p = new Pool { key = key, factory = factory }; _pools[key] = p; }
            GameObject go = null;
            while (p.free.Count > 0) { go = p.free.Dequeue(); if (go != null) break; }
            if (go == null) { go = factory(); go.transform.SetParent(_root.transform, false); }
            go.SetActive(true);
            return go;
        }

        static void Release(string key, GameObject go, float delay)
        {
            var holder = go.GetComponent<AutoDestroyPool>();
            if (holder == null) holder = go.AddComponent<AutoDestroyPool>();
            holder.key = key;
            holder.time = delay;
        }

        static void Back(string key, GameObject go)
        {
            if (go == null) return;
            go.SetActive(false);
            Pool p;
            if (_pools.TryGetValue(key, out p)) p.free.Enqueue(go);
            else UnityEngine.Object.Destroy(go);
        }

        class AutoDestroyPool : MonoBehaviour
        {
            public string key; public float time;
            float t;
            void OnEnable() { t = 0f; }
            void Update() { t += Time.deltaTime; if (t >= time) Back(key, gameObject); }
        }

        // ---------------- Tracer (arco con caída de bala) ----------------
        public static void Tracer(Vector3 from, Vector3 to, float sag, Color color, float width = 0.02f)
        {
            var go = Take("tracer", () =>
            {
                var g = new GameObject("tracer");
                var lr = g.AddComponent<LineRenderer>();
                lr.material = new Material(ShaderUtil.PickUnlit());
                lr.positionCount = 16;
                lr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                lr.receiveShadows = false;
                lr.startWidth = width; lr.endWidth = width * 0.4f;
                return g;
            });
            var line = go.GetComponent<LineRenderer>();
            for (int i = 0; i < 16; i++)
            {
                float t = i / 15f;
                var p = Vector3.Lerp(from, to, t);
                p.y -= sag * Mathf.Sin(t * Mathf.PI);
                line.SetPosition(i, p);
            }
            line.startColor = color; line.endColor = new Color(color.r, color.g, color.b, 0f);
            Release("tracer", go, 0.16f);
        }

        // ---------------- Impacto por material ----------------
        public static void Impact(Vector3 pos, Vector3 normal, string surface, Color tint)
        {
            var go = Take("impact_" + surface, () =>
            {
                var g = new GameObject("impact");
                var ps = g.AddComponent<ParticleSystem>();
                var main = ps.main;
                main.duration = 0.35f; main.loop = false; main.playOnAwake = false;
                main.startLifetime = 0.22f; main.startSpeed = 4.5f;
                main.startSize = 0.05f; main.gravityModifier = 1.6f; main.maxParticles = 24;
                main.simulationSpace = ParticleSystemSimulationSpace.World;
                var em = ps.emission; em.rateOverTime = 0f; em.SetBursts(new[] { new ParticleSystem.Burst(0f, 14) });
                var shp = ps.shape; shp.shapeType = ParticleSystemShapeType.Sphere; shp.radius = 0.03f;
                var col = ps.colorOverLifetime; col.enabled = true;
                var grad = new Gradient();
                grad.SetKeys(new[] { new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
                             new[] { new GradientAlphaKey(1f, 0f), new GradientAlphaKey(0f, 1f) });
                col.color = grad;
                var rnd = g.GetComponent<ParticleSystemRenderer>();
                if (rnd != null)
                {
                    var mat = new Material(ShaderUtil.PickParticle());
                    var tex = Resources.Load<Texture2D>("Textures/fx_spark");
                    if (tex != null) mat.mainTexture = tex;
                    rnd.material = mat;
                    rnd.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                }
                return g;
            });
            go.transform.position = pos + normal * 0.02f;
            go.transform.rotation = Quaternion.LookRotation(normal);
            var psx = go.GetComponent<ParticleSystem>();
            var main2 = psx.main; main2.startColor = tint;
            psx.Play();
            Release("impact_" + surface, go, 1.2f);
            // sonido por superficie
            string snd = "bullet_impact_concrete";
            if (surface == "metal") snd = "bullet_impact_metal";
            else if (surface == "wood") snd = "bullet_impact_wood";
            AudioManager.PlayAt(snd, pos, 0.7f, 0.1f, 40f);
        }

        // ---------------- Sangre ----------------
        public static void Blood(Vector3 pos)
        {
            var go = Take("blood", () =>
            {
                var g = new GameObject("blood");
                var ps = g.AddComponent<ParticleSystem>();
                var main = ps.main;
                main.duration = 0.3f; main.loop = false; main.playOnAwake = false;
                main.startLifetime = 0.25f; main.startSpeed = 3f; main.startSize = 0.06f;
                main.gravityModifier = 1.2f; main.maxParticles = 20;
                main.simulationSpace = ParticleSystemSimulationSpace.World;
                var em = ps.emission; em.rateOverTime = 0f; em.SetBursts(new[] { new ParticleSystem.Burst(0f, 12) });
                var rnd = g.GetComponent<ParticleSystemRenderer>();
                if (rnd != null)
                {
                    var mat = new Material(ShaderUtil.PickParticle());
                    var tex = Resources.Load<Texture2D>("Textures/fx_spark");
                    if (tex != null) mat.mainTexture = tex;
                    rnd.material = mat;
                    rnd.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                }
                return g;
            });
            go.transform.position = pos;
            var psx = go.GetComponent<ParticleSystem>();
            var main2 = psx.main; main2.startColor = new Color(0.55f, 0.05f, 0.05f, 1f);
            psx.Play();
            Release("blood", go, 1f);
        }

        // ---------------- Fogonazo ----------------
        public static void Muzzle(Vector3 pos, Quaternion rot, float scale = 1f)
        {
            var go = Take("muzzle", () =>
            {
                var g = new GameObject("muzzle");
                var mr = g.AddComponent<MeshRenderer>();
                var mf = g.AddComponent<MeshFilter>();
                mf.sharedMesh = Quad();
                var mat = new Material(ShaderUtil.PickUnlit());
                var tex = Resources.Load<Texture2D>("Textures/fx_muzzle");
                if (tex != null) mat.mainTexture = tex;
                mr.material = mat;
                mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                return g;
            });
            go.transform.position = pos;
            go.transform.rotation = rot;
            go.transform.localScale = Vector3.one * scale;
            Release("muzzle", go, 0.05f);
        }

        // ---------------- Casquillo ----------------
        public static void Casing(Vector3 pos, Vector3 vel)
        {
            var go = Take("casing", () =>
            {
                var g = new GameObject("casing");
                var mr = g.AddComponent<MeshRenderer>();
                var mf = g.AddComponent<MeshFilter>();
                mf.sharedMesh = CasingMesh();
                mr.material = new Material(ShaderUtil.PickLit());
                if (mr.material.HasProperty("_Color")) mr.material.color = new Color(0.85f, 0.72f, 0.35f);
                var rb = g.AddComponent<Rigidbody>();
                rb.mass = 0.01f; rb.drag = 0.6f;
                return g;
            });
            go.transform.position = pos;
            go.transform.rotation = Random.rotation;
            go.transform.localScale = Vector3.one;
            var rb2 = go.GetComponent<Rigidbody>();
            if (rb2 != null)
            {
                rb2.velocity = vel;
                rb2.angularVelocity = Random.insideUnitSphere * 12f;
            }
            Release("casing", go, 3f);
        }

        // ---------------- Sombra blob ----------------
        public static GameObject BlobShadow(Transform parent, float radius)
        {
            var go = Take("blob", () =>
            {
                var g = new GameObject("blob");
                var mr = g.AddComponent<MeshRenderer>();
                var mf = g.AddComponent<MeshFilter>();
                mf.sharedMesh = Quad();
                var mat = new Material(ShaderUtil.PickUnlit());
                var tex = Resources.Load<Texture2D>("Textures/fx_blobshadow");
                if (tex != null) mat.mainTexture = tex;
                mr.material = mat;
                mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                g.transform.rotation = Quaternion.Euler(90f, 0f, 0f);
                return g;
            });
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0f, 0.03f, 0f);
            go.transform.localScale = new Vector3(radius, radius, radius);
            go.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            return go;
        }

        // ---------------- Nube de humo (bloquea visión + overlay al entrar) ----------------
        public static GameObject SmokeCloud(Vector3 pos, float duration)
        {
            var go = Take("smoke", () =>
            {
                var g = new GameObject("smokecloud");
                var col = g.AddComponent<SphereCollider>();
                col.radius = 3.2f; col.isTrigger = true;
                g.layer = LayerMask.NameToLayer("Smoke");
                for (int i = 0; i < 3; i++)
                {
                    var layer = new GameObject("layer" + i);
                    layer.transform.SetParent(g.transform, false);
                    layer.transform.localPosition = new Vector3(Random.Range(-0.6f, 0.6f), 0.8f + i * 0.5f, Random.Range(-0.6f, 0.6f));
                    var ps = layer.AddComponent<ParticleSystem>();
                    var main = ps.main;
                    main.duration = duration; main.loop = true; main.playOnAwake = false;
                    main.startLifetime = duration; main.startSpeed = 0.4f;
                    main.startSize = 4.2f; main.maxParticles = 40;
                    main.simulationSpace = ParticleSystemSimulationSpace.World;
                    main.startRotation = Random.value * 6.28f;
                    var em = ps.emission; em.rateOverTime = 0f; em.SetBursts(new[] { new ParticleSystem.Burst(0f, 40) });
                    var shp = ps.shape; shp.shapeType = ParticleSystemShapeType.Sphere; shp.radius = 1.4f;
                    var rnd = layer.GetComponent<ParticleSystemRenderer>();
                    if (rnd != null)
                    {
                        var mat = new Material(ShaderUtil.PickParticle());
                        var tex = Resources.Load<Texture2D>("Textures/fx_smoke");
                        if (tex != null) mat.mainTexture = tex;
                        rnd.material = mat;
                        rnd.renderMode = ParticleSystemRenderMode.Billboard;
                        rnd.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                    }
                    ps.Play();
                }
                return g;
            });
            go.transform.position = pos;
            var holder = go.GetComponent<AutoDestroyPool>();
            if (holder != null) Object.Destroy(holder);
            var timer = go.GetComponent<SmokeTimer>();
            if (timer == null) timer = go.AddComponent<SmokeTimer>();
            timer.time = duration;
            return go;
        }

        class SmokeTimer : MonoBehaviour
        {
            public float time; float t;
            void Update() { t += Time.deltaTime; if (t >= time) Back("smoke", gameObject); }
        }

        // ---------------- Explosión ----------------
        public static void Explosion(Vector3 pos, float radius)
        {
            var go = Take("boom", () =>
            {
                var g = new GameObject("boom");
                var ps = g.AddComponent<ParticleSystem>();
                var main = ps.main;
                main.duration = 0.8f; main.loop = false; main.playOnAwake = false;
                main.startLifetime = 0.6f; main.startSpeed = 10f; main.startSize = 1.6f;
                main.gravityModifier = 0.6f; main.maxParticles = 60;
                main.simulationSpace = ParticleSystemSimulationSpace.World;
                var em = ps.emission; em.rateOverTime = 0f; em.SetBursts(new[] { new ParticleSystem.Burst(0f, 50) });
                var shp = ps.shape; shp.shapeType = ParticleSystemShapeType.Sphere; shp.radius = 0.4f;
                var rnd = g.GetComponent<ParticleSystemRenderer>();
                if (rnd != null)
                {
                    var mat = new Material(ShaderUtil.PickParticle());
                    var tex = Resources.Load<Texture2D>("Textures/fx_smoke");
                    if (tex != null) mat.mainTexture = tex;
                    rnd.material = mat;
                    rnd.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                }
                return g;
            });
            go.transform.position = pos;
            var psx = go.GetComponent<ParticleSystem>();
            var main2 = psx.main; main2.startSize = radius * 0.22f;
            psx.Play();
            Release("boom", go, 2.5f);
        }

        static Mesh _quad, _casing;
        public static Mesh Quad()
        {
            if (_quad != null) return _quad;
            _quad = new Mesh();
            _quad.vertices = new[] { new Vector3(-0.5f, -0.5f, 0f), new Vector3(0.5f, -0.5f, 0f), new Vector3(0.5f, 0.5f, 0f), new Vector3(-0.5f, 0.5f, 0f) };
            _quad.uv = new[] { new Vector2(0, 0), new Vector2(1, 0), new Vector2(1, 1), new Vector2(0, 1) };
            _quad.triangles = new[] { 0, 1, 2, 0, 2, 3 };
            _quad.RecalculateNormals();
            return _quad;
        }

        public static Mesh CasingMesh()
        {
            if (_casing != null) return _casing;
            // casquillo de 1.5cm hecho con geometría propia (sin primitivas de Unity)
            var hx = 0.006f; var hy = 0.006f; var hz = 0.015f;
            _casing = new Mesh();
            _casing.vertices = new[]
            {
                new Vector3(-hx,-hy,hz), new Vector3(hx,-hy,hz), new Vector3(hx,hy,hz), new Vector3(-hx,hy,hz),
                new Vector3(-hx,-hy,-hz), new Vector3(hx,-hy,-hz), new Vector3(hx,hy,-hz), new Vector3(-hx,hy,-hz)
            };
            _casing.triangles = new[] { 0,2,1, 0,3,2, 5,6,4, 6,7,4, 3,5,2, 5,6,2, 1,7,5, 1,6,7, 4,3,0, 4,7,3 };
            _casing.RecalculateNormals();
            return _casing;
        }

        public static void ClearAll()
        {
            foreach (var kv in _pools)
            {
                while (kv.Value.free.Count > 0)
                {
                    var go = kv.Value.free.Dequeue();
                    if (go != null) UnityEngine.Object.Destroy(go);
                }
            }
            _pools.Clear();
        }
    }
}
