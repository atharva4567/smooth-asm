; Where each colour is: `c_text` and so on. In the order of palette.inc.
%ifndef COLORS_INC
%define COLORS_INC
extern pal, white, black, clear, palette_dark
%define c_text pal + 0
%define c_dim pal + 16
%define c_faint pal + 32
%define c_card pal + 48
%define c_track pal + 64
%define c_well pal + 80
%define c_raised pal + 96
%define c_glow pal + 112
%define c_line pal + 128
%define c_accent pal + 144
%define c_on_accent pal + 160
%define c_tint_top pal + 176
%define c_tint_bottom pal + 192
%define c_solid pal + 208
%define c_rim pal + 224
%define c_gleam pal + 240
%define c_sheen pal + 256
%define c_aura pal + 272
%define c_aura_far pal + 288
%define c_beam pal + 304
%define c_shade pal + 320
%define c_good pal + 336
%define c_warn pal + 352
%define c_bad pal + 368
%endif
