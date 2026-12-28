using Alteruna.Multiplayer.Core;
using Alteruna.Multiplayer.Unity;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Componente del prefab PlayerRoot (avatar de red). Al ser poseído construye el pawn:
    /// local (input + cámara + viewmodel) o remoto (sincronizado por NetPlayer).
    /// El modelo humano real (Soldier GLB) lo arma FpsAnimator en runtime.
    /// </summary>
    public class PlayerAvatar : MonoBehaviour
    {
        public FpsPawn pawn;
        public NetPlayer netPlayer;
        Alteruna.Multiplayer.Unity.Avatar _avatar;
        bool _initialized;

        void Awake()
        {
            netPlayer = GetComponent<NetPlayer>();
            _avatar = GetComponent<Alteruna.Multiplayer.Unity.Avatar>();
            if (netPlayer == null) netPlayer = gameObject.AddComponent<NetPlayer>();
        }

        void OnEnable()
        {
            if (_avatar != null)
            {
                _avatar.OnPossessed.AddListener(OnPossessed);
                _avatar.OnUnpossessed.AddListener(OnUnpossessed);
                if (_avatar.IsPossessed) OnPossessed(_avatar.Possessor);
            }
        }

        void OnDisable()
        {
            if (_avatar != null)
            {
                _avatar.OnPossessed.RemoveListener(OnPossessed);
                _avatar.OnUnpossessed.RemoveListener(OnUnpossessed);
            }
        }

        void OnPossessed(User user)
        {
            if (_initialized || pawn != null) return;
            bool isMe = _avatar.IsMe;
            string name = user != null && !string.IsNullOrEmpty(user.Name) ? user.Name : "Player";
            int idx = user != null ? user.Index : 0;
            TeamFor(idx, out GameConfig.Team team, out string op);
            var cc = GetComponent<CharacterController>();
            if (cc == null) cc = gameObject.AddComponent<CharacterController>();
            pawn = gameObject.AddComponent<FpsPawn>();
            pawn.Setup(isMe ? FpsPawn.Mode.Local : FpsPawn.Mode.Remote, team, op, name, idx);
            pawn.transform.position = transform.position;
            pawn.Frozen = true; // congelado hasta el inicio de la partida online
            netPlayer.Bind(pawn);
            // loadout por defecto para la visual 3P
            pawn.weapons.GiveLoadout(team, team == GameConfig.Team.T ? GameConfig.WeaponId.AK47 : GameConfig.WeaponId.M4,
                team == GameConfig.Team.T ? GameConfig.WeaponId.Glock : GameConfig.WeaponId.USP, false);
            pawn.weapons.Equip(1, true);
            _initialized = true;

            if (isMe) GameApp.Instance?.BindLocalPlayer(pawn);
            else
            {
                var cc2 = pawn.GetComponent<CharacterController>();
                if (cc2 != null) cc2.enabled = false;
            }
        }

        void OnUnpossessed()
        {
            // desconexión del dueño: el SDK destruye el avatar
        }

        public static void TeamFor(int userIndex, out GameConfig.Team team, out string op)
        {
            // roster determinista: CT par, T impar
            team = (userIndex % 2 == 0) ? GameConfig.Team.CT : GameConfig.Team.T;
            string teamPrefix = team == GameConfig.Team.CT ? "ct_" : "t_";
            int variant = (userIndex / 2) % 3;
            op = teamPrefix + (variant == 0 ? "urban" : variant == 1 ? "desert" : "black");
        }
    }
}
