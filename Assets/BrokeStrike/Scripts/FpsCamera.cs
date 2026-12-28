using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Cámara 1P/3P del jugador local: mouse look, head bob, hombro 3P con anti-pared,
    /// zoom de mira telescópica, espectador tras muerte y tecla V para alternar en caliente.</summary>
    public class FpsCamera : MonoBehaviour
    {
        public FpsPawn pawn;
        public bool thirdPerson = false;
        Camera _cam;
        Transform _camT;
        float _yaw, _pitch;
        float _bobT;
        Vector3 _sway;
        public FpsPawn specTarget;
        public bool spectating;

        public const float BaseFov = 75f;

        public void Setup(FpsPawn p, bool startThird)
        {
            pawn = p;
            thirdPerson = startThird;
            _cam = GetComponent<Camera>();
            _camT = transform;
            _yaw = p.lookYaw;
            _pitch = 0f;
            _cam.fieldOfView = BaseFov;
        }

        public void SetScoped(bool scoped, float scopeFov, bool secondStage)
        {
            if (_cam == null) return;
            _cam.fieldOfView = scoped ? (secondStage ? scopeFov * 0.55f : scopeFov) : BaseFov;
        }

        void Update()
        {
            if (pawn == null || _cam == null) return;

            if (spectating && specTarget != null)
            {
                TickSpectate();
                return;
            }

            if (Cursor.lockState != CursorLockMode.Locked) return;

            float sens = SettingsManager.Sens() * (_cam.fieldOfView < 40f ? _cam.fieldOfView / BaseFov : 1f);
            float mx = Input.GetAxis("Mouse X") * 2.2f * sens;
            float my = Input.GetAxis("Mouse Y") * 2.2f * sens;
            _yaw += mx;
            _pitch -= my;
            _pitch = Mathf.Clamp(_pitch, -89f, 89f);
            _sway = Vector3.Lerp(_sway, new Vector3(mx, my, 0f), Time.deltaTime * 9f);

            pawn.lookYaw = _yaw % 360f;
            pawn.lookPitch = _pitch;

            if (SettingsManager.Down(SettingsManager.Action.CameraToggle))
            {
                thirdPerson = !thirdPerson;
                if (UiHud.Instance != null) UiHud.Instance.NotifyCamMode(thirdPerson);
            }

            if (thirdPerson) TickThirdPerson();
            else TickFirstPerson();
        }

        void TickFirstPerson()
        {
            var flat = new Vector3(pawn.velocity.x, 0f, pawn.velocity.z);
            float spd = flat.magnitude;
            _bobT += spd * Time.deltaTime * 1.9f;
            float bobY = Mathf.Sin(_bobT * 2f) * Mathf.Clamp01(spd / 6f) * 0.022f;
            float bobX = Mathf.Cos(_bobT) * Mathf.Clamp01(spd / 6f) * 0.014f;
            var eye = pawn.EyePos();
            _camT.position = eye + new Vector3(bobX, bobY, 0f) - pawn.transform.right * 0.0f;
            _camT.rotation = Quaternion.Euler(_pitch, _yaw, Mathf.Cos(_bobT) * Mathf.Clamp01(spd / 6f) * 0.6f);
        }

        void TickThirdPerson()
        {
            var eye = pawn.EyePos();
            var dir = Quaternion.Euler(_pitch, _yaw, 0f);
            var desired = eye + dir * new Vector3(0.55f, 0.25f, -3.1f);
            // anti-pared: acercar si hay obstáculo
            var ray = new Ray(eye, (desired - eye).normalized);
            float dist = Vector3.Distance(eye, desired);
            RaycastHit hit;
            if (Physics.Raycast(ray, out hit, dist, LayerMasks.GeometryMask))
                dist = Mathf.Max(0.6f, hit.distance - 0.25f);
            _camT.position = eye + ray.direction * dist;
            _camT.rotation = dir;
        }

        void TickSpectate()
        {
            var eye = specTarget.EyePos();
            var dir = Quaternion.Euler(specTarget.lookPitch * 0.6f, specTarget.lookYaw, 0f);
            var desired = eye + dir * new Vector3(0f, 0.4f, -3.4f);
            var ray = new Ray(eye, (desired - eye).normalized);
            float dist = 3.4f;
            RaycastHit hit;
            if (Physics.Raycast(ray, out hit, dist, LayerMasks.GeometryMask)) dist = Mathf.Max(0.8f, hit.distance - 0.25f);
            _camT.position = eye + ray.direction * dist;
            _camT.rotation = dir;
            if (SettingsManager.Down(SettingsManager.Action.Fire1) || SettingsManager.Down(SettingsManager.Action.Loot))
                MatchManager.Instance?.SpectateNext(-1);
            if (SettingsManager.Down(SettingsManager.Action.Fire2) || SettingsManager.Down(SettingsManager.Action.Spray))
                MatchManager.Instance?.SpectateNext(1);
        }

        public void StartSpectate(FpsPawn target)
        {
            spectating = true;
            specTarget = target;
        }

        public void StopSpectate()
        {
            spectating = false;
            specTarget = null;
        }

        public void SyncFromPawn()
        {
            if (pawn != null) { _yaw = pawn.lookYaw; _pitch = pawn.lookPitch; }
        }

        public Vector3 Sway { get { return _sway; } }
    }
}
