using UnityEngine;

namespace BrokeStrike
{
    public enum Zone { Head = 0, Chest = 1, Stomach = 2, Arms = 3, Legs = 4 }

    /// <summary>Hitbox por zona con multiplicadores de daño (Head one-shot, Stomach 115%, etc).</summary>
    public class Hitbox : MonoBehaviour
    {
        public Zone zone = Zone.Chest;
        [HideInInspector] public FpsPawn owner;

        public static float Mult(Zone z)
        {
            switch (z)
            {
                case Zone.Head: return 4.0f;
                case Zone.Chest: return 1.0f;
                case Zone.Stomach: return 1.15f;
                case Zone.Arms: return 0.75f;
                case Zone.Legs: return 0.60f;
                default: return 1f;
            }
        }

        public static Hitbox Build(FpsPawn pawn, Transform bodyRoot, float height)
        {
            // head 0.24r en top, chest, stomach, legs x2, arms x2 - cápsulas alineadas al cuerpo
            var root = new GameObject("Hitboxes");
            root.transform.SetParent(bodyRoot, false);
            root.transform.localPosition = Vector3.zero;
            Make(root, pawn, Zone.Head, new Vector3(0f, height * 0.875f, 0f), new Vector3(0.24f, height * 0.22f, 0.24f));
            Make(root, pawn, Zone.Chest, new Vector3(0f, height * 0.66f, 0f), new Vector3(0.42f, height * 0.24f, 0.28f));
            Make(root, pawn, Zone.Stomach, new Vector3(0f, height * 0.46f, 0f), new Vector3(0.38f, height * 0.20f, 0.26f));
            Make(root, pawn, Zone.Arms, new Vector3(-0.28f, height * 0.62f, 0f), new Vector3(0.14f, height * 0.34f, 0.14f));
            Make(root, pawn, Zone.Arms, new Vector3(0.28f, height * 0.62f, 0f), new Vector3(0.14f, height * 0.34f, 0.14f));
            Make(root, pawn, Zone.Legs, new Vector3(-0.11f, height * 0.17f, 0f), new Vector3(0.16f, height * 0.34f, 0.16f));
            Make(root, pawn, Zone.Legs, new Vector3(0.11f, height * 0.17f, 0f), new Vector3(0.16f, height * 0.34f, 0.16f));
            return null;
        }

        static Hitbox Make(GameObject parent, FpsPawn pawn, Zone zone, Vector3 pos, Vector3 size)
        {
            var go = new GameObject("hb_" + zone);
            go.transform.SetParent(parent.transform, false);
            go.transform.localPosition = pos;
            go.layer = LayerMask.NameToLayer("Hitbox");
            var hb = go.AddComponent<Hitbox>();
            hb.zone = zone;
            hb.owner = pawn;
            var col = go.AddComponent<BoxCollider>();
            col.size = size;
            return hb;
        }
    }
}
