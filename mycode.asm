.model small
.stack 100h

.data
    ; --- Atributos de color en modo texto (INTACTOS) ---
    ATTR_SNAKE  EQU 0Ah         ; Verde brillante
    ATTR_HEAD   EQU 0Eh         ; Amarillo brillante
    ATTR_FOOD   EQU 0Ch         ; Rojo brillante (comida)
    ATTR_HUD    EQU 0Fh         ; Blanco brillante
    ATTR_BOX    EQU 08h         ; Gris oscuro para borde del cartel
    CHAR_BLOCK  EQU 0DBh        ; Bloque solido ASCII 219
    CHAR_FOOD   EQU 0FEh        ; Cuadrado grande centrado ASCII 254 (comida)

    ; --- Direcciones con valores positivos (INTACTAS) ---
    DIR_RIGHT   EQU 0
    DIR_LEFT    EQU 1
    DIR_DOWN    EQU 2
    DIR_UP      EQU 3

    cur_dir     DB DIR_RIGHT
    next_dir    DB DIR_RIGHT

    ; --- Buffer circular de la serpiente (INTACTO) ---
    snake_buf   DW 512 DUP(0)
    head_idx    DW 0
    tail_idx    DW 0
    grew_flag   DB 0

    ; --- Puntaje y textos del HUD superior (INTACTOS) ---
    score       DW 0
    txt_title   DB 'QBASIC NIBBLES'
    LEN_TITLE   EQU 14
    txt_score   DB 'SCORE: 0000'
    LEN_SCORE   EQU 11

    ; --- Textos de pantalla INICIO (INTACTOS) ---
    txt_start   DB 'PRESS ENTER TO START'
    LEN_START   EQU 20

    ; --- Textos de pantalla GAME OVER (INTACTOS) ---
    txt_go      DB 'GAME OVER'
    LEN_GO      EQU 9
    txt_fscore  DB 'FINAL SCORE: 0000'
    LEN_FSCORE  EQU 17
    txt_retry   DB 'PRESS ENTER TO PLAY AGAIN'
    LEN_RETRY   EQU 25

.code
Main proc
    MOV AX, @data
    MOV DS, AX
    CLD

    MOV AX, 0003h
    INT 10h

    ; Ocultar cursor
    MOV AH, 01h
    MOV CX, 2607h
    INT 10h

    MOV AX, 0B800h
    MOV ES, AX

    ; --- PANTALLA DE INICIO (TITULO + ENTER PARA EMPEZAR) (INTACTA) ---
    CALL show_start_screen

wait_start_key:
    MOV AH, 00h
    INT 16h

    CMP AL, 0Dh                 ; Tecla ENTER -> comenzar partida
    JE start_new_game
    CMP AL, 1Bh                 ; Tecla ESC -> salir
    JE exit_game
    JMP wait_start_key

start_new_game:
    ; Reiniciar estado de la partida (INTACTO)
    MOV score, 0
    MOV cur_dir, DIR_RIGHT
    MOV next_dir, DIR_RIGHT
    MOV grew_flag, 0

    MOV AX, 0003h
    INT 10h

    ; Ocultar cursor
    MOV AH, 01h
    MOV CX, 2607h
    INT 10h

    MOV AX, 0B800h
    MOV ES, AX

    CALL draw_hud
    CALL init_snake
    CALL spawn_food

    MOV BP, 1

game_loop:
    ; 1. Revisar teclado en cualquier momento (respuesta instantanea INTACTA)
    MOV AH, 01h
    INT 16h
    JZ check_cadence

drain_keys:
    MOV AH, 00h
    INT 16h

    CMP AL, 1Bh                 ; ESC para salir
    JE exit_game

    CALL update_dir_from_key

    MOV AH, 01h
    INT 16h
    JNZ drain_keys

check_cadence:
    DEC BP
    JNZ move_now
    MOV BP, 4

