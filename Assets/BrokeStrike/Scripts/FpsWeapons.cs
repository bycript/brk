using UnityEngine;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>
    /// Sistema de armas: slots 1-7 (primaria, secundaria, cuchillo, granadas HE/Flash/Smoke, C4),
    /// draw/fire/reload con audio sincronizado, retroceso progresivo, cuchillo LMB/RMB,
    /// granadas equipar-antes-de-lanzar (larga/corta), C4 plantar, mira telescópica SOLO con click
    /// derecho y SIEMPRE reseteada al equipar/disparar/recargar/cambiar/morir.
    /// </summary>
    public class FpsWeapons : MonoBehaviour
    {
        public FpsPawn pawn;

        public class Slot
        {
            public WeaponId id = WeaponId.None;
            public int mag, reserve;
            public bool has;
        }

        public Slot[] slots = new Slot[8];
        public WeaponId current = WeaponId.None;

        public enum State { Idle, Draw, Reload, GrenadeAim, Planting }
        public State state = State.Idle;
        float _stateT;
        float _nextFireAt;
        int _shotIdx;
        float _bloom;
        float _reloadingPlayed1, _reloadingPlayed2, _reloadingPlayed3;

        public bool IsScoped { get; private set; }
        int _scopeStage;
        public bool HasSniper { get { return current == WeaponId.AWP; } }

        [HideInInspector] public WeaponView view;   // viewmodel 1P (solo local)

        public GameConfig.WeaponDef CurrentDef()
        {
            GameConfig.WeaponDef w;
            if (current == WeaponId.None || !GameConfig.Weapons.TryGetValue(current, out w)) return null;
            return w;
        }

        public WeaponClass CurrentWeaponClass()
        {
            var d = CurrentDef();
            return d != null ? d.wclass : WeaponClass.Knife;
        }

        // ---------------------------------------------------------------- carga inicial
        public void GiveLoadout(GameConfig.Team team, WeaponId primary, WeaponId secondary, bool carryC4)
        {
            slots = new Slot[8];
            for (int i = 0; i < 8; i++) slots[i] = new Slot();
            SetSlot(1, primary);
            SetSlot(2, secondary);
            SetSlot(3, WeaponId.Knife);
            SetSlot(4, WeaponId.HE);
            SetSlot(5, WeaponId.Flash);
            SetSlot(6, WeaponId.Smoke);
            if (carryC4 && team == GameConfig.Team.T) SetSlot(7, WeaponId.C4);
            Equip(3, true); // arranca con el cuchillo
        }

        void SetSlot(int idx, WeaponId id)
        {
            if (id == WeaponId.None) { slots[idx].has = false; slots[idx].id = WeaponId.None; return; }
            GameConfig.WeaponDef w;
            if (!GameConfig.Weapons.TryGetValue(id, out w)) return;
            slots[idx].id = id;
            slots[idx].has = true;
            slots[idx].mag = w.mag;
            slots[idx].reserve = w.reserve;
        }

        /// <summary>Fijar/quitar un slot desde el exterior (C4, loot).</summary>
        public void SetSlotPublic(int idx, WeaponId id) { SetSlot(idx, id); }

        /// <summary>Cambio de arma visual para pawns remotos (solo 3P).</summary>
        public void EquipVisualRemote(WeaponId id)
        {
            if (current == id) return;
            current = id;
            GameConfig.WeaponDef d;
            GameConfig.Weapons.TryGetValue(id, out d);
            if (pawn != null && pawn.animator != null) pawn.animator.AttachWeapon3P(d);
        }

        // ---------------------------------------------------------------- hotkeys / tick
        public void TickHotkeys()
        {
            if (SettingsManager.Down(SettingsManager.Action.Slot1)) Equip(1);
            if (SettingsManager.Down(SettingsManager.Action.Slot2)) Equip(2);
            if (SettingsManager.Down(SettingsManager.Action.Slot3)) Equip(3);
            if (SettingsManager.Down(SettingsManager.Action.Slot4)) Equip(4);
            if (SettingsManager.Down(SettingsManager.Action.Slot5)) Equip(5);
            if (SettingsManager.Down(SettingsManager.Action.Slot6)) Equip(6);
            if (SettingsManager.Down(SettingsManager.Action.Slot7)) Equip(7);
            if (SettingsManager.Down(SettingsManager.Action.Reload)) TryReload();
        }

        public void LocalTick()
        {
            if (pawn == null || !pawn.IsAlive || MatchManager.Instance == null) return;
            if (!MatchManager.Instance.CanAct(pawn)) return;

            // Mira telescópica: SOLO click derecho. Se resetea al disparar/recargar/cambiar/morir.
            var def = CurrentDef();
            if (def != null && def.scoped && state == State.Idle && SettingsManager.Down(SettingsManager.Action.Fire2))
            {
                IsScoped = !IsScoped;
                _scopeStage = IsScoped ? 1 : 0;
                ApplyScopeState();
                AudioManager.Play2d("ui_click", 0.35f, 0f);
            }

            switch (state)
            {
                case State.Idle:
                    HandleFire(def);
                    break;
                case State.Draw:
                    _stateT -= Time.deltaTime;
                    if (_stateT <= 0f) state = State.Idle;
                    break;
                case State.Reload:
                    _stateT += Time.deltaTime;
                    ReloadSounds(def, _stateT);
                    if (_stateT >= def.reloadTime) FinishReload(def);
                    break;
                case State.GrenadeAim:
                    // lanzar al soltar el botón
                    if (!Input.GetKey(SettingsManager.Get(SettingsManager.Action.Fire1)) && _grenadeLong)
                        ThrowGrenade(def, true);
                    else if (!Input.GetKey(SettingsManager.Get(SettingsManager.Action.Fire2)) && !_grenadeLong)
                        ThrowGrenade(def, false);
                    break;
            }

            // plantar C4: mantener Fire1 dentro del bombsite con el C4 equipado
            if (def != null && def.wclass == WeaponClass.C4 && pawn.wantFire1 && MatchManager.Instance.CanPlant(pawn))
                MatchManager.Instance.FeedPlant(pawn, Time.deltaTime);

            // desactivar C4: mantener E cerca de la bomba
            if (pawn.team == GameConfig.Team.CT && pawn.wantLoot)
                MatchManager.Instance.FeedDefuse(pawn, Time.deltaTime);
        }

        public void BotTick()
        {
            if (pawn == null || !pawn.IsAlive || MatchManager.Instance == null) return;
            var def = CurrentDef();
            if (state == State.Reload)
            {
                _stateT += Time.deltaTime;
                if (_stateT >= def.reloadTime) FinishReload(def);
                return;
            }
            if (state == State.Draw)
            {
                _stateT -= Time.deltaTime;
                if (_stateT <= 0f) state = State.Idle;
                return;
            }
            if (state != State.Idle) return;
            if (pawn.bot == null) return;
            var brain = pawn.bot;
            if (!brain.WantsShoot) return;
            if (Time.time < _nextFireAt) return;

            var slot = slots[CurrentSlotIndex()];
            if (def != null && def.wclass == WeaponClass.Grenade)
            {
                ThrowGrenade(def, Random.value < 0.6f);
                return;
            }
            if (slot.mag <= 0)
            {
                TryReload();
                return;
            }
            Fire(def, slot, false);
        }

        public int CurrentSlotIndex()
        {
            for (int i = 1; i < slots.Length; i++) if (slots[i].has && slots[i].id == current) return i;
            return 3;
        }

        public float CurrentBloom { get { return _bloom; } }

        // ---------------------------------------------------------------- equipar
        public void Equip(int slotIdx, bool instant = false)
        {
            if (slots == null || slotIdx < 1 || slotIdx >= slots.Length) return;
            var s = slots[slotIdx];
            if (!s.has || s.id == current) return;
            var def = CurrentDef();

            // FIX sniper: al cambiar/equipar SIEMPRE sin mira y con overlay oculto + FOV normal
            ForceUnscope();

            current = s.id;
            state = instant ? State.Idle : State.Draw;
            _stateT = instant ? 0f : 0.42f;
            _bloom = 0f;
            _shotIdx = 0;
            AudioManager.Play2d("weapon_draw", 0.5f, 0.08f);
            if (pawn.animator != null) pawn.animator.AttachWeapon3P(def);
            if (view != null) view.Equip(def, s.mag);
        }

        public void ForceUnscope()
        {
            IsScoped = false;
            _scopeStage = 0;
            ApplyScopeState();
        }

        void ApplyScopeState()
        {
            var def = CurrentDef();
            if (pawn.IsLocal)
            {
                var cam = GameApp.Instance != null ? GameApp.Instance.LocalCamera : null;
                float fov = def != null && def.scoped ? def.scopeFov : BaseFovFallback;
                if (cam != null) cam.SetScoped(IsScoped && def != null && def.scoped, fov, _scopeStage >= 2);
                if (UiHud.Instance != null) UiHud.Instance.SetScopeOverlay(IsScoped && def != null && def.scoped);
            }
            if (view != null) view.SetScopedVisible(!IsScoped);
        }

        const float BaseFovFallback = 75f;

        // ---------------------------------------------------------------- disparo
        void HandleFire(GameConfig.WeaponDef def)
        {
            if (def == null) return;
            var slot = slots[CurrentSlotIndex()];
            if (def.wclass == WeaponClass.Knife)
            {
                if (SettingsManager.Down(SettingsManager.Action.Fire1)) KnifeAttack(false);
                else if (SettingsManager.Down(SettingsManager.Action.Fire2)) KnifeAttack(true);
                return;
            }
            if (def.wclass == WeaponClass.Grenade)
            {
                if (SettingsManager.Down(SettingsManager.Action.Fire1)) BeginGrenade(def, true);
                else if (SettingsManager.Down(SettingsManager.Action.Fire2)) BeginGrenade(def, false);
                return;
            }
            if (def.wclass == WeaponClass.C4) return; // el plant se maneja en LocalTick

            bool auto = def.wclass == WeaponClass.Primary;
            bool fireNow = auto ? SettingsManager.Pressing(SettingsManager.Action.Fire1) : SettingsManager.Down(SettingsManager.Action.Fire1);
            if (!fireNow || Time.time < _nextFireAt) return;
            if (slot.mag <= 0)
            {
                if (SettingsManager.Down(SettingsManager.Action.Fire1))
                {
                    AudioManager.Play2d(def.drySnd, 0.6f, 0.05f);
                    TryReload();
                }
                return;
            }
            Fire(def, slot, true);
        }

        void Fire(GameConfig.WeaponDef def, Slot slot, bool local)
        {
            slot.mag--;
            _nextFireAt = Time.time + 60f / Mathf.Max(1f, def.rpm);
            var origin = pawn.EyePos();
            var dir = pawn.AimDir();

            // fogonazo, casquillo y audio del tirador
            if (pawn.IsLocal)
            {
                FxPool.Muzzle(origin + dir * 0.35f + pawn.transform.right * 0.12f - Vector3.up * 0.08f, Quaternion.LookRotation(dir), 0.22f);
                FxPool.Casing(origin + pawn.transform.right * 0.2f, pawn.transform.right * 1.4f + Vector3.up * 1.8f);
                AudioManager.Play2d(def.fireSnd, 1f, 0.06f);
                if (IsScoped) { ForceUnscope(); } // FIX: reset al disparar
            }
            else
            {
                AudioManager.PlayAt(def.fireSnd, origin, 0.9f, 0.06f);
                FxPool.Muzzle(origin + dir * 0.4f, Quaternion.LookRotation(dir), 0.2f);
            }

            float spread = Mathf.Clamp(def.baseSpread + _bloom, 0.0005f, def.bloomMax);
            if (IsScoped) spread = def.baseSpread;
            var finalDir = Ballistics.ApplySpread(dir, spread);

            if (pawn.mode == FpsPawn.Mode.Local && MatchManager.Instance != null && MatchManager.Instance.IsOnline)
            {
                // autoridad del tirador: RPC a todos (incluye al propio) - la víctima aplica su daño
                var np = pawn.GetComponent<NetPlayer>();
                if (np != null) np.BroadcastFire(origin, finalDir, def.id, IsScoped);
            }
            else
            {
                var res = Ballistics.Fire(pawn, origin, finalDir, def, 0f, true);
                if (res.hitPawn && res.pawn != null)
                {
                    res.pawn.ApplyDamage(def.dmg, res.zone, pawn, def.id, false, false);
                }
            }

            // retroceso progresivo + bloom
            var kick = Ballistics.RecoilKick(def, _shotIdx);
            pawn.lookPitch += kick.x;
            pawn.lookYaw += kick.y;
            _shotIdx++;
            _bloom = Mathf.Min(def.bloomMax, _bloom + def.bloomPerShot);
            if (view != null) view.FireKick(def);
        }

        // ---------------------------------------------------------------- recarga
        public void TryReload()
        {
            var def = CurrentDef();
            if (def == null || state != State.Idle) return;
            if (def.wclass == WeaponClass.Knife || def.wclass == WeaponClass.C4) return;
            var slot = slots[CurrentSlotIndex()];
            if (slot.mag >= def.mag || slot.reserve <= 0) return;
            ForceUnscope(); // FIX: reset al recargar
            state = State.Reload;
            _stateT = 0f;
            _reloadingPlayed1 = _reloadingPlayed2 = _reloadingPlayed3 = -1f;
            if (view != null) view.ReloadStart(def.reloadTime);
        }

        void ReloadSounds(GameConfig.WeaponDef def, float t)
        {
            if (view != null) view.TickReload(t);
            float dur = Mathf.Max(0.1f, def.reloadTime);
            if (_reloadingPlayed1 < 0f && t > dur * 0.12f)
            {
                _reloadingPlayed1 = 1f;
                PlaySnd(def.magOutSnd, 0.9f);
            }
            if (_reloadingPlayed2 < 0f && t > dur * 0.55f)
            {
                _reloadingPlayed2 = 1f;
                PlaySnd(def.magInSnd, 0.9f);
            }
            if (_reloadingPlayed3 < 0f && t > dur * 0.85f)
            {
                _reloadingPlayed3 = 1f;
                if (def.scoped) { PlaySnd("sniper_bolt1", 0.8f); PlaySnd("sniper_bolt2", 0.7f); }
                else PlaySnd(def.slideSnd, 0.85f);
            }
        }

        void PlaySnd(string n, float v) { if (!string.IsNullOrEmpty(n)) AudioManager.Play2d(n, v, 0.05f); }

        void FinishReload(GameConfig.WeaponDef def)
        {
            var slot = slots[CurrentSlotIndex()];
            int need = def.mag - slot.mag;
            int take = Mathf.Min(need, slot.reserve);
            slot.mag += take;
            slot.reserve -= take;
            state = State.Idle;
            if (view != null) view.ReloadDone();
        }

        // ---------------------------------------------------------------- cuchillo
        void KnifeAttack(bool strong)
        {
            _nextFireAt = Time.time + 60f / 160f;
            AudioManager.Play2d("knife_swing", 0.8f, 0.08f);
            if (view != null) view.KnifeSwing(strong);
            var eye = pawn.EyePos();
            var dir = pawn.AimDir();
            float best = float.MaxValue;
            FpsPawn hitPawn = null;
            foreach (var p in MatchManager.AllPawns())
            {
                if (p == null || p == pawn || !p.IsAlive) continue;
                var to = p.transform.position + Vector3.up * 0.9f - eye;
                float dist = to.magnitude;
                if (dist > 2.1f) continue;
                if (Vector3.Dot(to.normalized, dir) < 0.72f) continue;
                if (Physics.Raycast(eye, to.normalized, dist - 0.3f, LayerMasks.GeometryMask)) continue;
                if (dist < best) { best = dist; hitPawn = p; }
            }
            if (hitPawn != null)
            {
                bool back = Vector3.Dot(hitPawn.transform.forward, dir) > 0.45f;
                float dmg = strong ? (back ? 100f : 65f) : 35f;
                AudioManager.Play2d("knife_stab", 0.9f, 0.06f);
                hitPawn.ApplyDamage(dmg, Zone.Chest, pawn, WeaponId.Knife, false, false);
            }
        }

        // ---------------------------------------------------------------- granadas
        bool _grenadeLong;
        void BeginGrenade(GameConfig.WeaponDef def, bool longThrow)
        {
            _grenadeLong = longThrow;
            state = State.GrenadeAim;
        }

        void ThrowGrenade(GameConfig.WeaponDef def, bool longThrow)
        {
            state = State.Idle;
            var slot = slots[CurrentSlotIndex()];
            if (slot.mag <= 0) { Equip(3); return; }
            slot.mag--;
            var eye = pawn.EyePos();
            var dir = pawn.AimDir();
            float vel = longThrow ? def.throwVelLong : def.throwVelLob;
            var v = dir * vel + Vector3.up * (longThrow ? 2.4f : 3.2f);
            var spawnPos = eye + dir * 0.45f;

            if (pawn.mode == FpsPawn.Mode.Local && MatchManager.Instance != null && MatchManager.Instance.IsOnline)
            {
                var np = pawn.GetComponent<NetPlayer>();
                if (np != null) np.BroadcastGrenade(def.id, spawnPos, v);
            }
            else
            {
                Grenade.Spawn(def.id, pawn, spawnPos, v);
            }
            if (view != null) view.ThrowAnim();
            // sin más granadas del mismo tipo → volver a la anterior
            if (slot.mag <= 0) Equip(3, false);
        }

        // ---------------------------------------------------------------- muerte/respawn
        public void OnOwnerDeath()
        {
            ForceUnscope();
            state = State.Idle;
            if (view != null) view.gameObject.SetActive(false);
        }

        public void OnOwnerRespawn()
        {
            if (view != null) view.gameObject.SetActive(true);
            GiveLoadout(pawn.team, MatchManager.Instance != null ? MatchManager.Instance.PickPrimary(pawn.team) : WeaponId.M4,
                pawn.team == GameConfig.Team.T ? WeaponId.Glock : WeaponId.USP, MatchManager.Instance != null && MatchManager.Instance.IsBombCarrier(pawn));
            if (pawn.animator != null) pawn.animator.AttachWeapon3P(CurrentDef());
            if (view != null) view.Equip(CurrentDef(), slots[CurrentSlotIndex()].mag);
        }

        public void AddAmmo(WeaponId id, int mag, int reserve)
        {
            for (int i = 1; i < slots.Length; i++)
            {
                if (slots[i].has && slots[i].id == id)
                {
                    slots[i].mag = mag;
                    slots[i].reserve = Mathf.Max(slots[i].reserve, reserve);
                    return;
                }
            }
            SetSlot(1, id);
            slots[1].mag = mag;
            slots[1].reserve = reserve;
        }

        public void AddGrenade(WeaponId id)
        {
            int idx = id == WeaponId.HE ? 4 : id == WeaponId.Flash ? 5 : 6;
            SetSlot(idx, id);
        }

        public Slot GetSlot(int i) { return slots != null && i >= 0 && i < slots.Length ? slots[i] : null; }
    }
}
