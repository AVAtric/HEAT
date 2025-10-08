; HEAT Compiler - Fully Generic Multi-statement
; CSV now defines parameter types (num/str)

default rel

%define SYS_open   0x2000005
%define SYS_read   0x2000003
%define SYS_write  0x2000004
%define SYS_close  0x2000006
%define SYS_exit   0x2000001

section __TEXT,__cstring
csv_file: db "cmd_map.csv", 0
hdr: db "default rel",10,"global _main",10,"section __TEXT,__cstring",10,"nl_str: db 10",10
hdr_len equ $-hdr
code_hdr: db "section __TEXT,__text",10,"_main:",10,"    xor eax, eax",10
code_hdr_len equ $-code_hdr

str_label: db "str"
str_label_len equ $-str_label
str_def: db ": db "
str_def_len equ $-str_def
str_len_label: db "_len equ $-str"
str_len_label_len equ $-str_len_label

quote: db 34
newline: db 10
err: db "Error",10
err_len equ $-err

section __DATA,__bss
csv_buf:     resb 4096
csv_len:     resq 1
inbuf:       resb 4096
outbuf:      resb 4096

cmd_count:   resq 1
cmd_tokens:  resb 1024       ; 64 commands * 16 bytes  <-- CHANGE
cmd_param_types: resb 64     ; 64 commands  <-- CHANGE
cmd_tmpls:   resq 64         ; 64 commands  <-- CHANGE
cmd_tmpl_lens: resq 64       ; 64 commands  <-- CHANGE

label_count:     resq 1          ; Number of labels found
label_names:     resb 512        ; 32 labels * 16 bytes each
label_positions: resq 32         ; Code position for each label
label_used:      resb 32         ; Track which labels are actually used

str_count:   resq 1
str_ptrs:    resq 16
str_lens:    resq 16

save_param:  resq 1
save_plen:   resq 1
input_pos:   resq 1
input_len:   resq 1
current_str_id: resq 1

section __TEXT,__text
global _main
_main:
    mov     eax, SYS_open
    lea     rdi, [rel csv_file]
    xor     esi, esi
    xor     edx, edx
    syscall
    test    eax, eax
    js      .fail
    mov     edi, eax
    mov     eax, SYS_read
    lea     rsi, [rel csv_buf]
    mov     edx, 4096
    syscall
    mov     [rel csv_len], rax
    mov     eax, SYS_close
    syscall

    call    parse_csv

    mov     eax, SYS_read
    xor     edi, edi
    lea     rsi, [rel inbuf]
    mov     edx, 4096
    syscall
    test    eax, eax
    jle     .fail
    
    mov     [rel input_len], rax
    mov     qword [rel str_count], 0
    mov     qword [rel current_str_id], 0

    call    collect_strings

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel hdr]
    mov     edx, hdr_len
    syscall

    call    output_string_defs

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel code_hdr]
    mov     edx, code_hdr_len
    syscall

    mov     qword [rel input_pos], 0
    mov     qword [rel current_str_id], 0

    call    collect_labels
    call    generate_code

.success:
    xor     edi, edi
    mov     eax, SYS_exit
    syscall

.fail:
    mov     eax, SYS_write
    mov     edi, 2
    lea     rsi, [rel err]
    mov     edx, err_len
    syscall
    mov     edi, 1
    mov     eax, SYS_exit
    syscall

parse_csv:
    push    rbx
    push    r12
    push    r13
    push    r14

    lea     r12, [rel csv_buf]
    mov     r13, [rel csv_len]
    xor     r14, r14

.skip_hdr:
    test    r13, r13
    jz      .done
    mov     al, [r12]
    inc     r12
    dec     r13
    cmp     al, 10
    jne     .skip_hdr

.line:
    test    r13, r13
    jz      .done
    mov     al, [r12]
    cmp     al, '#'
    je      .skip
    cmp     al, 10
    je      .skip

    ; Parse token
    mov     rax, r14
    shl     rax, 4
    lea     rbx, [rel cmd_tokens]
    add     rbx, rax
    xor     r15, r15
.tok:
    mov     al, [r12]
    cmp     al, '|'
    je      .tok_done
    mov     [rbx + r15], al
    inc     r12
    dec     r13
    inc     r15
    jmp     .tok