move_now:
    ; 2. Obtener posicion actual y aplicar direccion (INTACTO)
    MOV AL, next_dir
    MOV cur_dir, AL

    MOV BX, head_idx
    MOV SI, snake_buf[BX]
    MOV DI, SI

    CMP AL, DIR_RIGHT
    JE step_right
    CMP AL, DIR_LEFT
    JE step_left
    CMP AL, DIR_DOWN
    JE step_down

    ; --- DIR_UP ---
    SUB DI, 160
    CMP DI, 160
    JB lose_game
    JMP check_body_hit

step_down:
    ADD DI, 160
    CMP DI, 4000
    JAE lose_game
    JMP check_body_hit

step_left:
    MOV AX, SI
    XOR DX, DX
    MOV CX, 160
    DIV CX
    CMP DX, 0
    JE lose_game
    SUB DI, 2
    JMP check_body_hit

step_right:
    MOV AX, SI
    XOR DX, DX
    MOV CX, 160
    DIV CX
    CMP DX, 158
    JE lose_game
    ADD DI, 2

check_body_hit:
    ; 3. Revisar si la cabeza choco con alguna parte de su cuerpo (INTACTO)
    CMP BYTE PTR ES:[DI+1], ATTR_SNAKE
    JE lose_game

    ; Revisar si la nueva celda destino (DI) tiene la comida (INTACTO)
    CMP BYTE PTR ES:[DI], CHAR_FOOD
    JNE paint_step
    MOV grew_flag, 1
    INC score
    CALL update_score_display
    CALL sfx_eat                ; Efecto 1: 1 pulso corto al comer
    CALL spawn_food

paint_step:
    ; 4. Convertir cabeza anterior (SI) en cuerpo verde (INTACTO)
    MOV AH, ATTR_SNAKE
    MOV AL, CHAR_BLOCK
    MOV ES:[SI], AX

    ; 5. Dibujar nueva cabeza (DI) amarilla (INTACTO)
    ADD BX, 2
    AND BX, 1022
    MOV head_idx, BX
    MOV snake_buf[BX], DI

    MOV AH, ATTR_HEAD
    MOV ES:[DI], AX

    ; 6. Borrar cola anterior (solo si no acaba de comer) (INTACTO)
    CMP grew_flag, 1
    JE skip_tail_erase

    MOV BX, tail_idx
    MOV SI, snake_buf[BX]
    MOV AX, 0020h
    MOV ES:[SI], AX

    ADD BX, 2
    AND BX, 1022
    MOV tail_idx, BX
    JMP game_loop

skip_tail_erase:
    MOV grew_flag, 0
    JMP game_loop

lose_game:
    ; Marcar cabeza actual en rojo al chocar (INTACTO)
    MOV AH, 0Ch
    MOV AL, CHAR_BLOCK
    MOV ES:[SI], AX

    CALL sfx_lose               ; Efecto 2: rafaga de 3 pitidos de alerta al perder

    CALL show_game_over

wait_restart_key:
    MOV AH, 00h
    INT 16h

    CMP AL, 0Dh                 ; Tecla ENTER -> repetir partida
    JE start_new_game
    CMP AL, 1Bh                 ; Tecla ESC -> salir
    JE exit_game
    JMP wait_restart_key

exit_game:
    MOV AX, 0003h
    INT 10h
    MOV AX, 4C00h
    INT 21h
Main endp

; ==============================================================================
; EFECTOS DE SONIDO DE BIOS (DOS PATRONES DISTINTOS SIN FRENAR EL JUEGO)
; ==============================================================================
bios_beep proc near
    PUSH AX
    PUSH BX
    MOV AH, 0Eh
    MOV AL, 07h                 ; Caracter BEL (campana BIOS)
    MOV BH, 00h
    INT 10h
    POP BX
    POP AX
    ret
bios_beep endp

; Efecto 1: Pulso unico rapido al comer comida
sfx_eat proc near
    CALL bios_beep
    ret
sfx_eat endp

