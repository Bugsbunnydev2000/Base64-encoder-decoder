; What's you looking at for? you can write your own base64 encoder/decoder in python with 15-20 line of code idiot .

; ------------------- Code -------------------


; asm64_base64.asm — Base64 encoder/decoder in x86-64 NASM (Linux, syscalls only)
; Build: nasm -felf64 src/asm64_base64.asm -o build.o && ld -o asm64-base64 build.o
; Usage: ./asm64-base64            -> encode
;        ./asm64-base64 -e         -> encode
;        ./asm64-base64 -d         -> decode
; Reads from STDIN, writes to STDOUT. Exits 0 on success, 1 on error.


BITS 64
GLOBAL _start

%define SYS_READ   0
%define SYS_WRITE  1
%define SYS_EXIT   60

SECTION .data
b64tab: db "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
; dec_table: 256-byte lookup (0..63), 0xFE='=', 0xFF=invalid, 0xFD=whitespace to skip
dec_table:
; 0..255 initialized:
%assign i 0
%rep 256
    db 0FFh
%assign i i+1
%endrep

whitespace_chars: db 9,10,13,32    ; \t \n \r space
ws_len equ $-whitespace_chars

usage_msg: db "Usage: asm64-base64 [-e|-d]  (reads stdin, writes stdout)",10
usage_len equ $-usage_msg

SECTION .bss
inbuf:    resb 4096
outbuf:   resb 6144    ; enough for encoded output of 4/3 + padding
quad:     resb 4

SECTION .text

; ------------------- helpers -------------------
; write_all(rdi=fd, rsi=buf, rdx=len)
write_all:
    push rbx
.wloop:
    cmp rdx, 0
    je .done
    mov rax, SYS_WRITE
    syscall
    cmp rax, 0
    jle .err
    add rsi, rax
    sub rdx, rax
    jmp .wloop
.err:
    mov rdi, 1
    mov rax, SYS_EXIT
    syscall
.done:
    pop rbx
    ret

; memcmp(rdi=a, rsi=b, rdx=n) -> returns ZF=1 if equal, rax=0 if equal, 1 otherwise
memcmp:
    xor rax, rax
.mcloop:
    cmp rdx, 0
    je .eq
    mov bl, [rdi]
    mov cl, [rsi]
    cmp bl, cl
    jne .ne
    inc rdi
    inc rsi
    dec rdx
    jmp .mcloop
.eq:
    xor rax, rax
    ret
.ne:
    mov rax, 1
    ret

; init_dec_table(): set valid mappings + '=' and whitespace
init_dec_table:
    push rbx
    ; fill for 'A'-'Z' -> 0..25
    mov rcx, 26
    xor rbx, rbx
    mov rdi, dec_table
    ; We'll set explicit ranges
    ; 'A'..'Z'
    mov rax, 'A'
.Aloop:
    mov byte [dec_table + rax], bl
    inc bl
    inc rax
    loop .Aloop
    ; 'a'..'z' -> 26..51
    mov rcx, 26
    mov bl, 26
    mov rax, 'a'
.al:
    mov byte [dec_table + rax], bl
    inc bl
    inc rax
    loop .al
    ; '0'..'9' -> 52..61
    mov rcx, 10
    mov bl, 52
    mov rax, '0'
.numl:
    mov byte [dec_table + rax], bl
    inc bl
    inc rax
    loop .numl
    ; '+' -> 62, '/' -> 63
    mov byte [dec_table + '+'], 62
    mov byte [dec_table + '/'], 63
    ; '=' -> 0xFE
    mov byte [dec_table + '='], 0FEh
    ; whitespace -> 0xFD
    mov rcx, ws_len
    mov rsi, whitespace_chars
.wsloop:
    movzx eax, byte [rsi]
    mov byte [dec_table + rax], 0FDh
    inc rsi
    loop .wsloop

    pop rbx
    ret

; ------------------- encoder -------------------
; encode_stdin_to_stdout()
encode_main:
    ; read loop
.read:
    mov rax, SYS_READ
    xor rdi, rdi            ; fd=0
    lea rsi, [rel inbuf]
    mov rdx, 4096
    syscall
    cmp rax, 0
    jl .exit1
    je .exit0
    ; rax = bytes_read
    mov r8, rax             ; total
    xor rcx, rcx            ; i=0
    lea rsi, [rel inbuf]    ; inptr
    lea rdi, [rel outbuf]   ; outptr
.loop3:
    mov rax, r8
    sub rax, rcx
    cmp rax, 3
    jb .tail
    ; load b0,b1,b2
    movzx ebx, byte [rsi + rcx]
    movzx edx, byte [rsi + rcx + 1]
    movzx ebp, byte [rsi + rcx + 2]

    ; s0 = b0 >> 2
    mov eax, ebx
    shr eax, 2
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi], al

    ; s1 = ((b0 & 3) << 4) | (b1 >> 4)
    mov eax, ebx
    and eax, 3
    shl eax, 4
    mov esi, edx
    shr esi, 4
    or eax, esi
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi+1], al

    ; s2 = ((b1 & 0xF) << 2) | (b2 >> 6)
    mov eax, edx
    and eax, 0x0F
    shl eax, 2
    mov esi, ebp
    shr esi, 6
    or eax, esi
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi+2], al

    ; s3 = b2 & 0x3F
    mov eax, ebp
    and eax, 0x3F
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi+3], al

    add rdi, 4
    add rcx, 3
    jmp .loop3

