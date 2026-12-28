using System.Collections.Generic;
using UnityEngine;

namespace BrokeStrike
{
    /// <summary>Localización Auto / EN / ES / PT.</summary>
    public static class Loc
    {
        static Dictionary<string, string> _cur;
        public static string Language = "EN";

        static readonly Dictionary<string, string> EN = new Dictionary<string, string>
        {
            {"play","PLAY"},{"servers","SERVERS"},{"locker","LOCKER"},{"settings","SETTINGS"},{"quit","QUIT"},
            {"back","BACK"},{"deploy","DEPLOY"},{"offline_play","PLAY OFFLINE"},{"create_server","CREATE SERVER"},
            {"join_code","JOIN BY CODE"},{"map","MAP"},{"mode","MODE"},{"difficulty","DIFFICULTY"},{"bots","BOTS"},
            {"camera","CAMERA"},{"fps_1","1st Person"},{"fps_3","3rd Person"},{"team","TEAM"},{"operator","OPERATOR"},
            {"primary","PRIMARY WEAPON"},{"secondary","SECONDARY"},{"spray","SPRAY"},{"ready","READY"},
            {"mode_defuse","Defuse (Classic)"},{"mode_dm","Deathmatch"},{"mode_aim","Aim Practice"},
            {"easy","Easy"},{"medium","Medium"},{"hard","Hard"},
            {"room_name","ROOM NAME"},{"room_code","CODE"},{"players","PLAYERS"},{"join","JOIN"},{"refresh","REFRESH"},
            {"server_hint","Server code format: BRK-XXXX"},{"connecting","Connecting..."},{"offline","Offline"},
            {"crosshair","CROSSHAIR"},{"keybinds","KEYBINDS"},{"audio","AUDIO"},{"language","LANGUAGE"},
            {"fullscreen","FULLSCREEN"},{"sens","MOUSE SENSITIVITY"},{"volume_master","MASTER"},{"volume_sfx","SFX"},
            {"volume_ui","UI"},{"dynamic","DYNAMIC"},{"press_key","Press a key..."},{"reset","RESET"},
            {"hp","HP"},{"armor","ARMOR"},{"ammo_res","/"},{"reload","RELOADING"},{"planting","PLANTING"},
            {"defusing","DEFUSING"},{"loot_prompt","[E] Open backpack / Loot"},{"backpack","BACKPACK"},
            {"take","TAKE"},{"close","CLOSE"},{"empty","EMPTY"},
            {"score","SCORE"},{"ping","PING"},{"player","PLAYER"},{"dead","DEAD"},{"alive","ALIVE"},
            {"paused","PAUSED"},{"resume","RESUME"},{"leave_match","LEAVE MATCH"},
            {"spectating","SPECTATING"},{"round_ct","CT WINS THE ROUND"},{"round_t","T WINS THE ROUND"},
            {"match_ct","CT WINS THE MATCH"},{"match_t","T WINS THE MATCH"},{"draw","DRAW"},
            {"bomb_planted","THE BOMB HAS BEEN PLANTED"},{"bomb_defused","BOMB DEFUSED"},
            {"loading","LOADING"},{"loading_map","Loading map"},{"you_died","YOU DIED"},
            {"respawn_in","Respawn in"},{"waiting_players","Waiting for players..."},
            {"start","START"},{"enter_code","Enter server code"},{"connect","CONNECT"},{"cancel","CANCEL"},
            {"crouch","CROUCH"},{"stand","STAND"},{"cam_mode","CAM"},{"locked_freeze","ROUND STARTS IN"},
            {"select_server","Select a server"},{"name","NAME"},{"open","OPEN"}
        };
        static readonly Dictionary<string, string> ES = new Dictionary<string, string>
        {
            {"play","JUGAR"},{"servers","SERVIDORES"},{"locker","CASILLERO"},{"settings","AJUSTES"},{"quit","SALIR"},
            {"back","VOLVER"},{"deploy","DESPLIEGUE"},{"offline_play","JUGAR OFFLINE"},{"create_server","CREAR SERVIDOR"},
            {"join_code","UNIRSE POR CÓDIGO"},{"map","MAPA"},{"mode","MODO"},{"difficulty","DIFICULTAD"},{"bots","BOTS"},
            {"camera","CÁMARA"},{"fps_1","1ra Persona"},{"fps_3","3ra Persona"},{"team","EQUIPO"},{"operator","OPERADOR"},
            {"primary","ARMA PRIMARIA"},{"secondary","SECUNDARIA"},{"spray","SPRAY"},{"ready","LISTO"},
            {"mode_defuse","Defuse (Clásico)"},{"mode_dm","Deathmatch"},{"mode_aim","Práctica de puntería"},
            {"easy","Fácil"},{"medium","Medio"},{"hard","Difícil"},
            {"room_name","NOMBRE DE SALA"},{"room_code","CÓDIGO"},{"players","JUGADORES"},{"join","UNIRSE"},{"refresh","ACTUALIZAR"},
            {"server_hint","Formato del código: BRK-XXXX"},{"connecting","Conectando..."},{"offline","Offline"},
            {"crosshair","MIRA"},{"keybinds","CONTROLES"},{"audio","AUDIO"},{"language","IDIOMA"},
            {"fullscreen","PANTALLA COMPLETA"},{"sens","SENSIBILIDAD"},{"volume_master","GENERAL"},{"volume_sfx","EFECTOS"},
            {"volume_ui","INTERFAZ"},{"dynamic","DINÁMICA"},{"press_key","Presioná una tecla..."},{"reset","REINICIAR"},
            {"hp","VIDA"},{"armor","CHALECO"},{"ammo_res","/"},{"reload","RECARGANDO"},{"planting","PLANTANDO"},
            {"defusing","DESACTIVANDO"},{"loot_prompt","[E] Abrir mochila / Lootear"},{"backpack","MOCHILA"},
            {"take","TOMAR"},{"close","CERRAR"},{"empty","VACÍA"},
            {"score","PUNTOS"},{"ping","PING"},{"player","JUGADOR"},{"dead","MUERTO"},{"alive","VIVO"},
            {"paused","PAUSA"},{"resume","CONTINUAR"},{"leave_match","ABANDONAR PARTIDA"},
            {"spectating","ESPECTANDO"},{"round_ct","CT GANA LA RONDA"},{"round_t","T GANA LA RONDA"},
            {"match_ct","CT GANA LA PARTIDA"},{"match_t","T GANA LA PARTIDA"},{"draw","EMPATE"},
            {"bomb_planted","LA BOMBA FUE PLANTADA"},{"bomb_defused","BOMBA DESACTIVADA"},
            {"loading","CARGANDO"},{"loading_map","Cargando mapa"},{"you_died","MORISTE"},
            {"respawn_in","Respawn en"},{"waiting_players","Esperando jugadores..."},
            {"start","INICIAR"},{"enter_code","Ingresá el código del servidor"},{"connect","CONECTAR"},{"cancel","CANCELAR"},
            {"crouch","AGACHADO"},{"stand","DE PIE"},{"cam_mode","CÁM"},{"locked_freeze","LA RONDA EMPIEZA EN"},
            {"select_server","Elegí un servidor"},{"name","NOMBRE"},{"open","ABRIR"}
        };
        static readonly Dictionary<string, string> PT = new Dictionary<string, string>
        {
            {"play","JOGAR"},{"servers","SERVIDORES"},{"locker","ARMÁRIO"},{"settings","AJUSTES"},{"quit","SAIR"},
            {"back","VOLTAR"},{"deploy","IMPLANTAÇÃO"},{"offline_play","JOGAR OFFLINE"},{"create_server","CRIAR SERVIDOR"},
            {"join_code","ENTRAR POR CÓDIGO"},{"map","MAPA"},{"mode","MODO"},{"difficulty","DIFICULDADE"},{"bots","BOTS"},
            {"camera","CÂMERA"},{"fps_1","1ª Pessoa"},{"fps_3","3ª Pessoa"},{"team","EQUIPE"},{"operator","OPERADOR"},
            {"primary","ARMA PRIMÁRIA"},{"secondary","SECUNDÁRIA"},{"spray","SPRAY"},{"ready","PRONTO"},
            {"mode_defuse","Defuse (Clássico)"},{"mode_dm","Deathmatch"},{"mode_aim","Treino de mira"},
            {"easy","Fácil"},{"medium","Médio"},{"hard","Difícil"},
            {"room_name","NOME DA SALA"},{"room_code","CÓDIGO"},{"players","JOGADORES"},{"join","ENTRAR"},{"refresh","ATUALIZAR"},
            {"server_hint","Formato do código: BRK-XXXX"},{"connecting","Conectando..."},{"offline","Offline"},
            {"crosshair","MIRA"},{"keybinds","CONTROLES"},{"audio","ÁUDIO"},{"language","IDIOMA"},
            {"fullscreen","TELA CHEIA"},{"sens","SENSIBILIDADE"},{"volume_master","GERAL"},{"volume_sfx","EFEITOS"},
            {"volume_ui","INTERFACE"},{"dynamic","DINÂMICA"},{"press_key","Pressione uma tecla..."},{"reset","REINICIAR"},
            {"hp","VIDA"},{"armor","COLETE"},{"ammo_res","/"},{"reload","RECARREGANDO"},{"planting","PLANTANDO"},
            {"defusing","DESARMANDO"},{"loot_prompt","[E] Abrir mochila / Saquear"},{"backpack","MOCHILA"},
            {"take","PEGAR"},{"close","FECHAR"},{"empty","VAZIA"},
            {"score","PONTOS"},{"ping","PING"},{"player","JOGADOR"},{"dead","MORTO"},{"alive","VIVO"},
            {"paused","PAUSA"},{"resume","CONTINUAR"},{"leave_match","SAIR DA PARTIDA"},
            {"spectating","ESPECTANDO"},{"round_ct","CT GANHA A RODADA"},{"round_t","T GANHA A RODADA"},
            {"match_ct","CT GANHA A PARTIDA"},{"match_t","T GANHA A PARTIDA"},{"draw","EMPATE"},
            {"bomb_planted","A BOMBA FOI PLANTADA"},{"bomb_defused","BOMBA DESARMADA"},
            {"loading","CARREGANDO"},{"loading_map","Carregando mapa"},{"you_died","VOCÊ MORREU"},
            {"respawn_in","Respawn em"},{"waiting_players","Aguardando jogadores..."},
            {"start","INICIAR"},{"enter_code","Digite o código do servidor"},{"connect","CONECTAR"},{"cancel","CANCELAR"},
            {"crouch","AGACHADO"},{"stand","EM PÉ"},{"cam_mode","CÂM"},{"locked_freeze","A RODADA COMEÇA EM"},
            {"select_server","Escolha um servidor"},{"name","NOME"},{"open","ABRIR"}
        };

        public static void SetLanguage(string code)
        {
            Language = string.IsNullOrEmpty(code) ? "EN" : code.ToUpperInvariant();
            if (Language == "ES") _cur = ES;
            else if (Language == "PT") _cur = PT;
            else if (Language == "AUTO")
            {
                var sys = Application.systemLanguage;
                if (sys == SystemLanguage.Spanish) _cur = ES;
                else if (sys == SystemLanguage.Portuguese) _cur = PT;
                else _cur = EN;
            }
            else _cur = EN;
        }

        public static string T(string key)
        {
            if (_cur != null && _cur.ContainsKey(key)) return _cur[key];
            if (EN.ContainsKey(key)) return EN[key];
            return key;
        }
    }
}