; Efecto 2: Alerta de 3 pitidos consecutivos al perder (Game Over)
sfx_lose proc near
    PUSH AX
    PUSH CX
    PUSH DX

    CALL bios_beep

    MOV CX, 0001h
    MOV DX, 86A0h               ; ~100 ms
    MOV AH, 86h
    INT 15h

    CALL bios_beep

    MOV CX, 0001h
    MOV DX, 86A0h               ; ~100 ms
    MOV AH, 86h
    INT 15h

    CALL bios_beep

    POP DX
    POP CX
    POP AX
    ret
sfx_lose endp

; ==============================================================================
; PANTALLA DE INICIO (TITULO CENTRADO + PRESS ENTER TO START) (INTACTA)
; ==============================================================================
show_start_screen proc near
    MOV DI, 9 * 160 + 46
    MOV CX, 34
    MOV AH, ATTR_BOX
    MOV AL, 0C4h
    REP STOSW

    MOV DI, 15 * 160 + 46
    MOV CX, 34
    MOV AH, ATTR_BOX
    MOV AL, 0C4h
    REP STOSW

    LEA SI, txt_title
    MOV DI, 11 * 160 + 66
    MOV CX, LEN_TITLE
    MOV AH, 0Eh
print_start_title:
    LODSB
    STOSW
    LOOP print_start_title

    LEA SI, txt_start
    MOV DI, 13 * 160 + 60
    MOV CX, LEN_START
    MOV AH, 0Fh
print_start_prompt:
    LODSB
    STOSW
    LOOP print_start_prompt

    ret
show_start_screen endp

; ==============================================================================
; PANTALLA CENTRAL DE GAME OVER CON MARCADOR FINAL Y REINICIO (INTACTA)
; ==============================================================================
show_game_over proc near
    MOV BX, 9 * 160 + 46
    MOV DX, 7
clear_box_row:
    MOV DI, BX
    MOV CX, 34
    MOV AX, 0020h
    REP STOSW
    ADD BX, 160
    DEC DX
    JNZ clear_box_row

    MOV DI, 9 * 160 + 46
    MOV CX, 34
    MOV AH, ATTR_BOX
    MOV AL, 0C4h
    REP STOSW

    MOV DI, 15 * 160 + 46
    MOV CX, 34
    MOV AH, ATTR_BOX
    MOV AL, 0C4h
    REP STOSW

    LEA SI, txt_go
    MOV DI, 10 * 160 + 70
    MOV CX, LEN_GO
    MOV AH, 0Ch
print_go:
    LODSB
    STOSW
    LOOP print_go

    LEA SI, txt_fscore
    MOV DI, 12 * 160 + 62
    MOV CX, LEN_FSCORE
    MOV AH, 0Eh
print_fscore:
    LODSB
    STOSW
    LOOP print_fscore

    MOV AX, score
    MOV BX, 10
    MOV CX, 4
    MOV DI, 12 * 160 + 94
fscore_digits:
    XOR DX, DX
    DIV BX
    ADD DL, '0'
    MOV DH, 0Eh
    MOV ES:[DI], DX
    SUB DI, 2
    LOOP fscore_digits

    LEA SI, txt_retry
    MOV DI, 14 * 160 + 54
    MOV CX, LEN_RETRY
    MOV AH, 0Fh
print_retry:
    LODSB
    STOSW
    LOOP print_retry

    ret
show_game_over endp

; ==============================================================================
; DIBUJAR TITULO (ARRIBA IZQUIERDA) Y MARCADOR (ARRIBA DERECHA) (INTACTO)
; ==============================================================================
draw_hud proc near
    LEA SI, txt_title
    MOV DI, 2
    MOV CX, LEN_TITLE
    MOV AH, ATTR_HUD
hud_left:
    LODSB
    STOSW
    LOOP hud_left

    LEA SI, txt_score
    MOV DI, 136
    MOV CX, LEN_SCORE
    MOV AH, ATTR_HUD
