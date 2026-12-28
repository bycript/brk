using Alteruna.Multiplayer.Core.MethodArguments;
using Alteruna.Multiplayer.Core.PacketProcessing;
using Alteruna.Multiplayer.Unity;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Sincronización por red del avatar (posición/yaw/pitch/postura/arma/muerte) siguiendo el patrón
    /// Synchronizable del SDK Alteruna 2.2.6. El dueño escribe; los demás reciben e interpolan.
    /// Los disparos y granadas viajan como métodos remotos (autoridad del tirador).
    /// </summary>
    public class NetPlayer : Synchronizable
    {
        [HideInInspector] public FpsPawn pawn;

        Vector3 _lastPos;
        float _lastYaw, _lastPitch;
        byte _lastWeapon;
        bool _lastCrouch, _lastDead;
        bool _force;

        Vector3 _targetPos;
        float _tYaw, _tPitch;
        bool _tCrouch;
        bool _hasTarget;
        byte _tWeapon;

        public bool IsMine { get { return pawn != null && pawn.mode == FpsPawn.Mode.Local; } }

        public void Bind(FpsPawn p)
        {
            pawn = p;
            _lastPos = p.transform.position;
        }

        void LateUpdate()
        {
            if (pawn == null) return;
            if (IsMine)
            {
                if (CommitPending || DataChanged())
                {
                    Commit();
                }
                SyncUpdate();
            }
            else if (_hasTarget)
            {
                // interpolación suave del estado remoto
                var t = Time.deltaTime * 12f;
                pawn.RemoteDisablePhysics();
                pawn.transform.position = Vector3.Lerp(pawn.transform.position, _targetPos, t);
                pawn.lookYaw = _tYaw;
                pawn.lookPitch = _tPitch;
                if (pawn.crouching != _tCrouch) pawn.RemoteSetCrouch(_tCrouch);
                var flat = (_targetPos - pawn.transform.position);
                flat.y = 0f;
                pawn.RemoteSetVelocity(flat * 6f);
                if (_tWeapon != _lastWeapon)
                {
                    _lastWeapon = _tWeapon;
                    var wid = (GameConfig.WeaponId)_tWeapon;
                    if (pawn.weapons != null) pawn.weapons.EquipVisualRemote(wid);
                }
            }
        }

        bool DataChanged()
        {
            bool changed =
                Mathf.Abs(_lastPos.x - pawn.transform.position.x) + Mathf.Abs(_lastPos.y - pawn.transform.position.y) + Mathf.Abs(_lastPos.z - pawn.transform.position.z) > 0.05f ||
                Mathf.Abs(_lastYaw - pawn.lookYaw) > 0.15f ||
                Mathf.Abs(_lastPitch - pawn.lookPitch) > 0.15f ||
                _lastCrouch != pawn.crouching ||
                _lastDead != !pawn.IsAlive ||
                _lastWeapon != (byte)pawn.weapons.current;
            if (changed) Snapshot();
            return changed;
        }

        void Snapshot()
        {
            _lastPos = pawn.transform.position;
            _lastYaw = pawn.lookYaw;
            _lastPitch = pawn.lookPitch;
            _lastCrouch = pawn.crouching;
            _lastDead = !pawn.IsAlive;
            _lastWeapon = (byte)pawn.weapons.current;
        }

        public override void AssembleData(Writer writer, SerializeInfo info)
        {
            _force = info.ForceSync;
            Snapshot();
            byte flags = 0;
            if (true) flags |= 1 | 2 | 4;
            if (_lastCrouch) flags |= 8;
            if (_lastDead) flags |= 16;
            writer.Write(flags);
            writer.Write(_lastPos);
            writer.Write(_lastYaw);
            writer.Write(_lastPitch);
            writer.Write(_lastWeapon);
        }

        public override void DisassembleData(Reader reader, UnserializeInfo info)
        {
            byte flags = reader.ReadByte();
            _targetPos = reader.ReadVector3();
            _tYaw = reader.ReadFloat();
            _tPitch = reader.ReadFloat();
            _tWeapon = reader.ReadByte();
            _tCrouch = (flags & 8) != 0;
            bool dead = (flags & 16) != 0;
            _hasTarget = true;
            if (pawn != null && dead && pawn.IsAlive)
            {
                // muerte replicada de un avatar remoto (sin atacante local)
                pawn.ApplyDamage(9999f, Zone.Chest, null, GameConfig.WeaponId.None, true, true);
            }
        }

        // ------------------------------------------------------------ RPCs del tirador
        public void BroadcastFire(Vector3 origin, Vector3 dir, GameConfig.WeaponId wid, bool scoped)
        {
            BroadcastRemoteMethod(nameof(FireBulletRpc), origin, dir, (int)wid, scoped);
        }

        [SynchronizableMethod]
        void FireBulletRpc(Vector3 origin, Vector3 dir, int widInt, bool scoped)
        {
            if (pawn == null) return;
            GameConfig.WeaponDef w;
            if (!GameConfig.Weapons.TryGetValue((GameConfig.WeaponId)widInt, out w)) return;
            var res = Ballistics.Fire(pawn, origin, dir, w, 0f, true);
            if (res.hitPawn && res.pawn != null && res.pawn.IsLocal)
            {
                // la víctima aplica su propio daño (evita doble conteo)
                res.pawn.ApplyDamage(w.dmg, res.zone, pawn, w.id, false, false);
            }
        }

        public void BroadcastGrenade(GameConfig.WeaponId wid, Vector3 pos, Vector3 vel)
        {
            BroadcastRemoteMethod(nameof(GrenadeRpc), pos, vel, (int)wid);
        }

        [SynchronizableMethod]
        void GrenadeRpc(Vector3 pos, Vector3 vel, int widInt)
        {
            Grenade.Spawn((GameConfig.WeaponId)widInt, pawn, pos, vel);
        }
    }
}
