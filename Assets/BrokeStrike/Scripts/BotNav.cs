using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Grafo de waypoints por mapa con A* liviano y helpers de visibilidad.</summary>
    public static class BotNav
    {
        public static MapBuilder.BuiltMap Map;

        public static int NearestNode(Vector3 pos)
        {
            if (Map == null || Map.waypoints == null || Map.waypoints.Length == 0) return -1;
            int best = -1;
            float bd = float.MaxValue;
            for (int i = 0; i < Map.waypoints.Length; i++)
            {
                float d = (Map.waypoints[i] - pos).sqrMagnitude;
                if (d < bd) { bd = d; best = i; }
            }
            return best;
        }

        public static List<Vector3> Path(Vector3 from, Vector3 to)
        {
            var result = new List<Vector3>();
            if (Map == null) return result;
            int a = NearestNode(from);
            int b = NearestNode(to);
            if (a < 0 || b < 0) { result.Add(to); return result; }
            if (a == b) { result.Add(to); return result; }

            int n = Map.waypoints.Length;
            var dist = new float[n];
            var prev = new int[n];
            var open = new List<int>();
            var closed = new HashSet<int>();
            for (int i = 0; i < n; i++) { dist[i] = float.MaxValue; prev[i] = -1; }
            dist[a] = 0f;
            open.Add(a);
            var adj = BuildAdjacency();
            int guard = 0;
            while (open.Count > 0 && guard++ < 4000)
            {
                // nodo abierto con menor f = dist + heurística
                int cur = -1;
                float bf = float.MaxValue;
                foreach (var i in open)
                {
                    float f = dist[i] + Vector3.Distance(Map.waypoints[i], Map.waypoints[b]);
                    if (f < bf) { bf = f; cur = i; }
                }
                if (cur < 0) break;
                open.Remove(cur);
                closed.Add(cur);
                if (cur == b) break;
                List<int> neighbors;
                if (!adj.TryGetValue(cur, out neighbors)) continue;
                foreach (var nb in neighbors)
                {
                    if (closed.Contains(nb)) continue;
                    float nd = dist[cur] + Vector3.Distance(Map.waypoints[cur], Map.waypoints[nb]);
                    if (nd < dist[nb])
                    {
                        dist[nb] = nd;
                        prev[nb] = cur;
                        if (!open.Contains(nb)) open.Add(nb);
                    }
                }
            }
            if (prev[b] < 0 && a != b)
            {
                // sin camino: directo
                result.Add(to);
                return result;
            }
            var stack = new List<int>();
            int c = b;
            while (c >= 0 && c != a) { stack.Add(c); c = prev[c]; }
            stack.Reverse();
            foreach (var i in stack) result.Add(Map.waypoints[i]);
            result.Add(to);
            return result;
        }

        static Dictionary<int, List<int>> _adjCache;
        public static Dictionary<int, List<int>> BuildAdjacency()
        {
            if (_adjCache != null && Map != null && _adjCache.Count > 0) return _adjCache;
            _adjCache = new Dictionary<int, List<int>>();
            if (Map == null) return _adjCache;
            foreach (var e in Map.edges)
            {
                if (!_adjCache.ContainsKey(e.x)) _adjCache[e.x] = new List<int>();
                if (!_adjCache.ContainsKey(e.y)) _adjCache[e.y] = new List<int>();
                _adjCache[e.x].Add(e.y);
                _adjCache[e.y].Add(e.x);
            }
            return _adjCache;
        }

        public static void ResetCache() { _adjCache = null; }

        /// <summary>¿El punto está visible desde el ojo (sin geometría ni humo)?</summary>
        public static bool CanSee(Vector3 eye, Vector3 target)
        {
            var d = target - eye;
            float dist = d.magnitude;
            if (dist < 0.4f) return true;
            return !Physics.Raycast(eye, d / dist, dist - 0.35f, LayerMasks.GeometryMask | (1 << LayerMasks.Smoke));
        }

        public static Vector3 RandomPointNear(Vector3 center, float radius)
        {
            var p = center + new Vector3(Random.Range(-radius, radius), 0f, Random.Range(-radius, radius));
            if (Map != null)
            {
                p.x = Mathf.Clamp(p.x, Map.boundsMin.x + 2f, Map.boundsMax.x - 2f);
                p.z = Mathf.Clamp(p.z, Map.boundsMin.z + 2f, Map.boundsMax.z - 2f);
            }
            return p;
        }
    }
}
