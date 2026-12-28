using System.Collections.Generic;
using UnityEngine;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>
    /// IA de bots: patrulla por waypoints, avanza al objetivo, combate con errores por dificultad,
    /// se agacha, recarga, tira granadas, planta/desactiva C4 y evita el humo.
    /// </summary>
    public class BotBrain : MonoBehaviour
    {
        public FpsPawn pawn;
        public Difficulty difficulty = Difficulty.Medium;

        enum BotState { Patrol, Advance, Engage, Plant, Defuse, Hold }
        BotState _state = BotState.Patrol;
        List<Vector3> _path = new List<Vector3>();
        int _pathIdx;
        float _repathAt;
        float _reactionLeft;
        FpsPawn _target;
        float _blindLeft;
        float _nextGrenadeAt;
        float _strafeDir = 1f;
        float _strafeSwap;
        Vector3 _lastKnownPos;
        float _holdUntil;

        // perfil por dificultad
        float Reaction { get { return difficulty == Difficulty.Easy ? 0.85f : difficulty == Difficulty.Medium ? 0.42f : 0.18f; } }
        float AimErr { get { return difficulty == Difficulty.Easy ? 6.5f : difficulty == Difficulty.Medium ? 3.0f : 1.1f; } }
        float BurstMin { get { return difficulty == Difficulty.Easy ? 3 : 5; } }
        float ViewDist { get { return difficulty == Difficulty.Easy ? 40f : 65f; } }

        public bool WantsShoot { get; private set; }

        public void Init(FpsPawn p, Difficulty d)
        {
            pawn = p;
            difficulty = d;
            _nextGrenadeAt = Time.time + Random.Range(18f, 45f);
        }

        public void NotifyBlinded(float s) { _blindLeft = Mathf.Max(_blindLeft, s); }

        void Start()
        {
            PickPatrolTarget();
        }

        void PickPatrolTarget()
        {
            var nodes = BotNav.Map != null ? BotNav.Map.waypoints : null;
            if (nodes == null || nodes.Length == 0) return;
            int i = Random.Range(0, nodes.Length);
            _path = BotNav.Path(pawn.transform.position, nodes[i]);
            _pathIdx = 0;
        }

        public void Tick()
        {
            if (pawn == null || !pawn.IsAlive || MatchManager.Instance == null) return;
            if (!MatchManager.Instance.CanAct(pawn)) { pawn.ClearIntent(); WantsShoot = false; return; }
            if (_blindLeft > 0f)
            {
                _blindLeft -= Time.deltaTime;
                pawn.ClearIntent();
                WantsShoot = false;
                return;
            }

            AcquireTarget();
            Think();
            FollowPath();
            SimulateWeapon();
        }

        void AcquireTarget()
        {
            FpsPawn best = null;
            float bd = float.MaxValue;
            var eye = pawn.EyePos();
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null || !p.IsAlive || p.team == pawn.team) continue;
                var d = p.EyePos() - eye;
                float dist = d.magnitude;
                if (dist > ViewDist) continue;
                if (Vector3.Dot(d.normalized, pawn.AimDir()) < 0.05f && dist > 6f) continue;
                if (!BotNav.CanSee(eye, p.EyePos())) continue;
                if (dist < bd) { bd = dist; best = p; }
            }
            if (best != null && _target != best)
            {
                _target = best;
                _reactionLeft = Reaction * Random.Range(0.8f, 1.3f);
            }
            if (best == null && _target != null)
            {
                // perdió de vista: avanzar a última posición conocida
                _lastKnownPos = _target.transform.position;
                if (_state == BotState.Engage) Goto(_lastKnownPos);
            }
            _target = best;
        }

        void Think()
        {
            var mm = MatchManager.Instance;
            if (_reactionLeft > 0f) _reactionLeft -= Time.deltaTime;

            // bomba: T con C4 planta; CT defusa
            if (pawn.team == Team.T && mm.HasC4(pawn) && mm.CanPlant(pawn))
            {
                _state = BotState.Plant;
                pawn.ClearIntent();
                WantsShoot = false;
                mm.FeedPlant(pawn, Time.deltaTime);
                return;
            }
            if (pawn.team == Team.CT && mm.BombPlanted && mm.PlantedBomb != null &&
                Vector3.Distance(pawn.transform.position, mm.PlantedBomb.transform.position) < 1.8f)
            {
                _state = BotState.Defuse;
                pawn.ClearIntent();
                WantsShoot = false;
                mm.FeedDefuse(pawn, Time.deltaTime);
                return;
            }

            if (_target != null && _reactionLeft <= 0f)
            {
                _state = BotState.Engage;
                _lastKnownPos = _target.transform.position;
                Engage();
                return;
            }

            // sin objetivo: avanzar hacia objetivo táctico (bombsite para T con bomba, patrulla resto)
            if (_state != BotState.Advance && _state != BotState.Patrol && Time.time > _holdUntil) { _state = BotState.Patrol; PickPatrolTarget(); }
            if (_state == BotState.Patrol && (_path.Count == 0 || _pathIdx >= _path.Count))
            {
                var goal = TacticalGoal();
                _path = BotNav.Path(pawn.transform.position, goal);
                _pathIdx = 0;
                _state = BotState.Advance;
            }
            if (_state == BotState.Advance && (_path.Count == 0 || _pathIdx >= _path.Count))
            {
                _holdUntil = Time.time + Random.Range(2.5f, 5f);
                _state = BotState.Hold;
                PickPatrolTarget();
            }
        }

        Vector3 TacticalGoal()
        {
            var mm = MatchManager.Instance;
            if (mm == null) return pawn.transform.position + pawn.transform.forward * 6f;
            if (pawn.team == Team.T && mm.HasC4(pawn)) return mm.RandomSitePoint();
            if (pawn.team == Team.T && !mm.BombPlanted) return mm.RandomSitePoint();
            if (pawn.team == Team.CT && mm.BombPlanted && mm.PlantedBomb != null) return mm.PlantedBomb.transform.position;
            // CT: defender/rotar entre sitios
            return mm.RandomSitePoint();
        }

        void Engage()
        {
            var t = _target;
            if (t == null) { WantsShoot = false; return; }
            var to = t.transform.position + Vector3.up * 1.3f - pawn.EyePos();
            float dist = to.magnitude;

            // apuntar con error por dificultad
            var aim = to.normalized;
            float err = AimErr * Mathf.Deg2Rad * Random.Range(0.4f, 1.2f);
            var aimErr = Quaternion.AngleAxis(Random.Range(-err, err) * Mathf.Rad2Deg, Vector3.up) * Quaternion.AngleAxis(Random.Range(-err, err) * Mathf.Rad2Deg, Vector3.right);
            var aim2 = aimErr * aim;
            var targetYaw = Mathf.Atan2(aim2.x, aim2.z) * Mathf.Rad2Deg;
            var pitch = Mathf.Asin(Mathf.Clamp(aim.y, -1f, 1f)) * Mathf.Rad2Deg;
            pawn.lookYaw = Mathf.LerpAngle(pawn.lookYaw, targetYaw, Time.deltaTime * 9f);
            pawn.lookPitch = Mathf.Lerp(pawn.lookPitch, pitch, Time.deltaTime * 9f);

            // movimiento de combate: strafe + mantener distancia + agacharse a veces
            _strafeSwap -= Time.deltaTime;
            if (_strafeSwap <= 0f) { _strafeSwap = Random.Range(0.7f, 1.6f); _strafeDir = Random.value < 0.5f ? -1f : 1f; }
            bool crouchFight = dist > 12f && Random.value < 0.5f;
            pawn.wantCrouch = crouchFight;
            pawn.wantWalk = false;
            pawn.moveIntent = new Vector2(_strafeDir * 0.8f, dist > 8f ? 0.7f : dist < 4f ? -0.6f : 0f);
            if (pawn.moveIntent.sqrMagnitude > 1f) pawn.moveIntent = pawn.moveIntent.normalized;
            pawn.wantJump = false;
            WantsShoot = dist < 60f && BotNav.CanSee(pawn.EyePos(), t.EyePos());
        }

        void FollowPath()
        {
            if (_state == BotState.Engage || _state == BotState.Plant || _state == BotState.Defuse) return;
            if (_path == null || _pathIdx >= _path.Count) { pawn.moveIntent = Vector2.zero; return; }
            var wp = _path[_pathIdx];
            var to = wp - pawn.transform.position;
            to.y = 0f;
            if (to.magnitude < 1.0f) { _pathIdx++; return; }
            var dir = to.normalized;
            float targetYaw = Mathf.Atan2(dir.x, dir.z) * Mathf.Rad2Deg;
            pawn.lookYaw = Mathf.LerpAngle(pawn.lookYaw, targetYaw, Time.deltaTime * 8f);
            pawn.lookPitch = Mathf.Lerp(pawn.lookPitch, 0f, Time.deltaTime * 6f);
            pawn.moveIntent = Vector2.up;
            pawn.wantCrouch = false;
            pawn.wantWalk = Random.value < 0.25f; // a veces camina sigiloso
            pawn.wantJump = false;
        }

        void SimulateWeapon()
        {
            var w = pawn.weapons;
            if (w == null) return;
            var def = w.CurrentDef();
            if (def == null) return;
            if (_state == BotState.Engage && WantsShoot)
            {
                var slot = w.GetSlot(w.CurrentSlotIndex());
                if (def.wclass != WeaponClass.Knife && slot != null && slot.mag <= 0 && slot.reserve > 0)
                {
                    w.TryReload();
                    return;
                }
                if (def.wclass == WeaponClass.Grenade && Time.time < _nextGrenadeAt)
                {
                    WantsShoot = false;
                    return;
                }
            }
            else WantsShoot = false;
        }

        void Goto(Vector3 target)
        {
            _path = BotNav.Path(pawn.transform.position, target);
            _pathIdx = 0;
            _state = BotState.Advance;
        }
    }
}