.tok_done:
    mov     byte [rbx + r15], 0
    inc     r12
    dec     r13
    
    ; Parse param type (num/str/lbl)
    mov     al, [r12]
    lea     rbx, [rel cmd_param_types]
    cmp     al, 'n'
    je      .is_num
    cmp     al, 's'
    je      .is_str
    cmp     al, 'l'
    je      .is_lbl
    mov     byte [rbx + r14], 'n'   ; default
    jmp     .skip_to_pipe
    
.is_num:
    mov     byte [rbx + r14], 'n'
    jmp     .skip_to_pipe
    
.is_str:
    mov     byte [rbx + r14], 's'
    jmp     .skip_to_pipe
    
.is_lbl:
    mov     byte [rbx + r14], 'l'
    jmp     .skip_to_pipe
    
.skip_to_pipe:
    test    r13, r13
    jz      .done
    mov     al, [r12]
    inc     r12
    dec     r13
    cmp     al, '|'
    jne     .skip_to_pipe
    
    ; Parse template
    mov     rax, r14
    shl     rax, 3
    lea     rbx, [rel cmd_tmpls]
    mov     [rbx + rax], r12
    xor     r10, r10
.tmpl_scan:
    test    r13, r13
    jz      .tmpl_end
    mov     al, [r12]
    cmp     al, 10
    je      .tmpl_end
    inc     r12
    dec     r13
    inc     r10
    jmp     .tmpl_scan

.tmpl_end:
    mov     rax, r14
    shl     rax, 3
    lea     rbx, [rel cmd_tmpl_lens]
    mov     [rbx + rax], r10
    inc     r14
    jmp     .line

.skip:
    test    r13, r13
    jz      .done
    mov     al, [r12]
    inc     r12
    dec     r13
    cmp     al, 10
    jne     .skip
    jmp     .line

.done:
    mov     [rel cmd_count], r14
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

collect_strings:
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15

    lea     rsi, [rel inbuf]
    mov     rcx, [rel input_len]
    xor     r14, r14              ; string counter

.loop:
    test    rcx, rcx
    jz      .done
    
    ; Save current position
    mov     r11, rsi
    mov     r13, rcx
    
    ; Try matching commands that have 'str' param type
    xor     r15, r15
.try_cmd:
    cmp     r15, [rel cmd_count]
    jge     .no_match
    
    ; Check if this command has str param type
    lea     rax, [rel cmd_param_types]
    cmp     byte [rax + r15], 's'
    jne     .next_cmd
    
    ; Try matching the token
    mov     rax, r15
    shl     rax, 4
    lea     rbx, [rel cmd_tokens]
    add     rbx, rax
    
    ; Reset to saved position
    mov     rsi, r11
    mov     rcx, r13
    mov     r12, rbx
.match_tok:
    test    rcx, rcx
    jz      .next_cmd
    mov     al, [r12]
    test    al, al
    jz      .find_quote
    cmp     al, [rsi]
    jne     .next_cmd
    inc     r12
    inc     rsi
    dec     rcx
    jmp     .match_tok

.find_quote:
    test    rcx, rcx
    jz      .done
    mov     al, [rsi]
    cmp     al, 39              ; '
    je      .got_quote
    inc     rsi
    dec     rcx
    jmp     .find_quote

.got_quote:
    inc     rsi
    dec     rcx
    
    ; Save string pointer
    lea     rax, [rel str_ptrs]
    mov     [rax + r14*8], rsi
    
    ; Find closing quote and measure length
    xor     r12, r12
.scan_str:
    test    rcx, rcx
    jz      .done
    mov     al, [rsi]
    cmp     al, 39              ; '
    je      .str_done
    inc     rsi
    dec     rcx
    inc     r12
    jmp     .scan_str

.str_done:
    inc     rsi
    dec     rcx
    lea     rax, [rel str_lens]
    mov     [rax + r14*8], r12
    inc     r14
    jmp     .loop

.next_cmd:
    inc     r15
    jmp     .try_cmd

.no_match:
    ; No match, advance by 1
    mov     rsi, r11
    mov     rcx, r13
    inc     rsi
    dec     rcx
    jmp     .loop

.skip:
    inc     rsi
    dec     rcx
    jmp     .loop

.done:
    mov     [rel str_count], r14
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

output_string_defs:
    push    rbx
    push    r12

    xor     r12, r12

