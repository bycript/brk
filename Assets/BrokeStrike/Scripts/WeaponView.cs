using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Viewmodel en primera persona: brazos con guantes + arma real (GLB) con anclas
    /// GripPoint (mano derecha en la empuñadura), ForegripPoint (mano izquierda en el guardamanos)
    /// y MuzzlePoint (boca del cañón). Sway del mouse, head bob, kick de disparo,
    /// animaciones procedurales de recarga/lanzamiento/puñalada/inspección.
    /// </summary>
    public class WeaponView : MonoBehaviour
    {
        public FpsPawn pawn;
        public FpsWeapons weapons;

        Transform _rig;              // contenedor (siguió a la cámara)
        Transform _weaponT;
        Transform _arms;
        Transform _grip, _foregrip, _muzzle;
        GameObject _curWeapon;
        Vector3 _swayPos, _swayRot;
        float _kick, _kickRot;
        float _animT = 1f;
        string _anim = "idle";
        float _bobT;
        Camera _cam;
        Vector3 _basePos = new Vector3(0.17f, -0.155f, 0.28f);
        static GameObject _armsProto;

        public void Setup(FpsPawn p, Camera cam)
        {
            pawn = p;
            weapons = p.weapons;
            _cam = cam;
            if (_rig != null) return;
            _rig = new GameObject("ViewmodelRig").transform;
            _rig.SetParent(cam.transform, false);
            LoadArms();
        }

        void LoadArms()
        {
            if (_armsProto == null) _armsProto = MapBuilder.LoadModel("Arms_FPS", 0.55f);
            if (_armsProto != null)
            {
                _arms = Object.Instantiate(_armsProto).transform;
                _arms.SetParent(_rig, false);
                _arms.localPosition = new Vector3(0.02f, -0.16f, 0.12f);
                _arms.localRotation = Quaternion.Euler(8f, 4f, 0f);
                _arms.gameObject.SetActive(true);
                foreach (var r in _arms.GetComponentsInChildren<MeshRenderer>())
                {
                    r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                    // brazos en primer plano: siempre visibles
                    r.material.renderQueue = 3000;
                }
            }
        }

        public void Equip(GameConfig.WeaponDef def, int mag)
        {
            if (_curWeapon != null) Destroy(_curWeapon);
            _curWeapon = null;
            _weaponT = null;
            _grip = _foregrip = _muzzle = null;
            if (def == null) return;
            var proto = MapBuilder.LoadModel(def.model, 0f);
            if (proto == null)
            {
                Debug.LogWarning("[View] no model for " + def.model);
                return;
            }
            _curWeapon = Object.Instantiate(proto);
            _curWeapon.SetActive(true);
            _weaponT = _curWeapon.transform;
            _weaponT.SetParent(_rig, false);

            // normalizar tamaño del arma según su clase (longitud realista)
            float len = def.wclass == GameConfig.WeaponClass.Knife ? 0.30f :
                        def.wclass == GameConfig.WeaponClass.Secondary ? 0.24f :
                        def.wclass == GameConfig.WeaponClass.Primary ? 0.82f :
                        def.wclass == GameConfig.WeaponClass.C4 ? 0.34f : 0.16f;
            MapBuilder.NormalizeScale(_curWeapon, len);

            // anclas obligatorias: la boca del cañón al frente (+Z), empuñadura y guardamanos abajo
            var rends = _curWeapon.GetComponentsInChildren<Renderer>();
            if (rends.Length > 0)
            {
                Bounds b = rends[0].bounds;
                foreach (var r in rends) b.Encapsulate(r.bounds);
                var local = _weaponT.position;
                Vector3 ToLocal(Vector3 w) { return _weaponT.InverseTransformPoint(w); }
                var centerLocal = _weaponT.InverseTransformPoint(b.center);
                var size = _curWeapon.transform.lossyScale;
                float ext = Mathf.Max(0.05f, b.extents.magnitude);

                _grip = MakeAnchor("GripPoint", centerLocal + new Vector3(0f, -ext * 0.22f, -ext * 0.10f));
                _foregrip = MakeAnchor("ForegripPoint", centerLocal + new Vector3(0f, -ext * 0.12f, ext * 0.28f));
                _muzzle = MakeAnchor("MuzzlePoint", centerLocal + new Vector3(0f, ext * 0.02f, ext * 0.92f));

                // pose de manos: derecha en GripPoint, izquierda en ForegripPoint
                if (_arms != null)
                {
                    _arms.SetParent(_weaponT, false);
                    _arms.localPosition = _grip.localPosition + new Vector3(0.045f, -0.055f, -0.02f);
                    _arms.localRotation = Quaternion.Euler(14f, 180f, 0f);
                }

                // pose base del arma frente a la cámara: cañón SIEMPRE hacia +Z (adelante)
                _weaponT.localPosition = _basePos;
                _weaponT.localRotation = Quaternion.Euler(-1.5f, 0f, 0f);
                switch (def.wclass)
                {
                    case GameConfig.WeaponClass.Secondary:
                        _weaponT.localPosition = new Vector3(0.14f, -0.16f, 0.30f);
                        break;
                    case GameConfig.WeaponClass.Knife:
                        _weaponT.localPosition = new Vector3(0.16f, -0.18f, 0.26f);
                        _weaponT.localRotation = Quaternion.Euler(0f, 12f, 6f);
                        break;
                    case GameConfig.WeaponClass.Grenade:
                        _weaponT.localPosition = new Vector3(0.15f, -0.14f, 0.30f);
                        break;
                    case GameConfig.WeaponClass.C4:
                        _weaponT.localPosition = new Vector3(0.13f, -0.15f, 0.30f);
                        break;
                }
                _wBasePos = _weaponT.localPosition;
                _wBaseRot = _weaponT.localRotation;
            }
            StartAnim("draw", 0.42f);
        }

        Transform MakeAnchor(string name, Vector3 localPos)
        {
            var t = new GameObject(name).transform;
            t.SetParent(_weaponT, false);
            t.localPosition = localPos;
            return t;
        }

        public Transform MuzzlePoint { get { return _muzzle != null ? _muzzle : _weaponT; } }

        public void SetScopedVisible(bool visible)
        {
            // con la mira telescópica activa el viewmodel se oculta (overlay de mira en el HUD)
            if (_rig != null) _rig.gameObject.SetActive(visible);
        }

        public void FireKick(GameConfig.WeaponDef def)
        {
            float k = def != null ? Mathf.Clamp(def.recoilV * 0.035f, 0.012f, 0.09f) : 0.02f;
            _kick = k;
            _kickRot = k * 320f;
            FxPool.Muzzle(_muzzle != null ? _muzzle.position : transform.position + Vector3.up, Quaternion.LookRotation(_cam != null ? _cam.transform.forward : Vector3.forward), 0.16f);
        }

        public void KnifeSwing(bool strong)
        {
            StartAnim("knife", strong ? 0.5f : 0.32f);
        }

        public void ThrowAnim() { StartAnim("throw", 0.5f); }
        public void ReloadDone() { StartAnim("idle", 0.2f); }

        void StartAnim(string a, float dur)
        {
            _anim = a;
            _animT = dur;
        }

        void Update()
        {
            if (_rig == null || pawn == null) return;
            // sway por movimiento del mouse (el rig está pegado a la cámara; compensamos con micro-offsets)
            var cam = GameApp.Instance != null ? GameApp.Instance.LocalCamera : null;
            var sway = cam != null ? cam.Sway : Vector3.zero;
            _swayPos = Vector3.Lerp(_swayPos, new Vector3(-sway.x * 0.0035f, -sway.y * 0.0035f, 0f), Time.deltaTime * 10f);
            _swayRot = Vector3.Lerp(_swayRot, new Vector3(-sway.y * 0.6f, -sway.x * 0.6f, 0f), Time.deltaTime * 10f);

            // bob al caminar
            var flat = new Vector3(pawn.velocity.x, 0f, pawn.velocity.z);
            float spd = flat.magnitude;
            _bobT += spd * Time.deltaTime * 1.7f;
            float bob = Mathf.Sin(_bobT * 2f) * Mathf.Clamp01(spd / 6f) * 0.014f;

            // kick de disparo
            _kick = Mathf.Lerp(_kick, 0f, Time.deltaTime * 14f);
            _kickRot = Mathf.Lerp(_kickRot, 0f, Time.deltaTime * 12f);

            // animación procedural del estado
            float a = _animT > 0f ? Mathf.Clamp01(_animT) : 0f;
            if (_animT > 0f) _animT -= Time.deltaTime;
            Vector3 animPos = Vector3.zero;
            Vector3 animRot = Vector3.zero;
            switch (_anim)
            {
                case "draw":
                    animPos = new Vector3(0f, -0.18f * a, -0.12f * a);
                    animRot = new Vector3(38f * a, 0f, 0f);
                    break;
                case "knife":
                    animPos = new Vector3(-0.10f * a, 0.02f * a, 0.16f * a);
                    animRot = new Vector3(0f, -46f * a, 14f * a);
                    break;
                case "throw":
                    animPos = new Vector3(0.06f * a, 0.10f * a, -0.18f * a);
                    animRot = new Vector3(30f * a, 0f, 0f);
                    break;
                case "reload":
                    animPos = new Vector3(0.02f, -0.10f * Mathf.Sin(Mathf.PI * Mathf.Clamp01(1f - _reloadT / Mathf.Max(0.1f, _reloadDur))), 0.05f);
                    animRot = new Vector3(16f * Mathf.Sin(Mathf.PI * Mathf.Clamp01(1f - _reloadT / Mathf.Max(0.1f, _reloadDur))), 6f, 0f);
                    break;
            }

            if (_weaponT != null)
            {
                _weaponT.localPosition = _wBasePos + _swayPos + animPos + new Vector3(0f, bob, _kick);
                _weaponT.localRotation = Quaternion.Euler(_wBaseRot.eulerAngles.x + _swayRot.x + animRot.x + _kickRot,
                    _wBaseRot.eulerAngles.y + _swayRot.y + animRot.y, animRot.z);
            }
        }

        float _reloadT, _reloadDur;
        Vector3 _wBasePos;
        Quaternion _wBaseRot;
        public void ReloadStart(float dur)
        {
            _anim = "reload";
            _reloadT = 0f;
            _reloadDur = dur;
            _animT = dur;
        }

        public void TickReload(float t) { _reloadT = t; }

        public void Inspect() { StartAnim("knife", 0.8f); }

        void OnDestroy()
        {
            if (_curWeapon != null) Destroy(_curWeapon);
            if (_arms != null) Destroy(_arms.gameObject);
            if (_rig != null) Destroy(_rig.gameObject);
        }
    }
}
