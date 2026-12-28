using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Datos de mapas: pinceles (geometría), props, spawns, bombsites y waypoints para bots.</summary>
    public static class MapData
    {
        // Texturas: 0 concrete, 1 concrete_dark, 2 metal, 3 wood, 4 sand, 5 asphalt, 6 plaster, 7 brick, 8 roof
        public struct Brush { public Vector3 pos, size; public int tex; public Brush(Vector3 p, Vector3 s, int t) { pos = p; size = s; tex = t; } }
        public struct PropDef { public string model; public Vector3 pos; public float rot; public float scale; public PropDef(string m, Vector3 p, float r, float s) { model = m; pos = p; rot = r; scale = s; } }

        public class MapDef
        {
            public string id, display;
            public Vector2 worldSize;      // ancho X, profundidad Z
            public int groundTex;
            public List<Brush> brushes = new List<Brush>();
            public List<PropDef> props = new List<PropDef>();
            public Vector3[] spawnCT, spawnT;
            public Vector3 siteA, siteB;
            public float siteRadius = 7f;
            public Vector3[] waypoints;
        }

        static Brush B(float x, float y, float z, float sx, float sy, float sz, int tex) { return new Brush(new Vector3(x, y, z), new Vector3(sx, sy, sz), tex); }
        static PropDef P(string m, float x, float z, float rot = 0f, float scale = 1.2f) { return new PropDef(m, new Vector3(x, 0, z), rot, scale); }

        static Vector3[] V(params float[] xyz)
        {
            var list = new List<Vector3>();
            for (int i = 0; i + 1 < xyz.Length; i += 2) list.Add(new Vector3(xyz[i], 0f, xyz[i + 1]));
            return list.ToArray();
        }

        static MapDef Perimeter(MapDef m, int tex)
        {
            float w = m.worldSize.x * 0.5f + 0.5f;
            float d = m.worldSize.y * 0.5f + 0.5f;
            m.brushes.Add(B(0, 2.5f, -d, m.worldSize.x + 2f, 5f, 1f, tex));
            m.brushes.Add(B(0, 2.5f, d, m.worldSize.x + 2f, 5f, 1f, tex));
            m.brushes.Add(B(-w, 2.5f, 0, 1f, 5f, m.worldSize.y + 2f, tex));
            m.brushes.Add(B(w, 2.5f, 0, 1f, 5f, m.worldSize.y + 2f, tex));
            return m;
        }

        // ---------------------------------------------------------------- de_warehouse
        public static MapDef Warehouse()
        {
            var m = new MapDef { id = "de_warehouse", display = "Warehouse", worldSize = new Vector2(60, 50), groundTex = 5 };
            m.brushes.Add(B(0, -0.25f, 0, 62, 0.5f, 52, m.groundTex));
            Perimeter(m, 1);

            // Oficina NW (3 muros con puerta)
            m.brushes.Add(B(-14f, 2f, -17f, 0.6f, 4f, 10f, 1));
            m.brushes.Add(B(-25f, 2f, -12f, 6f, 4f, 0.6f, 1));
            m.brushes.Add(B(-16.5f, 2f, -12f, 3f, 4f, 0.6f, 1));

            // Fila de contenedores centrales
            m.brushes.Add(B(0f, 1.25f, 0f, 14f, 2.5f, 2.6f, 2));
            m.brushes.Add(B(3f, 1.25f, 4.5f, 10f, 2.5f, 2.6f, 2));
            // Muro bajo de metal (mid)
            m.brushes.Add(B(-10f, 0.9f, 6f, 8f, 1.8f, 0.6f, 2));
            m.brushes.Add(B(12f, 0.9f, -6f, 8f, 1.8f, 0.6f, 2));
            // Pasarela oeste + escalones
            m.brushes.Add(B(-27f, 2.75f, 0f, 5f, 0.3f, 26f, 2));
            m.brushes.Add(B(-24.4f, 0.45f, 14f, 0.4f, 0.9f, 3f, 1));
            m.brushes.Add(B(-25.4f, 1.35f, 14f, 0.4f, 0.9f, 2f, 1));
            m.brushes.Add(B(-26.4f, 2.25f, 14f, 0.4f, 0.9f, 1f, 1));
            // Techos parciales para variedad visual
            m.brushes.Add(B(-20f, 4.9f, -20f, 18f, 0.4f, 12f, 8));

            m.props.Add(P("Crate_Wooden", -8f, -18f, 12f, 1.4f));
            m.props.Add(P("Crate", -9.5f, -16.5f, -8f, 1.2f));
            m.props.Add(P("Crate", -8.5f, -19.8f, 65f, 1.2f));
            m.props.Add(P("Barrel", -5.5f, -16f, 0f, 1.1f));
            m.props.Add(P("Barrel", -4.2f, -17.2f, 0f, 1.1f));
            m.props.Add(P("Crate_Wooden", 18f, 12f, -20f, 1.4f));
            m.props.Add(P("Crate", 19.5f, 10.5f, 30f, 1.2f));
            m.props.Add(P("Sandbag", 16.5f, 14.5f, 15f, 1.0f));
            m.props.Add(P("Barrel", 8f, -18f, 0f, 1.1f));
            m.props.Add(P("Jerrycan", 9.4f, -17f, 40f, 0.6f));
            m.props.Add(P("Crate", 6f, 16f, 8f, 1.2f));
            m.props.Add(P("Trashbag", -2f, 21f, 0f, 0.7f));
            m.props.Add(P("Trashbag", -0.5f, 21.6f, 90f, 0.7f));
            m.props.Add(P("AmmoBox", -16f, 2f, 10f, 0.8f));
            m.props.Add(P("PropaneTank", 26f, -8f, 0f, 1.2f));

            m.spawnCT = V(-20, -18, -23, -18, -20, -15, -23, -15, -17.5f, -20);
            m.spawnT = V(22, 18, 25, 18, 22, 15, 25, 15, 23.5f, 21);
            m.siteA = new Vector3(-15, 0, -18);
            m.siteB = new Vector3(20, 0, 12);
            m.waypoints = V(
                -26, -22, -16, -22, -8, -22, 0, -22, 8, -22, 16, -22, 26, -22,
                -26, -10, -16, -10, -8, -10, 0, -10, 8, -10, 16, -10, 26, -10,
                -26, 0, -16, 0, -8, 0, 0, 0, 8, 0, 16, 0, 26, 0,
                -26, 10, -16, 10, -8, 10, 0, 10, 8, 10, 16, 10, 26, 10,
                -22, 20, -10, 20, 0, 20, 10, 20, 20, 20, 26, 16);
            return m;
        }

        // ---------------------------------------------------------------- de_dustyard
        public static MapDef Dustyard()
        {
            var m = new MapDef { id = "de_dustyard", display = "Dust Yard", worldSize = new Vector2(70, 70), groundTex = 4 };
            m.brushes.Add(B(0, -0.25f, 0, 72, 0.5f, 72, m.groundTex));
            Perimeter(m, 6);

            // Muro medio horizontal con dos huecos
            m.brushes.Add(B(-20f, 2f, -5f, 14f, 4f, 1f, 6));
            m.brushes.Add(B(4f, 2f, -5f, 12f, 4f, 1f, 6));
            m.brushes.Add(B(26f, 2f, -5f, 16f, 4f, 1f, 6));
            // Muro vertical este
            m.brushes.Add(B(0f, 2f, 10f, 1f, 4f, 20f, 6));
            // Arco estilo dust (columnas + dintel)
            m.brushes.Add(B(14f, 2f, 10f, 1.4f, 4f, 1.4f, 7));
            m.brushes.Add(B(18.6f, 2f, 10f, 1.4f, 4f, 1.4f, 7));
            m.brushes.Add(B(16.3f, 4.2f, 10f, 7f, 0.8f, 1.6f, 7));
            // Caseta sur
            m.brushes.Add(B(-24f, 2f, 24f, 0.6f, 4f, 10f, 6));
            m.brushes.Add(B(-19f, 2f, 19.2f, 10f, 4f, 0.6f, 6));

            m.props.Add(P("Crate_Wooden", 18f, -18f, 10f, 1.5f));
            m.props.Add(P("Crate_Wooden", 20f, -16f, -25f, 1.3f));
            m.props.Add(P("Crate", 16.2f, -16.5f, 40f, 1.2f));
            m.props.Add(P("Sandbag", 21f, -20.5f, 35f, 1.0f));
            m.props.Add(P("Sandbag", 15.5f, -20.8f, -15f, 1.0f));
            m.props.Add(P("Barrel", -20f, 16f, 0f, 1.1f));
            m.props.Add(P("Barrel", -21.6f, 17.2f, 0f, 1.1f));
            m.props.Add(P("Crate", -18.5f, 14.5f, 20f, 1.2f));
            m.props.Add(P("Crate_Wide_Kenney", -23.5f, 13f, 5f, 1.6f));
            m.props.Add(P("Box", 4f, -22f, 0f, 1.0f));
            m.props.Add(P("Box", 5.4f, -22.3f, 30f, 0.9f));
            m.props.Add(P("Crate_Wooden", -8f, 0f, 15f, 1.3f));
            m.props.Add(P("Crate", 22f, 24f, -10f, 1.2f));
            m.props.Add(P("Barrel", 26f, 20f, 0f, 1.1f));
            m.props.Add(P("Trashbag", -30f, -26f, 0f, 0.7f));
            m.props.Add(P("Jerrycan", -29f, -24f, 70f, 0.6f));

            m.spawnCT = V(28, -28, 31, -28, 28, -25, 31, -25, 29.5f, -31);
            m.spawnT = V(-28, 28, -31, 28, -28, 25, -31, 25, -29.5f, 31);
            m.siteA = new Vector3(18, 0, -18);
            m.siteB = new Vector3(-20, 0, 16);
            m.waypoints = V(
                -30, -30, -12, -30, 4, -30, 20, -30, 30, -30,
                -30, -18, -12, -18, 4, -18, 12, -18, 20, -18, 30, -18,
                -30, -12, -12, -12, -6, -12, 4, -12, 12, -12, 22, -12, 30, -12,
                -30, 0, -12, 0, -6, 0, 2, 0, 10, 0, 22, 0, 30, 0,
                -30, 10, -26, 10, -12, 10, -6, 10, 12, 10, 22, 10, 30, 10,
                -30, 22, -14, 22, -4, 22, 8, 22, 18, 22, 30, 22,
                -30, 30, -16, 30, 0, 30, 14, 30, 30, 30);
            return m;
        }

        // ---------------------------------------------------------------- aim_map
        public static MapDef AimMap()
        {
            var m = new MapDef { id = "aim_map", display = "Aim Arena", worldSize = new Vector2(44, 26), groundTex = 5 };
            m.brushes.Add(B(0, -0.25f, 0, 46, 0.5f, 28, m.groundTex));
            Perimeter(m, 0);

            // Coberturas simétricas
            m.brushes.Add(B(-8f, 0.6f, -4f, 8f, 1.2f, 1.2f, 3));
            m.brushes.Add(B(8f, 0.6f, -4f, 8f, 1.2f, 1.2f, 3));
            m.brushes.Add(B(-8f, 0.6f, 4f, 8f, 1.2f, 1.2f, 3));
            m.brushes.Add(B(8f, 0.6f, 4f, 8f, 1.2f, 1.2f, 3));
            m.brushes.Add(B(0f, 1.0f, 0f, 2.4f, 2.0f, 2.4f, 1));
            m.brushes.Add(B(-14f, 0.8f, 0f, 1.2f, 1.6f, 6f, 2));
            m.brushes.Add(B(14f, 0.8f, 0f, 1.2f, 1.6f, 6f, 2));

            m.props.Add(P("Crate_Wooden", -4f, -8f, 20f, 1.3f));
            m.props.Add(P("Crate_Wooden", 4f, 8f, -30f, 1.3f));
            m.props.Add(P("Barrel", -16f, -9f, 0f, 1.1f));
            m.props.Add(P("Barrel", 16f, 9f, 0f, 1.1f));
            m.props.Add(P("Crate", 0f, -10f, 12f, 1.2f));
            m.props.Add(P("Crate", 0f, 10f, -12f, 1.2f));

            m.spawnCT = V(-19, -3, -19, 0, -19, 3, -21, -1.5f, -21, 1.5f);
            m.spawnT = V(19, -3, 19, 0, 19, 3, 21, -1.5f, 21, 1.5f);
            m.siteA = new Vector3(0, 0, -8);
            m.siteB = new Vector3(0, 0, 8);
            m.siteRadius = 6f;
            m.waypoints = V(
                -18, -8, -12, -8, -6, -8, 0, -8, 6, -8, 12, -8, 18, -8,
                -18, 0, -12, 0, -6, 0, 3.2f, 0, 6, 0, 12, 0, 18, 0,
                -18, 8, -12, 8, -6, 8, 0, 8, 6, 8, 12, 8, 18, 8);
            return m;
        }

        public static MapDef Get(int index)
        {
            switch (Mathf.Clamp(index, 0, 2))
            {
                case 0: return Warehouse();
                case 1: return Dustyard();
                default: return AimMap();
            }
        }
    }
}
