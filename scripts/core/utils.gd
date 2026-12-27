## Utilidades compartidas del juego: constantes de equipo/estado, raycasts
## con oclusion por humo y helpers de formato. Clase estatica (sin instancias).
class_name Utils


# ---------------------------------------------------------------------------
# Equipos
# ---------------------------------------------------------------------------
const TEAM_CT := 0
const TEAM_T := 1

# ---------------------------------------------------------------------------
# Tipos de granada
# ---------------------------------------------------------------------------
const GRENADE_HE := 0
const GRENADE_FLASH := 1
const GRENADE_SMOKE := 2

# ---------------------------------------------------------------------------
# Estados del C4
# ---------------------------------------------------------------------------
const BOMB_CARRIED := 0
const BOMB_DROPPED := 1
const BOMB_PLANTING := 2
const BOMB_PLANTED := 3
const BOMB_DEFUSING := 4
const BOMB_DEFUSED := 5
const BOMB_EXPLODED := 6

# ---------------------------------------------------------------------------
# Modos de juego / plugins de servidor
# ---------------------------------------------------------------------------
const MODE_BOMB := "bomb"
const MODE_DEATHMATCH := "deathmatch"
const MODE_MIX := "mix"
const MODE_CTF := "capture_the_flag"

const DIFF_EASY := "easy"
const DIFF_MEDIUM := "medium"
const DIFF_HARD := "hard"

const DIFFICULTIES := [DIFF_EASY, DIFF_MEDIUM, DIFF_HARD]

# Multiplicadores de dano por zona del cuerpo (estilo CS:GO):
#  cabeza = one-shot con rifle/sniper (muy alto con pistola), pecho 100%,
#  estomago 115%, brazos 75%, piernas 60%.
# "torso" y "limbs" se mantienen como alias de compatibilidad.
const ZONE_HEAD := "head"
const ZONE_CHEST := "chest"
const ZONE_STOMACH := "stomach"
const ZONE_ARMS := "arms"
const ZONE_LEGS := "legs"
const ZONE_TORSO := "torso"   # alias -> pecho (codigo viejo)
const ZONE_LIMBS := "limbs"   # alias -> piernas (codigo viejo)
const ZONE_MULT := {
        ZONE_HEAD: 4.0,
        ZONE_CHEST: 1.0,
        ZONE_STOMACH: 1.15,
        ZONE_ARMS: 0.75,
        ZONE_LEGS: 0.6,
        ZONE_TORSO: 1.0,
        ZONE_LIMBS: 0.6,
}


static func zone_mult(zone: String) -> float:
        return float(ZONE_MULT.get(zone, 1.0))


## Formatea segundos como m:ss (para timers de ronda).
static func fmt_time(seconds: float) -> String:
        var s := int(maxf(seconds, 0.0))
        return "%d:%02d" % [s / 60, s % 60]


## Raycast contra el mundo. Mascara 1 (geometria) y opcionalmente 4 (hitboxes).
## Devuelve {"hit": bool, "pos": Vector3, "normal": Vector3, "collider": Object}
static func world_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3,
                exclude_rids: Array = [], hit_areas: bool = false) -> Dictionary:
        var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4, exclude_rids)
        q.collide_with_areas = hit_areas
        var res := space.intersect_ray(q)
        if res.is_empty():
                return {"hit": false, "pos": to, "normal": Vector3.UP, "collider": null}
        return {
                "hit": true,
                "pos": res.position,
                "normal": res.normal,
                "collider": res.collider,
        }


## Indica si la linea de vision entre dos puntos esta despejada de geometria
## (los jugadores NO bloquean la vision; el humo si, ver mas abajo).
static func vision_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
        var q := PhysicsRayQueryParameters3D.create(from, to, 1)
        var res := space.intersect_ray(q)
        if not res.is_empty():
                return false
        return not segment_hits_smoke(from, to)


## Detecta si el segmento a-b atraviesa alguna zona de humo activa.
static func segment_hits_smoke(a: Vector3, b: Vector3) -> bool:
        var ab := b - a
        var len_sq := ab.length_squared()
        if len_sq < 0.0001:
                return false
        for z in GameEvents.smoke_zones:
                var t: float = clampf((Vector3(z.pos) - a).dot(ab) / len_sq, 0.0, 1.0)
                var closest := a + ab * t
                if closest.distance_to(Vector3(z.pos)) < float(z.radius):
                        return true
        return false


## Escapa un texto para mostrarlo en una sola linea (chat / nombres).
static func sanitize_text(text: String, max_len: int = 24) -> String:
        var out := text.strip_edges().replace("\n", " ").replace("\r", "")
        if out.length() > max_len:
                out = out.substr(0, max_len)
        return out
