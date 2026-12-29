; Fetching documents. Only over https: nothing the shell fetches has a reason to travel in the open.
;
; Built with -DWEB_TEST it also takes plain http, but only from this computer, for the tests.
%include "macros.inc"
extern alloc, free_, grow, pool_add

WEB_MOST equ 8 << 20        ; a longer answer is cut off
WEB_PIECE equ 16384

section .text
; The document at address rcx, with more headers rdx (lines of text, or 0) → rax: bytes until the end of
; the turn, two zeros after them, or 0. r8: where the number of bytes goes; without an answer, the status
; the server gave instead, or 0. Waits; not for the thread of the window.
proc web_get
 local %$u, URL_COMPONENTS_size
 local %$host, 520
 local %$more
 local %$length
 local %$path
 local %$session
 local %$link
 local %$ask
 local %$code
 local %$four
 local %$got
 begin
 mov rsi, rcx
 mov [%$more], rdx
 mov [%$length], r8
 xor eax, eax
 mov [r8], rax
 mov [%$session], rax
 mov [%$link], rax
 mov [%$ask], rax
 xor r12d, r12d             ; the bytes
 xor r13d, r13d             ; how many
 lea rdi, [%$u]
 mov ecx, URL_COMPONENTS_size / 8
 rep stosq
 mov dword [%$u + URL_COMPONENTS.dw_struct_size], URL_COMPONENTS_size
 mov dword [%$u + URL_COMPONENTS.dw_host_name_length], -1
 mov dword [%$u + URL_COMPONENTS.dw_url_path_length], -1
 inv WinHttpCrackUrl, rsi, 0, 0, &%$u
 test eax, eax
 jz .no
 cmp dword [%$u + URL_COMPONENTS.n_scheme], WINHTTP_INTERNET_SCHEME_HTTPS
%ifndef WEB_TEST
 jne .no
%endif
 mov rsi, [%$u + URL_COMPONENTS.lpsz_host_name]
 mov ecx, [%$u + URL_COMPONENTS.dw_host_name_length]
 test rsi, rsi
 jz .no
 cmp ecx, 255
 ja .no
 lea rdi, [%$host]
 rep movsw
 mov word [rdi], 0
 ; The path goes on to the end of the address, with what is behind the question mark.
 mov rax, [%$u + URL_COMPONENTS.lpsz_url_path]
 mov [%$path], rax
 test rax, rax
 jz .no
 mov r14d, WINHTTP_FLAG_SECURE
 mov r15d, WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY
%ifdef WEB_TEST
 mov r15d, 1                ; no proxy, and nobody but this computer
 lw rdx, "127.0.0.1"
 lea rcx, [%$host]
 extern wsame
 call wsame
 test eax, eax
 jz .no
 cmp dword [%$u + URL_COMPONENTS.n_scheme], WINHTTP_INTERNET_SCHEME_HTTPS
 je .secure
 xor r14d, r14d
.secure:
%endif

 lw rcx, "Smooth/0.4.0"
 inv WinHttpOpen, rcx, r15, 0, 0, 0
 mov [%$session], rax
 test rax, rax
 jz .no
 inv WinHttpSetTimeouts, [%$session], 5000, 5000, 5000, 10000
 test eax, eax
 jz .no
 ; No compression: with it, reading fails on some machines, and the documents are small.
 movzx r8d, word [%$u + URL_COMPONENTS.n_port]
 inv WinHttpConnect, [%$session], &%$host, r8, 0
 mov [%$link], rax
 test rax, rax
 jz .no
 lw rdx, "GET"
 inv WinHttpOpenRequest, [%$link], rdx, [%$path], 0, 0, 0, r14
 mov [%$ask], rax
 test rax, rax
 jz .no
 mov rdx, [%$more]
 xor r8d, r8d
 test rdx, rdx
 jz .send
 mov r8d, -1                ; measured by its zero
.send:
 inv WinHttpSendRequest, [%$ask], rdx, r8, 0, 0, 0, 0
 test eax, eax
 jz .no
 inv WinHttpReceiveResponse, [%$ask], 0
 test eax, eax
 jz .no
 mov dword [%$four], 4
 inv WinHttpQueryHeaders, [%$ask], WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, 0, &%$code, &%$four, 0
 test eax, eax
 jz .no
 mov eax, [%$code]
 cmp eax, 200
 je .good
 mov rdx, [%$length]
 mov [rdx], rax
 jmp .no

.good:
 mov r14d, 4 * WEB_PIECE    ; room
 call_ alloc, r14
 mov r12, rax
.piece:
 lea rax, [r13 + WEB_PIECE + 4]
 cmp rax, r14
 jbe .room
 add r14, r14
 call_ grow, r12, r14
 mov r12, rax
.room:
 mov dword [%$got], 0
 lea rdx, [r12 + r13]
 inv WinHttpReadData, [%$ask], rdx, WEB_PIECE, &%$got
 test eax, eax
 jz .broken                 ; half a document is none
 mov eax, [%$got]
 add r13, rax
 test eax, eax
 jz .whole
 cmp r13, WEB_MOST
 jbe .piece
.whole:
 mov dword [r12 + r13], 0
 mov rax, [%$length]
 mov [rax], r13
 lea rcx, [r12 + 1]         ; it belongs to the pool from now on
 call pool_add
 jmp .shut
.broken:
 call_ free_, r12
.no:
 xor r12d, r12d
.shut:
 ; Every handle is closed whatever happened: a connection left open would stay for good.
 call_ web_shut, [%$ask]
 call_ web_shut, [%$link]
 call_ web_shut, [%$session]
 mov rax, r12
 leave_
endproc
proc web_shut
 begin
 test rcx, rcx
 jz .out
 inv WinHttpCloseHandle, rcx
.out:
 leave_
endproc