.tail:
    mov rax, r8
    sub rax, rcx
    cmp rax, 0
    je .write
    cmp rax, 1
    je .one
    ; two bytes
    ; b0,b1
    movzx ebx, byte [rsi + rcx]
    movzx edx, byte [rsi + rcx + 1]
    ; s0
    mov eax, ebx
    shr eax, 2
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi], al
    ; s1
    mov eax, ebx
    and eax, 3
    shl eax, 4
    mov esi, edx
    shr esi, 4
    or eax, esi
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi+1], al
    ; s2
    mov eax, edx
    and eax, 0x0F
    shl eax, 2
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi+2], al
    ; padding
    mov byte [rdi+3], '='
    add rdi, 4
    jmp .write

.one:
    movzx ebx, byte [rsi + rcx]
    ; s0
    mov eax, ebx
    shr eax, 2
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi], al
    ; s1
    mov eax, ebx
    and eax, 3
    shl eax, 4
    movzx eax, byte [rel b64tab + rax]
    mov byte [rdi+1], al
    mov byte [rdi+2], '='
    mov byte [rdi+3], '='
    add rdi, 4

.write:
    ; bytes to write = outptr - outbuf
    lea rax, [rel outbuf]
    mov rbx, rdi
    sub rbx, rax
    mov rdx, rbx
    mov rdi, 1
    lea rsi, [rel outbuf]
    call write_all
    jmp .read

.exit0:
    xor rdi, rdi
    mov rax, SYS_EXIT
    syscall
.exit1:
    mov rdi, 1
    mov rax, SYS_EXIT
    syscall

; ------------------- decoder -------------------
; decode_stdin_to_stdout()
decode_main:
    ; initialize table
    call init_dec_table
    ; state: gather 4 sextets (or paddings) into quad buffer, then write 1-3 bytes
    xor r12, r12          ; count in quad (0..4)

.read_d:
    mov rax, SYS_READ
    xor rdi, rdi
    lea rsi, [rel inbuf]
    mov rdx, 4096
    syscall
    cmp rax, 0
    jl .d_err
    je .flush             ; EOF
    mov r8, rax
    xor rcx, rcx
    lea rbx, [rel inbuf]
.proc:
    cmp rcx, r8
    je .out_and_read
    movzx eax, byte [rbx + rcx]
    inc rcx
    movzx edx, byte [rel dec_table + rax]
    cmp dl, 0FDh          ; whitespace
    je .proc
    cmp dl, 0FFh          ; invalid
    je .d_err
    ; store into quad
    mov byte [rel quad + r12], dl
    inc r12
    cmp r12, 4
    jne .proc
    ; we have 4 items in quad -> emit 1..3 bytes
    ; check paddings
    mov al, [rel quad+0]
    mov bl, [rel quad+1]
    mov cl, [rel quad+2]
    mov dl, [rel quad+3]

    ; byte0 = (a<<2) | (b>>4)
    mov esi, eax
    shl esi, 2
    mov edi, ebx
    shr edi, 4
    or esi, edi
    mov byte [rel outbuf], sil
    mov r9, 1              ; produced count

    ; if c != PAD (0xFE): byte1
    cmp cl, 0FEh
    je .emit1
    mov esi, ebx
    and esi, 0x0F
    shl esi, 4
    mov edi, ecx
    shr edi, 2
    or esi, edi
    mov byte [rel outbuf+1], sil
    inc r9
    ; if d != PAD: byte2
    cmp dl, 0FEh
    je .emit2
    mov esi, ecx
    and esi, 0x03
    shl esi, 6
    mov edi, edx
    or esi, edi
    mov byte [rel outbuf+2], sil
    inc r9
.emit2:
.emit1:
    ; write r9 bytes
    mov rdi, 1
    lea rsi, [rel outbuf]
    mov rdx, r9
    call write_all
    xor r12, r12           ; reset quad count
    jmp .proc

.out_and_read:
    jmp .read_d

.flush:
    ; if there's leftover (shouldn't be valid), error unless it's 0
    cmp r12, 0
    jne .d_err
    xor rdi, rdi
    mov rax, SYS_EXIT
    syscall

.d_err:
    mov rdi, 1
    mov rax, SYS_EXIT
    syscall

; ------------------- entry & arg parse -------------------
_start:
    ; RDI=argc, RSI=argv
    mov rbx, rdi           ; argc
    mov r10, rsi           ; argv
    cmp rbx, 1
    jle .do_encode         ; no args => encode
    ; check argv[1]
    mov rsi, [r10 + 8]     ; argv[1]
    ; compare to "-d"
    mov rdi, rel str_d
    mov rdx, 3
    call memcmp
    cmp rax, 0
    je .do_decode
    ; compare to "-e"
    mov rsi, [r10 + 8]
    mov rdi, rel str_e
    mov rdx, 3
    call memcmp
    cmp rax, 0
    je .do_encode
    ; unknown -> print usage to stdout and exit 1
    mov rax, SYS_WRITE
    mov rdi, 1
    mov rsi, rel usage_msg
    mov rdx, usage_len
    syscall
    mov rdi, 1
    mov rax, SYS_EXIT
    syscall

.do_encode:
    jmp encode_main
.do_decode:
    jmp decode_main

SECTION .rodata
str_d: db "-d",0
str_e: db "-e",0
