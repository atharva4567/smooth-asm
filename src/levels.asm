; How loud the music is in five bands, for the bars that dance beside it.
;
; Listens to what is being played, about 30 times a second. Only the loudness leaves this file; the
; sound itself is thrown away.
%include "macros.inc"
%include "float.inc"
%include "panel.inc"
extern own, pool_drain, m_cos, m_log10
extern MMDeviceEnumerator, IID_IMMDeviceEnumerator, IID_IAudioClient, IID_IAudioCaptureClient

; Methods the list in win.inc does not have
IAudioClient.get_mix_format equ 64
IAudioCaptureClient.get_buffer equ 24

N equ 1024                  ; samples looked at together
BANDS equ 5
M_LEVELS equ 0x8005

section .bss
alignb 16
global levels_now
levels_now: resd BANDS      ; 0 to 1
on_: resd 1
at_: resd 1                 ; where the next sample goes
rate: resd 1
alignb 16
out_: resd BANDS            ; smoothed
now_: resd BANDS
alignb 16
ring: resd N
re: resd N
im: resd N
turn: resd N                ; the cosine of every part of a turn
alignb 8
go: resq 1

section .rdata
align 4
edges: dd 50.0, 160.0, 400.0, 1000.0, 3000.0, 10000.0

section .text
; Begins to listen. The window gets message 0x8005 whenever `levels_now` has changed.
proc levels_start
 begin
 mov dword [on_], 1
 cmp qword [go], 0
 jne .there
 inv CreateEventW, 0, 0, 0, 0
 mov [go], rax
 call_ spawn, &levels_thread, 0
.there:
 inv SetEvent, [go]
 leave_
endproc
proc levels_stop
 begin
 mov dword [on_], 0
 xorps xmm0, xmm0
 movups [levels_now], xmm0
 movss [levels_now + 16], xmm0
 leave_
endproc

; One thread for good: it sleeps while there is nothing to listen to.
proc levels_thread
 begin
 call levels_table
.wait:
 inv WaitForSingleObject, [go], -1
.again:
 cmp dword [on_], 0
 je .wait
 ; The output may change or vanish; start over with whatever is there.
 call levels_capture
 call_ pool_drain, 0
 cmp dword [on_], 0
 je .wait
 inv Sleep, 500
 jmp .again
 leave_
endproc
proc levels_table
 begin
 xor ebx, ebx
 lea rsi, [turn]
.next:
 cvtsi2sd xmm0, ebx
 ld_ xmm1, 0.006135923151542565 ; a whole turn / N
 mulsd xmm0, xmm1
 call m_cos
 cvtsd2ss xmm0, xmm0
 movss [rsi + rbx * 4], xmm0
 inc ebx
 cmp ebx, N
 jb .next
 leave_
endproc

; Listens until it is no longer wanted or something goes wrong.
proc levels_capture
 local %$o
 local %$data
 local %$n
 local %$flags
 local %$any
 local %$quiet
 begin
 inv CoCreateInstance, &MMDeviceEnumerator, 0, CLSCTX_ALL, &IID_IMMDeviceEnumerator, &%$o
 failed .out
 call_ own, [%$o]
 com rax, IMMDeviceEnumerator.get_default_audio_endpoint, eRender, 1, &%$o
 failed .out
 call_ own, [%$o]
 com rax, IMMDevice.activate, &IID_IAudioClient, CLSCTX_ALL, 0, &%$o
 failed .out
 call_ own, [%$o]
 mov r12, rax
 com r12, IAudioClient.get_mix_format, &%$data
 failed .out
 mov rsi, [%$data]
 movzx r15d, word [rsi + WAVEFORMATEX.n_channels]
 cvtsi2ss xmm0, dword [rsi + WAVEFORMATEX.n_samples_per_sec]
 movss [rate], xmm0
 movzx edi, word [rsi + WAVEFORMATEX.w_bits_per_sample]
 ; A fifth of a second of room
 com r12, IAudioClient.initialize, AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK, 2000000, 0, rsi, 0
 mov ebx, eax
 inv CoTaskMemFree, rsi
 test ebx, ebx
 js .out
 ; The shared mix is always 32-bit float.
 cmp edi, 32
 jne .out
 test r15d, r15d
 jz .out
 com r12, IAudioClient.get_service, &IID_IAudioCaptureClient, &%$o
 failed .out
 call_ own, [%$o]
 mov r13, rax
 com r12, IAudioClient.start
 failed .out
 xor eax, eax
 mov [%$quiet], rax
 lea rdi, [ring]
 mov ecx, N
 rep stosd
 xorps xmm0, xmm0
 movups [out_], xmm0
 movss [out_ + 16], xmm0