.loop:
    cmp     r12, [rel str_count]
    jge     .done

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel str_label]
    mov     edx, str_label_len
    syscall

    mov     rax, r12
    call    write_digit

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel str_def]
    mov     edx, str_def_len
    syscall

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel quote]
    mov     edx, 1
    syscall

    lea     rax, [rel str_ptrs]
    mov     rsi, [rax + r12*8]
    lea     rax, [rel str_lens]
    mov     rdx, [rax + r12*8]
    mov     eax, SYS_write
    mov     edi, 1
    syscall

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel quote]
    mov     edx, 1
    syscall

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel newline]
    mov     edx, 1
    syscall

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel str_label]
    mov     edx, str_label_len
    syscall

    mov     rax, r12
    call    write_digit

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel str_len_label]
    mov     edx, str_len_label_len
    syscall

    mov     rax, r12
    call    write_digit

    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel newline]
    mov     edx, 1
    syscall

    inc     r12
    jmp     .loop

.done:
    pop     r12
    pop     rbx
    ret

collect_labels:
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    
    lea     rsi, [rel inbuf]
    mov     rcx, [rel input_len]
    xor     r14, r14              ; label count
    xor     r15, r15              ; code position counter
    
.loop:
    test    rcx, rcx
    jz      .done
    
    ; Skip whitespace
    mov     al, [rsi]
    cmp     al, ' '
    je      .skip
    cmp     al, 9
    je      .skip
    cmp     al, 10
    je      .skip
    cmp     al, ';'
    je      .skip
    
    ; Check for label (alphanumeric followed by ':')
    mov     r12, rsi
    xor     r13, r13          ; label name length
    
.scan_name:
    test    rcx, rcx
    jz      .not_label
    mov     al, [r12]
    
    ; Check if ':' found
    cmp     al, ':'
    je      .found_label
    
    ; Check if valid label character (a-z, A-Z, 0-9, _)
    cmp     al, 'a'
    jb      .check_upper
    cmp     al, 'z'
    jbe     .valid_char
.check_upper:
    cmp     al, 'A'
    jb      .check_digit
    cmp     al, 'Z'
    jbe     .valid_char
.check_digit:
    cmp     al, '0'
    jb      .check_underscore
    cmp     al, '9'
    jbe     .valid_char
.check_underscore:
    cmp     al, '_'
    je      .valid_char
    
    ; Not a valid label char, skip this token
    jmp     .not_label
    
.valid_char:
    inc     r12
    dec     rcx
    inc     r13
    cmp     r13, 15           ; max label length
    jl      .scan_name
    jmp     .not_label
    
.found_label:
    ; Store label name
    mov     rax, r14
    shl     rax, 4            ; * 16 bytes per label
    lea     rbx, [rel label_names]
    add     rbx, rax
    
    ; Copy label name
    push    rsi
    push    rcx
    mov     rdi, rbx
    mov     rsi, [rsp + 16]   ; original position
    mov     rcx, r13          ; name length
    rep movsb
    mov     byte [rdi], 0     ; null terminate
    pop     rcx
    pop     rsi
    
    ; Store code position
    lea     rbx, [rel label_positions]
    mov     rax, r14                  ; ← NEW LINE
    shl     rax, 3                    ; ← NEW LINE - multiply by 8
    mov     [rbx + rax], r15

    inc     r14
    inc     r12
    dec     rcx
    mov     rsi, r12
    jmp     .loop
    
.not_label:
    ; Not a label, count this as code
    ; Skip to next semicolon
.skip_to_semi:
    test    rcx, rcx
    jz      .done
    mov     al, [rsi]
    inc     rsi
    dec     rcx
    cmp     al, ';'
    jne     .skip_to_semi
    
    ; Each command = 1 code unit
    inc     r15
    jmp     .loop
    
.skip:
    inc     rsi
    dec     rcx
    jmp     .loop
    
.done:
    mov     [rel label_count], r14
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

generate_code:
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15

.stmt_loop:
    mov     rax, [rel input_pos]
    mov     rcx, [rel input_len]
    sub     rcx, rax
    jle     .done
    
    lea     rsi, [rel inbuf]
    add     rsi, rax

