using System.Collections.Generic;
using UnityEngine;
using static BrokeStrike.GameConfig;

namespace BrokeStrike
{
    /// <summary>
    /// Loot de cuerpos: mochila táctica con animación (flotación + rotación + brillo),
    /// prompt [E] en el HUD, animación de apertura con sonido y panel para tomar ítems.
    /// Autoridad: offline local; online vía RPC del host.
    /// </summary>
    public static class LootSystem
    {
        public class LootItem
        {
            public WeaponId id;
            public int mag, reserve;
            public int uid;
        }

        static Dictionary<int, LootBag> _bags = new Dictionary<int, LootBag>();
        static int _nextUid = 1;
        public static LootBag Nearest { get; private set; }

        public static void DropFrom(FpsPawn pawn)
        {
            if (pawn == null || pawn.weapons == null) return;
            var items = new List<LootItem>();
            for (int i = 1; i <= 7; i++)
            {
                var s = pawn.weapons.GetSlot(i);
                if (s == null || !s.has || s.id == WeaponId.None) continue;
                if (s.id == WeaponId.Knife) continue;
                if (s.id == WeaponId.C4 && pawn.team != Team.T) continue;
                if ((s.id == WeaponId.HE || s.id == WeaponId.Flash || s.id == WeaponId.Smoke) && s.mag <= 0) continue;
                items.Add(new LootItem { id = s.id, mag = s.mag, reserve = s.reserve, uid = _nextUid++ });
            }
            if (items.Count == 0) return;
            SpawnBag(pawn.transform.position + pawn.transform.forward * 0.4f, items, pawn);
        }

        public static LootBag SpawnBag(Vector3 pos, List<LootItem> items, FpsPawn owner)
        {
            var go = new GameObject("LootBag");
            go.transform.position = pos + Vector3.up * 0.18f;
            var proto = MapBuilder.LoadModel("Backpack", 0.5f);
            if (proto != null)
            {
                var v = Object.Instantiate(proto);
                v.SetActive(true);
                v.transform.SetParent(go.transform, false);
                foreach (var r in v.GetComponentsInChildren<MeshRenderer>())
                {
                    r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                    // brillo sutil para distinguirlo del escenario
                    if (r.material.HasProperty("_Color")) r.material.color = r.material.color * 1.6f;
                }
            }
            var bag = go.AddComponent<LootBag>();
            bag.items = items;
            bag.visual = go.transform;
            _bags[bag.bagUid = _nextUid++] = bag;
            return bag;
        }

        public static void RemoveBag(LootBag bag)
        {
            if (bag == null) return;
            _bags.Remove(bag.bagUid);
            if (bag.gameObject != null) Object.Destroy(bag.gameObject);
            if (Nearest == bag) Nearest = null;
        }

        public static void ClearAll()
        {
            foreach (var kv in _bags)
                if (kv.Value != null && kv.Value.gameObject != null) Object.Destroy(kv.Value.gameObject);
            _bags.Clear();
            Nearest = null;
        }

        public static void Tick(FpsPawn localPawn)
        {
            if (localPawn == null || !localPawn.IsAlive) { Nearest = null; return; }
            LootBag best = null;
            float bd = 2.3f * 2.3f;
            foreach (var kv in _bags)
            {
                var b = kv.Value;
                if (b == null || b.items.Count == 0) continue;
                var d = b.transform.position - localPawn.transform.position;
                d.y = 0f;
                if (d.sqrMagnitude < bd) { bd = d.sqrMagnitude; best = b; }
            }
            Nearest = best;
        }

        /// <summary>Abre la mochila: animación + sonido y devuelve el bag para el panel.</summary>
        public static LootBag OpenNearest(FpsPawn localPawn)
        {
            if (Nearest == null) return null;
            Nearest.Open();
            return Nearest;
        }

        public static void TakeItem(FpsPawn localPawn, LootBag bag, int itemUid)
        {
            if (bag == null || localPawn == null) return;
            LootItem found = null;
            foreach (var it in bag.items) if (it.uid == itemUid) { found = it; break; }
            if (found == null) return;
            var def = CurrentDef(found.id);
            if (def == null) return;
            if (def.wclass == WeaponClass.Grenade) localPawn.weapons.AddGrenade(found.id);
            else localPawn.weapons.AddAmmo(found.id, found.mag, found.reserve);
            bag.items.Remove(found);
            AudioManager.Play2d("loot_pickup", 0.8f, 0.05f);
            if (bag.items.Count == 0) RemoveBag(bag);
        }

        static GameConfig.WeaponDef CurrentDef(WeaponId id)
        {
            GameConfig.WeaponDef w;
            return GameConfig.Weapons.TryGetValue(id, out w) ? w : null;
        }
    }

    public class LootBag : MonoBehaviour
    {
        public List<LootSystem.LootItem> items = new List<LootSystem.LootItem>();
        public Transform visual;
        public int bagUid;
        float _t;
        float _openAnim;
        bool _opened;
        MeshRenderer _glowRenderer;

        void Start()
        {
            var r = GetComponentInChildren<MeshRenderer>();
            if (r != null) _glowRenderer = r;
        }

        public void Open()
        {
            if (_opened) return;
            _opened = true;
            _openAnim = 1f;
            AudioManager.PlayAt("backpack_open", transform.position, 0.9f, 0.05f, 12f);
        }

        void Update()
        {
            _t += Time.deltaTime;
            if (visual != null)
            {
                // flotación + rotación suave para distinguir el loot
                visual.localPosition = new Vector3(0f, 0.14f + Mathf.Sin(_t * 2.1f) * 0.05f, 0f);
                visual.localRotation = Quaternion.Euler(0f, _t * 44f, Mathf.Sin(_t * 1.7f) * 6f);
            }
            if (_openAnim > 0f)
            {
                _openAnim -= Time.deltaTime * 2.5f;
                if (visual != null) visual.localScale = Vector3.one * (1f + Mathf.Sin(Mathf.Clamp01(_openAnim) * Mathf.PI) * 0.18f);
            }
        }
    }
}