hud_right:
    LODSB
    STOSW
    LOOP hud_right
    ret
draw_hud endp

; ==============================================================================
; ACTUALIZAR LOS 4 DIGITOS DEL MARCADOR EN MEMORIA DE VIDEO (INTACTO)
; ==============================================================================
update_score_display proc near
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH DI

    MOV AX, score
    MOV BX, 10
    MOV CX, 4
    MOV DI, 156
score_digit_loop:
    XOR DX, DX
    DIV BX
    ADD DL, '0'
    MOV DH, ATTR_HUD
    MOV ES:[DI], DX
    SUB DI, 2
    LOOP score_digit_loop

    POP DI
    POP DX
    POP CX
    POP BX
    POP AX
    ret
update_score_display endp

; ==============================================================================
; GENERAR UN SOLO TROZO DE COMIDA ALEATORIO EN CELDA LIBRE (INTACTO)
; ==============================================================================
spawn_food proc near
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH DI

    MOV AH, 00h
    INT 1Ah

    MOV BX, head_idx
    MOV AX, snake_buf[BX]
    ADD AX, DX

    XOR DX, DX
    MOV BX, 1920
    DIV BX
    SHL DX, 1
    ADD DX, 160
    MOV DI, DX

search_free_cell:
    MOV AL, ES:[DI]
    CMP AL, 00h
    JE put_food_here
    CMP AL, 20h
    JE put_food_here

    ADD DI, 2
    CMP DI, 4000
    JL search_free_cell
    MOV DI, 160
    JMP search_free_cell

put_food_here:
    MOV AH, ATTR_FOOD
    MOV AL, CHAR_FOOD
    MOV ES:[DI], AX

    POP DI
    POP DX
    POP CX
    POP BX
    POP AX
    ret
spawn_food endp

; ==============================================================================
; INICIALIZAR SERPIENTE EN EL CENTRO (INTACTO)
; ==============================================================================
init_snake proc near
    MOV snake_buf[0], 1990
    MOV snake_buf[2], 1992
    MOV snake_buf[4], 1994
    MOV snake_buf[6], 1996
    MOV snake_buf[8], 1998
    MOV tail_idx, 0
    MOV head_idx, 8

    MOV AH, ATTR_SNAKE
    MOV AL, CHAR_BLOCK
    MOV SI, 0
    MOV CX, 4
init_s:
    MOV DI, snake_buf[SI]
    MOV ES:[DI], AX
    ADD SI, 2
    LOOP init_s

    MOV DI, 1998
    MOV AH, ATTR_HEAD
    MOV ES:[DI], AX
    ret
init_snake endp

; ==============================================================================
; ACTUALIZAR DIRECCION SEGUN TECLA LEIDA (FLECHAS + WASD) (INTACTO)
; ==============================================================================
update_dir_from_key proc near
    CMP AH, 48h
    JE k_up
    CMP AL, 'w'
    JE k_up
    CMP AL, 'W'
    JE k_up

    CMP AH, 50h
    JE k_down
    CMP AL, 's'
    JE k_down
    CMP AL, 'S'
    JE k_down

    CMP AH, 4Bh
    JE k_left
    CMP AL, 'a'
    JE k_left
    CMP AL, 'A'
    JE k_left

    CMP AH, 4Dh
    JE k_right
    CMP AL, 'd'
    JE k_right
    CMP AL, 'D'
    JE k_right
    ret

k_up:
    CMP cur_dir, DIR_DOWN
    JE k_done
    MOV next_dir, DIR_UP
    ret
k_down:
    CMP cur_dir, DIR_UP
    JE k_done
    MOV next_dir, DIR_DOWN
    ret
k_left:
    CMP cur_dir, DIR_RIGHT
    JE k_done
    MOV next_dir, DIR_LEFT
    ret
k_right:
    CMP cur_dir, DIR_LEFT
    JE k_done
    MOV next_dir, DIR_RIGHT
k_done:
    ret
update_dir_from_key endp

End Main