.skip_ws:
    test    rcx, rcx
    jz      .done
    mov     al, [rsi]
    cmp     al, 32                ; space
    je      .ws_char
    cmp     al, 9                 ; tab
    je      .ws_char
    jmp     .start_token_match    ; found non-whitespace
    
.ws_char:
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    jmp     .skip_ws
.start_token_match:

.try_cmd:
    mov     r11, rsi
    mov     r10, rcx
    mov     r14, rsi 
.check_colon:
    test    r10, r10
    jz      .not_label_def
    mov     al, [r11]
    cmp     al, ':'
    je      .is_label_def
    cmp     al, ' '
    je      .not_label_def
    cmp     al, ';'
    je      .not_label_def
    inc     r11
    dec     r10
    jmp     .check_colon
    
.is_label_def:
    ; Build output: .L_<name>:\n
    lea     rdi, [rel outbuf]
    mov     byte [rdi], '.'
    mov     byte [rdi+1], 'L'
    mov     byte [rdi+2], '_'
    add     rdi, 3
    
    ; Copy label name  
    mov     rsi, r14              ; ← Now r14 is correctly set!
    mov     rcx, r11              
    sub     rcx, r14              ; length of label name
    rep movsb
    mov     byte [rdi], ':'
    inc     rdi
    mov     byte [rdi], 10
    inc     rdi
    
    ; Calculate total length
    lea     rax, [rel outbuf]
    mov     rdx, rdi
    sub     rdx, rax              ; total length
    
    ; Output
    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel outbuf]
    syscall
    
    ; Skip past the ':' in input
    mov     rax, r11
    lea     rbx, [rel inbuf]
    sub     rax, rbx
    inc     rax           ; skip ':'
    mov     [rel input_pos], rax
    
    ; NEW: Skip whitespace after ':'
    lea     rsi, [rel inbuf]
    add     rsi, rax
    mov     rcx, [rel input_len]
    sub     rcx, rax

.skip_space_after_label:
    test    rcx, rcx
    jz      .stmt_loop
    mov     al, [rsi]
    cmp     al, ' '
    jne     .done_skip_space
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    jmp     .skip_space_after_label

.done_skip_space:
    jmp     .stmt_loop
    
.not_label_def:
    xor     r12, r12
.try_next:
    mov     r13, [rel cmd_count]
    cmp     r12, r13
    jge     .skip_stmt
    
    mov     rax, r12
    shl     rax, 4
    lea     r10, [rel cmd_tokens]
    add     r10, rax
    
    lea     r14, [rel inbuf]
    add     r14, [rel input_pos]
    mov     r15, rcx
.cmp:
    mov     al, [r10]
    test    al, al
    jz      .found
    cmp     al, [r14]
    jne     .next
    inc     r10
    inc     r14
    dec     r15
    jmp     .cmp
.next:
    inc     r12
    jmp     .try_next

.found:
    mov     rax, r14
    lea     rbx, [rel inbuf]
    sub     rax, rbx
    mov     [rel input_pos], rax
    
    ; ← ADD THIS: Reload rsi and rcx from updated position
    lea     rsi, [rel inbuf]
    add     rsi, rax
    mov     rcx, [rel input_len]
    sub     rcx, rax
    mov     r15, rcx             ; ← Save remaining length
    
    ; Now continue with param type checking...
    lea     rax, [rel cmd_param_types]
    mov     al, [rax + r12]
    cmp     al, 's'
    je      .skip_str
    cmp     al, 'l'
    je      .handle_label
    
    ; Handle numeric parameter
    cmp     byte [rsi], ' '
    jne     .skip_stmt
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    
    mov     r8, rsi
    xor     r9, r9
    jmp     .dig 

.handle_label:                   ; NEW SECTION
    ; Skip whitespace
    cmp     byte [rsi], ' '
    jne     .skip_stmt
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    
    ; Find label name
    mov     r8, rsi           ; start of label name
    xor     r9, r9            ; length

.scan_label:
    test    rcx, rcx
    jz      .got_label
    mov     al, [rsi]
    cmp     al, ' '
    je      .got_label
    cmp     al, ';'
    je      .got_label
    cmp     al, 10
    je      .got_label
    inc     rsi
    inc     r9
    dec     rcx
    jmp     .scan_label
    
