; What comes from outside: weather, contributions, limits of AI accounts, pictures for the desktop.
; Blocks are made whole on a worker, published by one pointer, and never changed after that.
%ifndef FEEDS_INC
%define FEEDS_INC
DAY_SECS equ 86400

; The kinds of sky
SKY_CLEAR equ 0
SKY_PARTLY equ 1
SKY_CLOUDY equ 2
SKY_FOG equ 3
SKY_RAIN equ 4
SKY_SNOW equ 5
SKY_STORM equ 6

struc HOUR
.hour: resd 1               ; on the clock of that place
.temp: resd 1
.sky: resd 1
.rain: resd 1               ; the chance of it in per cent
endstruc
MOST_HOURS equ 24
struc DAY
.date: resd 1               ; days since 1970, like all dates here
.low: resd 1
.high: resd 1
.sky: resd 1
endstruc
MOST_DAYS equ 16
struc WEATHER
.temp: resd 1
.feels: resd 1
.wind: resd 1
.humidity: resd 1
.sky: resd 1
.day: resd 1                ; 1 while the sun is up
.hours_n: resd 1
.days_n: resd 1
.hours: resb HOUR_size * MOST_HOURS
.days: resb DAY_size * MOST_DAYS
endstruc

; A day of contributions
struc BUSY
.date: resd 1
.level: resd 1              ; how dark it is, 0 to 4
.count: resd 1
endstruc
MOST_BUSY equ 800
struc BUSIES
.n: resd 1
.items: resb BUSY_size * MOST_BUSY
endstruc

; What the settings show; all of them texts
struc TOWN
.name: resq 1
.area: resq 1
.lat: resq 1
.lon: resq 1
endstruc
MOST_TOWNS equ 8
struc ACCOUNT
.id: resq 1
.name: resq 1
.maker: resq 1
.used: resq 1               ; `42% left`
endstruc

; One limit of an account
struc LIMIT
.label: resw 48             ; what is limited, when it is not simply everything
.used: resd 1               ; per cent
.pad: resd 1
.resets: resq 1             ; Unix seconds, 0 when nobody said
.length: resq 1             ; seconds
endstruc
MOST_LIMITS equ 16
; An account somewhere
struc PLAN
.id: resw 512               ; stays the same from one reading to the next, whoever did the reading
.name: resw 64
.maker: resw 64             ; whose service it is
.seen: resq 1               ; when the numbers were written, Unix seconds
.spare: resd 1              ; how often a limit can still be reset by hand
.n: resd 1
.limits: resb LIMIT_size * MOST_LIMITS
endstruc
MOST_PLANS equ 32
MOST_SOURCES equ 16
struc PLANS
.n: resd 1
.t3: resd 1                 ; accounts T3 Code knows, -1 when it is not on this computer
.claude: resd 1             ; 1 when Claude Code tells its limits
.own_n: resd 1
.own: resd MOST_SOURCES     ; how many accounts each source has
.items: resb PLAN_size * MOST_PLANS
endstruc
SEAT_BAR equ 0
SEAT_PANEL equ 1
SEAT_HIDDEN equ 2
%endif
