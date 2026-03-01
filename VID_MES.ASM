.model tiny
.code
org 100h

start:
    jmp main

; === Global Vars ===
; Default frame characters: TL, TR, BL, BR, HORZ, VERT
frame_chars db 0C9h, 0BBh, 0C8h, 0BCh, 0CDh, 0BAh 
msg_ptr     dw 0
msg_len     dw 0

; =============================================================
; Parses command line arguments, acting as a dispatcher
; Entry: DS -> PSP (80h - length, 81h - tail)
; Exit:  msg_ptr, msg_len, frame_chars (if they are updated)
; Destr: AX, BX, CX, DX, SI, DI
; =============================================================
ParseCMD proc
    mov cl, ds:[80h]    ; get cmd length
    xor ch, ch
    cmp cx, 0
    je parse_done

    mov si, 81h         ; cmd line offset
next_token:
    call SkipSpaces
    cmp cx, 0
    je parse_done

    cmp byte ptr [si], '-'
    jne not_a_flag      ; skip if doesn't start with '-'

    inc si              ; skip '-'
    dec cx
    cmp cx, 0
    je parse_done

    mov al, [si]        ; read flag char
    inc si
    dec cx

    cmp al, 's'
    jne check_m
    call ParseFlagS
    jmp next_token

check_m:
    cmp al, 'm'
    jne not_a_flag      ; unknown flag - skip
    call ParseFlagM
    jmp next_token

not_a_flag:
    call SkipWord
    jmp next_token

parse_done:
    ret
ParseCMD endp

; =============================================================
; Parses the -s flag arguments (6 frame characters)
; Entry: SI -> Position after 's', CX -> Remaining length
; Exit:  frame_chars updated, SI/CX point to next token
; Destr: AX, BX, CX, SI, DI
; =============================================================
ParseFlagS proc
    mov bx, 6
    mov di, offset frame_chars
read_s_loop:
    call SkipSpaces
    cmp cx, 0
    je s_done
    mov al, [si]
    mov [di], al
    inc di
    inc si
    dec cx
    dec bx
    jnz read_s_loop
s_done:
    ret
ParseFlagS endp

; =============================================================
; Parses the -m flag argument
; Entry: SI -> Position after 'm', CX -> Remaining length
; Exit:  msg_ptr, msg_len updated if valid quote found
; Destr: AX, CX, DX, SI
; =============================================================
ParseFlagM proc
    call SkipSpaces
    cmp cx, 0
    je mes_done

    cmp byte ptr [si], '"'
    jne mes_done

    inc si              ; skip '"'
    dec cx
    mov [msg_ptr], si
    xor dx, dx          ; length counter

mes_loop:
    cmp cx, 0           ; cmd line end check
    je mes_end
    mov al, [si]
    cmp al, '"'         ; checking for '"'
    je mes_end
    inc dx
    inc si
    dec cx
    jmp mes_loop

mes_end:
    mov [msg_len], dx   ; saving length
    cmp cx, 0
    je mes_done
    inc si              ; skip '"'
    dec cx

mes_done:
    ret
ParseFlagM endp

; =============================================================
; Skips space characters in the string
; Entry: SI -> Current position, CX -> Remaining length
; Exit:  SI -> First non-space char, CX -> Updated length
; Destr: SI, CX
; =============================================================
SkipSpaces proc
skip_loop:
    cmp cx, 0
    je skip_done
    cmp byte ptr [si], ' '
    jne skip_done
    inc si
    dec cx
    jmp skip_loop
skip_done:
    ret
SkipSpaces endp

; =============================================================
; Skips characters until a space is found
; Entry: SI -> Current position, CX -> Remaining length
; Exit:  SI -> First space char (or end), CX -> Updated length
; Destr: SI, CX
; =============================================================
SkipWord proc
skip_w_loop:
    cmp cx, 0
    je skip_w_done
    cmp byte ptr [si], ' '
    je skip_w_done
    inc si
    dec cx
    jmp skip_w_loop
skip_w_done:
    ret
