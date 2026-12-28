using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Sprays (T): decal de textura en la pared, uno activo por jugador, limpio al resetear ronda.</summary>
    public static class SpraySystem
    {
        static Dictionary<int, GameObject> _active = new Dictionary<int, GameObject>();

        public static void TrySpray(FpsPawn pawn, int sprayIndex)
        {
            var eye = pawn.EyePos();
            var dir = pawn.AimDir();
            RaycastHit hit;
            if (!Physics.Raycast(eye, dir, out hit, 4.5f, LayerMasks.GeometryMask)) return;
            Place(pawn.userIndex, sprayIndex, hit.point, hit.normal);
            if (NetLobby.Instance != null && NetLobby.InRoomGuard())
                NetLobby.Instance.BroadcastSpray(sprayIndex, hit.point, hit.normal);
        }

        static bool _placing;

        public static void SprayRemote(int idx, Vector3 pos, Vector3 normal)
        {
            Place(-2 - idx, idx, pos, normal);
        }

        static void Place(int key, int sprayIndex, Vector3 point, Vector3 normal)
        {
            GameObject old;
            if (_active.TryGetValue(key, out old) && old != null) Object.Destroy(old);
            var tex = Resources.Load<Texture2D>("Sprays/spray_" + Mathf.Clamp(sprayIndex, 1, 4));
            var go = new GameObject("spray");
            go.transform.position = point + normal * 0.02f;
            go.transform.rotation = Quaternion.LookRotation(normal);
            go.transform.Rotate(new Vector3(0f, Random.Range(-8f, 8f), 0f));
            var mr = go.AddComponent<MeshRenderer>();
            var mf = go.AddComponent<MeshFilter>();
            mf.sharedMesh = FxPool.Quad();
            var mat = new Material(ShaderUtil.PickUnlit());
            if (tex != null) mat.mainTexture = tex;
            mr.material = mat;
            go.transform.localScale = Vector3.one * 0.55f;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            _active[key] = go;
            AudioManager.PlayAt("sprayer", point, 0.7f, 0.05f, 20f);
        }

        public static bool InRoomGuard() { return true; }

        public static void ClearAll()
        {
            foreach (var kv in _active)
                if (kv.Value != null) Object.Destroy(kv.Value);
            _active.Clear();
        }
    }
}
