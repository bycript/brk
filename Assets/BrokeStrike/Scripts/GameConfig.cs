using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Config global, definiciones de armas, paletas de uniformes y metadatos de mapas.</summary>
    public static class GameConfig
    {
        // Paleta visual estilo Rockstar
        public static readonly Color C_BG0 = Hex("#0b0b0c");
        public static readonly Color C_BG1 = Hex("#141416");
        public static readonly Color C_CARD = Hex("#1b1b1e");
        public static readonly Color C_BORDER = Hex("#2e2e33");
        public static readonly Color C_TEXT = Hex("#ffffff");
        public static readonly Color C_TEXT2 = Hex("#9ea0a6");
        public static readonly Color C_AMBER = Hex("#fcaf17");
        public static readonly Color C_RED = Hex("#e53935");
        public static readonly Color C_CT = new Color(0.35f, 0.55f, 0.85f);
        public static readonly Color C_T = new Color(0.90f, 0.65f, 0.25f);

        public static Color Hex(string hex)
        {
            hex = hex.TrimStart('#');
            byte r = byte.Parse(hex.Substring(0, 2), System.Globalization.NumberStyles.HexNumber);
            byte g = byte.Parse(hex.Substring(2, 2), System.Globalization.NumberStyles.HexNumber);
            byte b = byte.Parse(hex.Substring(4, 2), System.Globalization.NumberStyles.HexNumber);
            return new Color32(r, g, b, 255);
        }

        // ---------------- Modos de juego ----------------
        public enum GameMode { Defuse = 0, Deathmatch = 1, AimPractice = 2 }
        public enum Difficulty { Easy = 0, Medium = 1, Hard = 2 }
        public enum Team { None = 0, CT = 1, T = 2 }

        // ---------------- Armas ----------------
        public enum WeaponClass { Primary, Secondary, Knife, Grenade, C4 }
        public enum WeaponId { None = 0, AK47 = 1, M4 = 2, MP5 = 3, AWP = 4, USP = 5, Glock = 6, Deagle = 7, Knife = 8, HE = 9, Flash = 10, Smoke = 11, C4 = 12 }

        public class WeaponDef
        {
            public WeaponId id;
            public string name;
            public string display;
            public WeaponClass wclass;
            public string model;           // prefab en Resources/Models/Weapons
            public float dmg;
            public float rpm;
            public int mag;
            public int reserve;
            public float reloadTime;
            public float baseSpread;       // radianes
            public float bloomPerShot;
            public float bloomMax;
            public float recoilV;          // kick vertical por disparo (grados)
            public float recoilH;
            public float bulletDropG;      // gravedad efectiva del proyectil (arco visible)
            public float tracerSpeed;
            public float range;
            public bool scoped;
            public float scopeFov;
            public float throwVelLong;
            public float throwVelLob;
            public float fuse;
            public string fireSnd, magOutSnd, magInSnd, slideSnd, drySnd;
        }

        public static readonly Dictionary<WeaponId, WeaponDef> Weapons = BuildWeapons();

        static Dictionary<WeaponId, WeaponDef> BuildWeapons()
        {
            var d = new Dictionary<WeaponId, WeaponDef>();
            d[WeaponId.AK47] = new WeaponDef
            {
                id = WeaponId.AK47, name = "w_ak47", display = "AK-47", wclass = WeaponClass.Primary,
                model = "Rifle_AK47", dmg = 27f, rpm = 600f, mag = 30, reserve = 90, reloadTime = 2.4f,
                baseSpread = 0.016f, bloomPerShot = 0.008f, bloomMax = 0.05f, recoilV = 1.5f, recoilH = 0.45f,
                bulletDropG = 26f, tracerSpeed = 330f, range = 220f,
                fireSnd = "rifle_fire", magOutSnd = "rifle_magout", magInSnd = "rifle_magin", slideSnd = "rifle_slide", drySnd = "rifle_dry"
            };
            d[WeaponId.M4] = new WeaponDef
            {
                id = WeaponId.M4, name = "w_m4", display = "M4A4", wclass = WeaponClass.Primary,
                model = "Rifle", dmg = 25f, rpm = 666f, mag = 30, reserve = 90, reloadTime = 2.3f,
                baseSpread = 0.013f, bloomPerShot = 0.007f, bloomMax = 0.045f, recoilV = 1.25f, recoilH = 0.4f,
                bulletDropG = 24f, tracerSpeed = 340f, range = 220f,
                fireSnd = "smg_fire", magOutSnd = "rifle_magout", magInSnd = "rifle_magin", slideSnd = "rifle_bolt", drySnd = "rifle_dry"
            };
            d[WeaponId.MP5] = new WeaponDef
            {
                id = WeaponId.MP5, name = "w_mp5", display = "MP5-SD", wclass = WeaponClass.Primary,
                model = "SMG_MP5", dmg = 21f, rpm = 800f, mag = 30, reserve = 120, reloadTime = 2.1f,
                baseSpread = 0.011f, bloomPerShot = 0.006f, bloomMax = 0.04f, recoilV = 0.85f, recoilH = 0.3f,
                bulletDropG = 22f, tracerSpeed = 330f, range = 160f,
                fireSnd = "smg_fire", magOutSnd = "rifle_magout", magInSnd = "rifle_magin", slideSnd = "rifle_bolt", drySnd = "rifle_dry"
            };
            d[WeaponId.AWP] = new WeaponDef
            {
                id = WeaponId.AWP, name = "w_awp", display = "AWP", wclass = WeaponClass.Primary,
                model = "Sniper", dmg = 112f, rpm = 41f, mag = 5, reserve = 30, reloadTime = 3.2f,
                baseSpread = 0.0008f, bloomPerShot = 0.02f, bloomMax = 0.06f, recoilV = 3.2f, recoilH = 0.6f,
                bulletDropG = 14f, tracerSpeed = 420f, range = 300f, scoped = true, scopeFov = 20f,
                fireSnd = "sniper_fire", magOutSnd = "sniper_magout", magInSnd = "sniper_magin", slideSnd = "sniper_bolt2", drySnd = "sniper_dry"
            };
            d[WeaponId.USP] = new WeaponDef
            {
                id = WeaponId.USP, name = "w_usp", display = "USP-S", wclass = WeaponClass.Secondary,
                model = "Pistol", dmg = 24f, rpm = 352f, mag = 12, reserve = 36, reloadTime = 2.2f,
                baseSpread = 0.012f, bloomPerShot = 0.010f, bloomMax = 0.05f, recoilV = 1.1f, recoilH = 0.35f,
                bulletDropG = 22f, tracerSpeed = 300f, range = 120f,
                fireSnd = "pistol_fire", magOutSnd = "pistol_magout", magInSnd = "pistol_magin", slideSnd = "pistol_slide", drySnd = "pistol_dry"
            };
            d[WeaponId.Glock] = new WeaponDef
            {
                id = WeaponId.Glock, name = "w_glock", display = "Glock-18", wclass = WeaponClass.Secondary,
                model = "Pistol_Glock", dmg = 20f, rpm = 400f, mag = 20, reserve = 60, reloadTime = 2.1f,
                baseSpread = 0.014f, bloomPerShot = 0.009f, bloomMax = 0.05f, recoilV = 0.95f, recoilH = 0.32f,
                bulletDropG = 22f, tracerSpeed = 300f, range = 120f,
                fireSnd = "pistol_fire", magOutSnd = "pistol_magout", magInSnd = "pistol_magin", slideSnd = "pistol_slide", drySnd = "pistol_dry"
            };
            d[WeaponId.Deagle] = new WeaponDef
            {
                id = WeaponId.Deagle, name = "w_deagle", display = "Desert Eagle", wclass = WeaponClass.Secondary,
                model = "Pistol_Deagle", dmg = 40f, rpm = 230f, mag = 7, reserve = 21, reloadTime = 2.4f,
                baseSpread = 0.010f, bloomPerShot = 0.016f, bloomMax = 0.06f, recoilV = 2.4f, recoilH = 0.5f,
                bulletDropG = 20f, tracerSpeed = 320f, range = 140f,
                fireSnd = "pistol_fire", magOutSnd = "pistol_magout", magInSnd = "pistol_magin", slideSnd = "pistol_slide", drySnd = "pistol_dry"
            };
            d[WeaponId.Knife] = new WeaponDef
            {
                id = WeaponId.Knife, name = "w_knife", display = "Tactical Knife", wclass = WeaponClass.Knife,
                model = "Knife_Grab3D_CC0", dmg = 35f, rpm = 160f, mag = 0, reserve = 0, reloadTime = 0f,
                baseSpread = 0f, bloomPerShot = 0f, bloomMax = 0f, recoilV = 0f, recoilH = 0f,
                bulletDropG = 0f, tracerSpeed = 0f, range = 2.0f,
                fireSnd = "knife_swing", magOutSnd = "", magInSnd = "", slideSnd = "knife_stab", drySnd = ""
            };
            d[WeaponId.HE] = new WeaponDef
            {
                id = WeaponId.HE, name = "w_he", display = "HE Grenade", wclass = WeaponClass.Grenade,
                model = "Grenade", dmg = 98f, rpm = 0f, mag = 1, reserve = 0, reloadTime = 0f,
                baseSpread = 0f, bloomPerShot = 0f, bloomMax = 0f, recoilV = 0f, recoilH = 0f,
                bulletDropG = 0f, tracerSpeed = 0f, range = 0f, throwVelLong = 17f, throwVelLob = 8f, fuse = 1.8f,
                fireSnd = "he_explode", magOutSnd = "", magInSnd = "", slideSnd = "", drySnd = ""
            };
            d[WeaponId.Flash] = new WeaponDef
            {
                id = WeaponId.Flash, name = "w_flash", display = "Flashbang", wclass = WeaponClass.Grenade,
                model = "Grenade_Flash", dmg = 0f, rpm = 0f, mag = 1, reserve = 0, reloadTime = 0f,
                baseSpread = 0f, bloomPerShot = 0f, bloomMax = 0f, recoilV = 0f, recoilH = 0f,
                bulletDropG = 0f, tracerSpeed = 0f, range = 0f, throwVelLong = 17f, throwVelLob = 8f, fuse = 1.5f,
                fireSnd = "flash_pop", magOutSnd = "", magInSnd = "", slideSnd = "", drySnd = ""
            };
            d[WeaponId.Smoke] = new WeaponDef
            {
                id = WeaponId.Smoke, name = "w_smoke", display = "Smoke Grenade", wclass = WeaponClass.Grenade,
                model = "Grenade_Smoke", dmg = 0f, rpm = 0f, mag = 1, reserve = 0, reloadTime = 0f,
                baseSpread = 0f, bloomPerShot = 0f, bloomMax = 0f, recoilV = 0f, recoilH = 0f,
                bulletDropG = 0f, tracerSpeed = 0f, range = 0f, throwVelLong = 15f, throwVelLob = 7f, fuse = 2.2f,
                fireSnd = "smoke_release", magOutSnd = "", magInSnd = "", slideSnd = "", drySnd = ""
            };
            d[WeaponId.C4] = new WeaponDef
            {
                id = WeaponId.C4, name = "w_c4", display = "C4 Explosive", wclass = WeaponClass.C4,
                model = "AmmoBox", dmg = 0f, rpm = 0f, mag = 0, reserve = 0, reloadTime = 0f,
                baseSpread = 0f, bloomPerShot = 0f, bloomMax = 0f, recoilV = 0f, recoilH = 0f,
                bulletDropG = 0f, tracerSpeed = 0f, range = 0f,
                fireSnd = "c4_plant", magOutSnd = "", magInSnd = "", slideSnd = "", drySnd = ""
            };
            return d;
        }

        public static string FireSound(WeaponId id)
        {
            WeaponDef w; return Weapons.TryGetValue(id, out w) ? w.fireSnd : "";
        }

        // ---------------- Operadores (humanos reales riggeados, variantes de uniforme) ----------------
        public class OperatorDef
        {
            public string id, nameKey, display;
            public Team team;
            public Color bodyTint;
            public Color gearTint;
            public string showcase;
        }

        public static readonly OperatorDef[] Operators = new OperatorDef[]
        {
            new OperatorDef { id="ct_urban",  nameKey="op_ct_urban",  display="CT Urban Ranger",  team=Team.CT, bodyTint=new Color(0.62f,0.72f,0.85f), gearTint=new Color(0.35f,0.42f,0.55f), showcase="Soldier_CT_TinyStrike" },
            new OperatorDef { id="ct_desert", nameKey="op_ct_desert", display="CT Desert Recon",  team=Team.CT, bodyTint=new Color(1.05f,0.92f,0.62f), gearTint=new Color(0.78f,0.66f,0.42f), showcase="Soldier_Magdump_CCBY4" },
            new OperatorDef { id="ct_black",  nameKey="op_ct_black",  display="CT Night Ops",     team=Team.CT, bodyTint=new Color(0.32f,0.34f,0.40f), gearTint=new Color(0.18f,0.18f,0.22f), showcase="" },
            new OperatorDef { id="t_urban",   nameKey="op_t_urban",   display="T Urban Militia",  team=Team.T,  bodyTint=new Color(0.72f,0.72f,0.52f), gearTint=new Color(0.45f,0.48f,0.34f), showcase="Soldier_T_TinyStrike" },
            new OperatorDef { id="t_desert",  nameKey="op_t_desert",  display="T Desert Irregular", team=Team.T, bodyTint=new Color(1.10f,0.86f,0.52f), gearTint=new Color(0.70f,0.55f,0.32f), showcase="" },
            new OperatorDef { id="t_black",   nameKey="op_t_black",   display="T Red Cell",       team=Team.T,  bodyTint=new Color(0.48f,0.30f,0.30f), gearTint=new Color(0.26f,0.16f,0.16f), showcase="" },
        };

        public static OperatorDef OpById(string id)
        {
            foreach (var o in Operators) if (o.id == id) return o;
            return Operators[0];
        }

        // ---------------- Mapas ----------------
        public static readonly string[] MapNames = { "de_warehouse", "de_dustyard", "aim_map" };
        public static readonly string[] MapDisplays = { "Warehouse", "Dust Yard", "Aim Arena" };
        public static readonly string[] MapTips =
        {
            "TIP: Hold CTRL to crouch - release to stand up.",
            "TIP: Aim for the head - zones change the damage.",
            "TIP: Press V to toggle 1st/3rd person camera.",
            "TIP: Loot fallen players with E to take their gear.",
            "TIP: Right click throws a short grenade lob.",
            "TIP: The sniper zoom only opens with right click."
        };

        public static int RoundsToWin = 8;
        public static float RoundTime = 115f;
        public static float BombTime = 40f;
        public static float PlantTime = 3.2f;
        public static float DefuseTime = 5f;
        public static float FreezeTime = 3f;
        public static float RoundEndTime = 4f;
        public static int DmKillTarget = 30;
        public static float RespawnTime = 3f;
    }
}