.got_label:
    ; Update input_pos to after label name
    mov     rax, rsi
    lea     rbx, [rel inbuf]
    sub     rax, rbx
    mov     [rel input_pos], rax
    
    ; Save label for template substitution
    mov     [rel save_param], r8
    mov     [rel save_plen], r9
    
    ; NEW: Skip to semicolon
    lea     rsi, [rel inbuf]
    add     rsi, rax
    mov     rcx, [rel input_len]
    sub     rcx, rax
    
.skip_to_semi_after_label:
    test    rcx, rcx
    jz      .output_label
    mov     al, [rsi]
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    cmp     al, ';'
    jne     .skip_to_semi_after_label
    
.output_label:
    call    output_template_label
    jmp     .stmt_loop

.dig:
    test    rcx, rcx
    jz      .got_num
    mov     al, [rsi]
    cmp     al, '0'
    jb      .got_num
    cmp     al, '9'
    ja      .got_num
    inc     rsi
    inc     r9
    dec     rcx
    jmp     .dig

.got_num:
    mov     rax, rsi
    lea     rbx, [rel inbuf]
    sub     rax, rbx
    mov     [rel input_pos], rax
    
    mov     [rel save_param], r8
    mov     [rel save_plen], r9
    
    ; NEW: Skip to semicolon after number
    mov     rcx, [rel input_len]
    sub     rcx, rax              ; rcx = remaining bytes
    
.skip_to_semi_after_num:
    test    rcx, rcx
    jz      .call_output
    mov     al, [rsi]             ; ← BUG: rsi was already updated!
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    cmp     al, ';'
    jne     .skip_to_semi_after_num
    
.call_output:
    call    output_template_p0
    jmp     .stmt_loop

.skip_str:
    ; First, skip to opening quote
.find_open_quote:
    test    rcx, rcx
    jz      .str_done
    mov     al, [rsi]
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    cmp     al, 39                ; opening quote
    jne     .find_open_quote
    
    ; Now skip to closing quote
.find_close_quote:
    test    rcx, rcx
    jz      .str_done
    mov     al, [rsi]
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    cmp     al, 39                ; closing quote
    jne     .find_close_quote
    
.skip_to_semi_after_str:
    test    rcx, rcx
    jz      .str_done
    mov     al, [rsi]
    inc     rsi
    dec     rcx
    inc     qword [rel input_pos]
    cmp     al, ';'
    jne     .skip_to_semi_after_str

.str_done:
    call    output_template_id
    jmp     .stmt_loop

.skip_stmt:
    ; Skip to next semicolon and continue
    lea     rsi, [rel inbuf]
    add     rsi, [rel input_pos]
    mov     rcx, [rel input_len]
    mov     rax, [rel input_pos]
    sub     rcx, rax
    
.skip_to_semi:
    test    rcx, rcx
    jz      .done
    mov     al, [rsi]
    inc     rsi
    dec     rcx
    cmp     al, ';'
    jne     .skip_to_semi
    
    ; Update input_pos and continue to next statement
    mov     rax, rsi
    lea     rbx, [rel inbuf]
    sub     rax, rbx
    mov     [rel input_pos], rax
    jmp     .stmt_loop

.done:
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

output_template_p0:
    push    rbx
    push    r12
    push    r13

    mov     rax, r12
    shl     rax, 3
    lea     rbx, [rel cmd_tmpls]
    mov     r12, [rbx + rax]
    lea     rbx, [rel cmd_tmpl_lens]
    mov     r13, [rbx + rax]
    
    lea     rbx, [rel outbuf]
    xor     r10, r10
.tmpl:
    test    r13, r13
    jz      .out
    mov     al, [r12]
    
    cmp     al, '~'
    je      .do_newline
    
    cmp     al, '{'
    je      .sub
    
    mov     [rbx + r10], al
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl

.do_newline:
    mov     byte [rbx + r10], 10
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl

.sub:
    cmp     byte [r12+1], 'p'
    jne     .nosub
    cmp     byte [r12+2], '0'
    jne     .nosub
    cmp     byte [r12+3], '}'
    jne     .nosub
    
    mov     r14, [rel save_param]
    mov     r15, [rel save_plen]
.cp:
    test    r15, r15
    jz      .subdone
    mov     al, [r14]
    mov     [rbx + r10], al
    inc     r10
    inc     r14
    dec     r15
    jmp     .cp