.round:
 inv Sleep, 33
 cmp dword [on_], 0
 je .stop
 mov dword [%$any], 0
.packet:
 com r13, IAudioCaptureClient.get_next_packet_size, &%$n
 failed .stop
 cmp dword [%$n], 0
 je .heard
 com r13, IAudioCaptureClient.get_buffer, &%$data, &%$n, &%$flags, 0, 0
 failed .stop
 mov rsi, [%$data]
 test dword [%$flags], AUDCLNT_BUFFERFLAGS_SILENT
 jz .loud
 xor esi, esi
.loud:
 mov ecx, [%$n]
 test ecx, ecx
 jz .taken
 test rsi, rsi
 jz .store
 mov dword [%$any], 1
.store:
 cvtsi2ss xmm2, r15d
 lea rdi, [ring]
 mov edx, [at_]
.sample:
 xorps xmm0, xmm0
 test rsi, rsi
 jz .put
 mov eax, r15d
.channel:
 addss xmm0, [rsi]
 add rsi, 4
 dec eax
 jnz .channel
 divss xmm0, xmm2
.put:
 movss [rdi + rdx * 4], xmm0
 inc edx
 and edx, N - 1
 dec ecx
 jnz .sample
 mov [at_], edx
.taken:
 com r13, IAudioCaptureClient.release_buffer, dword [%$n]
 failed .stop
 jmp .packet
.heard:
 xorps xmm0, xmm0
 movups [now_], xmm0
 movss [now_ + 16], xmm0
 cmp dword [%$any], 0
 je .smooth
 movss xmm1, [rate]
 call_ levels_bands, &ring, _, &now_, dword [at_]
.smooth:
 ; Up at once, down gently
 lea rsi, [now_]
 lea rdi, [out_]
 xor ecx, ecx
 xor edx, edx
.band:
 movss xmm0, [rsi + rcx * 4]
 movss xmm1, [rdi + rcx * 4]
 subss xmm0, xmm1           ; how far there is to go
 lf xmm2, 0.65
 xorps xmm3, xmm3
 comiss xmm0, xmm3
 ja .up
 lf xmm2, 0.2
.up:
 mulss xmm0, xmm2
 addss xmm0, xmm1
 movss [rdi + rcx * 4], xmm0
 mf xmm1, 0.01
 comiss xmm0, xmm1
 jb .soft
 inc edx
.soft:
 inc ecx
 cmp ecx, BANDS
 jb .band
 inc dword [%$quiet]
 test edx, edx
 jz .silent
 mov dword [%$quiet], 0
.silent:
 ; Once the bars lie still nobody has to be told.
 cmp dword [%$quiet], 4
 jae .round
 cmp dword [on_], 0
 je .stop
 movups xmm0, [out_]
 movups [levels_now], xmm0
 movss xmm0, [out_ + 16]
 movss [levels_now + 16], xmm0
 mov rcx, [input_w]
 test rcx, rcx
 jz .round
 inv PostMessageW, rcx, M_LEVELS, 0, 0
 jmp .round
.stop:
 com r12, IAudioClient.stop
.out:
 leave_
endproc

; How loud five bands are, 0 to 1, in the N samples at rcx, the oldest at place r9d; xmm1: samples in
; a second → r8: five numbers
proc levels_bands
 local %$rate
 local %$lift
 begin
 mov r12, r8
 movss [%$rate], xmm1
 ; Fades in and out, and lies in the order the transform wants: the bits of its place turned round
 lea rsi, [re]
 lea rdi, [im]
 lea r10, [turn]
 lf xmm2, 0.5
 xorps xmm3, xmm3
 xor edx, edx
 xor r8d, r8d
