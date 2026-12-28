using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>
    /// Visual y animación del personaje humano real (GLB riggeado): mezcla Idle/Walk/Run acoplada a
    /// velocity.length (anti foot-sliding), overlays procedurales de crouch/jump/fall/aim/death,
    /// tintado de uniforme por operador y anclaje 3P del arma al hueso de la mano.
    /// </summary>
    public class FpsAnimator : MonoBehaviour
    {
        public FpsPawn pawn;
        public Transform visualRoot;
        public Transform handSocket;      // hueso mano derecha (o fallback)
        public Transform chestSocket;
        Transform _hips, _spine, _head, _legL, _legR, _armL, _armR;
        Animation _anim;
        float _phase;
        float _deathT;
        bool _dead;
        Vector3 _lastPos;
        public bool hasClips;
        public static float ModelYawFlip = 180f; // +Z exportado → mirar al frente (+Z Unity)

        static Dictionary<string, GameObject> _protoCache = new Dictionary<string, GameObject>();

        public void Build(string opId)
        {
            if (visualRoot != null) return;
            var op = GameConfig.OpById(opId);
            GameObject proto;
            if (!_protoCache.TryGetValue("Soldier", out proto) || proto == null)
            {
                proto = MapBuilder.LoadModel("Soldier", 1.78f);
                _protoCache["Soldier"] = proto;
            }
            if (proto == null)
            {
                Debug.LogError("[Animator] No soldier model found (Models/Characters/Soldier)");
                return;
            }
            var inst = Object.Instantiate(proto);
            inst.SetActive(true);
            inst.transform.SetParent(transform, false);
            visualRoot = inst.transform;
            visualRoot.name = "Visual";
            visualRoot.localRotation = Quaternion.Euler(0f, ModelYawFlip, 0f);
            AnchorFeet(inst);

            // tintado del uniforme (copias de material por operador)
            var tint = op.bodyTint;
            foreach (var r in inst.GetComponentsInChildren<MeshRenderer>())
            {
                r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                r.receiveShadows = false;
                var mats = r.sharedMaterials;
                var copies = new Material[mats.Length];
                for (int i = 0; i < mats.Length; i++)
                {
                    var m = new Material(mats[i]);
                    if (m.HasProperty("_Color")) m.color = m.color * tint;
                    copies[i] = m;
                }
                r.materials = copies;
            }

            FindBones(inst.transform);
            if (_hips != null) handSocket = FindBone(inst.transform, "righthand") ?? _spine;
            else handSocket = null;
            chestSocket = _spine != null ? _spine : visualRoot;

            TrySetupLegacyClips();
            Hitbox.Build(pawn, transform, 1.8f);
            _lastPos = transform.position;
        }

        void AnchorFeet(GameObject model)
        {
            var rends = model.GetComponentsInChildren<Renderer>();
            if (rends.Length == 0) return;
            Bounds b = rends[0].bounds;
            foreach (var r in rends) b.Encapsulate(r.bounds);
            float feet = b.min.y - model.transform.position.y;
            var p = model.transform.localPosition;
            model.transform.localPosition = new Vector3(p.x, p.y - feet, p.z);
        }

        Transform FindBone(Transform root, string contains)
        {
            var t = root.GetComponentsInChildren<Transform>();
            Transform best = null;
            foreach (var x in t)
            {
                if (x.name.ToLowerInvariant().Contains(contains)) { best = x; break; }
            }
            return best;
        }

        void FindBones(Transform root)
        {
            _hips = FindBone(root, "hips");
            _spine = FindBone(root, "spine");
            _head = FindBone(root, "head");
            _legL = FindBone(root, "leftupleg") ?? FindBone(root, "leftleg");
            _legR = FindBone(root, "rightupleg") ?? FindBone(root, "rightleg");
            _armL = FindBone(root, "leftarm") ?? FindBone(root, "leftupperarm");
            _armR = FindBone(root, "rightarm") ?? FindBone(root, "rightupperarm");
        }

        void TrySetupLegacyClips()
        {
            var clips = Resources.LoadAll<AnimationClip>("Models/Characters");
            if (clips == null || clips.Length == 0) return;
            _anim = gameObject.AddComponent<Animation>();
            _anim.playAutomatically = false;
            bool added = false;
            foreach (var c in clips)
            {
                if (c == null) continue;
                try { c.legacy = true; } catch { continue; }
                _anim.AddClip(c, c.name);
                added = true;
            }
            hasClips = added;
            if (hasClips) PlayClip(FindClipName("idle"), 0.2f);
        }

        string FindClipName(string contains)
        {
            foreach (AnimationState st in _anim)
            {
                if (st == null || st.clip == null) continue;
                if (st.clip.name.ToLowerInvariant().Contains(contains)) return st.clip.name;
            }
            return null;
        }

        public void PlayClip(string name, float fade = 0.2f)
        {
            if (_anim == null || string.IsNullOrEmpty(name) || _anim.GetClip(name) == null) return;
            _anim.CrossFade(name, fade);
        }

        // ---------------------------------------------------------------- ciclo
        void Update()
        {
            if (visualRoot == null || pawn == null) return;
            var flat = new Vector3(pawn.velocity.x, 0f, pawn.velocity.z);
            float spd = flat.magnitude;

            if (_dead)
            {
                _deathT += Time.deltaTime;
                float k = Mathf.Clamp01(_deathT / 0.55f);
                visualRoot.localRotation = Quaternion.Euler(-88f * k, ModelYawFlip, 8f * k);
                visualRoot.localPosition = new Vector3(0f, -0.55f * k, 0.1f * k);
                return;
            }

            if (hasClips)
            {
                // acoplar velocidad real a la animación (sin foot sliding)
                string target = spd > 4.2f ? FindClipName("run") : spd > 0.5f ? FindClipName("walk") : FindClipName("idle");
                if (!string.IsNullOrEmpty(target)) PlayClip(target, 0.22f);
                string cur = target;
                if (!string.IsNullOrEmpty(cur))
                {
                    var st = _anim[cur];
                    if (st != null && st.clip != null)
                    {
                        float baseSpd = cur.ToLowerInvariant().Contains("run") ? 3.4f : cur.ToLowerInvariant().Contains("walk") ? 1.55f : 1f;
                        st.speed = Mathf.Clamp(spd / baseSpd, 0.25f, 2.4f);
                    }
                }
            }
            else
            {
                _phase += spd * Time.deltaTime * 5.4f;
                float amp = Mathf.Clamp01(spd / SpeedRunRef) * 0.85f;
                float swing = Mathf.Sin(_phase) * amp;
                if (_legL != null) _legL.localRotation = Quaternion.Euler(swing * 42f, 0f, 0f);
                if (_legR != null) _legR.localRotation = Quaternion.Euler(-swing * 42f, 0f, 0f);
                bool aiming = pawn.weapons != null && pawn.weapons.CurrentWeaponClass() != GameConfig.WeaponClass.Knife && spd < 1.2f;
                if (_armL != null) _armL.localRotation = Quaternion.Euler(-swing * 30f, 0f, aiming ? 0f : 6f);
                if (_armR != null) _armR.localRotation = Quaternion.Euler(aiming ? -78f : swing * 30f, 0f, 0f);
            }

            // overlays procedurales
            float crouchScale = pawn.crouching ? 0.78f : 1f;
            var ls = visualRoot.localScale;
            ls.y = crouchScale;
            visualRoot.localScale = ls;

            if (pawn.onGround == false && !_dead)
            {
                // salto/caída: leve contracción
                if (_legL != null && !hasClips) { /* ya animado por swing */ }
                visualRoot.localPosition = new Vector3(0f, pawn.velocity.y < 0 ? -0.06f : 0.03f, 0f);
            }
            else if (!_dead) visualRoot.localPosition = Vector3.zero;

            // inclinación de apuntado (3P): el torso sigue el pitch
            if (_spine != null)
            {
                var pitch = Mathf.Clamp(pawn.lookPitch, -60f, 60f) * 0.4f;
                _spine.localRotation = Quaternion.Euler(pitch, 0f, 0f);
            }
            // rotar la cabeza
            if (_head != null) _head.localRotation = Quaternion.Euler(Mathf.Clamp(pawn.lookPitch, -45f, 45f) * 0.35f, 0f, 0f);

            _lastPos = transform.position;
        }

        const float SpeedRunRef = 6.1f;

        public void PlayDeath()
        {
            _dead = true;
            _deathT = 0f;
            if (_anim != null) _anim.Stop();
            // mantener el arma visible junto al cuerpo
        }

        public void PlayRespawn()
        {
            _dead = false;
            _deathT = 0f;
            visualRoot.localRotation = Quaternion.Euler(0f, ModelYawFlip, 0f);
            visualRoot.localPosition = Vector3.zero;
        }

        /// <summary>Arma visible en tercera persona anclada al hueso de la mano.</summary>
        public GameObject AttachWeapon3P(GameConfig.WeaponDef w)
        {
            DetachWeapon3P();
            if (w == null) return null;
            var proto = MapBuilder.LoadModel(w.model, 0f);
            if (proto == null) return null;
            var inst = Object.Instantiate(proto);
            inst.SetActive(true);
            Transform parent = handSocket != null ? handSocket : chestSocket;
            float targetLen = w.wclass == GameConfig.WeaponClass.Knife ? 0.30f :
                w.wclass == GameConfig.WeaponClass.Secondary ? 0.24f :
                w.wclass == GameConfig.WeaponClass.Primary ? 0.85f : 0.35f;
            MapBuilder.NormalizeScale(inst, targetLen);
            inst.transform.SetParent(parent, false);
            inst.transform.localPosition = handSocket != null ? new Vector3(0.03f, -0.04f, 0.06f) : new Vector3(0.16f, -0.08f, 0.22f);
            inst.transform.localRotation = Quaternion.Euler(handSocket != null ? 4f : 0f, 0f, 0f);
            foreach (var r in inst.GetComponentsInChildren<MeshRenderer>())
            {
                r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            }
            _wpn3p = inst;
            return inst;
        }

        GameObject _wpn3p;
        public void DetachWeapon3P()
        {
            if (_wpn3p != null) { Destroy(_wpn3p); _wpn3p = null; }
        }
    }
}
