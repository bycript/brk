## Overlay de mira telescopica del sniper (estilo CS:GO / AWP).
## Interior transparente con reticula fina; el exterior se tapa con quads
## negros + arco de borde (el "recorte" circular del visor).
## El zoom lo setea el HUD via `zoom_stage` (1 = 1x, 2 = 2x).
extends Control

## Etapa de zoom: 1 = mira 1x, 2 = mira 2x (recorte mas chico).
var zoom_stage := 1


func _draw() -> void:
        var vsize := get_viewport_rect().size
        var center := vsize * 0.5
        var radius := vsize.y * 0.46
        if zoom_stage == 2:
                radius = vsize.y * 0.34
        # Viñeta interna sutil (profundidad de lente).
        draw_circle(center, radius * 0.985, Color(0, 0, 0, 0.05))
        draw_circle(center, radius * 0.955, Color(0, 0, 0, 0.04))
        # Reticula fina: cruz completa + mil-dots.
        var line := Color(0.04, 0.04, 0.04, 0.95)
        var lw := 1.6
        draw_line(center + Vector2(-radius, 0), center + Vector2(radius, 0), line, lw)
        draw_line(center + Vector2(0, -radius), center + Vector2(0, radius), line, lw)
        for i in range(1, 7):
                var off := radius * 0.125 * i
                var tick := 4.0 if i % 2 == 0 else 2.5
                draw_line(center + Vector2(off, -tick), center + Vector2(off, tick), line, lw)
                draw_line(center + Vector2(-off, -tick), center + Vector2(-off, tick), line, lw)
                draw_line(center + Vector2(-tick, off), center + Vector2(tick, off), line, lw)
                draw_line(center + Vector2(-tick, -off), center + Vector2(tick, -off), line, lw)
        draw_circle(center, 1.1, Color(0.05, 0.05, 0.05, 1.0))
        # Anillo del borde del vidrio.
        draw_arc(center, radius + 3.5, 0.0, TAU, 96, Color(0.10, 0.10, 0.10, 1.0), 3.0)
        # Marco negro alrededor del circulo (quads + borde curvo).
        var black := Color(0.0, 0.0, 0.0, 1.0)
        draw_rect(Rect2(Vector2(0, 0), Vector2(vsize.x, maxf(0.0, center.y - radius))), black)
        draw_rect(Rect2(Vector2(0, center.y + radius),
                        Vector2(vsize.x, maxf(0.0, vsize.y - center.y - radius))), black)
        draw_rect(Rect2(Vector2(0, center.y - radius),
                        Vector2(maxf(0.0, center.x - radius), radius * 2.0)), black)
        draw_rect(Rect2(Vector2(center.x + radius, center.y - radius),
                        Vector2(maxf(0.0, vsize.x - center.x - radius), radius * 2.0)), black)
        for i in 96:
                var a0 := TAU * i / 96.0
                var a1 := TAU * (i + 1) / 96.0
                var p0 := center + Vector2(cos(a0), sin(a0)) * (radius + 2.0)
                var p1 := center + Vector2(cos(a1), sin(a1)) * (radius + 2.0)
                draw_line(p0, p1, black, 9.0)