.sample:
 movaps xmm0, xmm2
 mulss xmm0, [r10 + rdx * 4]
 movaps xmm1, xmm2
 subss xmm1, xmm0
 lea eax, [r9 + rdx]
 and eax, N - 1
 mulss xmm1, [rcx + rax * 4]
 movss [rsi + r8 * 4], xmm1
 movss [rdi + r8 * 4], xmm3
 mov eax, N / 2
.carry:
 test r8d, eax
 jz .placed
 xor r8d, eax
 shr eax, 1
 jnz .carry
.placed:
 or r8d, eax
 inc edx
 cmp edx, N
 jb .sample

 ; The transform. r8: half a block, r9: the step in `turn`, rbx: block, rcx: within it
 mov r8d, 1
 mov r9d, N / 2
.length:
 xor ebx, ebx
.block:
 xor ecx, ecx
.pair:
 mov eax, ecx
 imul eax, r9d
 movss xmm4, [r10 + rax * 4]
 add eax, N / 4             ; a quarter further it is minus the sine
 and eax, N - 1
 movss xmm5, [r10 + rax * 4]
 lea eax, [rbx + rcx]
 lea edx, [rax + r8]
 movss xmm0, [rsi + rdx * 4]
 movss xmm1, [rdi + rdx * 4]
 movaps xmm2, xmm0
 movaps xmm3, xmm1
 mulss xmm0, xmm4
 mulss xmm1, xmm5
 subss xmm0, xmm1
 mulss xmm2, xmm5
 mulss xmm3, xmm4
 addss xmm2, xmm3
 movss xmm1, [rsi + rax * 4]
 movss xmm3, [rdi + rax * 4]
 movaps xmm4, xmm1
 movaps xmm5, xmm3
 subss xmm4, xmm0
 subss xmm5, xmm2
 movss [rsi + rdx * 4], xmm4
 movss [rdi + rdx * 4], xmm5
 addss xmm1, xmm0
 addss xmm3, xmm2
 movss [rsi + rax * 4], xmm1
 movss [rdi + rax * 4], xmm3
 inc ecx
 cmp ecx, r8d
 jb .pair
 lea ebx, [rbx + r8 * 2]
 cmp ebx, N
 jb .block
 add r8d, r8d
 shr r9d, 1
 jnz .length

 ; The loudest place of each band
 xor ebx, ebx
 ff [%$lift], 1.0
.band:
 lea rax, [edges]
 movss xmm0, [rax + rbx * 4]
 movss xmm1, [rax + rbx * 4 + 4]
 mfop xmm0, mul, 1024.0
 mfop xmm1, mul, 1024.0
 divss xmm0, [%$rate]
 divss xmm1, [%$rate]
 cvttss2si ecx, xmm0
 cvttss2si edx, xmm1
 call place
 xchg ecx, edx
 call place
 xchg ecx, edx
 lea eax, [rcx + 1]
 cmp edx, eax
 cmovb edx, eax
 xorps xmm2, xmm2
.bin:
 movss xmm0, [rsi + rcx * 4]
 movss xmm1, [rdi + rcx * 4]
 mulss xmm0, xmm0
 mulss xmm1, xmm1
 addss xmm0, xmm1
 maxss xmm2, xmm0
 inc ecx
 cmp ecx, edx
 jb .bin
 sqrtss xmm0, xmm2
 mfop xmm0, div, 256.0      ; N / 4
 ; Music gets quieter towards the treble; lift it so that all bars dance.
 mulss xmm0, [%$lift]
 mfop xmm0, max, 0.000001
 cvtss2sd xmm0, xmm0
 call m_log10
 cvtsd2ss xmm0, xmm0
 mfop xmm0, mul, 20.0       ; decibels
 mfop xmm0, add, 52.0
 mfop xmm0, div, 46.0
 mfop xmm0, max, 0.0
 mfop xmm0, min, 1.0
 movss [r12 + rbx * 4], xmm0
 mf [%$lift], [%$lift], add, 0.9
 inc ebx
 cmp ebx, BANDS
 jb .band
 leave_
endproc
; Keeps ecx between 1 and the last place that means something. Changes only eax.
place:
 mov eax, 1
 cmp ecx, eax
 cmovl ecx, eax
 mov eax, N / 2 - 1
 cmp ecx, eax
 cmovg ecx, eax
 ret