SkipWord endp

; =============================================================
; Draws a centered frame on the screen using frame_chars array
; Entry: Stack: [bp+8] Color, [bp+6] StartRow, [bp+4] Width
; Exit:  SP is incremented by 6
; Exp:   DF = 0, ES = 0B800h
; Destr: NONE (all registers are stored)
; =============================================================
DrawFrame proc
    push bp
    mov bp, sp
    push ax bx cx di dx

    mov ax, [bp+6]      ; row
    mov bx, 160
    mul bx              
    
    ; === Centring ===
    mov dx, [bp+4]      ; width
    shr dx, 1           ; width/2
    mov bx, 40
    sub bx, dx          ; 40 - width/2          
    shl bx, 1           ; (40 - width/2)*2
    add ax, bx          ; centring
    
    mov di, ax
    mov bx, ax 

    xor ax, ax
    mov ah, [bp+8]      ; color       

    ; === Top ===
    mov al, [frame_chars + 0] ; TL
    stosw
    mov cx, [bp+4]      
    sub cx, 2
    mov al, [frame_chars + 4] ; HORZ
    rep stosw
    mov al, [frame_chars + 1] ; TR
    stosw

    ; === Sides ===
    mov cx, 3           ; height           
draw_sides:
    mov al, [frame_chars + 5] ; VERT
    add bx, 160
    mov di, bx
    stosw
    mov dx, [bp+4]      ; width
    sub dx, 2           ; width - 2
    shl dx, 1           ; (width - 2)*2
    add di, dx
    mov al, [frame_chars + 5] ; VERT
    stosw
    loop draw_sides

    ; === Bottom ===
    add bx, 160
    mov di, bx
    mov al, [frame_chars + 2] ; BL
    stosw
    mov cx, [bp+4]      
    sub cx, 2
    mov al, [frame_chars + 4] ; HORZ
    rep stosw
    mov al, [frame_chars + 3] ; BR
    stosw

    pop dx di cx bx ax bp
    ret 6
DrawFrame endp

; =============================================================
; Prints a centered string to the screen
; Entry: Stack: [bp+10] Row, [bp+8] Color, [bp+6] Length, [bp+4] Offset
; Exit:  NONE
; Exp:   DF = 0, ES = 0B800h
; Destr: NONE (all registers are stored)
; =============================================================
PrintString proc
    push bp
    mov bp, sp
    push si di ax bx cx dx

    mov ax, [bp+10]     ; row
    mov bx, 160
    mul bx              
    mov di, ax

    mov ax, [bp+6]      ; length
    shr ax, 1           ; length/2
    mov dx, 40          
    sub dx, ax          ; 40 - length/2
    shl dx, 1           ; (40 - length/2)*2
    add di, dx          ; centring

    mov si, [bp+4]      ; address
    mov cx, [bp+6]      ; length
    cmp cx, 0
    je done_print

    xor ax, ax
    mov ah, [bp+8]      ; color                 

print_loop:
    lodsb        
    stosw               
    loop print_loop

done_print:
    pop dx cx bx ax di si bp
    ret
PrintString endp

; ========== MAIN ==========

main:
    ; === Set Video Segment ===
    mov ax, 0B800h
    mov es, ax
    
    ; === Clear Screen ===
    xor di, di
    mov cx, 80 * 25
    mov ax, 0720h       
    rep stosw

    call ParseCMD
    
    mov ax, [msg_len]
    cmp ax, 0           
    je do_exit          ; Exit if no message was provided

    mov si, [msg_ptr]

    push si             ; address
    push ax             ; length

    mov bx, ax          
    add bx, 4           ; Frame width = message length + 4

    push 07h            ; color
    push 5              ; row
    push bx             ; width
    call DrawFrame
    
    pop ax              ; restore length
    pop si              ; restore address
    
    push 7              ; row
    push 07h            ; color
    push ax             ; length
    push si             ; address
    call PrintString
    add sp, 8           

do_exit:
    mov ax, 4C00h       
    int 21h

end start