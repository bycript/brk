## Vista previa en vivo del crosshair para el editor de Settings.
## Replica el dibujado del HUD (lineas + contorno + punto) usando los valores
## actuales de SettingsManager; se redibuja con queue_redraw() al cambiar.
extends Control


func _ready() -> void:
        SettingsManager.settings_changed.connect(queue_redraw)


func _draw() -> void:
        var c := size * 0.5
        var color: Color = SettingsManager.cross_color
        var size_l: float = SettingsManager.cross_size
        var thick: float = maxf(SettingsManager.cross_thickness, 1.0)
        var gap: float = SettingsManager.cross_gap
        var outline: bool = SettingsManager.cross_outline
        var dot_only: bool = SettingsManager.cross_preset == "dot"
        var tshape: bool = SettingsManager.cross_preset == "tshape"
        # Fondo de prueba (gris oscuro con gradiente sutil).
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.17, 0.19))
        draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * 0.5, size.y)), Color(0.20, 0.21, 0.23))

        var arms := [
                [Vector2(-thick * 0.5, -gap - size_l), Vector2(thick * 0.5, -gap), true],
                [Vector2(-thick * 0.5, gap), Vector2(thick * 0.5, gap + size_l), true],
                [Vector2(-gap - size_l, -thick * 0.5), Vector2(-gap, thick * 0.5), true],
                [Vector2(gap, -thick * 0.5), Vector2(gap + size_l, thick * 0.5), true],
        ]
        for i in arms.size():
                var a: Array = arms[i]
                if dot_only or (tshape and i == 0) or size_l <= 0.5:
                        continue
                var p0: Vector2 = c + a[0]
                var p1: Vector2 = c + a[1]
                if outline:
                        draw_rect(Rect2(p0 - Vector2(1, 1), (p1 - p0) + Vector2(2, 2)),
                                        Color(0, 0, 0, 0.85))
                draw_rect(Rect2(p0, p1 - p0), color)
        # Punto central.
        if SettingsManager.cross_dot:
                var half := maxf(thick * 0.6, 1.0)
                if outline:
                        draw_rect(Rect2(c + Vector2(-half - 1, -half - 1),
                                        Vector2(half * 2 + 2, half * 2 + 2)), Color(0, 0, 0, 0.85))
                draw_rect(Rect2(c + Vector2(-half, -half), Vector2(half * 2, half * 2)), color)
