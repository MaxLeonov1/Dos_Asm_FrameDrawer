.model tiny
.code
org 100h

; === Constants ===
TL_CHAR     equ 0C9h
TR_CHAR     equ 0BBh
BL_CHAR     equ 0C8h
BR_CHAR     equ 0BCh
HORZ_CHAR   equ 0CDh
VERT_CHAR   equ 0BAh

start:
    jmp main

; =============================================================
; Reads  the command line arguments length and offset from the PSP
; Entry: DS -> PSP
; Exit:  AX = Adjusted length of the string, 
;        SI = Offset (82h)
; Exp:   NONE
; Destr: NONE
; =============================================================
GetCMDString proc
    xor ax, ax
    mov al, ds:[80h]    ; get str len

    cmp al, 1           ; return if <= 1 space
    jbe no_args

    dec al              ; ignore 1 space
    mov si, 82h         ; start at 82h (space ignored)
    ret

no_args:
    xor ax, ax          
    ret
GetCMDString endp

; =============================================================
; Draws a centered frame on the screen
; Entry: Stack: [bp+8] Color, [bp+6] StartRow, [bp+4] Width;
; Exit:  SP is incremented by 6
; Expr:  DF = 0
;        ES = 0B800h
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
    mov al, TL_CHAR
    stosw
    mov cx, [bp+4]      
    sub cx, 2
    mov al, HORZ_CHAR
    rep stosw
    mov al, TR_CHAR
    stosw

    ; === Sides ===
    mov cx, 3           ; height           
draw_sides:
    mov al, VERT_CHAR
    add bx, 160
    mov di, bx
    stosw
    mov dx, [bp+4]      ; width
    sub dx, 2           ; width - 2
    shl dx, 1           ; (width - 2)*2
    add di, dx
    stosw
    loop draw_sides

    ; === Bottom ===
    add bx, 160
    mov di, bx
    mov al, BL_CHAR
    stosw
    mov cx, [bp+4]      
    sub cx, 2
    mov al, HORZ_CHAR
    rep stosw
    mov al, BR_CHAR
    stosw

    pop dx di cx bx ax bp
    ret 6
DrawFrame endp

; =============================================================
; Prints a centered string to the screen
; Entry: Stack: [bp+10] Row number, [bp+8] Color, [bp+6] Length, [bp+4] String offset;
; Exit:  NONE
; Expr:  DF = 0
;        ES = 0B800h
; Destr: NONE   (all registers are stored)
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
    jcxz done_print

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
    ; === Set Vid Seg ===
    mov ax, 0B800h
    mov es, ax
    
    ; === CLS ===
    xor di, di
    mov cx, 80 * 25
    mov ax, 0720h       
    rep stosw

    call GetCMDString
    
    cmp ax, 0           
    je do_exit

    push si             ; address
    push ax             ; length

    mov bx, ax          
    add bx, 4           ; width = length + 4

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