.subdone:
    add     r12, 4
    sub     r13, 4
    jmp     .tmpl

.nosub:
    mov     [rbx + r10], al
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl

.out:
    mov     eax, SYS_write
    mov     edi, 1
    mov     rsi, rbx
    mov     rdx, r10
    syscall
    
    pop     r13
    pop     r12
    pop     rbx
    ret

output_template_id:
    push    rbx
    push    r12
    push    r13

    mov     rax, r12
    shl     rax, 3
    lea     rbx, [rel cmd_tmpls]
    mov     r12, [rbx + rax]
    lea     rbx, [rel cmd_tmpl_lens]
    mov     r13, [rbx + rax]
    
    lea     rbx, [rel outbuf]
    xor     r10, r10
.tmpl:
    test    r13, r13
    jz      .out
    mov     al, [r12]
    
    cmp     al, '~'
    je      .do_newline
    
    cmp     al, '{'
    je      .sub
    
    mov     [rbx + r10], al
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl

.do_newline:
    mov     byte [rbx + r10], 10
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl

.sub:
    cmp     byte [r12+1], 'i'
    jne     .nosub
    cmp     byte [r12+2], 'd'
    jne     .nosub
    cmp     byte [r12+3], '}'
    jne     .nosub
    
    mov     rax, [rel current_str_id]
    add     al, '0'
    mov     [rbx + r10], al
    inc     r10
    add     r12, 4
    sub     r13, 4
    jmp     .tmpl

.nosub:
    mov     [rbx + r10], al
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl

.out:
    mov     eax, SYS_write
    mov     edi, 1
    mov     rsi, rbx
    mov     rdx, r10
    syscall
    
    inc     qword [rel current_str_id]
    
    pop     r13
    pop     r12
    pop     rbx
    ret

output_template_label:
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    
    ; Get template
    mov     rax, r12
    shl     rax, 3
    lea     rbx, [rel cmd_tmpls]
    mov     r12, [rbx + rax]
    lea     rbx, [rel cmd_tmpl_lens]
    mov     r13, [rbx + rax]
    
    lea     rbx, [rel outbuf]
    xor     r10, r10
    
.tmpl:
    test    r13, r13
    jz      .out
    mov     al, [r12]
    
    cmp     al, '~'
    je      .do_newline
    
    cmp     al, '{'
    je      .sub
    
    mov     [rbx + r10], al
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl
    
.do_newline:
    mov     byte [rbx + r10], 10
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl
    
.sub:
    ; Check for {label}
    cmp     byte [r12+1], 'l'
    jne     .nosub
    cmp     byte [r12+2], 'a'
    jne     .nosub
    cmp     byte [r12+3], 'b'
    jne     .nosub
    cmp     byte [r12+4], 'e'
    jne     .nosub
    cmp     byte [r12+5], 'l'
    jne     .nosub
    cmp     byte [r12+6], '}'
    jne     .nosub
    
    ; Find label and output name with prefix
    ; For now, just output the label name directly
    ; (proper implementation would output .L_<name>)
    mov     byte [rbx + r10], '.'
    inc     r10
    mov     byte [rbx + r10], 'L'
    inc     r10
    mov     byte [rbx + r10], '_'
    inc     r10
    
    ; Copy label name
    mov     r14, [rel save_param]
    mov     r15, [rel save_plen]
.copy_label:
    test    r15, r15
    jz      .subdone
    mov     al, [r14]
    mov     [rbx + r10], al
    inc     r10
    inc     r14
    dec     r15
    jmp     .copy_label
    
.subdone:
    add     r12, 7        ; skip "{label}"
    sub     r13, 7
    jmp     .tmpl
    
.nosub:
    mov     [rbx + r10], al
    inc     r10
    inc     r12
    dec     r13
    jmp     .tmpl
    
.out:
    mov     eax, SYS_write
    mov     edi, 1
    mov     rsi, rbx
    mov     rdx, r10
    syscall
    
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

write_digit:
    push    rax
    push    rsi
    push    rdx
    push    rdi

    add     al, '0'
    mov     byte [rel outbuf], al
    mov     eax, SYS_write
    mov     edi, 1
    lea     rsi, [rel outbuf]
    mov     edx, 1
    syscall

    pop     rdi
    pop     rdx
    pop     rsi
    pop     rax
    ret
