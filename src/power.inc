; What power.asm knows about plans.
%ifndef POWER_INC
%define POWER_INC
PLAN_LETTERS equ 128
struc PLAN
.id: resb 16                ; the number Windows knows it by
.active: resd 1
.pad: resd 1
.name: resw PLAN_LETTERS
endstruc
MOST_PLANS equ 16
%endif
