using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Peón FPS unificado (jugador local, remoto y bots). Movimiento táctico con aceleración/fricción,
    /// agachado por MANTENER Ctrl (hold-to-crouch con chequeo de techo), salto con air-control,
    /// pasos por superficie, salud/armadura, daño por zonas, muerte y respawn.
    /// </summary>
    [RequireComponent(typeof(CharacterController))]
    public class FpsPawn : MonoBehaviour
    {
        public enum Mode { Local, Remote, Bot }
        public Mode mode = Mode.Local;

        public string displayName = "Player";
        public int userIndex = 0;
        public GameConfig.Team team = GameConfig.Team.CT;
        public string opId = "ct_urban";
        public int kills, deaths, score;
        public bool IsAlive { get; private set; }

        public float health = 100f;
        public float armor = 100f;
        public bool crouching { get; private set; }
        public bool walking { get; private set; }
        public bool onGround { get; private set; }
        public Vector3 velocity { get; private set; }
        public float lookYaw, lookPitch;

        [HideInInspector] public FpsWeapons weapons;
        [HideInInspector] public FpsAnimator animator;
        [HideInInspector] public BotBrain bot;

        // intenciones (input local, red o bot)
        public Vector2 moveIntent;
        public bool wantJump, wantCrouch, wantWalk, wantFire1, wantFire2, wantReload, wantLoot, wantPlant;

        CharacterController _cc;
        const float StandH = 1.8f, CrouchH = 1.15f;
        const float SpeedRun = 6.1f, SpeedWalk = 2.7f, SpeedCrouch = 1.85f;
        const float JumpVel = 5.1f, Gravity = 17.5f, GroundAccel = 11f, AirAccel = 2.2f, Friction = 9.5f;
        float _footAccum;
        float _blindUntil;
        float _smokeCheck;
        bool _inSmoke;

        public float respawnAt = 3f;
        public bool IsRespawnBlocked = false;
        public bool Frozen = false;

        public bool IsLocal { get { return mode == Mode.Local; } }
        public GameConfig.Team Team { get { return team; } }
        public bool IsBlind { get { return Time.time < _blindUntil; } }
        public bool InSmoke { get { return _inSmoke; } }

        void Awake()
        {
            _cc = GetComponent<CharacterController>();
            _cc.height = StandH;
            _cc.radius = 0.3f;
            _cc.center = new Vector3(0f, StandH * 0.5f, 0f);
            _cc.slopeLimit = 50f;
            _cc.stepOffset = 0.4f;
            _cc.skinWidth = 0.02f;
            gameObject.layer = LayerMask.NameToLayer("Player");
            IsAlive = true;
        }

        public void Setup(Mode m, GameConfig.Team t, string op, string name, int idx)
        {
            mode = m;
            team = t;
            opId = op;
            displayName = name;
            userIndex = idx;
            gameObject.name = "Pawn_" + name;
            if (weapons == null) weapons = gameObject.AddComponent<FpsWeapons>();
            weapons.pawn = this;
            if (animator == null) animator = gameObject.AddComponent<FpsAnimator>();
            animator.pawn = this;
            animator.Build(op);
            FxPool.BlobShadow(transform, 0.9f);
            MatchManager.Register(this);
        }

        void OnDestroy() { MatchManager.Unregister(this); }

        // ------------------------------------------------------------------ INPUT
        public void ReadLocalInput()
        {
            moveIntent.x = (SettingsManager.Pressing(SettingsManager.Action.Right) ? 1f : 0f) - (SettingsManager.Pressing(SettingsManager.Action.Left) ? 1f : 0f);
            moveIntent.y = (SettingsManager.Pressing(SettingsManager.Action.Forward) ? 1f : 0f) - (SettingsManager.Pressing(SettingsManager.Action.Back) ? 1f : 0f);
            wantJump = SettingsManager.Down(SettingsManager.Action.Jump);
            wantCrouch = SettingsManager.Pressing(SettingsManager.Action.Crouch); // HOLD, no toggle
            wantWalk = SettingsManager.Pressing(SettingsManager.Action.Walk);
            wantReload = SettingsManager.Down(SettingsManager.Action.Reload);
            wantLoot = SettingsManager.Pressing(SettingsManager.Action.Loot);
            wantFire1 = SettingsManager.Pressing(SettingsManager.Action.Fire1);
            wantFire2 = SettingsManager.Pressing(SettingsManager.Action.Fire2);
            weapons.TickHotkeys();
        }

        public void ClearIntent()
        {
            moveIntent = Vector2.zero;
            wantJump = wantCrouch = wantWalk = wantFire1 = wantFire2 = wantReload = false;
        }

        // ------------------------------------------------------------------ MOVIMIENTO
        void Update()
        {
            if (Frozen) { velocity = Vector3.zero; return; }
            if (!IsAlive) { velocity = Vector3.zero; return; }
            if (mode == Mode.Remote) { PostureFollow(); return; }
            StepMovement();
            if (mode == Mode.Local)
            {
                CheckSmoke();
                if (weapons != null) weapons.LocalTick();
            }
            else if (mode == Mode.Bot && bot != null) { bot.Tick(); if (weapons != null) weapons.BotTick(); }
        }

        void StepMovement()
        {
            var wish = (transform.right * moveIntent.x + transform.forward * moveIntent.y);
            wish.y = 0f;
            if (wish.sqrMagnitude > 1f) wish.Normalize();

            // agachado: mantener Ctrl; al soltar chequear techo antes de pararse
            if (wantCrouch && !crouching) SetCrouch(true);
            else if (!wantCrouch && crouching && CanStand()) SetCrouch(false);

            float target = crouching ? SpeedCrouch : (wantWalk ? SpeedWalk : SpeedRun);
            if (weapons != null && weapons.IsScoped) target *= 0.45f; // con mira telescópica casi quieto

            var flat = new Vector3(velocity.x, 0f, velocity.z);
            if (onGround)
            {
                if (wish.sqrMagnitude > 0.001f)
                {
                    var accel = wish * (GroundAccel * target / SpeedRun);
                    flat += accel * Time.deltaTime;
                    var maxV = target * wish.normalized;
                    if (Vector3.Dot(flat, maxV) > target) flat = maxV * target;
                }
                else
                {
                    flat = Vector3.MoveTowards(flat, Vector3.zero, Friction * target * Time.deltaTime * 0.55f);
                }
                if (wantJump)
                {
                    flat += Vector3.up * JumpVel;
                    wantJump = false;
                }
                flat.y = Mathf.Max(flat.y - Gravity * Time.deltaTime, -30f);
            }
            else
            {
                // air-control: aceleración limitada en la dirección deseada
                if (wish.sqrMagnitude > 0.001f)
                {
                    var add = wish * AirAccel * Time.deltaTime;
                    var projected = flat + add;
                    if (projected.magnitude < SpeedRun) flat = projected;
                    else flat += new Vector3(add.x, 0, add.z).normalized * 0.3f;
                }
                flat.y -= Gravity * Time.deltaTime;
            }
            velocity = flat;
            var flags = _cc.Move(velocity * Time.deltaTime);
            onGround = (flags & CollisionFlags.Below) != 0;
            if (onGround && velocity.y < 0f) velocity = new Vector3(velocity.x, 0f, velocity.z);

            Footsteps();
        }

        void SetCrouch(bool c)
        {
            crouching = c;
            float h = c ? CrouchH : StandH;
            _cc.height = h;
            _cc.center = new Vector3(0f, h * 0.5f, 0f);
            var p = transform.position;
            if (!c) { /* CheckCapsule ya garantizó el espacio */ }
        }

        public bool CanStand()
        {
            var c = _cc.center;
            var p1 = transform.position + c + Vector3.up * (CrouchH * 0.5f - _cc.radius);
            var p2 = transform.position + c + Vector3.up * (StandH * 0.5f - _cc.radius);
            return !Physics.CheckCapsule(p1, p2, _cc.radius * 0.92f, LayerMasks.GeometryMask);
        }

        void PostureFollow()
        {
            // los pawns remotos son movidos por NetPlayer; aquí solo se corrige la postura
            if (crouching != _remoteCrouch)
            {
                crouching = _remoteCrouch;
                _cc.height = crouching ? CrouchH : StandH;
                _cc.center = new Vector3(0f, _cc.height * 0.5f, 0f);
            }
        }
        bool _remoteCrouch;
        public void RemoteSetCrouch(bool c) { _remoteCrouch = c; }

        public void RemoteSetVelocity(Vector3 v) { velocity = v; }

        /// <summary>Los pawns remotos se mueven por interpolación (sin física local).</summary>
        public void RemoteDisablePhysics()
        {
            if (_cc != null && _cc.enabled) _cc.enabled = false;
        }

        // ------------------------------------------------------------------ PASOS
        void Footsteps()
        {
            var flat = new Vector3(velocity.x, 0f, velocity.z);
            float spd = flat.magnitude;
            if (spd < 0.6f || !onGround) { _footAccum = 1.2f; return; }
            _footAccum += spd * Time.deltaTime;
            float stride = crouching ? 1.7f : (wantWalk ? 1.35f : 2.2f);
            if (_footAccum >= stride)
            {
                _footAccum = 0f;
                string surf = GroundSurface();
                if (mode == Mode.Local)
                {
                    // pasos locales: silenciosos si camina agachado/lento (ventaja táctica)
                    float vol = crouching ? 0.10f : (wantWalk ? 0.22f : 0.55f);
                    if (vol > 0.01f) AudioManager.Play2d(AudioManager.FootstepName(surf, crouching), vol, 0.12f);
                    // los cercanos escuchan igualmente si corres
                    if (!crouching && !wantWalk) AudioManager.PlayAt(AudioManager.FootstepName(surf, crouching), transform.position, 0.5f, 0.1f, 18f);
                }
                else
                {
                    float vol = crouching ? 0.22f : 0.75f;
                    AudioManager.PlayAt(AudioManager.FootstepName(surf, crouching), transform.position, vol, 0.1f, 20f);
                }
            }
        }

        string GroundSurface()
        {
            var hit = new RaycastHit();
            if (Physics.Raycast(transform.position + Vector3.up * 0.2f, Vector3.down, out hit, 1.2f, LayerMasks.GeometryMask))
                return Ballistics.SurfaceOf(hit.collider);
            return "concrete";
        }

        // ------------------------------------------------------------------ OJO / MIRA
        public Vector3 EyePos()
        {
            return transform.position + Vector3.up * (crouching ? CrouchH * 0.86f : StandH * 0.9f);
        }

        public Vector3 AimDir()
        {
            return Quaternion.Euler(lookPitch, lookYaw, 0f) * Vector3.forward;
        }

        // ------------------------------------------------------------------ DAÑO
        public void ApplyDamage(float raw, Zone zone, FpsPawn attacker, GameConfig.WeaponId wid, bool explosive = false, bool byGrenade = false)
        {
            if (!IsAlive || MatchManager.Instance == null || MatchManager.Instance.State == MatchManager.Phase.RoundEnd) return;
            float dmg = raw * Hitbox.Mult(zone);
            // reducción por chaleco (no aplica a piernas)
            if (zone != Zone.Legs && armor > 0f)
            {
                float absorbed = Mathf.Min(armor, dmg * 0.5f);
                armor -= absorbed;
                dmg -= absorbed;
            }
            if (zone == Zone.Head && armor <= 0f) dmg *= 1.15f; // sin casco
            health -= dmg;
            FxPool.Blood(EyePos() + Vector3.down * 0.25f);

            if (IsLocal)
            {
                if (UiHud.Instance != null) UiHud.Instance.DamageFlash();
                AudioManager.Play2d("hitmarker", 0.5f, 0.1f);
            }
            if (attacker != null && attacker.IsLocal && !byGrenade)
            {
                if (UiHud.Instance != null) UiHud.Instance.Hitmarker(zone == Zone.Head);
            }

            if (health <= 0f)
            {
                health = 0f;
                Die(attacker, wid, zone == Zone.Head);
            }
        }

        public void Die(FpsPawn killer, GameConfig.WeaponId wid, bool headshot)
        {
            if (!IsAlive) return;
            IsAlive = false;
            deaths++;
            if (killer != null && killer != this)
            {
                killer.kills++;
                killer.score += headshot ? 4 : 2;
                if (killer.team != team) MatchManager.Instance?.AddTeamKill(killer.team);
                else killer.kills--; // friendly fire resta
            }
            MatchManager.Instance?.OnKill(killer, this, wid, headshot);
            LootSystem.DropFrom(this);
            AudioManager.PlayAt("body_fall", transform.position, 0.9f, 0.08f, 40f);
            respawnAt = GameConfig.RespawnTime;
            IsRespawnBlocked = MatchManager.Instance != null && MatchManager.Instance.mode == GameConfig.GameMode.Defuse;
            if (animator != null) animator.PlayDeath();
            _cc.enabled = false;
            foreach (var hb in GetComponentsInChildren<Hitbox>()) hb.gameObject.SetActive(false);
            if (mode == Mode.Local && UiHud.Instance != null) UiHud.Instance.OnLocalDeath();
            if (weapons != null) weapons.OnOwnerDeath();
        }

        public void Respawn(Vector3 pos, GameConfig.Team t, string op)
        {
            IsAlive = true;
            health = 100f;
            armor = 100f;
            team = t;
            opId = op;
            transform.position = pos;
            velocity = Vector3.zero;
            _cc.enabled = true;
            _cc.height = StandH;
            _cc.center = new Vector3(0f, StandH * 0.5f, 0f);
            crouching = false;
            foreach (var hb in GetComponentsInChildren<Hitbox>()) hb.gameObject.SetActive(true);
            if (animator != null) animator.PlayRespawn();
            if (weapons != null) weapons.OnOwnerRespawn();
        }

        // ------------------------------------------------------------------ FLASH / HUMO
        public void Blind(float seconds)
        {
            _blindUntil = Mathf.Max(_blindUntil, Time.time + seconds);
            if (IsLocal)
            {
                if (UiHud.Instance != null) UiHud.Instance.Flash(seconds);
                AudioManager.Play2d("flash_tinnitus", 0.8f, 0f);
            }
            if (bot != null) bot.NotifyBlinded(seconds);
        }

        void CheckSmoke()
        {
            _smokeCheck -= Time.deltaTime;
            if (_smokeCheck > 0f) return;
            _smokeCheck = 0.25f;
            _inSmoke = Physics.CheckSphere(EyePos(), 0.8f, 1 << LayerMasks.Smoke);
            if (UiHud.Instance != null) UiHud.Instance.SetSmokeOverlay(_inSmoke);
        }
    }
}
