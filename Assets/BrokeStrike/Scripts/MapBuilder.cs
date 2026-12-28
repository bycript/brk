using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Construye los mapas en runtime: pinceles con texturas procedurales, props GLB,
    /// spawns, bombsites, waypoints, iluminación y niebla. Optimizado para GPU integrada.
    /// </summary>
    public static class MapBuilder
    {
        public class BuiltMap
        {
            public MapData.MapDef def;
            public Transform root;
            public Vector3[] waypoints;               // nodos con altura de suelo
            public List<Vector2Int> edges = new List<Vector2Int>();
            public Vector3 boundsMin, boundsMax;
        }

        static Dictionary<int, Material> _mats;
        static Dictionary<string, GameObject> _modelCache = new Dictionary<string, GameObject>();
        static Dictionary<string, Mesh> _brushMeshCache = new Dictionary<string, Mesh>();

        public static Material PickMat(int texId)
        {
            if (_mats == null) _mats = new Dictionary<int, Material>();
            Material mat;
            if (_mats.TryGetValue(texId, out mat) && mat != null) return mat;
            var tex = Resources.Load<Texture2D>("Textures/t_" + TexName(texId));
            var sh = ShaderUtil.PickLit();
            mat = new Material(sh);
            if (tex != null) mat.mainTexture = tex;
            if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", 0.12f);
            _mats[texId] = mat;
            return mat;
        }

        static string TexName(int i)
        {
            switch (i)
            {
                case 0: return "concrete";
                case 1: return "concrete_dark";
                case 2: return "metal";
                case 3: return "wood";
                case 4: return "sand";
                case 5: return "asphalt";
                case 6: return "plaster";
                case 7: return "brick";
                default: return "roof";
            }
        }

        /// <summary>Cubo con UVs escaladas al tamaño real (tile 2m).</summary>
        public static Mesh BoxMesh(Vector3 size)
        {
            string key = size.ToString("F2");
            Mesh cached;
            if (_brushMeshCache.TryGetValue(key, out cached) && cached != null) return cached;
            var m = new Mesh();
            var hx = size.x * 0.5f; var hy = size.y * 0.5f; var hz = size.z * 0.5f;
            var verts = new Vector3[24];
            var norms = new Vector3[24];
            var uv = new Vector2[24];
            var tris = new int[36];
            // caras: +Z, -Z, +X, -X, +Y, -Y
            Vector3[] dirs = { Vector3.forward, Vector3.back, Vector3.right, Vector3.left, Vector3.up, Vector3.down };
            for (int f = 0; f < 6; f++)
            {
                var n = dirs[f];
                Vector3 u, v;
                RightUp(n, out u, out v);
                Vector3 c = n * 0.5f;
                verts[f * 4 + 0] = (c - u * 0.5f - v * 0.5f);
                verts[f * 4 + 1] = (c + u * 0.5f - v * 0.5f);
                verts[f * 4 + 2] = (c + u * 0.5f + v * 0.5f);
                verts[f * 4 + 3] = (c - u * 0.5f + v * 0.5f);
                for (int k = 0; k < 4; k++) norms[f * 4 + k] = n;
                float uw = 0f, vh = 0f;
                if (f <= 1) { uw = size.x; vh = size.y; }
                else if (f <= 3) { uw = size.z; vh = size.y; }
                else { uw = size.x; vh = size.z; }
                uv[f * 4 + 0] = new Vector2(0, 0);
                uv[f * 4 + 1] = new Vector2(uw / 2f, 0);
                uv[f * 4 + 2] = new Vector2(uw / 2f, vh / 2f);
                uv[f * 4 + 3] = new Vector2(0, vh / 2f);
                int b = f * 4;
                tris[f * 6 + 0] = b; tris[f * 6 + 1] = b + 1; tris[f * 6 + 2] = b + 2;
                tris[f * 6 + 3] = b; tris[f * 6 + 4] = b + 2; tris[f * 6 + 5] = b + 3;
            }
            m.vertices = verts; m.normals = norms; m.uv = uv; m.triangles = tris;
            m.RecalculateBounds();
            _brushMeshCache[key] = m;
            return m;
        }

        static void RightUp(Vector3 n, out Vector3 u, out Vector3 v)
        {
            if (Mathf.Abs(n.y) > 0.9f) { u = Vector3.right; v = n.y > 0 ? Vector3.forward : Vector3.back; }
            else { u = Vector3.Cross(Vector3.up, n).normalized; v = Vector3.up; }
        }

        public static GameObject AddBrush(Transform parent, Vector3 pos, Vector3 size, int tex, bool collider = true)
        {
            var go = new GameObject("brush_" + tex + "_" + Mathf.RoundToInt(size.x) + "x" + Mathf.RoundToInt(size.z));
            go.transform.SetParent(parent, false);
            go.transform.position = pos;
            go.layer = LayerMask.NameToLayer("Geometry");
            var mf = go.AddComponent<MeshFilter>();
            mf.sharedMesh = BoxMesh(size);
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = PickMat(tex);
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = false;
            if (collider)
            {
                var bc = go.AddComponent<BoxCollider>();
                bc.size = size;
            }
            return go;
        }

        /// <summary>Carga un modelo GLB por nombre (prefab importado por glTFast desde Resources) normalizado a targetSize metros.</summary>
        public static GameObject LoadModel(string name, float targetSize = 0f)
        {
            GameObject cached;
            if (_modelCache.TryGetValue(name, out cached) && cached != null) return cached;
            var prefab = Resources.Load<GameObject>("Models/" + name);
            if (prefab == null)
            {
                Debug.LogWarning("[Models] Missing model prefab: Models/" + name);
                return null;
            }
            var go = Object.Instantiate(prefab);
            go.SetActive(false);
            if (targetSize > 0f) NormalizeScale(go, targetSize);
            // asegurarse de que tiene un MeshCollider approximate via bounds (se añade por instancia)
            _modelCache[name] = go;
            return go;
        }

        public static void NormalizeScale(GameObject go, float targetSize)
        {
            var rends = go.GetComponentsInChildren<Renderer>();
            Bounds b = new Bounds(go.transform.position, Vector3.zero);
            bool any = false;
            foreach (var r in rends)
            {
                if (any) { b.Encapsulate(r.bounds); } else { b = r.bounds; any = true; }
            }
            if (!any) return;
            float maxDim = Mathf.Max(b.size.x, Mathf.Max(b.size.y, b.size.z));
            if (maxDim > 0.0001f)
            {
                float s = targetSize / maxDim;
                go.transform.localScale = go.transform.localScale * s;
            }
        }

        public static void AddPropCollider(GameObject inst, Vector3 pos, float rotY, float footY = 0f)
        {
            var rends = inst.GetComponentsInChildren<Renderer>();
            Bounds b = new Bounds(pos, Vector3.zero); bool any = false;
            foreach (var r in rends) { if (any) b.Encapsulate(r.bounds); else { b = r.bounds; any = true; } }
            if (!any) return;
            var bc = inst.AddComponent<BoxCollider>();
            var local = inst.transform.position;
            bc.center = new Vector3(b.center.x - local.x, b.center.y - local.y, b.center.z - local.z);
            bc.size = new Vector3(b.size.x, b.size.y, b.size.z);
        }

        /// <summary>Construye el mapa completo.</summary>
        public static BuiltMap Build(int mapIndex, Transform parent)
        {
            var def = MapData.Get(mapIndex);
            var root = new GameObject("Map_" + def.id);
            root.transform.SetParent(parent, false);

            foreach (var b in def.brushes) AddBrush(root.transform, b.pos, b.size, b.tex);

            foreach (var p in def.props)
            {
                var proto = LoadModel(p.model, p.scale);
                if (proto == null) continue;
                var inst = Object.Instantiate(proto);
                inst.SetActive(true);
                inst.transform.SetParent(root.transform, false);
                inst.transform.position = p.pos + Vector3.up * 0.02f;
                inst.transform.rotation = Quaternion.Euler(0f, p.rot, 0f);
                inst.layer = LayerMask.NameToLayer("Geometry");
                foreach (var t in inst.GetComponentsInChildren<Transform>()) t.gameObject.layer = LayerMask.NameToLayer("Geometry");
                foreach (var mr in inst.GetComponentsInChildren<MeshRenderer>())
                {
                    mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                    mr.receiveShadows = false;
                }
                AddPropCollider(inst, p.pos, p.rot);
            }

            var bm = new BuiltMap { def = def, root = root.transform, waypoints = def.waypoints };
            // Grafo de navegación: aristas por cercanía + línea de visión
            int n = def.waypoints.Length;
            for (int i = 0; i < n; i++)
            {
                for (int j = i + 1; j < n; j++)
                {
                    float d = Vector3.Distance(def.waypoints[i], def.waypoints[j]);
                    if (d < 16f)
                    {
                        var a = def.waypoints[i] + Vector3.up * 1.1f;
                        var dir = (def.waypoints[j] - def.waypoints[i]).normalized;
                        if (!Physics.Raycast(a, dir, d - 0.4f, LayerMasks.Geometry))
                        {
                            bm.edges.Add(new Vector2Int(i, j));
                        }
                    }
                }
            }
            Debug.Log("[Map] " + def.id + " built: " + n + " waypoints, " + bm.edges.Count + " edges, " + def.brushes.Count + " brushes");
            return bm;
        }

        /// <summary>Iluminación y ambiente de bajo costo (GPU integrada / 4GB).</summary>
        public static void SetupLighting(Transform parent, Vector3 center)
        {
            var sunGo = new GameObject("Sun");
            sunGo.transform.SetParent(parent, false);
            sunGo.transform.position = center + Vector3.up * 30f;
            sunGo.transform.rotation = Quaternion.Euler(50f, -35f, 0f);
            var light = sunGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.color = new Color(1f, 0.96f, 0.9f);
            light.intensity = 1.0f;
            light.shadows = LightShadows.None;

            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.55f, 0.56f, 0.6f);
            RenderSettings.fog = true;
            RenderSettings.fogColor = new Color(0.62f, 0.64f, 0.68f);
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogStartDistance = 55f;
            RenderSettings.fogEndDistance = 140f;
        }
    }

    /// <summary>Fallbacks de shaders incluidos en build (evita stripping con geometría 100% runtime).</summary>
    public static class ShaderUtil
    {
        static Material _litMat;
        public static Shader PickLit()
        {
            string[] pref = { "Standard", "Mobile/Diffuse", "Legacy Shaders/Diffuse", "Unlit/Texture", "Unlit/Color", "Sprites/Default" };
            foreach (var s in pref)
            {
                var sh = Shader.Find(s);
                if (sh != null) return sh;
            }
            return Shader.Find("Sprites/Default");
        }

        public static Shader PickUnlit()
        {
            string[] pref = { "Unlit/Transparent", "Sprites/Default", "Unlit/Texture", "Standard" };
            foreach (var s in pref)
            {
                var sh = Shader.Find(s);
                if (sh != null) return sh;
            }
            return Shader.Find("Sprites/Default");
        }

        public static Shader PickParticle()
        {
            string[] pref = { "Particles/Standard Unlit", "Legacy Shaders/Particles/Alpha Blended", "Sprites/Default", "Unlit/Transparent" };
            foreach (var s in pref)
            {
                var sh = Shader.Find(s);
                if (sh != null) return sh;
            }
            return Shader.Find("Sprites/Default");
        }

        public static Material LitMaterial(Texture tex, Color tint)
        {
            if (_litMat != null && _litMat != null) { /* shared base - no reutilizar tintes */ }
            var m = new Material(PickLit());
            if (tex != null) m.mainTexture = tex;
            if (m.HasProperty("_Color")) m.color = tint;
            return m;
        }
    }

    public static class LayerMasks
    {
        public static int Geometry = -1, Player = -1, Hitbox = -1, Smoke = -1;
        public static int GeometryMask { get { return 1 << Geometry; } }
        public static int HitMask { get { return (1 << Geometry) | (1 << Hitbox); } }

        static LayerMasks()
        {
            Geometry = LayerMask.NameToLayer("Geometry");
            Player = LayerMask.NameToLayer("Player");
            Hitbox = LayerMask.NameToLayer("Hitbox");
            Smoke = LayerMask.NameToLayer("Smoke");
            if (Geometry < 0) Geometry = 0;
            if (Player < 0) Player = 0;
            if (Hitbox < 0) Hitbox = 0;
            if (Smoke < 0) Smoke = 0;
        }
    }
}
