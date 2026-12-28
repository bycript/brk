using UnityEngine;

namespace BrokeStrike
{
    public struct TraceResult
    {
        public bool hitPawn;
        public FpsPawn pawn;
        public Zone zone;
        public Vector3 point, normal;
        public string surface;
    }

    /// <summary>
    /// Balística: dispersión, caída de bala (arco visible en trazadora), impactos por material,
    /// retroceso progresivo. El disparo se simula en el cliente que dispara (autoridad del tirador).
    /// </summary>
    public static class Ballistics
    {
        public static Vector3 ApplySpread(Vector3 dir, float spreadRad)
        {
            if (spreadRad <= 0f) return dir.normalized;
            var rx = Random.Range(-spreadRad, spreadRad);
            var ry = Random.Range(-spreadRad, spreadRad);
            var q = Quaternion.AngleAxis(rx * Mathf.Rad2Deg, Vector3.up) * Quaternion.AngleAxis(ry * Mathf.Rad2Deg, Vector3.right);
            return (q * dir).normalized;
        }

        /// <summary>Simula el proyectil con gravedad y resuelve impacto (peón o geometría).</summary>
        public static TraceResult Fire(FpsPawn shooter, Vector3 origin, Vector3 dir, GameConfig.WeaponDef w, float spreadRad, bool drawTracer)
        {
            var res = new TraceResult { point = origin + dir * w.range, normal = Vector3.up, surface = "concrete" };
            dir = ApplySpread(dir, spreadRad);
            var pos = origin;
            var vel = dir * w.tracerSpeed;
            float dt = 1f / 90f;
            float maxTime = w.range / Mathf.Max(60f, w.tracerSpeed);
            float t = 0f;
            int guard = 0;
            Vector3 prev = pos;
            while (t < maxTime && guard++ < 96)
            {
                vel += Vector3.down * w.bulletDropG * dt;
                prev = pos;
                pos += vel * dt;
                var seg = pos - prev;
                var ray = new Ray(prev, seg.normalized);
                RaycastHit hit;
                if (Physics.Raycast(ray, out hit, seg.magnitude + 0.01f, LayerMasks.HitMask))
                {
                    res.point = hit.point;
                    res.normal = hit.normal;
                    var hb = hit.collider.GetComponent<Hitbox>();
                    if (hb != null && hb.owner != null && hb.owner != shooter && hb.owner.IsAlive)
                    {
                        res.hitPawn = true;
                        res.pawn = hb.owner;
                        res.zone = hb.zone;
                        res.surface = "body";
                        if (drawTracer) FxPool.Tracer(origin, hit.point, Sag(origin, hit.point, w), tracerColor(shooter));
                    }
                    else
                    {
                        res.surface = SurfaceOf(hit.collider);
                        if (drawTracer) FxPool.Tracer(origin, hit.point, Sag(origin, hit.point, w), tracerColor(shooter));
                        var tint = res.surface == "metal" ? new Color(1f, 0.9f, 0.6f) :
                                   res.surface == "wood" ? new Color(0.7f, 0.5f, 0.3f) :
                                   res.surface == "dirt" ? new Color(0.55f, 0.45f, 0.3f) : new Color(0.8f, 0.8f, 0.82f);
                        FxPool.Impact(hit.point, hit.normal, res.surface, tint);
                    }
                    return res;
                }
                t += dt;
            }
            // sin impacto: trazadora con arco visible por la caída
            if (drawTracer) FxPool.Tracer(origin, pos, Sag(origin, pos, w), tracerColor(shooter));
            return res;
        }

        static Color tracerColor(FpsPawn p)
        {
            if (p != null && p.Team == GameConfig.Team.T) return new Color(1f, 0.82f, 0.45f, 0.9f);
            return new Color(0.75f, 0.9f, 1f, 0.9f);
        }

        static float Sag(Vector3 a, Vector3 b, GameConfig.WeaponDef w)
        {
            float d = Vector3.Distance(a, b);
            float tt = d / Mathf.Max(60f, w.tracerSpeed);
            return 0.5f * w.bulletDropG * tt * tt;
        }

        public static string SurfaceOf(Collider c)
        {
            var n = c.name.ToLowerInvariant();
            if (n.Contains("metal") || n.Contains("container") || n.Contains("barrel") || n.Contains("propane") || n.Contains("jerrycan")) return "metal";
            if (n.Contains("crate") || n.Contains("wood") || n.Contains("pallet") || n.Contains("box") || n.Contains("sandbag")) return "wood";
            if (n.Contains("sand") || n.Contains("dirt")) return "dirt";
            var ph = c.GetComponent<PhysicMaterial>();
            if (ph != null && ph.name.ToLowerInvariant().Contains("metal")) return "metal";
            return "concrete";
        }

        /// <summary>Retroceso progresivo: vertical dominante al inicio, horizontal creciente.</summary>
        public static Vector2 RecoilKick(GameConfig.WeaponDef w, int shotIndex)
        {
            float ramp = Mathf.Clamp01(shotIndex / 8f);
            float v = w.recoilV * (0.85f + 0.15f * ramp);
            float h = w.recoilH * (0.35f + 0.65f * ramp) * (Random.value < 0.5f ? -1f : 1f);
            return new Vector2(v, h);
        }
    }
}
